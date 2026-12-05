% [Alien pure view (erlang) | 306 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xar_cpp_spaces_loop/2, xar_cpp_indent/1, xar_cpp_oct_byte/1, xar_cpp_esc_ascii/1, xar_cpp_bidi_len/3, xar_cpp_oct_span/4, xar_cpp_escape_str_loop/6, xar_cpp_escape_str/1, xar_cpp_ends_with_bs_p/2, xar_cpp_sanitize_comment_loop/6, xar_cpp_sanitize_comment/2, xar_cpp_render_doc_prefix_loop/2, xar_cpp_render_docblock_for/4, xar_cpp_annotate_line/1, xar_cpp_fix_utf8/1, xar_cpp_kw_map/0, xar_cpp_helper_names/0, xar_cpp_internal_names/0, xar_cpp_all_under_p/3, xar_cpp_no_dunder_loop/5, xar_cpp_fix_head/2, xar_cpp_fmt_mod_segs/3, xar_cpp_fmt_mod_path/2, xar_cpp_sanitize_ident_base/2, xar_cpp_sanitize_ident/2, xar_cpp_pascal_ident/2, xar_cpp_decl_pascal/4, xar_cpp_user_defs_loop/2, xar_cpp_top_slash_defs_loop/3, xar_cpp_mangle_bases_and_map/4, xar_cpp_mangle_assign2/8, xar_cpp_build_mangle/2, xar_cpp_stbl_kw/1, xar_cpp_fn_name_for/3, xar_cpp_env_empty/1, xar_cpp_env_alloc/2, xar_cpp_env_alloc_wild/2, xar_cpp_lookup_pascal/4, xar_cpp_env_lookup/3, xar_cpp_add_used_idents/3, xar_cpp_env_apply_import/3, xar_cpp_collect_top_defs/4, xar_cpp_seed_def_names/4, xar_cpp_env_seed_top_defs/2, xar_cpp_tparam_fresh/2, xar_cpp_add_str_set/2, xar_cpp_disambig_tparams_loop/5, xar_cpp_disambig_tparams/5, xar_cpp_render_type_list/6, xar_cpp_render_type_tp/5, xar_cpp_render_type/4, xar_cpp_render_ret_type_tp/5, xar_cpp_render_ret_type/4, xar_cpp_multi_ret_ty_p/1, xar_cpp_tuple_alval_loop/2, xar_cpp_trait_name/3, xar_cpp_concept_pname/3, xar_cpp_concept_params_one/7, xar_cpp_concept_params/7, xar_cpp_method_raw/3, xar_cpp_member_ptys_loop/5, xar_cpp_member_sig_key/4, xar_cpp_impl_has_sig_p/5, xar_cpp_earlier_has_sig_p/6, xar_cpp_has_bool_pty_p/1, xar_cpp_bool_wrap_p/5, xar_cpp_bool_wrap_parts/7, xar_cpp_bool_wrap_decl/5, xar_cpp_impl_member_for/5, xar_cpp_impl_members_named/4, xar_cpp_concept_reqs/7, xar_cpp_concept_args/4, xar_cpp_impl_protos_for/6, xar_cpp_impl_bool_wraps/6, xar_cpp_trait_impl_protos/5, xar_cpp_impl_protos/4, xar_cpp_render_trait_env/3, xar_cpp_render_impl_env/3, xar_cpp_render_impl_defs/4, xar_cpp_fmt_tparams_decl_opts/3, xar_cpp_fmt_tparams_decl/2, xar_cpp_tparam_entry/6, xar_cpp_requires_terms/5, xar_cpp_tparams_decl_b/6, xar_cpp_tparam_entries/7, xar_cpp_fmt_tparams_use/1, xar_cpp_resolve_alias_loop/4, xar_cpp_resolve_alias/3, xar_cpp_split_targs_loop/6, xar_cpp_trim_spaces_l/3, xar_cpp_trim_spaces_r/3, xar_cpp_trim_spaces/1, xar_cpp_split_targs/1, xar_cpp_tuple_elem_tys/1, xar_cpp_in_fn_p/1, xar_cpp_cap_ref/1, xar_cpp_cap_val/1, xar_cpp_stbl_in_fn/1, xar_cpp_keyword_sym_p/1, xar_cpp_int_lit/1, xar_cpp_f64_lit/1, xar_cpp_fold_cons/2, xar_cpp_render_quote_list/2, xar_cpp_render_quote/1, xar_cpp_render_qq_list/5, xar_cpp_render_qq/4, xar_cpp_wrap_recv/1, xar_cpp_static_bool_p/3, xar_cpp_all_static_bool_p/3, xar_cpp_alien_ty_is_list_p/3, xar_cpp_expr_is_list_p/3, xar_cpp_render_cond_list/4, xar_cpp_render_cond/3, xar_cpp_render_andor/4, xar_cpp_infix_op/1, xar_cpp_cmp_op_p/1, xar_cpp_all_atoms_p/1, xar_cpp_render_cmp_chain/3, xar_cpp_cmp_bind_loop/5, xar_cpp_render_cmp_chain_safe/5, xar_cpp_render_infix/4, xar_cpp_render_expr_list/4, xar_cpp_render_map_pairs/2, xar_cpp_render_map_expr/3, xar_cpp_adt_vname/4, xar_cpp_extract_targs/2, xar_cpp_short_type_name/1, xar_cpp_last_colons/4, xar_cpp_type_matches_p/2, xar_cpp_extract_targs_any/2, xar_cpp_default_targs_loop/2, xar_cpp_zip_tmap/3, xar_cpp_render_adt_fields/8, xar_cpp_render_adt_lit_ty/5, xar_cpp_render_adt_lit/4, xar_cpp_env_for_callee_mod/3, xar_cpp_ty_mentions_tpset_p/2, xar_cpp_render_call_args/7, xar_cpp_expr_is_boxed_p/3, xar_cpp_try_struct_acc/4, xar_cpp_try_type_pred/4, xar_cpp_special_head_p/1, xar_cpp_compound_form_p/1, xar_cpp_render_iife_ret/5, xar_cpp_render_iife/3, xar_cpp_mutates_outer_p/3, xar_cpp_param_raw_set/3, xar_cpp_render_lambda_expr/4, xar_cpp_static_int_expr_p/2, xar_cpp_static_ty/3, xar_cpp_ternary_same_kind_p/4, xar_cpp_render_tuple_args/5, xar_cpp_render_typed_expr/4, xar_cpp_render_ret_expr/3, xar_cpp_binding_ty/2, xar_cpp_dyn_alias_p/2, xar_cpp_ret_needs_narrow_p/5, xar_cpp_pack_args_loop/3, xar_cpp_pack_args/2, xar_cpp_render_user_call/4, xar_cpp_render_index_call/5, xar_cpp_render_builtin_expr/3, xar_cpp_render_expr/3, xar_cpp_pat_or/5, xar_cpp_pat_list/4, xar_cpp_pat_vec/7, xar_cpp_scrut_is_struct_p/3, xar_cpp_scrut_is_variant_p/4, xar_cpp_single_adt_p/3, xar_cpp_pat_struct_name/5, xar_cpp_field_access/4, xar_cpp_pat_field_boxed_p/4, xar_cpp_pat_struct_fields_direct/7, xar_cpp_pat_struct/6, xar_cpp_pat_quote_eq/2, xar_cpp_pat_cond/4, xar_cpp_pat_collect_list_binds/5, xar_cpp_pat_collect_vec_binds/6, xar_cpp_pat_collect_struct_binds_direct/8, xar_cpp_pat_collect_binds/5, xar_cpp_under_prefixed_p/1, xar_cpp_emit_pat_binds/6, xar_cpp_match_struct_pat_info/4, xar_cpp_flatten_ws_loop/8, xar_cpp_flatten_ws/1, xar_cpp_render_guard_with_binds/4, xar_cpp_emit_nil_fallback/5, xar_cpp_render_match_or_guarded/15, xar_cpp_match_has_guard_p/1, xar_cpp_render_match_clauses_loop/10, xar_cpp_render_match_clauses/8, xar_cpp_collect_muts/2, xar_cpp_sym_mut_in_p/2, xar_cpp_emit_ret_str/4, xar_cpp_emit_let_line/7, xar_cpp_expr_is_opt_call_p/3, xar_cpp_let_prep_loop/6, xar_cpp_emit_let_bnds/3, xar_cpp_letstar_emit_loop/6, xar_cpp_mvlet_bind_loop/7, xar_cpp_any_true_p/1, xar_cpp_emit_void_lines/3, xar_cpp_emit_mvlet_direct/7, xar_cpp_scalar_lit_p/1, xar_cpp_emit_mvlet/5, xar_cpp_wrapped_parens_loop/6, xar_cpp_strip_outer_parens/1, xar_cpp_render_if_chain/10, xar_cpp_render_cond_chain/8, xar_cpp_case_keys_int_p/2, xar_cpp_case_all_int_p/3, xar_cpp_switch_case_labels/3, xar_cpp_split_case_default/2, xar_cpp_render_switch_clauses_opt/10, xar_cpp_case_if_cond/3, xar_cpp_render_case_if_clauses/9, xar_cpp_static_int_key_p/4, xar_cpp_render_case_stmt/7, xar_cpp_render_match_stmt/7, xar_cpp_render_recv_match_stmt/6, xar_cpp_render_stmts/7, xar_cpp_raw_param_names_loop/3, xar_ty_list_mentions_tpset_p/2, xar_ty_mentions_tpset_p/2, xar_cpp_render_param_type/4, xar_cpp_bind_params_loop/8, xar_cpp_bind_params/4, xar_cpp_record_param_types/3, xar_cpp_record_param_lists/5, xar_cpp_fmt_params/4, xar_cpp_fmt_params_def_loop/6, xar_cpp_fmt_params_def/6, xar_cpp_render_contract_asserts/5, xar_cpp_render_contract_comments/5, xar_cpp_clauses_values_arity/2, xar_cpp_expr_values_arity/1, xar_cpp_body_values_arity/1, xar_cpp_render_defun_proto/4, xar_cpp_collect_qq_refs_in/4, xar_cpp_collect_form_refs_in/3, xar_cpp_collect_form_refs/2, xar_cpp_collect_muts_and_used/4, xar_cpp_is_fn_or_macro_p/1, xar_cpp_fn_form_info/1, xar_cpp_collect_struct_fwds_loop/6, xar_cpp_collect_fwd_decls_loop/9, xar_cpp_render_defun_env/4, xar_cpp_prep_struct_fields/10, xar_cpp_struct_field_lines/3, xar_cpp_ctor_params/3, xar_cpp_ctor_inits/2, xar_cpp_render_defstruct_env/5, xar_cpp_data_decl_names/7, xar_cpp_ty_refs_set_p/2, xar_cpp_ty_list_refs_set_p/2, xar_cpp_collect_ty_refs/3, xar_cpp_collect_ty_list_refs/3, xar_cpp_collect_fields_ty_refs/3, xar_cpp_collect_variants_ty_refs/3, xar_cpp_fields_ref_self_p/2, xar_cpp_data_is_self_rec_p/2, xar_cpp_data_variant_types/8, xar_cpp_render_data_fwd_decls/8, xar_cpp_render_data_variants/11, xar_cpp_render_data_env/5, xar_cpp_render_type_alias_env/3, xar_cpp_render_import/2, xar_cpp_scope_last_defs/8, xar_cpp_mod_local_vals/2, xar_cpp_expr_refs_outer_p/3, xar_cpp_mod_refs_outer_p/2, xar_cpp_type_decl_form_p/1, xar_cpp_find_fwd_types/8, xar_cpp_mark_undef_refs/4, xar_cpp_emit_fwd_types_loop/7, xar_cpp_partition_scope/6, xar_cpp_diff_sets/3, xar_cpp_render_module_p1/6, xar_cpp_render_pass1/13, xar_cpp_add_member_refs/2, xar_cpp_collect_mod_needed_protos/7, xar_cpp_emit_split_mod_fwds/7, xar_cpp_render_module_p2/4, xar_cpp_render_pass2/9, xar_cpp_render_scope/6, xar_cpp_render_module_env/6, xar_cpp_prelude_code/1, xar_cpp_ident_byte_p/1, xar_cpp_scan_ident_end/3, xar_cpp_scan_al_loop/5, xar_cpp_scan_altypes_loop/5, xar_cpp_render_prelude/1, xar_cpp_has_in_either/3, xar_cpp_render_includes/2, xar_cpp_render_banner/1, xar_cpp_record_decl_type/3, xar_cpp_extract_field_tys/2, xar_cpp_prescan_struct_accs/6, xar_cpp_put_pred/4, xar_cpp_prescan_scope_types/2, xar_cpp_prescan_data_variants/10, xar_cpp_prescan_extras_loop/7, xar_cpp_prescan_extras/5, xar_render_cpp_program_full/4, xar_render_cpp_program/3, xar_render_cpp_program_src/3]).

%% Build 2-space indentation strings in 8-space chunks for C++20 nesting depths beyond the fast-path cache.
xar_cpp_spaces_loop(N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> case (N >= 4) of
            true -> xar_cpp_spaces_loop(al_wrap((N - 4)), al_cons("        ", Acc));
            false -> xar_cpp_spaces_loop(al_wrap((N - 1)), al_cons("  ", Acc))
        end
    end.

%% Return 2-space indentation for a C++20 nesting level, fast-pathing depths 0..8.
xar_cpp_indent(Lvl) ->
    case Lvl of
        0 -> "";
        1 -> "  ";
        2 -> "    ";
        3 -> "      ";
        4 -> "        ";
        5 -> "          ";
        6 -> "            ";
        7 -> "              ";
        8 -> "                ";
        _ -> xar_cpp_spaces_loop(Lvl, nil)
    end.

%% Format a byte as a 3-digit C++ octal escape `\NNN` (immune to greedy hex-escape continuation).
xar_cpp_oct_byte(Cc) ->
    ("\\" ++ bytes_byte(al_wrap((48 + ((Cc bsr 6) band 7)))) ++ bytes_byte(al_wrap((48 + ((Cc bsr 3) band 7)))) ++ bytes_byte(al_wrap((48 + (Cc band 7))))).

%% Map ASCII control characters, quotes, and backslashes to canonical C++ string escapes.
xar_cpp_esc_ascii(Cc) ->
    case Cc of
        10 -> "\\n";
        13 -> "\\r";
        9 -> "\\t";
        34 -> "\\\"";
        92 -> "\\\\";
        _ -> xar_cpp_oct_byte(Cc)
    end.

%% Check whether byte sequence at `i` in `s` is a UTF-8 bidirectional control character (`-Wbidi-chars`).
xar_cpp_bidi_len(S, I, N) ->
    C0 = al_at(S, I),
    case ((C0 =:= 216) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 156)) of
        true -> 2;
        false -> case ((C0 =:= 226) andalso (al_wrap((I + 2)) < N)) of
            true -> C1 = al_at(S, al_wrap((I + 1))),
            C2 = al_at(S, al_wrap((I + 2))),
            case ((C1 =:= 128) andalso
                ((C2 =:= 142) orelse (C2 =:= 143) orelse ((C2 >= 170) andalso (C2 =< 174)))) of
                true -> 3;
                false -> case ((C1 =:= 129) andalso (C2 >= 166) andalso (C2 =< 169)) of
                    true -> 3;
                    false -> 0
                end
            end;
            false -> 0
        end
    end.

%% Format `k` consecutive raw bytes starting at `i` as 3-digit C++ octal escapes (used for UTF-8 bidi chars).
xar_cpp_oct_span(S, I, K, Acc) ->
    case (K =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xar_cpp_oct_span(S, al_wrap((I + 1)), al_wrap((K - 1)), al_cons(xar_cpp_oct_byte(al_at(S, I)), Acc))
    end.

%% Tail-recursively escape a byte string into a lossless C++20 double-quoted literal, escaping `??` and bidi chars and tracking embedded NUL bytes.
xar_cpp_escape_str_loop(S, I, N, Seg, Acc, HasNul) ->
    case (I >= N) of
        true ->
            Acc2 = case (I > Seg) of
                true -> al_cons(al_sub(S, Seg, I), Acc);
                false -> Acc
            end,
            Lit = bytes_concat(al_cons("\"", lists:reverse(al_cons("\"", Acc2)))),
            case al_truthy(HasNul) of
                true -> ("std::string(" ++ Lit ++ ", " ++ al_str(N) ++ ")");
                false -> Lit
            end;
        false ->
            Cc = al_at(S, I),
            case (Cc < 128) of
                true ->
                    case ((Cc =:= 34) orelse (Cc =:= 92) orelse (Cc < 32) orelse (Cc =:= 127)) of
                        true -> Acc2_1 = case (I > Seg) of
                            true -> al_cons(al_sub(S, Seg, I), Acc);
                            false -> Acc
                        end,
                        xar_cpp_escape_str_loop(
                            S,
                            al_wrap((I + 1)),
                            N,
                            al_wrap((I + 1)),
                            al_cons(xar_cpp_esc_ascii(Cc), Acc2_1),
                            case HasNul of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (Cc =:= 0) end
                        );
                        false -> case ((Cc =:= 63) andalso (I > 0) andalso (al_at(S, al_wrap((I - 1))) =:= 63)) of
                            true -> Acc2_2 = case (I > Seg) of
                                true -> al_cons(al_sub(S, Seg, I), Acc);
                                false -> Acc
                            end,
                            xar_cpp_escape_str_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons("\\?", Acc2_2), HasNul);
                            false -> xar_cpp_escape_str_loop(S, al_wrap((I + 1)), N, Seg, Acc, HasNul)
                        end
                    end;
                false ->
                    Bk = xar_cpp_bidi_len(S, I, N),
                    case (Bk > 0) of
                        true ->
                            Acc2_3 = case (I > Seg) of
                                true -> al_cons(al_sub(S, Seg, I), Acc);
                                false -> Acc
                            end,
                            xar_cpp_escape_str_loop(
                                S,
                                al_wrap((I + Bk)),
                                N,
                                al_wrap((I + Bk)),
                                al_cons(xar_cpp_oct_span(S, I, Bk, nil), Acc2_3),
                                HasNul
                            );
                        false ->
                            K = xar_utf8_seq_len(S, I, N),
                            case (K > 0) of
                                true -> xar_cpp_escape_str_loop(S, al_wrap((I + K)), N, Seg, Acc, HasNul);
                                false ->
                                    Acc2_4 = case (I > Seg) of
                                        true -> al_cons(al_sub(S, Seg, I), Acc);
                                        false -> Acc
                                    end,
                                    xar_cpp_escape_str_loop(
                                        S,
                                        al_wrap((I + 1)),
                                        N,
                                        al_wrap((I + 1)),
                                        al_cons(xar_cpp_oct_byte(Cc), Acc2_4),
                                        HasNul
                                    )
                            end
                    end
            end
    end.

%% Wrap a byte string in a lossless C++20 string literal (`std::string("...", len)` when NUL is present).
xar_cpp_escape_str(S) ->
    xar_cpp_escape_str_loop(S, 0, al_len(S), 0, nil, nil).

%% Test whether `s` ends with `\` optionally followed by horizontal spaces/tabs (C++20 Phase-2 line splice trigger).
xar_cpp_ends_with_bs_p(S, I) ->
    case (I < 0) of
        true -> nil;
        false -> case al_truthy(begin
            C = al_at(S, I),
            ((C =:= 32) orelse (C =:= 9) orelse (C =:= 11) orelse (C =:= 12))
        end) of
            true -> xar_cpp_ends_with_bs_p(S, al_wrap((I - 1)));
            false -> (al_at(S, I) =:= 92)
        end
    end.

%% Sanitize C++20 comment text: strip line breaks/NUL/bad UTF-8/bidi chars, break `??` trigraphs and block delimiters.
xar_cpp_sanitize_comment_loop(S, I, N, Seg, IsBlock, Acc) ->
    case (I >= N) of
        true ->
            Out = case ((Acc =:= nil orelse Acc =:= []) andalso (Seg =:= 0)) of
                true -> S;
                false ->
                    bytes_concat(
                        lists:reverse(case (I > Seg) of
                            true -> al_cons(al_sub(S, Seg, I), Acc);
                            false -> Acc
                        end)
                    )
            end,
            case ((not al_truthy(IsBlock)) andalso
                al_truthy(xar_cpp_ends_with_bs_p(Out, al_wrap((al_len(Out) - 1))))) of
                true -> (Out ++ " //");
                false -> Out
            end;
        false ->
            Cc = al_at(S, I),
            case (Cc =:= 0) of
                true -> Acc2 = case (I > Seg) of
                    true -> al_cons(al_sub(S, Seg, I), Acc);
                    false -> Acc
                end,
                xar_cpp_sanitize_comment_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), IsBlock, al_cons("?", Acc2));
                false -> case ((Cc =:= 10) orelse (Cc =:= 13)) of
                    true -> Acc2_1 = case (I > Seg) of
                        true -> al_cons(al_sub(S, Seg, I), Acc);
                        false -> Acc
                    end,
                    xar_cpp_sanitize_comment_loop(
                        S,
                        al_wrap((I + 1)),
                        N,
                        al_wrap((I + 1)),
                        IsBlock,
                        al_cons(" ", Acc2_1)
                    );
                    false -> case ((Cc =:= 63) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 63)) of
                        true -> Acc2_2 = case (I > Seg) of
                            true -> al_cons(al_sub(S, Seg, I), Acc);
                            false -> Acc
                        end,
                        xar_cpp_sanitize_comment_loop(
                            S,
                            al_wrap((I + 1)),
                            N,
                            al_wrap((I + 1)),
                            IsBlock,
                            al_cons("? ", Acc2_2)
                        );
                        false -> case (al_truthy(IsBlock) andalso
                            (Cc =:= 42) andalso
                            (al_wrap((I + 1)) < N) andalso
                            (al_at(S, al_wrap((I + 1))) =:= 47)) of
                            true -> Acc2_3 = case (I > Seg) of
                                true -> al_cons(al_sub(S, Seg, I), Acc);
                                false -> Acc
                            end,
                            xar_cpp_sanitize_comment_loop(
                                S,
                                al_wrap((I + 2)),
                                N,
                                al_wrap((I + 2)),
                                IsBlock,
                                al_cons("* /", Acc2_3)
                            );
                            false -> case (al_truthy(IsBlock) andalso
                                (Cc =:= 47) andalso
                                (al_wrap((I + 1)) < N) andalso
                                (al_at(S, al_wrap((I + 1))) =:= 42)) of
                                true -> Acc2_4 = case (I > Seg) of
                                    true -> al_cons(al_sub(S, Seg, I), Acc);
                                    false -> Acc
                                end,
                                xar_cpp_sanitize_comment_loop(
                                    S,
                                    al_wrap((I + 2)),
                                    N,
                                    al_wrap((I + 2)),
                                    IsBlock,
                                    al_cons("/ *", Acc2_4)
                                );
                                false -> case ((Cc =:= 226) andalso
                                    (al_wrap((I + 2)) < N) andalso
                                    (al_at(S, al_wrap((I + 1))) =:= 128) andalso
                                    ((al_at(S, al_wrap((I + 2))) =:= 168) orelse (al_at(S, al_wrap((I + 2))) =:= 169))) of
                                    true -> Acc2_5 = case (I > Seg) of
                                        true -> al_cons(al_sub(S, Seg, I), Acc);
                                        false -> Acc
                                    end,
                                    xar_cpp_sanitize_comment_loop(
                                        S,
                                        al_wrap((I + 3)),
                                        N,
                                        al_wrap((I + 3)),
                                        IsBlock,
                                        al_cons(" ", Acc2_5)
                                    );
                                    false -> case (Cc >= 128) of
                                        true -> Bk = xar_cpp_bidi_len(S, I, N),
                                        case (Bk > 0) of
                                            true ->
                                                Acc2_6 = case (I > Seg) of
                                                    true -> al_cons(al_sub(S, Seg, I), Acc);
                                                    false -> Acc
                                                end,
                                                xar_cpp_sanitize_comment_loop(
                                                    S,
                                                    al_wrap((I + Bk)),
                                                    N,
                                                    al_wrap((I + Bk)),
                                                    IsBlock,
                                                    al_cons("?", Acc2_6)
                                                );
                                            false ->
                                                K = xar_utf8_seq_len(S, I, N),
                                                case (K > 0) of
                                                    true -> xar_cpp_sanitize_comment_loop(S, al_wrap((I + K)), N, Seg, IsBlock, Acc);
                                                    false ->
                                                        Acc2_7 = case (I > Seg) of
                                                            true -> al_cons(al_sub(S, Seg, I), Acc);
                                                            false -> Acc
                                                        end,
                                                        xar_cpp_sanitize_comment_loop(
                                                            S,
                                                            al_wrap((I + 1)),
                                                            N,
                                                            al_wrap((I + 1)),
                                                            IsBlock,
                                                            al_cons("?", Acc2_7)
                                                        )
                                                end
                                        end;
                                        false -> xar_cpp_sanitize_comment_loop(S, al_wrap((I + 1)), N, Seg, IsBlock, Acc)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Make arbitrary text safe inside a C++20 single-line or block comment, preventing Phase-2 `\` line splicing and `-Werror` warnings.
xar_cpp_sanitize_comment(S, IsBlock) ->
    xar_cpp_sanitize_comment_loop(S, 0, al_len(S), 0, IsBlock, nil).

%% Format sanitized docblock lines with `/// ` prefixes for C++20 while neutralizing trailing `\` splices, trigraphs, and bidi chars.
xar_cpp_render_doc_prefix_loop(Lines, Acc) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Clean = xar_cpp_sanitize_comment(al_car(Lines), nil),
            Ln = case al_truthy(xar_doc_blank_line_p(Clean)) of
                true -> "///\n";
                false -> ("/// " ++ Clean ++ "\n")
            end,
            xar_cpp_render_doc_prefix_loop(al_cdr(Lines), al_cons(Ln, Acc))
    end.

%% Look up and render the scanned C++20 `///` docblock for an indexed declaration when present.
xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx) ->
    case ((Docmap =:= nil orelse Docmap =:= []) orelse
        (al_len(DocPfx) =:= 0) orelse
        (not al_truthy(xar_docblock_form_p(F)))) of
        true -> "";
        false ->
            Lines = maps:get((DocPfx ++ al_str(Idx)), Docmap, nil),
            case (Lines =:= nil orelse Lines =:= []) of
                true -> "";
                false -> xar_cpp_render_doc_prefix_loop(Lines, nil)
            end
    end.

%% Format a C++20 `--annotate` line comment safely neutralized against Phase-2 `\` line splicing and `-Werror` warnings.
xar_cpp_annotate_line(Form) ->
    Raw = format_sexp(Form),
    Cmp = xar_compact_str_loop(Raw, 0, al_len(Raw), 0, nil, nil),
    ("// Alien: " ++ xar_cpp_sanitize_comment(Cmp, nil) ++ "\n").

%% Replace raw NUL and invalid UTF-8 bytes outside string literals with `?` so g++ accepts all comments cleanly.
xar_cpp_fix_utf8(S) ->
    xar_go_fix_utf8(S).

%% Return the set of C++20 reserved keywords, alternative operator tokens, prelude/std names, and standard C macros that identifiers must avoid.
% -spec xar_cpp_kw_map() -> map().
xar_cpp_kw_map() ->
    xar_list_to_set(
        [
            "alignas",
            "alignof",
            "and",
            "and_eq",
            "asm",
            "auto",
            "bitand",
            "bitor",
            "bool",
            "break",
            "case",
            "catch",
            "char",
            "char8_t",
            "char16_t",
            "char32_t",
            "class",
            "compl",
            "concept",
            "const",
            "consteval",
            "constexpr",
            "constinit",
            "const_cast",
            "continue",
            "co_await",
            "co_return",
            "co_yield",
            "decltype",
            "default",
            "delete",
            "do",
            "double",
            "dynamic_cast",
            "else",
            "enum",
            "explicit",
            "export",
            "extern",
            "false",
            "final",
            "float",
            "for",
            "friend",
            "goto",
            "if",
            "import",
            "inline",
            "int",
            "long",
            "module",
            "mutable",
            "namespace",
            "new",
            "noexcept",
            "not",
            "not_eq",
            "nullptr",
            "operator",
            "or",
            "or_eq",
            "override",
            "private",
            "protected",
            "public",
            "register",
            "reinterpret_cast",
            "requires",
            "return",
            "short",
            "signed",
            "sizeof",
            "static",
            "static_assert",
            "static_cast",
            "struct",
            "switch",
            "template",
            "this",
            "thread_local",
            "throw",
            "true",
            "try",
            "typedef",
            "typeid",
            "typename",
            "union",
            "unsigned",
            "using",
            "virtual",
            "void",
            "volatile",
            "wchar_t",
            "while",
            "xor",
            "xor_eq",
            "main",
            "std",
            "AlVal",
            "AlSym",
            "AlPid",
            "AlPair",
            "AlMap",
            "AlBox",
            "errno",
            "NULL",
            "EOF",
            "stdin",
            "stdout",
            "stderr",
            "INT8_MIN",
            "INT8_MAX",
            "UINT8_MAX",
            "INT16_MIN",
            "INT16_MAX",
            "UINT16_MAX",
            "INT32_MIN",
            "INT32_MAX",
            "UINT32_MAX",
            "INT64_MIN",
            "INT64_MAX",
            "UINT64_MAX",
            "INT64_C",
            "UINT64_C",
            "SIZE_MAX",
            "PTRDIFF_MIN",
            "PTRDIFF_MAX",
            "INTPTR_MIN",
            "INTPTR_MAX",
            "UINTPTR_MAX",
            "NAN",
            "INFINITY",
            "HUGE_VAL",
            "linux",
            "unix",
            "major",
            "minor",
            "assert",
            "offsetof",
            "exp"
        ]
    ).

%% List all `al_*` and `sexp` C++20 runtime helper functions emitted selectively on demand.
% -spec xar_cpp_helper_names() -> xar_strlist().
xar_cpp_helper_names() ->
    [
        "sexp",
        "al_sym",
        "al_list",
        "al_is_null",
        "al_list_empty",
        "al_truthy",
        "al_and",
        "al_or",
        "al_if",
        "al_first_val",
        "al_unbox",
        "al_div",
        "al_mod",
        "al_shl",
        "al_shr",
        "al_fx_add",
        "al_fx_sub",
        "al_fx_mul",
        "al_fx_div",
        "al_fx_neg",
        "al_neg",
        "al_eq",
        "al_equal",
        "al_cons",
        "al_head",
        "al_tail",
        "al_list_head_or",
        "al_is_pair",
        "al_is_vec",
        "al_is_sym",
        "al_is_str",
        "al_is_int",
        "al_is_f64",
        "al_is_map",
        "al_is_list",
        "al_is_future",
        "al_is_pid",
        "al_is_fn",
        "al_at",
        "al_at_c",
        "al_nth",
        "al_vec_ref",
        "al_vec_get_or",
        "al_vec_from_list",
        "al_vec_sum",
        "al_i64_vec_from_list",
        "al_f64_vec_from_list",
        "al_f32_vec_from_list",
        "al_i32_vec_from_list",
        "al_u8_vec_from_list",
        "al_vec_set",
        "al_vec_push",
        "al_vec_dot",
        "al_vec_make",
        "al_i32_vec_make",
        "al_i64_vec_make",
        "al_f64_vec_make",
        "al_f32_vec_make",
        "al_u8_vec_make",
        "al_u8_vec_find",
        "al_append",
        "al_member",
        "al_assoc",
        "al_len",
        "al_sub",
        "al_int",
        "al_f64",
        "al_str",
        "al_cat",
        "al_get",
        "al_map_get_or",
        "al_put",
        "al_has",
        "al_del",
        "al_map_keys",
        "al_map_vals",
        "al_apply",
        "al_assert",
        "al_error",
        "al_big_int",
        "al_nan",
        "al_inf",
        "al_catch_return",
        "al_return_val",
        "al_future",
        "al_force",
        "al_recv",
        "al_recv_timeout",
        "al_quasiquote",
        "al_unquote",
        "al_unquote_splice",
        "al_values",
        "al_reverse",
        "al_format_sexp",
        "al_string_join",
        "al_string_downcase",
        "al_string_find",
        "al_string_eq_at",
        "al_string_ref",
        "al_print",
        "al_get_if",
        "al_is",
        "al_narrow",
        "al_sha256",
        "al_hmac_sha256",
        "al_bytes_concat",
        "al_bytes_byte",
        "al_bytes_find_byte",
        "al_bytes_skip_ws",
        "al_bytes_scan_atom",
        "al_bytes_u32_at",
        "al_bytes_u32",
        "al_bytes_u64",
        "al_bytes_u16",
        "al_bytes_i64",
        "al_bytes_write_file",
        "al_bytes_read_file",
        "al_try",
        "al_parse_lisp",
        "al_try_parse_lisp",
        "al_read_file",
        "al_write_file",
        "al_write_stdout",
        "al_write_stderr",
        "al_print_err",
        "al_sys_exec",
        "al_sys_time_ns",
        "al_sys_stat",
        "al_sys_argv",
        "al_sys_env",
        "al_sys_mkdir",
        "al_sys_unlink",
        "al_sys_rmdir",
        "al_sys_exit",
        "al_sys_getpid",
        "al_sys_sleep_ms",
        "al_self",
        "al_make_pid",
        "al_spawn",
        "al_send",
        "al_monitor",
        "al_node_listen",
        "al_node_connect",
        "al_node_send",
        "al_pmap",
        "al_pfold",
        "al_abs",
        "al_min",
        "al_max",
        "al_sqrt",
        "al_floor",
        "al_ceil",
        "al_round",
        "al_jit_call"
    ].

%% Return C++20 standard types, prelude types, and runtime helper names that user definitions must not shadow.
% -spec xar_cpp_internal_names() -> xar_strset().
xar_cpp_internal_names() ->
    xar_list_to_set(
        xar_append_fast(
            [
                "AlVal",
                "AlSym",
                "AlPid",
                "AlPair",
                "AlMap",
                "AlBox",
                "std",
                "main",
                "int8_t",
                "int16_t",
                "int32_t",
                "int64_t",
                "uint8_t",
                "uint16_t",
                "uint32_t",
                "uint64_t",
                "size_t",
                "ptrdiff_t",
                "nullptr_t"
            ],
            xar_cpp_helper_names()
        )
    ).

%% Check whether every byte of a C++ identifier candidate is `_` so non-wildcard symbols never collapse to `_`.
xar_cpp_all_under_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case (al_at(S, I) =:= 95) of
            true -> xar_cpp_all_under_p(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Eliminate reserved `__` double-underscore sequences inside a C++20 identifier candidate (`[lex.name]`).
xar_cpp_no_dunder_loop(S, I, N, Seg, Acc) ->
    case (I >= N) of
        true -> case ((Acc =:= nil orelse Acc =:= []) andalso (Seg =:= 0)) of
            true -> S;
            false ->
                bytes_concat(
                    lists:reverse(case (I > Seg) of
                        true -> al_cons(al_sub(S, Seg, I), Acc);
                        false -> Acc
                    end)
                )
        end;
        false -> case ((al_at(S, I) =:= 95) andalso
            (al_wrap((I + 1)) < N) andalso
            (al_at(S, al_wrap((I + 1))) =:= 95)) of
            true -> Acc2 = case (I > Seg) of
                true -> al_cons(al_sub(S, Seg, I), Acc);
                false -> Acc
            end,
            xar_cpp_no_dunder_loop(S, al_wrap((I + 2)), N, al_wrap((I + 2)), al_cons("_x_", Acc2));
            false -> xar_cpp_no_dunder_loop(S, al_wrap((I + 1)), N, Seg, Acc)
        end
    end.

%% Ensure a C++ identifier is non-empty, avoids reserved `__` / `_[A-Z]` / leading digits, and avoids C++ keywords and C macros.
xar_cpp_fix_head(S, Kw) ->
    S0 = case ((al_len(S) =:= 0) orelse al_truthy(xar_cpp_all_under_p(S, 0, al_len(S)))) of
        true -> "v_";
        false -> S
    end,
    S1 = case (string_find(S0, "__", 0) >= 0) of
        true -> xar_cpp_no_dunder_loop(S0, 0, al_len(S0), 0, nil);
        false -> S0
    end,
    C0 = al_at(S1, 0),
    S2 = case ((C0 >= 48) andalso (C0 =< 57)) of
        true -> ("v_" ++ S1);
        false -> case ((C0 =:= 95) andalso
            (al_len(S1) > 1) andalso
            al_truthy(begin
                C1 = al_at(S1, 1),
                ((C1 >= 65) andalso (C1 =< 90))
            end)) of
            true -> ("v" ++ S1);
            false -> S1
        end
    end,
    case maps:is_key(S2, Kw) of
        true -> (S2 ++ "_");
        false -> S2
    end.

%% Sanitize each dot-separated segment of an Alien module path for C++20 `::` namespace formatting.
xar_cpp_fmt_mod_segs(Segs, Kw, Acc) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_cpp_fmt_mod_segs(al_cdr(Segs), Kw, al_cons(xar_cpp_sanitize_ident(al_car(Segs), Kw), Acc))
    end.

%% Format a dotted Alien module path as a `::`-joined C++20 nested namespace path.
xar_cpp_fmt_mod_path(Modraw, Kw) ->
    Segs = xar_split_dot_loop(Modraw, 0, al_len(Modraw), 0, nil),
    Fsegs = xar_cpp_fmt_mod_segs(Segs, Kw, nil),
    string_join(Fsegs, "::").

%% Compute the base snake_case C++ identifier for a raw symbol, preserving qualified `mod/member` as `mod::member`.
xar_cpp_sanitize_ident_base(Raw, Kw) ->
    case (Raw =:= "_") of
        true -> "_";
        false ->
            N = al_len(Raw),
            Sl = case ((Raw =:= "/") orelse
                (Raw =:= "fx/") orelse
                (Raw =:= "f64/") orelse
                (Raw =:= "/=") orelse
                (bytes_find_byte(Raw, 0, 47) < 0)) of
                true -> -1;
                false -> xar_last_slash_loop(Raw, 0, N, -1)
            end,
            case ((Sl > 0) andalso
                (al_wrap((Sl + 1)) < N) andalso
                al_truthy(xar_qual_prefix_ok(Raw, al_sub(Raw, 0, Sl), Kw))) of
                true ->
                    Pfx = al_sub(Raw, 0, Sl),
                    Mem = al_sub(Raw, al_wrap((Sl + 1)), N),
                    (xar_cpp_fmt_mod_path(Pfx, Kw) ++ "::" ++ xar_cpp_sanitize_ident(Mem, Kw));
                false -> xar_cpp_fix_head(xar_san_loop(Raw, 0, N, 0, nil, nil, nil), Kw)
            end
    end.

%% Look up the injective mangled C++ identifier via `scache` fast path, `mg:` override, or base sanitization.
xar_cpp_sanitize_ident(Raw, Kw) ->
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
                        false -> xar_cpp_sanitize_ident_base(Raw, Kw)
                    end
            end
    end.

%% Convert a raw Alien name to a keyword-safe PascalCase C++ identifier for structs, ADTs, and template parameters.
xar_cpp_pascal_ident(Raw, Kw) ->
    Base = xar_pascal_loop(Raw, 0, al_len(Raw), true, nil),
    xar_cpp_fix_head(Base, Kw).

%% Look up the scanned original PascalCase declaration name for `raw` in `curmod` (preserving `IntList`, `GirKernel`, etc.).
xar_cpp_decl_pascal(Raw, Curmod, Stbl, Kw) ->
    Low = string:lowercase(Raw),
    Qkey = case (Curmod =:= nil orelse Curmod =:= []) of
        true -> Low;
        false -> (Curmod ++ "/" ++ Low)
    end,
    Hit = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get(("__pascal_" ++ Qkey), Stbl, nil)
    end,
    Hit2 = case ((Hit =:= nil orelse Hit =:= []) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__pascal_" ++ Low), Stbl, nil);
        false -> Hit
    end,
    Base = case is_list(Hit2) of
        true -> Hit2;
        false -> xar_pascal_loop(Raw, 0, al_len(Raw), true, nil)
    end,
    xar_cpp_fix_head(Base, Kw).

%% Collect user-defined function, macro, and `defvar` names across top-level and module forms to guard C++ prelude names.
xar_cpp_user_defs_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            F = al_car(Stk),
            Rest = al_cdr(Stk),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_cpp_user_defs_loop(Rest, Acc);
                false -> case (((al_car(F) =:= def) orelse
                        (al_car(F) =:= defun) orelse
                        (al_car(F) =:= 'def-') orelse
                        (al_car(F) =:= 'defun-local')) andalso
                    al_pairp(al_cdr(F)) andalso
                    al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                    true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    xar_cpp_user_defs_loop(Rest, al_put(Acc, Fraw, true));
                    false -> case (((al_car(F) =:= defmacro) orelse (al_car(F) =:= defvar)) andalso
                        al_pairp(al_cdr(F)) andalso
                        is_atom(al_car(al_cdr(F)))) of
                        true -> xar_cpp_user_defs_loop(Rest, al_put(Acc, al_str(al_car(al_cdr(F))), true));
                        false -> case ((al_car(F) =:= module) andalso al_pairp(al_cdr(F))) of
                            true -> xar_cpp_user_defs_loop(xar_append_fast(al_cdr(al_cdr(F)), Rest), Acc);
                            false -> xar_cpp_user_defs_loop(Rest, Acc)
                        end
                    end
                end
            end
    end.

%% Mark slash-bearing top-level `def`/`defmacro`/`defvar` declarations with `tl:` so they never split as `mod::member`.
xar_cpp_top_slash_defs_loop(Forms, Stbl, Kw) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Kw;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F)))) of
                true -> xar_cpp_top_slash_defs_loop(Rem, Stbl, Kw);
                false -> case (((al_car(F) =:= def) orelse
                        (al_car(F) =:= defun) orelse
                        (al_car(F) =:= 'def-') orelse
                        (al_car(F) =:= 'defun-local')) andalso
                    al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                    true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    xar_cpp_top_slash_defs_loop(
                        Rem,
                        Stbl,
                        case (bytes_find_byte(Fraw, 0, 47) >= 0) of
                            true -> xar_top_slash_mark_one(Fraw, Stbl, Kw);
                            false -> Kw
                        end
                    );
                    false -> case (((al_car(F) =:= defmacro) orelse (al_car(F) =:= defvar)) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> Raw = al_str(al_car(al_cdr(F))),
                        xar_cpp_top_slash_defs_loop(
                            Rem,
                            Stbl,
                            case (bytes_find_byte(Raw, 0, 47) >= 0) of
                                true -> xar_top_slash_mark_one(Raw, Stbl, Kw);
                                false -> Kw
                            end
                        );
                        false -> xar_cpp_top_slash_defs_loop(Rem, Stbl, Kw)
                    end
                end
            end
    end.

%% Precompute base C++ identifiers and a raw-to-base map in one pass so collision checks avoid re-sanitizing symbols.
xar_cpp_mangle_bases_and_map(Names, Kw, Bases, Bmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Bases, Bmap};
        false ->
            Raw = al_car(Names),
            B = xar_cpp_sanitize_ident_base(Raw, Kw),
            xar_cpp_mangle_bases_and_map(al_cdr(Names), Kw, al_put(Bases, B, true), al_put(Bmap, Raw, B))
    end.

%% Assign unique C++ identifiers across all symbols while populating the `scache` memo table for slash-free names.
xar_cpp_mangle_assign2(Names, Kw, Bases, Bmap, Taken, Ov, Scache, Udefs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Taken, Ov, Scache};
        false ->
            Raw = al_car(Names),
            B = maps:get(Raw, Bmap, nil),
            OwnerOk = ((maps:get(B, Taken, nil) =:= internal) andalso al_null(maps:get(Raw, Udefs, nil))),
            Cacheable = (bytes_find_byte(Raw, 0, 47) < 0),
            case ((Raw =:= "_") orelse (not maps:is_key(B, Taken)) orelse al_truthy(OwnerOk)) of
                true ->
                    xar_cpp_mangle_assign2(
                        al_cdr(Names),
                        Kw,
                        Bases,
                        Bmap,
                        al_put(Taken, B, Raw),
                        Ov,
                        case al_truthy(Cacheable) of
                            true -> al_put(Scache, Raw, B);
                            false -> Scache
                        end,
                        Udefs
                    );
                false ->
                    Cand = xar_mangle_fresh(B, 2, Taken, Bases),
                    xar_cpp_mangle_assign2(
                        al_cdr(Names),
                        Kw,
                        Bases,
                        Bmap,
                        al_put(Taken, Cand, Raw),
                        al_put(Ov, ("mg: " ++ Raw), Cand),
                        case al_truthy(Cacheable) of
                            true -> al_put(Scache, Raw, Cand);
                            false -> Scache
                        end,
                        Udefs
                    )
            end
    end.

%% Build the per-program C++20 keyword, `tl:` slash-def, `scache`, and injective mangling table.
xar_cpp_build_mangle(Forms, Stbl) ->
    Kw00 = al_put(xar_cpp_kw_map(), "qm-on", true),
    Kw01 = xar_top_slash_marks(Stbl, xar_merge_map(Kw00, xar_qual_mods_loop(Forms, #{}))),
    Kw0 = xar_cpp_top_slash_defs_loop(Forms, Stbl, Kw01),
    Names0 = xar_collect_syms(Forms, nil, #{}, nil),
    Names = xar_append_fast(Names0, xar_synth_ctor_names(Forms, xar_name_set(Names0, #{}), nil)),
    Udefs = xar_cpp_user_defs_loop(Forms, #{}),
    Inames = xar_cpp_internal_names(),
    Res0 = al_put(xar_list_to_set(xar_cpp_helper_names()), "_", true),
    Taken0 = xar_mark_internal(maps:keys(Inames), Res0),
    Kw1 = xar_mangle_marks_pfx(maps:keys(Inames), "int: ", Kw0),
    {values, Bases, Bmap} = xar_cpp_mangle_bases_and_map(Names, Kw0, #{}, #{}),
    {values, Taken, Ov, Scache} = xar_cpp_mangle_assign2(Names, Kw0, Bases, Bmap, Taken0, #{}, #{}, Udefs),
    al_put(xar_mangle_marks(maps:keys(Taken), xar_merge_map(Kw1, Ov)), scache, Scache).

%% Fetch the prebuilt C++20 mangling/keyword table from the symbol table, falling back to the base keyword set.
xar_cpp_stbl_kw(Stbl) ->
    K = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__kw_cpp", Stbl, nil)
    end,
    case (K =:= nil orelse K =:= []) of
        true -> xar_cpp_kw_map();
        false -> K
    end.

%% Format a top-level function name for C++20 (`main` is already reserved to `main_` via `xar-cpp-kw-map`).
xar_cpp_fn_name_for(Raw, _Curmod, Kw) ->
    xar_cpp_sanitize_ident(Raw, Kw).

%% Create a fresh C++20 lexical scope environment backed by the symbol table's mangling map.
xar_cpp_env_empty(Stbl) ->
    al_vec([#{}, #{}, xar_cpp_stbl_kw(Stbl), nil, #{}, #{}]).

%% Allocate a collision-free C++20 local variable name, appending numeric suffixes when shadowing in-scope names.
xar_cpp_env_alloc(RawSym, Env) ->
    Raw = case is_atom(RawSym) of
        true -> al_str(RawSym);
        false -> "v_"
    end,
    Kw = xar_env_kw(Env),
    Base = xar_cpp_sanitize_ident(Raw, Kw),
    Rmap = xar_env_rmap(Env),
    Used = xar_env_used(Env),
    NeedFresh = (maps:is_key(Base, Used) orelse maps:is_key(("int: " ++ Base), Kw)),
    Chosen = case al_truthy(NeedFresh) of
        true -> xar_env_fresh_loop(Base, 2, Used, Kw);
        false -> Base
    end,
    Nrmap = al_put(Rmap, Raw, Chosen),
    Nused = al_put(Used, Chosen, true),
    {values, Chosen, al_vec([Nrmap, Nused, Kw, xar_env_curmod(Env), xar_env_aliases(Env), xar_env_unqual(Env)])}.

%% Allocate a fresh C++20 local variable name while keeping `_` intact as a discard marker.
xar_cpp_env_alloc_wild(RawSym, Env) ->
    Raw = case is_atom(RawSym) of
        true -> al_str(RawSym);
        false -> "_"
    end,
    case (Raw =:= "_") of
        true -> {values, "_", Env};
        false -> xar_cpp_env_alloc(RawSym, Env)
    end.

%% Resolve a type or ADT variant name to its C++20 PascalCase identifier, qualifying cross-namespace inline modules with `::`.
xar_cpp_lookup_pascal(Raw, Env, Stbl, Kw) ->
    Cm = xar_env_curmod(Env),
    {values, Tmod, Mem} = xar_resolve_mod_sym(Raw, true, Env, Stbl),
    case (not (Tmod =:= nil orelse Tmod =:= [])) of
        true ->
            Qlow = (Tmod ++ "/" ++ string:lowercase(Mem)),
            Hit = case (Stbl =:= nil orelse Stbl =:= []) of
                true -> nil;
                false -> maps:get(("__pascal_" ++ Qlow), Stbl, nil)
            end,
            Mbase = xar_cpp_fix_head(
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> xar_pascal_loop(Mem, 0, al_len(Mem), true, nil);
                    false -> Hit
                end,
                Kw
            ),
            case ((not (Cm =:= nil orelse Cm =:= [])) andalso (Cm =:= Tmod)) of
                true -> Mbase;
                false -> (xar_cpp_fmt_mod_path(Tmod, Kw) ++ "::" ++ Mbase)
            end;
        false ->
            N = al_len(Raw),
            Sl = case ((Raw =:= "/") orelse
                (Raw =:= "fx/") orelse
                (Raw =:= "f64/") orelse
                (Raw =:= "/=") orelse
                (bytes_find_byte(Raw, 0, 47) < 0)) of
                true -> -1;
                false -> xar_last_slash_loop(Raw, 0, N, -1)
            end,
            case ((Sl > 0) andalso
                (al_wrap((Sl + 1)) < N) andalso
                al_truthy(xar_qual_prefix_ok(Raw, al_sub(Raw, 0, Sl), Kw))) of
                true ->
                    Pfx = al_sub(Raw, 0, Sl),
                    Mem_1 = al_sub(Raw, al_wrap((Sl + 1)), N),
                    Low = string:lowercase(Raw),
                    Hit_1 = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> nil;
                        false -> maps:get(("__pascal_" ++ Low), Stbl, nil)
                    end,
                    Mbase_1 = case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                        true -> xar_pascal_loop(Mem_1, 0, al_len(Mem_1), true, nil);
                        false -> Hit_1
                    end,
                    (xar_cpp_fmt_mod_path(Pfx, Kw) ++ "::" ++ xar_cpp_fix_head(Mbase_1, Kw));
                false ->
                    Low_1 = string:lowercase(Raw),
                    Hit_2 = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> nil;
                        false -> maps:get(("__pascal_" ++ Low_1), Stbl, nil)
                    end,
                    Base = case (Hit_2 =:= nil orelse Hit_2 =:= []) of
                        true -> xar_pascal_loop(Raw, 0, al_len(Raw), true, nil);
                        false -> Hit_2
                    end,
                    xar_cpp_fix_head(Base, Kw)
            end
    end.

%% Resolve a symbol reference in C++20 by checking local bindings, inline namespaces (`mod::fn`), and injective mangling.
xar_cpp_env_lookup(Raw, Env, Stbl) ->
    Hit = maps:get(Raw, xar_env_rmap(Env), nil),
    case al_truthy(Hit) of
        true -> Hit;
        false ->
            Kw = xar_env_kw(Env),
            Cm = xar_env_curmod(Env),
            case ((bytes_find_byte(Raw, 0, 47) < 0) andalso
                al_truthy(begin
                    Uq = xar_env_unqual(Env),
                    ((Uq =:= nil orelse Uq =:= []) orelse (not maps:is_key(string:lowercase(Raw), Uq)))
                end)) of
                true -> xar_cpp_sanitize_ident(Raw, Kw);
                false ->
                    {values, Tmod, Mem} = xar_resolve_mod_sym(Raw, nil, Env, Stbl),
                    case (not (Tmod =:= nil orelse Tmod =:= [])) of
                        true ->
                            Mfn = xar_cpp_sanitize_ident(Mem, Kw),
                            case ((not (Cm =:= nil orelse Cm =:= [])) andalso (Cm =:= Tmod)) of
                                true -> Mfn;
                                false -> (xar_cpp_fmt_mod_path(Tmod, Kw) ++ "::" ++ Mfn)
                            end;
                        false -> xar_cpp_sanitize_ident(Raw, Kw)
                    end
            end
    end.

%% Mark sanitized imported symbol names as used in the C++20 scope environment to prevent local shadowing collisions.
xar_cpp_add_used_idents(Ks, Kw, Used) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Used;
        false -> xar_cpp_add_used_idents(al_cdr(Ks), Kw, al_put(Used, xar_cpp_sanitize_ident(al_car(Ks), Kw), true))
    end.

%% Update C++20 scope aliases, unqualified imports, and reserved names from an `(import ...)` form.
xar_cpp_env_apply_import(Env, F, Stbl) ->
    case (not (al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F))))) of
        true -> Env;
        false ->
            Tm = string:lowercase(al_str(al_car(al_cdr(F)))),
            {values, HasAl, Alias, HasOn, Onlys} = xar_parse_import_opts(al_cdr(al_cdr(F)), nil, nil, nil, nil),
            Apfx = case al_truthy(HasAl) of
                true -> string:lowercase(al_str(Alias));
                false -> Tm
            end,
            Al0 = xar_env_aliases(Env),
            Al1 = al_put(case (Al0 =:= nil orelse Al0 =:= []) of
    true -> #{};
    false -> Al0
end, Apfx, Tm),
            Uq0 = begin
                M = xar_env_unqual(Env),
                case (M =:= nil orelse M =:= []) of
                    true -> #{};
                    false -> M
                end
            end,
            Uq1 = case (al_truthy(HasOn) andalso al_truthy(xar_proper_list_p(Onlys))) of
                true -> xar_env_add_only(Uq0, Tm, Onlys);
                false -> case al_truthy(HasAl) of
                    true -> Uq0;
                    false -> ExpAll = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> nil;
                        false -> maps:get(("__mod_exp_all_" ++ Tm), Stbl, nil)
                    end,
                    Exps = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> nil;
                        false -> maps:get(("__mod_exps_" ++ Tm), Stbl, nil)
                    end,
                    case ((not al_truthy(ExpAll)) andalso (not (Exps =:= nil orelse Exps =:= []))) of
                        true -> xar_env_add_keys(Uq0, Tm, maps:keys(Exps));
                        false ->
                            Defs = case (Stbl =:= nil orelse Stbl =:= []) of
                                true -> nil;
                                false -> maps:get(("__mod_defs_" ++ Tm), Stbl, nil)
                            end,
                            case (Defs =:= nil orelse Defs =:= []) of
                                true -> Uq0;
                                false -> xar_env_add_keys(Uq0, Tm, maps:keys(Defs))
                            end
                    end
                end
            end,
            Kw = xar_env_kw(Env),
            U1 = xar_cpp_add_used_idents(maps:keys(Uq1), Kw, xar_env_used(Env)),
            U2 = al_put(U1, xar_cpp_sanitize_ident(Apfx, Kw), true),
            xar_env_with_mod(xar_env_with_used(Env, U2), xar_env_curmod(Env), Al1, Uq1)
    end.

%% Pre-register top-level or module function names in the C++20 used-identifier set before rendering bodies.
xar_cpp_collect_top_defs(Forms, Kw, Curmod, Used) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Used;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (xar_proper_list_len(F) >= 3) andalso
                ((((al_car(F) =:= defun) orelse
                            (al_car(F) =:= 'defun-local') orelse
                            (al_car(F) =:= def) orelse
                            (al_car(F) =:= 'def-')) andalso
                        al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) orelse
                    ((al_car(F) =:= defmacro) andalso is_atom(al_car(al_cdr(F)))))) of
                true ->
                    {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    xar_cpp_collect_top_defs(Rem, Kw, Curmod, al_put(Used, xar_cpp_fn_name_for(Fraw, Curmod, Kw), true));
                false -> xar_cpp_collect_top_defs(Rem, Kw, Curmod, Used)
            end
    end.

%% Populate the C++20 lexical rename map with top-level/module function and macro bindings.
xar_cpp_seed_def_names(Forms, Rmap, Kw, Curmod) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Rmap;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (xar_proper_list_len(F) >= 3) andalso
                ((((al_car(F) =:= def) orelse
                            (al_car(F) =:= defun) orelse
                            (al_car(F) =:= 'def-') orelse
                            (al_car(F) =:= 'defun-local')) andalso
                        al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) orelse
                    ((al_car(F) =:= defmacro) andalso is_atom(al_car(al_cdr(F)))))) of
                true ->
                    {values, _Fsym, Raw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    xar_cpp_seed_def_names(
                        al_cdr(Forms),
                        al_put(Rmap, Raw, xar_cpp_fn_name_for(Raw, Curmod, Kw)),
                        Kw,
                        Curmod
                    );
                false -> xar_cpp_seed_def_names(al_cdr(Forms), Rmap, Kw, Curmod)
            end
    end.

%% Seed a C++20 scope environment with top-level or namespace definition names and used-identifier reservations.
xar_cpp_env_seed_top_defs(Forms, Env) ->
    Kw = xar_env_kw(Env),
    Cm = xar_env_curmod(Env),
    U1 = xar_cpp_collect_top_defs(Forms, Kw, Cm, xar_env_used(Env)),
    Rm = xar_cpp_seed_def_names(Forms, xar_env_rmap(Env), Kw, Cm),
    al_vec([Rm, U1, Kw, Cm, xar_env_aliases(Env), xar_env_unqual(Env)]).

%% Pick a collision-free C++20 template parameter name, preferring `<Base>T` (e.g. `OkT`, `ErrT`) before numeric suffixes.
xar_cpp_tparam_fresh(Base, Taken) ->
    CandT = (Base ++ "T"),
    case (not maps:is_key(CandT, Taken)) of
        true -> CandT;
        false -> xar_tparam_fresh(Base, 2, Taken)
    end.

%% Insert a list of string names into a `taken` set map.
xar_cpp_add_str_set(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xar_cpp_add_str_set(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Disambiguate C++20 template type parameters against prelude types, scope type declarations, and declaring struct/variant names.
xar_cpp_disambig_tparams_loop(Tps, Kw, Taken, AccVs, Tpmap) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> {values, lists:reverse(AccVs), Tpmap};
        false ->
            Tp = al_car(Tps),
            Base = xar_cpp_pascal_ident(Tp, Kw),
            Chosen = case maps:is_key(Base, Taken) of
                true -> xar_cpp_tparam_fresh(Base, Taken);
                false -> Base
            end,
            Ntaken = al_put(Taken, Chosen, true),
            Ntpmap = case maps:is_key(Tp, Tpmap) of
                true -> Tpmap;
                false -> al_put(Tpmap, Tp, Chosen)
            end,
            xar_cpp_disambig_tparams_loop(al_cdr(Tps), Kw, Ntaken, al_cons(Chosen, AccVs), Ntpmap)
    end.

%% Convert C++20 generic header parameters into distinct `typename` names that never shadow declared structs, ADTs, or variants.
xar_cpp_disambig_tparams(Tps, Kw, Env, Stbl, ExtraNames) ->
    {values, Vtps, _Evs} = xar_partition_tparams(Tps),
    case (Vtps =:= nil orelse Vtps =:= []) of
        true -> {values, nil, nil};
        false ->
            Cm = case (Env =:= nil orelse Env =:= []) of
                true -> nil;
                false -> xar_env_curmod(Env)
            end,
            TopTs = case (Stbl =:= nil orelse Stbl =:= []) of
                true -> nil;
                false -> maps:get("__cpp_decl_types_top", Stbl, nil)
            end,
            ModTs = case ((Stbl =:= nil orelse Stbl =:= []) orelse (Cm =:= nil orelse Cm =:= [])) of
                true -> nil;
                false -> maps:get(("__cpp_decl_types_" ++ Cm), Stbl, nil)
            end,
            T0 = case (TopTs =:= nil orelse TopTs =:= []) of
                true -> #{};
                false -> TopTs
            end,
            T1 = case (ModTs =:= nil orelse ModTs =:= []) of
                true -> T0;
                false -> xar_merge_map(T0, ModTs)
            end,
            T2 = xar_cpp_add_str_set(["AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox", "Std"], T1),
            Taken = xar_cpp_add_str_set(ExtraNames, T2),
            xar_cpp_disambig_tparams_loop(Vtps, Kw, Taken, nil, #{})
    end.

%% Translate a list of Alien type expressions into C++20 type strings while respecting template type parameters in scope.
xar_cpp_render_type_list(Tys, Kw, Env, Stbl, Tpset, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xar_cpp_render_type_list(
                al_cdr(Tys),
                Kw,
                Env,
                Stbl,
                Tpset,
                al_cons(xar_cpp_render_type_tp(al_car(Tys), Kw, Env, Stbl, Tpset), Acc)
            )
    end.

%% Translate an Alien gradual type into idiomatic C++20 type syntax (`int64_t`, `double`, `std::vector`, `std::optional`, `AlBox`, etc.).
xar_cpp_render_type_tp(Ty0, Kw, Env, Stbl, Tpset) ->
    Ty = xar_canon_or_nil_ty(Ty0),
    EffTp = xar_eff_tpset(Tpset, Stbl),
    BoxSet = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__cpp_box_types", Stbl, nil)
    end,
    case is_atom(Ty) of
        true -> {values, Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
        RawSym = case al_truthy(Isb) of
            true -> al_sub(al_str(Ty), 1, al_len(al_str(Ty)));
            false -> al_str(Ty)
        end,
        case ((not (EffTp =:= nil orelse EffTp =:= [])) andalso maps:is_key(Nm, EffTp)) of
            true -> Hit = maps:get(Nm, EffTp, nil),
            case is_list(Hit) of
                true -> Hit;
                false -> xar_cpp_pascal_ident(Nm, Kw)
            end;
            false -> case ((Nm =:= "i64") orelse (Nm =:= "int") orelse (Nm =:= "fixnum")) of
                true -> "int64_t";
                false -> case (Nm =:= "i32") of
                    true -> "int32_t";
                    false -> case (Nm =:= "u32") of
                        true -> "uint32_t";
                        false -> case (Nm =:= "u64") of
                            true -> "uint64_t";
                            false -> case (Nm =:= "u8") of
                                true -> "uint8_t";
                                false -> case al_truthy(xar_str_eq2(Nm, "f64", "float")) of
                                    true -> "double";
                                    false -> case (Nm =:= "f32") of
                                        true -> "float";
                                        false -> case al_truthy(xar_str_eq2(Nm, "bool", "boolean")) of
                                            true -> "bool";
                                            false -> case ((Nm =:= "str") orelse (Nm =:= "string") orelse (Nm =:= "slice")) of
                                                true -> "std::string";
                                                false -> case al_truthy(xar_str_eq2(Nm, "sym", "symbol")) of
                                                    true -> "AlSym";
                                                    false -> case (Nm =:= "f64-vec") of
                                                        true -> "std::vector<double>";
                                                        false -> case (Nm =:= "i64-vec") of
                                                            true -> "std::vector<int64_t>";
                                                            false -> case (Nm =:= "f32-vec") of
                                                                true -> "std::vector<float>";
                                                                false -> case (Nm =:= "i32-vec") of
                                                                    true -> "std::vector<int32_t>";
                                                                    false -> case (Nm =:= "u8-vec") of
                                                                        true -> "std::vector<uint8_t>";
                                                                        false -> case (Nm =:= "pid") of
                                                                            true -> "AlPid<>";
                                                                            false -> case ((Nm =:= "any") orelse (Nm =:= "val") orelse (Nm =:= "t")) of
                                                                                true -> "AlVal";
                                                                                false -> case ((Nm =:= "list") orelse (Nm =:= "vec") orelse (Nm =:= "vector") orelse (Nm =:= "pvec")) of
                                                                                    true -> "std::vector<AlVal>";
                                                                                    false -> case (Nm =:= "map") of
                                                                                        true -> "AlMap";
                                                                                        false -> case (Nm =:= "pair") of
                                                                                            true -> "AlPair";
                                                                                            false -> case (Nm =:= "tuple") of
                                                                                                true -> "std::vector<AlVal>";
                                                                                                false -> case (Nm =:= "future") of
                                                                                                    true -> "AlVal";
                                                                                                    false -> Res = xar_cpp_lookup_pascal(RawSym, Env, Stbl, Kw),
                                                                                                    case ((not (BoxSet =:= nil orelse BoxSet =:= [])) andalso maps:is_key(Nm, BoxSet)) of
                                                                                                        true -> ("AlBox<" ++ Res ++ ">");
                                                                                                        false -> Res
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
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
            true -> {values, _Isb, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
            Args = xar_strip_eff_type_args(al_cdr(Ty), Hn, Stbl, xar_env_to_mod_ctx(Env)),
            StblNobox = case (BoxSet =:= nil orelse BoxSet =:= []) of
                true -> Stbl;
                false -> al_put(Stbl, "__cpp_box_types", nil)
            end,
            case (Hn =:= "?") of
                true -> Inner = case (is_list(Args) andalso Args =/= []) of
                    true -> xar_cpp_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset);
                    false -> "AlVal"
                end,
                ("std::optional<" ++ Inner ++ ">");
                false -> case (Hn =:= "tuple") of
                    true -> Ts = xar_cpp_render_type_list(Args, Kw, Env, Stbl, Tpset, nil),
                    case (Ts =:= nil orelse Ts =:= []) of
                        true -> "std::vector<AlVal>";
                        false -> ("std::tuple<" ++ string_join(Ts, ", ") ++ ">")
                    end;
                    false -> case (Hn =:= "future") of
                        true -> "AlVal";
                        false -> case ((Hn =:= "list") orelse (Hn =:= "vec") orelse (Hn =:= "pvec")) of
                            true -> Elem = case (is_list(Args) andalso Args =/= []) of
                                true -> xar_cpp_render_type_tp(al_car(Args), Kw, Env, StblNobox, Tpset);
                                false -> "AlVal"
                            end,
                            Vlen = case (Hn =:= "list") of
                                true -> -1;
                                false -> xar_vec_tail_len(Args)
                            end,
                            case (Vlen < 0) of
                                true -> ("std::vector<" ++ Elem ++ ">");
                                false -> ("std::vector<" ++ Elem ++ ">" ++ xar_len_cmt(Vlen))
                            end;
                            false -> case al_truthy(xar_prim_vec_head_p(Hn)) of
                                true -> Vlen_1 = xar_prim_vec_len(Args),
                                case (Vlen_1 < 0) of
                                    true -> xar_cpp_render_type_tp(al_car(Ty), Kw, Env, Stbl, Tpset);
                                    false -> ("std::vector<" ++ xar_cpp_prim_vec_elem(Hn) ++ ">" ++ xar_len_cmt(Vlen_1))
                                end;
                                false -> case (Hn =:= "map") of
                                    true -> Kt = case (is_list(Args) andalso Args =/= []) of
                                        true -> xar_cpp_render_type_tp(al_car(Args), Kw, Env, StblNobox, Tpset);
                                        false -> "AlVal"
                                    end,
                                    Vt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true -> xar_cpp_render_type_tp(al_car(al_cdr(Args)), Kw, Env, StblNobox, Tpset);
                                        false -> "AlVal"
                                    end,
                                    ("std::unordered_map<" ++ Kt ++ ", " ++ Vt ++ ">");
                                    false -> case (Hn =:= "pair") of
                                        true -> At = case (is_list(Args) andalso Args =/= []) of
                                            true -> xar_cpp_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset);
                                            false -> "AlVal"
                                        end,
                                        Bt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true -> xar_cpp_render_type_tp(al_car(al_cdr(Args)), Kw, Env, Stbl, Tpset);
                                            false -> "AlVal"
                                        end,
                                        ("std::pair<" ++ At ++ ", " ++ Bt ++ ">");
                                        false -> case (Hn =:= "values") of
                                            true -> Ts_1 = xar_cpp_render_type_list(Args, Kw, Env, Stbl, Tpset, nil),
                                            case (Ts_1 =:= nil orelse Ts_1 =:= []) of
                                                true -> "AlVal";
                                                false -> case al_null(al_cdr(Ts_1)) of
                                                    true -> al_car(Ts_1);
                                                    false -> ("std::tuple<" ++ string_join(Ts_1, ", ") ++ ">")
                                                end
                                            end;
                                            false -> case al_truthy(xar_str_eq2(Hn, "fn", "function")) of
                                                true -> Ps = case ((is_list(Args) andalso Args =/= []) andalso al_truthy(xar_proper_list_p(al_car(Args)))) of
                                                    true -> xar_cpp_render_type_list(al_car(Args), Kw, Env, StblNobox, Tpset, nil);
                                                    false -> nil
                                                end,
                                                Rt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                    true -> xar_cpp_render_ret_type_tp(al_car(al_cdr(Args)), Kw, Env, StblNobox, Tpset);
                                                    false -> "AlVal"
                                                end,
                                                ("std::function<" ++ Rt ++ "(" ++ string_join(Ps, ", ") ++ ")>");
                                                false -> case (Hn =:= "struct") of
                                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                                        true -> xar_cpp_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset);
                                                        false -> "AlVal"
                                                    end;
                                                    false -> case (Hn =:= "or") of
                                                        true -> Ts_2 = xar_dedup_strs(
                                                            xar_strip_blk_cmts_list(
                                                                xar_cpp_render_type_list(xar_flatten_or_args(Args), Kw, Env, Stbl, Tpset, nil),
                                                                nil
                                                            )
                                                        ),
                                                        case (Ts_2 =:= nil orelse Ts_2 =:= []) of
                                                            true -> "AlVal";
                                                            false -> case al_null(al_cdr(Ts_2)) of
                                                                true -> al_car(Ts_2);
                                                                false -> ("AlVal /* " ++ string_join(Ts_2, " | ") ++ " */")
                                                            end
                                                        end;
                                                        false -> case (Hn =:= "pid") of
                                                            true -> case (is_list(Args) andalso Args =/= []) of
                                                                true -> ("AlPid<" ++ xar_cpp_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset) ++ ">");
                                                                false -> "AlPid<>"
                                                            end;
                                                            false -> Cname = xar_cpp_lookup_pascal(al_str(al_car(Ty)), Env, Stbl, Kw),
                                                            Ts_3 = xar_cpp_render_type_list(Args, Kw, Env, StblNobox, EffTp, nil),
                                                            Res_1 = case (Ts_3 =:= nil orelse Ts_3 =:= []) of
                                                                true -> Cname;
                                                                false -> (Cname ++ "<" ++ string_join(Ts_3, ", ") ++ ">")
                                                            end,
                                                            case ((not (BoxSet =:= nil orelse BoxSet =:= [])) andalso maps:is_key(Hn, BoxSet)) of
                                                                true -> ("AlBox<" ++ Res_1 ++ ">");
                                                                false -> Res_1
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
            false -> "AlVal"
        end
    end.

%% Translate an Alien type expression into C++20 syntax without active generic type parameters.
xar_cpp_render_type(Ty, Kw, Env, Stbl) ->
    xar_cpp_render_type_tp(Ty, Kw, Env, Stbl, nil).

%% Format a C++20 function return type, mapping `(values ...)` annotations to `std::tuple<...>`.
xar_cpp_render_ret_type_tp(Ty, Kw, Env, Stbl, Tpset) ->
    xar_cpp_render_type_tp(Ty, Kw, Env, Stbl, Tpset).

%% Format a C++20 function return type without active generic type parameters.
xar_cpp_render_ret_type(Ty, Kw, Env, Stbl) ->
    xar_cpp_render_ret_type_tp(Ty, Kw, Env, Stbl, nil).

%% Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2.
xar_cpp_multi_ret_ty_p(Ty) ->
    ((is_list(Ty) andalso Ty =/= []) andalso
        is_atom(al_car(Ty)) andalso
        (string:lowercase(al_str(al_car(Ty))) =:= "values") andalso
        (xar_proper_list_len(al_cdr(Ty)) >= 2)).

%% Build a concrete `std::tuple<AlVal, ...>` return type of arity `n` so inferred multi-return functions never emit deduced `auto` prototypes.
xar_cpp_tuple_alval_loop(N, Acc) ->
    case (N =< 0) of
        true -> ("std::tuple<" ++ string_join(Acc, ", ") ++ ">");
        false -> xar_cpp_tuple_alval_loop(al_wrap((N - 1)), al_cons("AlVal", Acc))
    end.

%% C++ name of a trait concept, honoring the declaration's own casing.
% -spec xar_cpp_trait_name(string(), any(), any()) -> string().
xar_cpp_trait_name(Traw, Stbl, Kw) ->
    xar_pascal_ident(al_map_get_or(Stbl, ("__trait_pascal_" ++ string:lowercase(Traw)), Traw), Kw).

%% Per-method parameter name of a concept requirement (`m2_y`), so two methods declaring the same
%% parameter name with different types never collapse into one unsatisfiable requirement.
% -spec xar_cpp_concept_pname(string(), string(), any()) -> string().
xar_cpp_concept_pname(Mraw, Pname, Kw) ->
    xar_cpp_sanitize_ident((string:lowercase(Mraw) ++ "-" ++ Pname), Kw).

%% Collect the `Type name` parameters one trait method contributes to a concept's `requires` clause.
% -spec xar_cpp_concept_params_one(any(), string(), any(), any(), any(), any(), any()) -> any().
xar_cpp_concept_params_one(Params, Mraw, Env, Stbl, Kw, Tpset, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> Acc;
        false ->
            {values, Psym, HasTy, Ty} = xar_split_typed_item(al_car(Params)),
            xar_cpp_concept_params_one(
                al_cdr(Params),
                Mraw,
                Env,
                Stbl,
                Kw,
                Tpset,
                al_cons((case al_truthy(HasTy) of
                    true -> xar_cpp_render_type_tp(Ty, Kw, Env, Stbl, Tpset);
                    false -> "AlVal"
                end ++ " " ++ xar_cpp_concept_pname(Mraw, al_str(Psym), Kw)), Acc)
            )
    end.

%% Walk every trait method, gathering the `requires` parameter list of the generated concept.
xar_cpp_concept_params(Ms, Env, Stbl, Kw, Tpset, Seen, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            {values, Mraw, Params, _Hr, _Rt} = xar_trait_method_parts(al_car(Ms)),
            xar_cpp_concept_params(
                al_cdr(Ms),
                Env,
                Stbl,
                Kw,
                Tpset,
                Seen,
                xar_cpp_concept_params_one(Params, Mraw, Env, Stbl, Kw, Tpset, Acc)
            )
    end.

%% Alien name a C++ impl method is rendered under: its own name, which the overload set keys on, or
%% a trait-qualified name when an ordinary top-level function already owns that name.
% -spec xar_cpp_method_raw(string(), string(), any()) -> string().
xar_cpp_method_raw(Tlow, Mraw, Stbl) ->
    Mlow = string:lowercase(Mraw),
    case al_truthy(xar_trait_owns_method_p(Tlow, Mlow, Stbl)) of
        true -> Mraw;
        false -> (Tlow ++ "-" ++ Mlow)
    end.

%% Render one C++20 impl member's comment-stripped parameter-type list so overloads whose C++ types
%% collapse (zero-arg methods or different-length `std::vector<T>` impls) can be detected.
% -spec xar_cpp_member_ptys_loop(any(), any(), any(), any(), xar_strlist()) -> string().
xar_cpp_member_ptys_loop(Params, Kw, Env, Stbl, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> string_join(lists:reverse(Acc), ",");
        false ->
            {values, _Ps, HasTy, Ty} = xar_split_typed_item(al_car(Params)),
            Ts = case al_truthy(HasTy) of
                true -> xar_strip_blk_cmts(xar_cpp_render_type(Ty, Kw, Env, Stbl));
                false -> "auto"
            end,
            xar_cpp_member_ptys_loop(al_cdr(Params), Kw, Env, Stbl, al_cons(Ts, Acc))
    end.

%% Canonical C++ overload signature key of an impl member (`name(T1,T2)` with `/* len=N */` stripped).
% -spec xar_cpp_member_sig_key(any(), string(), any(), any()) -> string().
xar_cpp_member_sig_key(D, Tlow, Env, Stbl) ->
    Base = xar_cpp_method_raw(Tlow, xar_impl_member_name(D), Stbl),
    Kw = xar_env_kw(Env),
    {values, Params, _Hr, _Rt} = xar_def_sig_parts(D),
    (string:lowercase(Base) ++ "(" ++ xar_cpp_member_ptys_loop(Params, Kw, Env, Stbl, nil) ++ ")").

%% Check whether any member of one impl shares the given C++ overload signature key.
% -spec xar_cpp_impl_has_sig_p(any(), string(), string(), any(), any()) -> boolean().
xar_cpp_impl_has_sig_p(Ds, Sig, Tlow, Env, Stbl) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> nil;
        false -> case (xar_cpp_member_sig_key(al_car(Ds), Tlow, Env, Stbl) =:= Sig) of
            true -> true;
            false -> xar_cpp_impl_has_sig_p(al_cdr(Ds), Sig, Tlow, Env, Stbl)
        end
    end.

%% True when an earlier impl of trait `tlow` (before `target`) already defines an overload with the
%% same C++ parameter signature `sig`.
% -spec xar_cpp_earlier_has_sig_p(any(), any(), string(), string(), any(), any()) -> boolean().
xar_cpp_earlier_has_sig_p(Impls, Target, Sig, Tlow, Env, Stbl) ->
    case (Impls =:= nil orelse Impls =:= []) of
        true -> nil;
        false -> case (al_car(Impls) =:= Target) of
            true -> nil;
            false -> case al_truthy(xar_cpp_impl_has_sig_p(xar_impl_members(al_car(Impls)), Sig, Tlow, Env, Stbl)) of
                true -> true;
                false -> xar_cpp_earlier_has_sig_p(al_cdr(Impls), Target, Sig, Tlow, Env, Stbl)
            end
        end
    end.

%% Test whether a C++20 parameter-type list contains at least one plain `bool` parameter.
% -spec xar_cpp_has_bool_pty_p(any()) -> boolean().
xar_cpp_has_bool_pty_p(Ptypes) ->
    case (not (is_list(Ptypes) andalso Ptypes =/= [])) of
        true -> nil;
        false -> case (xar_strip_blk_cmts(al_car(Ptypes)) =:= "bool") of
            true -> true;
            false -> xar_cpp_has_bool_pty_p(al_cdr(Ptypes))
        end
    end.

%% True when a `bool` impl member should render its body under a per-impl helper and expose a
%% C++20 `std::same_as<bool> || std::same_as<std::nullptr_t>` forwarding template on the trait
%% method name, so string literals (`const char*`) bind to `std::string` instead of `bool` and
%% `nullptr` (`nil`) binds to `bool` instead of `std::string(nullptr)`.
% -spec xar_cpp_bool_wrap_p(any(), any(), string(), any(), any()) -> boolean().
xar_cpp_bool_wrap_p(F, D, Tlow, Env, Stbl) ->
    {values, _Traw, Ty} = xar_impl_hdr(F),
    case (not (xar_ty_head_label(Ty) =:= "bool")) of
        true -> nil;
        false ->
            Sig = xar_cpp_member_sig_key(D, Tlow, Env, Stbl),
            Collides = xar_cpp_earlier_has_sig_p(xar_trait_impls(Tlow, Stbl), F, Sig, Tlow, Env, Stbl),
            case al_truthy(Collides) of
                true -> nil;
                false ->
                    Params = al_car(al_cdr(al_cdr(D))),
                    case (not ((Params =:= nil orelse Params =:= []) orelse (is_list(Params) andalso Params =/= []))) of
                        true -> nil;
                        false ->
                            {values, _Pns, Ptypes, HasRest, _Pr, _Up, _E1} = xar_cpp_bind_params(Params, nil, Env, Stbl),
                            case (not al_truthy(HasRest)) of true -> xar_cpp_has_bool_pty_p(Ptypes); false -> nil end
                    end
            end
    end.

%% Assemble template parameters, `requires` clauses, wrapper parameters, and forwarding arguments
%% for a C++20 constrained `bool` trait overload.
% -spec xar_cpp_bool_wrap_parts(any(), any(), integer(), any(), any(), any(), any()) -> any().
xar_cpp_bool_wrap_parts(Pnames, Ptypes, Idx, AccTp, AccReq, AccP, AccArg) ->
    case ((not (is_list(Pnames) andalso Pnames =/= [])) orelse
        (not (is_list(Ptypes) andalso Ptypes =/= []))) of
        true -> {values, lists:reverse(AccTp), lists:reverse(AccReq), lists:reverse(AccP), lists:reverse(AccArg)};
        false ->
            Pn = al_car(Pnames),
            Pt = al_car(Ptypes),
            IsBool = (xar_strip_blk_cmts(Pt) =:= "bool"),
            case al_truthy(IsBool) of
                true ->
                    Tv = ("XarB" ++ al_str(Idx)),
                    xar_cpp_bool_wrap_parts(
                        al_cdr(Pnames),
                        al_cdr(Ptypes),
                        al_wrap((Idx + 1)),
                        al_cons(("typename " ++ Tv), AccTp),
                        al_cons(("(std::same_as<std::decay_t<" ++ Tv ++ ">, bool> || std::same_as<std::decay_t<" ++ Tv ++ ">, std::nullptr_t>)"), AccReq),
                        al_cons((Tv ++ " " ++ Pn), AccP),
                        al_cons(("static_cast<bool>(" ++ Pn ++ ")"), AccArg)
                    );
                false ->
                    xar_cpp_bool_wrap_parts(
                        al_cdr(Pnames),
                        al_cdr(Ptypes),
                        al_wrap((Idx + 1)),
                        AccTp,
                        AccReq,
                        al_cons((Pt ++ " " ++ Pn), AccP),
                        al_cons(("std::move(" ++ Pn ++ ")"), AccArg)
                    )
            end
    end.

%% Emit the constrained inline forwarding template overload of one `bool` impl member so `const char*`
%% never beats `std::string` via pointer-to-bool conversion and `nullptr` dispatches to `bool`.
% -spec xar_cpp_bool_wrap_decl(any(), any(), string(), any(), any()) -> string().
xar_cpp_bool_wrap_decl(F, D, Tlow, Env, Stbl) ->
    {values, Traw, Ty} = xar_impl_hdr(F),
    Kw = xar_env_kw(Env),
    Cm = xar_env_curmod(Env),
    Mraw = xar_impl_member_name(D),
    OvName = xar_cpp_fn_name_for(xar_cpp_method_raw(Tlow, Mraw, Stbl), Cm, Kw),
    HelperName = xar_cpp_fn_name_for((xar_impl_base_raw(Traw, Ty) ++ "-" ++ string:lowercase(Mraw)), Cm, Kw),
    Params = al_car(al_cdr(al_cdr(D))),
    Rest = al_cdr(al_cdr(al_cdr(D))),
    ModCtx = xar_env_to_mod_ctx(Env),
    {values, HasRet, RawRet, _Hc, _Cs, _Rq, _En, _Dc, Body} = xar_split_defun_parts_ev(Rest, nil),
    {values, RetTyExpr, _Hrp, _Rpred} = case al_truthy(HasRet) of
        true -> xar_split_ret_refinement_tp(RawRet, Stbl, nil, ModCtx);
        false -> {values, nil, nil, nil}
    end,
    {values, Pnames, Ptypes, _HasRest, _Pr, _Up, Env1} = xar_cpp_bind_params(Params, nil, Env, Stbl),
    InferredMv = case al_truthy(HasRet) of
        true -> 0;
        false -> xar_cpp_body_values_arity(Body)
    end,
    RetAnn = case al_truthy(HasRet) of
        true -> xar_cpp_render_ret_type_tp(RetTyExpr, Kw, Env1, Stbl, nil);
        false -> case (InferredMv >= 2) of
            true -> xar_cpp_tuple_alval_loop(InferredMv, nil);
            false -> "AlVal"
        end
    end,
    {values, Tps, Reqs, Wps, Wargs} = xar_cpp_bool_wrap_parts(Pnames, Ptypes, 0, nil, nil, nil, nil),
    ("template <" ++ string_join(Tps, ", ") ++ ">\n" ++ "requires (" ++ string_join(Reqs, " && ") ++ ")\n" ++ "[[nodiscard]] inline " ++ RetAnn ++ " " ++ OvName ++ "(" ++ string_join(Wps, ", ") ++ ") {\n" ++ "  return " ++ HelperName ++ "(" ++ string_join(Wargs, ", ") ++ ");\n" ++ "}\n").

%% Rename one C++20 impl member when its trait does not own the bare method name, when an earlier
%% impl already claims the exact same C++ overload signature, or when a `bool` impl member is
%% fronted by a constrained forwarding template.
% -spec xar_cpp_impl_member_for(any(), any(), string(), any(), any()) -> any().
xar_cpp_impl_member_for(F, D, Tlow, Env, Stbl) ->
    Mraw = xar_impl_member_name(D),
    Sig = xar_cpp_member_sig_key(D, Tlow, Env, Stbl),
    Collides = xar_cpp_earlier_has_sig_p(xar_trait_impls(Tlow, Stbl), F, Sig, Tlow, Env, Stbl),
    case (al_truthy(Collides) orelse al_truthy(xar_cpp_bool_wrap_p(F, D, Tlow, Env, Stbl))) of
        true -> {values, Traw, Ty} = xar_impl_hdr(F),
        xar_impl_member_rename(xar_impl_base_raw(Traw, Ty), D);
        false -> case al_truthy(xar_trait_owns_method_p(Tlow, string:lowercase(Mraw), Stbl)) of
            true -> D;
            false -> [al_car(D) | al_cons(al_sym(xar_cpp_method_raw(Tlow, Mraw, Stbl)), al_cdr(al_cdr(D)))]
        end
    end.

%% Rename every member of an impl that needs a trait-qualified or collision-disambiguated C++ name.
% -spec xar_cpp_impl_members_named(any(), string(), any(), any()) -> any().
xar_cpp_impl_members_named(F, Tlow, Env, Stbl) ->
    xar_map_list(xar_impl_members(F), fun(D) -> xar_cpp_impl_member_for(F, D, Tlow, Env, Stbl) end).

%% Emit one `{ m(x, y) } -> std::convertible_to<R>;` requirement per trait method.
% -spec xar_cpp_concept_reqs(any(), string(), any(), any(), any(), any(), xar_strlist()) -> string().
xar_cpp_concept_reqs(Ms, Tlow, Env, Stbl, Kw, Tpset, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            {values, Mraw, Params, HasRet, Ret} = xar_trait_method_parts(al_car(Ms)),
            Call = (xar_cpp_fn_name_for(xar_cpp_method_raw(Tlow, Mraw, Stbl), xar_env_curmod(Env), Kw) ++ "(" ++ xar_cpp_concept_args(Params, Mraw, Kw, nil) ++ ")"),
            xar_cpp_concept_reqs(
                al_cdr(Ms),
                Tlow,
                Env,
                Stbl,
                Kw,
                Tpset,
                al_cons(case al_truthy(HasRet) of
                    true -> ("  { " ++ Call ++ " } -> std::convertible_to<" ++ xar_cpp_render_ret_type_tp(Ret, Kw, Env, Stbl, Tpset) ++ ">;\n");
                    false -> ("  { " ++ Call ++ " };\n")
                end, Acc)
            )
    end.

%% Argument names of one trait method, as the concept's requirement spells them.
% -spec xar_cpp_concept_args(any(), string(), any(), xar_strlist()) -> string().
xar_cpp_concept_args(Params, Mraw, Kw, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            {values, Psym, _Ht, _Ty} = xar_split_typed_item(al_car(Params)),
            xar_cpp_concept_args(
                al_cdr(Params),
                Mraw,
                Kw,
                al_cons(xar_cpp_concept_pname(Mraw, al_str(Psym), Kw), Acc)
            )
    end.

%% Emit prototypes (and constrained `bool` forwarding templates) for every member of one impl.
% -spec xar_cpp_impl_protos_for(any(), any(), string(), any(), any(), xar_strlist()) -> string().
xar_cpp_impl_protos_for(F, Ds, Tlow, Env, Stbl, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            D = al_car(Ds),
            Named = xar_cpp_impl_member_for(F, D, Tlow, Env, Stbl),
            Proto = xar_cpp_render_defun_proto(Named, "pub", Env, Stbl),
            Wrap = case al_truthy(xar_cpp_bool_wrap_p(F, D, Tlow, Env, Stbl)) of
                true -> xar_cpp_bool_wrap_decl(F, D, Tlow, Env, Stbl);
                false -> ""
            end,
            xar_cpp_impl_protos_for(F, al_cdr(Ds), Tlow, Env, Stbl, al_cons((Proto ++ Wrap), Acc))
    end.

%% Emit constrained `bool` forwarding templates for an orphan impl whose trait was not declared here.
% -spec xar_cpp_impl_bool_wraps(any(), any(), string(), any(), any(), xar_strlist()) -> string().
xar_cpp_impl_bool_wraps(F, Ds, Tlow, Env, Stbl, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            D = al_car(Ds),
            Wrap = case al_truthy(xar_cpp_bool_wrap_p(F, D, Tlow, Env, Stbl)) of
                true -> (xar_cpp_bool_wrap_decl(F, D, Tlow, Env, Stbl) ++ "\n");
                false -> ""
            end,
            xar_cpp_impl_bool_wraps(
                F,
                al_cdr(Ds),
                Tlow,
                Env,
                Stbl,
                case (al_len(Wrap) =:= 0) of
                    true -> Acc;
                    false -> al_cons(Wrap, Acc)
                end
            )
    end.

%% Hoist the prototypes of every impl method of a trait above its concept, so unqualified lookup in
%% the concept and in later constrained templates finds the whole overload set.
% -spec xar_cpp_trait_impl_protos(any(), string(), any(), any(), xar_strlist()) -> string().
xar_cpp_trait_impl_protos(Impls, Tlow, Env, Stbl, Acc) ->
    case (Impls =:= nil orelse Impls =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xar_cpp_trait_impl_protos(
                al_cdr(Impls),
                Tlow,
                Env,
                Stbl,
                al_cons(xar_cpp_impl_protos_for(al_car(Impls), xar_impl_members(al_car(Impls)), Tlow, Env, Stbl, nil), Acc)
            )
    end.

%% Prototypes of one impl's members.
% -spec xar_cpp_impl_protos(any(), any(), any(), xar_strlist()) -> string().
xar_cpp_impl_protos(Ds, Env, Stbl, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xar_cpp_impl_protos(
                al_cdr(Ds),
                Env,
                Stbl,
                al_cons(xar_cpp_render_defun_proto(al_car(Ds), "pub", Env, Stbl), Acc)
            )
    end.

%% Render a Wave-T9C trait as a C++20 concept: the impls provide plain overloads, so the concept
%% states exactly the call expressions a conforming type must support.
xar_cpp_render_trait_env(F, Env, Stbl) ->
    {values, Traw, Tyvar} = xar_trait_hdr(F),
    Kw = xar_env_kw(Env),
    Tlow = string:lowercase(Traw),
    Cname = xar_cpp_trait_name(Traw, Stbl, Kw),
    Tvlow = case (Tyvar =:= "") of
        true -> "a";
        false -> Tyvar
    end,
    Tv = xar_pascal_ident(Tvlow, Kw),
    Tpset = al_put(#{}, Tvlow, Tv),
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    Ms = xar_trait_methods(F),
    Protos = xar_cpp_trait_impl_protos(xar_trait_impls(Tlow, Stbl), Tlow, Env, Stbl, nil),
    Ps = xar_cpp_concept_params(Ms, Env, StblTp, Kw, Tpset, #{}, nil),
    Reqs = xar_cpp_concept_reqs(Ms, Tlow, Env, StblTp, Kw, Tpset, nil),
    (case (al_len(Protos) =:= 0) of
    true -> "";
    false -> (Protos ++ "\n")
end ++ "// " ++ xar_cpp_sanitize_comment(xar_trait_note(Cname), nil) ++ "\n" ++ "template <typename " ++ Tv ++ ">\n" ++ case (al_len(Reqs) =:= 0) of
    true -> ("concept " ++ Cname ++ " = true;\n\n");
    false ->
        ("concept " ++ Cname ++ " = requires" ++ case (al_len(Ps) =:= 0) of
    true -> "";
    false -> ("(" ++ Ps ++ ")")
end ++ " {\n" ++ Reqs ++ "};\n\n")
end).

%% Render a Wave-T9C impl in C++20: each member becomes a plain overload of the trait method, which
%% is exactly the zero-overhead static dispatch the concept checks for.
xar_cpp_render_impl_env(F, Env, Stbl) ->
    {values, Traw, Ty} = xar_impl_hdr(F),
    Kw = xar_env_kw(Env),
    Tlow = string:lowercase(Traw),
    Cname = xar_cpp_trait_name(Traw, Stbl, Kw),
    Wraps = case al_null(xar_trait_form_of(Tlow, Stbl)) of
        true -> xar_cpp_impl_bool_wraps(F, xar_impl_members(F), Tlow, Env, Stbl, nil);
        false -> ""
    end,
    ("// " ++ xar_cpp_sanitize_comment(("Alien impl (" ++ Cname ++ " " ++ xar_ty_expr_label(Ty) ++ ")"), nil) ++ "\n" ++ xar_cpp_render_impl_defs(xar_cpp_impl_members_named(F, Tlow, Env, Stbl), Env, Stbl, nil) ++ Wraps).

%% Render the member definitions of a C++20 impl as overloads of the trait method name.
% -spec xar_cpp_render_impl_defs(any(), any(), any(), xar_strlist()) -> string().
xar_cpp_render_impl_defs(Ds, Env, Stbl, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xar_cpp_render_impl_defs(
                al_cdr(Ds),
                Env,
                Stbl,
                al_cons(xar_cpp_render_defun_env(al_car(Ds), "pub", Env, Stbl), Acc)
            )
    end.

%% Format C++20 template header `template <typename A, typename B>\n` (or with `= AlVal` defaults on class/alias templates).
xar_cpp_fmt_tparams_decl_opts(Tvars, WithDefaults, Acc) ->
    case (Tvars =:= nil orelse Tvars =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> ("template <" ++ string_join(lists:reverse(Acc), ", ") ++ ">\n")
            end;
        false ->
            Entry = case al_truthy(WithDefaults) of
                true -> ("typename " ++ al_car(Tvars) ++ " = AlVal");
                false -> ("typename " ++ al_car(Tvars))
            end,
            xar_cpp_fmt_tparams_decl_opts(al_cdr(Tvars), WithDefaults, al_cons(Entry, Acc))
    end.

%% Format C++20 template header `template <typename A, typename B>\n` without default template arguments.
xar_cpp_fmt_tparams_decl(Tvars, Acc) ->
    xar_cpp_fmt_tparams_decl_opts(Tvars, nil, Acc).

%% Format one constrained C++20 template parameter: the terse `Ord A` form for a single constraint,
%% plain `typename A` when several constraints move to the trailing `requires` clause.
% -spec xar_cpp_tparam_entry(any(), any(), any(), any(), any(), any()) -> string().
xar_cpp_tparam_entry(Tv, Cs, Stbl, Kw, WithDefaults, Multi) ->
    Head = case (al_truthy(Multi) orelse (Cs =:= nil orelse Cs =:= [])) of
        true -> ("typename " ++ Tv);
        false -> (xar_cpp_trait_name(al_car(Cs), Stbl, Kw) ++ " " ++ Tv)
    end,
    case al_truthy(WithDefaults) of
        true -> (Head ++ " = AlVal");
        false -> Head
    end.

%% Build the trailing `requires (Ord<A> && Eq<A>)` clause for parameters carrying several constraints.
% -spec xar_cpp_requires_terms(any(), any(), any(), any(), xar_strlist()) -> xar_strlist().
xar_cpp_requires_terms(Tvars, Bounds, Stbl, Kw, Acc) ->
    case (Tvars =:= nil orelse Tvars =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Cs = case (Bounds =:= nil orelse Bounds =:= []) of
                true -> nil;
                false -> al_car(Bounds)
            end,
            xar_cpp_requires_terms(
                al_cdr(Tvars),
                case (Bounds =:= nil orelse Bounds =:= []) of
                    true -> nil;
                    false -> al_cdr(Bounds)
                end,
                Stbl,
                Kw,
                xar_rev_append(
                    xar_map_list(Cs, fun(C) -> (xar_cpp_trait_name(C, Stbl, Kw) ++ "<" ++ al_car(Tvars) ++ ">") end),
                    Acc
                )
            )
    end.

%% Format the C++20 template header of a Wave-T9C constrained declaration, keeping declaration and
%% definition textually identical so the two agree on their constraints.
% -spec xar_cpp_tparams_decl_b(any(), any(), any(), any(), any(), xar_strlist()) -> string().
xar_cpp_tparams_decl_b(Tvars, Bounds, Stbl, Kw, WithDefaults, Acc) ->
    Multi = xar_multi_bound_p(Bounds),
    case (Tvars =:= nil orelse Tvars =:= []) of
        true -> "";
        false ->
            ("template <" ++ string_join(xar_cpp_tparam_entries(Tvars, Bounds, Stbl, Kw, WithDefaults, Multi, nil), ", ") ++ ">\n" ++ case al_truthy(Multi) of
    true -> ("requires (" ++ string_join(xar_cpp_requires_terms(Tvars, Bounds, Stbl, Kw, nil), " && ") ++ ")\n");
    false -> ""
end)
    end.

%% Format every constrained template parameter of a declaration in order.
% -spec xar_cpp_tparam_entries(any(), any(), any(), any(), any(), any(), xar_strlist()) -> xar_strlist().
xar_cpp_tparam_entries(Tvars, Bounds, Stbl, Kw, WithDefaults, Multi, Acc) ->
    case (Tvars =:= nil orelse Tvars =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xar_cpp_tparam_entries(
                al_cdr(Tvars),
                case (Bounds =:= nil orelse Bounds =:= []) of
                    true -> nil;
                    false -> al_cdr(Bounds)
                end,
                Stbl,
                Kw,
                WithDefaults,
                Multi,
                al_cons(xar_cpp_tparam_entry(
                    al_car(Tvars),
                    case (Bounds =:= nil orelse Bounds =:= []) of
                        true -> nil;
                        false -> al_car(Bounds)
                    end,
                    Stbl,
                    Kw,
                    WithDefaults,
                    Multi
                ), Acc)
            )
    end.

%% Format C++20 template argument list `<A, B>` when type params are non-empty.
xar_cpp_fmt_tparams_use(Tvars) ->
    case (Tvars =:= nil orelse Tvars =:= []) of
        true -> "";
        false -> ("<" ++ string_join(Tvars, ", ") ++ ">")
    end.

%% Follow prescanned C++20 `type` alias expansions up to 8 hops so `OptScore`/`StrList`/`ScoreCard` resolve to `std::optional`/`std::vector`/`std::tuple`.
xar_cpp_resolve_alias_loop(Ty, Cm, Aliases, Depth) ->
    case ((not is_list(Ty)) orelse (Aliases =:= nil orelse Aliases =:= []) orelse (Depth =< 0)) of
        true -> Ty;
        false ->
            Q = case (Cm =:= nil orelse Cm =:= []) of
                true -> nil;
                false -> maps:get((Cm ++ "::" ++ Ty), Aliases, nil)
            end,
            Hit = case is_list(Q) of
                true -> Q;
                false -> maps:get(Ty, Aliases, nil)
            end,
            case (is_list(Hit) andalso (not (Hit =:= Ty))) of
                true -> xar_cpp_resolve_alias_loop(Hit, Cm, Aliases, al_wrap((Depth - 1)));
                false -> Ty
            end
    end.

%% Resolve a rendered C++20 type string through any prescanned `type` aliases in scope.
xar_cpp_resolve_alias(Ty, Env, Stbl) ->
    case ((not is_list(Ty)) orelse (Stbl =:= nil orelse Stbl =:= [])) of
        true -> Ty;
        false ->
            Aliases = maps:get("__cpp_aliases", Stbl, nil),
            Cm = case (Env =:= nil orelse Env =:= []) of
                true -> nil;
                false -> xar_env_curmod(Env)
            end,
            case (Aliases =:= nil orelse Aliases =:= []) of
                true -> Ty;
                false -> xar_cpp_resolve_alias_loop(Ty, Cm, Aliases, 8)
            end
    end.

%% Split top-level comma-separated template arguments inside `<...>` respecting nested angle brackets.
xar_cpp_split_targs_loop(S, I, N, Start, Depth, Acc) ->
    case (I >= N) of
        true ->
            Part = xar_cpp_trim_spaces(al_sub(S, Start, N)),
            lists:reverse(case (al_len(Part) > 0) of
    true -> al_cons(Part, Acc);
    false -> Acc
end);
        false ->
            C = al_at(S, I),
            case (C =:= 60) of
                true -> xar_cpp_split_targs_loop(S, al_wrap((I + 1)), N, Start, al_wrap((Depth + 1)), Acc);
                false -> case (C =:= 62) of
                    true -> xar_cpp_split_targs_loop(
                        S,
                        al_wrap((I + 1)),
                        N,
                        Start,
                        case (Depth > 0) of
                            true -> al_wrap((Depth - 1));
                            false -> 0
                        end,
                        Acc
                    );
                    false -> case ((C =:= 44) andalso (Depth =:= 0)) of
                        true -> Part_1 = xar_cpp_trim_spaces(al_sub(S, Start, I)),
                        xar_cpp_split_targs_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), 0, al_cons(Part_1, Acc));
                        false -> xar_cpp_split_targs_loop(S, al_wrap((I + 1)), N, Start, Depth, Acc)
                    end
                end
            end
    end.

%% Strip leading and trailing ASCII spaces from a template argument slice.
xar_cpp_trim_spaces_l(S, I, N) ->
    case ((I < N) andalso (al_at(S, I) =:= 32)) of
        true -> xar_cpp_trim_spaces_l(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Strip trailing ASCII spaces from a template argument slice.
xar_cpp_trim_spaces_r(S, I, Lo) ->
    case ((I > Lo) andalso (al_at(S, al_wrap((I - 1))) =:= 32)) of
        true -> xar_cpp_trim_spaces_r(S, al_wrap((I - 1)), Lo);
        false -> I
    end.

%% Trim ASCII spaces around a C++20 type argument string.
xar_cpp_trim_spaces(S) ->
    N = al_len(S),
    Lo = xar_cpp_trim_spaces_l(S, 0, N),
    Hi = xar_cpp_trim_spaces_r(S, N, Lo),
    case ((Lo =:= 0) andalso (Hi =:= N)) of
        true -> S;
        false -> al_sub(S, Lo, Hi)
    end.

%% Extract the list of top-level template argument strings from `"<T1, T2>"`.
xar_cpp_split_targs(TargsStr) ->
    N = al_len(TargsStr),
    case ((N >= 2) andalso
        (al_at(TargsStr, 0) =:= 60) andalso
        (al_at(TargsStr, al_wrap((N - 1))) =:= 62)) of
        true -> xar_cpp_split_targs_loop(TargsStr, 1, al_wrap((N - 1)), 1, 0, nil);
        false -> nil
    end.

%% Extract element type strings from a `std::tuple<T1, T2, ...>` string, or `nil` if not a tuple.
xar_cpp_tuple_elem_tys(TyRes) ->
    case (is_list(TyRes) andalso
        (al_len(TyRes) > 12) andalso
        al_truthy(string_eq_at(TyRes, 0, "std::tuple<"))) of
        true -> xar_cpp_split_targs(al_sub(TyRes, 10, al_len(TyRes)));
        false -> nil
    end.

%% Return true when `stbl` indicates we are currently emitting inside a function or lambda body (so local captures are legal).
xar_cpp_in_fn_p(Stbl) ->
    ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (not al_null(maps:get("__cpp_in_fn", Stbl, nil)))).

%% Return `"[&]"` inside a function/lambda body and `"[]"` at namespace scope (C++20 forbids capture-defaults on non-local lambdas).
xar_cpp_cap_ref(Stbl) ->
    case al_truthy(xar_cpp_in_fn_p(Stbl)) of
        true -> "[&]";
        false -> "[]"
    end.

%% Return `"[=]"` inside a function/lambda body and `"[]"` at namespace scope for escaping closures and futures.
xar_cpp_cap_val(Stbl) ->
    case al_truthy(xar_cpp_in_fn_p(Stbl)) of
        true -> "[=]";
        false -> "[]"
    end.

%% Return `stbl` marked with `__cpp_in_fn = t` for rendering inside a function or lambda body.
xar_cpp_stbl_in_fn(Stbl) ->
    al_put(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__cpp_in_fn", true).

%% Test whether raw symbol string `s` is a self-evaluating Alien keyword symbol (`:code`, `:ok`, etc.).
xar_cpp_keyword_sym_p(S) ->
    (is_list(S) andalso (al_len(S) >= 2) andalso (al_at(S, 0) =:= 58)).

%% Render an integer literal for C++20 as exact `int64_t{...}` (never 32-bit `int`), wrapping values outside 64-bit range in `al_big_int("...")`.
xar_cpp_int_lit(Q) ->
    case ((Q > 9223372036854775807) orelse (Q < -9223372036854775808)) of
        true -> ("al_big_int(\"" ++ al_str(Q) ++ "\")");
        false -> case (Q == -9223372036854775808) of
            true -> "int64_t{-9223372036854775807LL-1}";
            false -> case ((Q > 2147483647) orelse (Q < -2147483648)) of
                true -> ("int64_t{" ++ al_str(Q) ++ "LL}");
                false -> ("int64_t{" ++ al_str(Q) ++ "}")
            end
        end
    end.

%% Render an f64 literal for C++20, mapping NaN and +/-Inf to `al_nan()` and `al_inf(...)`.
xar_cpp_f64_lit(X) ->
    T0 = al_str(X),
    case (not (X == X)) of
        true -> "al_nan()";
        false -> case (T0 =:= "inf") of
            true -> "al_inf(1.0)";
            false -> case (T0 =:= "-inf") of
                true -> "al_inf(-1.0)";
                false -> T0
            end
        end
    end.

%% Fold reversed element expressions into nested `al_cons(...)` calls to preserve dotted list tails in C++20.
xar_cpp_fold_cons(Ritems, TailStr) ->
    case (Ritems =:= nil orelse Ritems =:= []) of
        true -> TailStr;
        false -> xar_cpp_fold_cons(al_cdr(Ritems), ("al_cons(" ++ al_car(Ritems) ++ ", " ++ TailStr ++ ")"))
    end.

%% Render a quoted list as a readable C++20 `sexp(...)` AST builder expression, or `al_cons` for dotted tails.
xar_cpp_render_quote_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xar_fmt_delim("sexp(", ")", lists:reverse(Acc), "  ", nil, 88);
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            (not (is_atom(al_car(Xs)) andalso (al_car(Xs) =:= '__xa_vec_lit')))) of
            true -> xar_cpp_render_quote_list(al_cdr(Xs), al_cons(xar_cpp_render_quote(al_car(Xs)), Acc));
            false -> xar_cpp_fold_cons(Acc, xar_cpp_render_quote(Xs))
        end
    end.

%% Render quoted Alien data into clean C++20 literals (`nullptr`, `true`, `al_sym`, `sexp(...)`, or `al_cons`).
xar_cpp_render_quote(Q) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> "nullptr";
        false -> case (Q =:= true) of
            true -> "true";
            false -> case is_number(Q) of
                true -> xar_cpp_int_lit(Q);
                false -> case is_float(Q) of
                    true -> xar_cpp_f64_lit(Q);
                    false -> case is_list(Q) of
                        true -> xar_cpp_escape_str(Q);
                        false -> case is_atom(Q) of
                            true -> ("al_sym(" ++ xar_cpp_escape_str(al_str(Q)) ++ ")");
                            false -> case (is_tuple(Q) andalso element(1, Q) =:= al_vec) of
                                true -> xar_cpp_render_quote_list(xar_vec_to_list(Q), nil);
                                false -> case (is_list(Q) andalso Q =/= []) of
                                    true -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= '__xa_vec_lit')) of
                                        true -> xar_cpp_render_quote_list(al_cdr(Q), nil);
                                        false -> xar_cpp_render_quote_list(Q, nil)
                                    end;
                                    false -> xar_cpp_escape_str(format_sexp(Q))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Render a quasiquoted list via `sexp(...)` or `al_cons` chains while threading quasiquote nesting depth.
xar_cpp_render_qq_list(Xs, Env, Stbl, Depth, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xar_fmt_delim("sexp(", ")", lists:reverse(Acc), "  ", nil, 88);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_cpp_render_qq_list(
                al_cdr(Xs),
                Env,
                Stbl,
                Depth,
                al_cons(xar_cpp_render_qq(al_car(Xs), Env, Stbl, Depth), Acc)
            );
            false -> xar_cpp_fold_cons(Acc, xar_cpp_render_qq(Xs, Env, Stbl, Depth))
        end
    end.

%% Render a quasiquoted template into C++20 expressions while tracking nesting depth.
xar_cpp_render_qq(Q, Env, Stbl, Depth) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> "nullptr";
        false -> case (Q =:= true) of
            true -> "true";
            false -> case is_number(Q) of
                true -> xar_cpp_int_lit(Q);
                false -> case is_float(Q) of
                    true -> xar_cpp_f64_lit(Q);
                    false -> case is_list(Q) of
                        true -> xar_cpp_escape_str(Q);
                        false -> case is_atom(Q) of
                            true -> ("al_sym(" ++ xar_cpp_escape_str(al_str(Q)) ++ ")");
                            false -> case (is_tuple(Q) andalso element(1, Q) =:= al_vec) of
                                true -> xar_cpp_render_qq_list(xar_vec_to_list(Q), Env, Stbl, Depth, nil);
                                false -> case (is_list(Q) andalso Q =/= []) of
                                    true -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= unquote) andalso al_pairp(al_cdr(Q))) of
                                        true -> case (Depth =:= 1) of
                                            true -> ("al_unquote(" ++ xar_cpp_render_expr(al_car(al_cdr(Q)), Env, Stbl) ++ ")");
                                            false -> ("sexp(al_sym(\"unquote\"), " ++ xar_cpp_render_qq(al_car(al_cdr(Q)), Env, Stbl, al_wrap((Depth - 1))) ++ ")")
                                        end;
                                        false -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= 'unquote-splicing') andalso al_pairp(al_cdr(Q))) of
                                            true -> case (Depth =:= 1) of
                                                true -> ("al_unquote_splice(" ++ xar_cpp_render_expr(al_car(al_cdr(Q)), Env, Stbl) ++ ")");
                                                false -> ("sexp(al_sym(\"unquote-splicing\"), " ++ xar_cpp_render_qq(al_car(al_cdr(Q)), Env, Stbl, al_wrap((Depth - 1))) ++ ")")
                                            end;
                                            false -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= quasiquote) andalso al_pairp(al_cdr(Q))) of
                                                true -> ("sexp(al_sym(\"quasiquote\"), " ++ xar_cpp_render_qq(al_car(al_cdr(Q)), Env, Stbl, al_wrap((Depth + 1))) ++ ")");
                                                false -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= '__xa_vec_lit')) of
                                                    true -> xar_cpp_render_qq_list(al_cdr(Q), Env, Stbl, Depth, nil);
                                                    false -> xar_cpp_render_qq_list(Q, Env, Stbl, Depth, nil)
                                                end
                                            end
                                        end
                                    end;
                                    false -> xar_cpp_escape_str(format_sexp(Q))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Parenthesize a C++20 subexpression when needed so unary operators, member access, or calls bind safely.
xar_cpp_wrap_recv(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> "nullptr";
        false ->
            C0 = al_at(S, 0),
            C1 = al_at(S, -1),
            case ((C0 =:= 45) orelse
                (C0 =:= 33) orelse
                (C0 =:= 126) orelse
                (al_truthy(xar_str_contains_p(S, " ")) andalso
                    (not ((C0 =:= 40) andalso (C1 =:= 41))) andalso
                    (not ((C0 =:= 91) andalso (C1 =:= 93))))) of
                true -> ("(" ++ S ++ ")");
                false -> S
            end
    end.

%% Check whether an expression statically yields C++20 `bool` (including `string-eq-at`, `mapp`, `futurep`, and prescanned `-> bool` calls).
xar_cpp_static_bool_p(Expr, Env, Stbl) ->
    case al_truthy(xar_static_bool_p(Expr, Env)) of
        true -> (not ((is_list(Expr) andalso Expr =/= []) andalso
    is_atom(al_car(Expr)) andalso
    (al_str(al_car(Expr)) =:= "or") andalso
    al_null(al_cdr(Expr))));
        false -> case (not ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr)))) of
            true -> nil;
            false -> Hn = al_str(al_car(Expr)),
            Local = (not al_null(maps:get(Hn, xar_env_rmap(Env), nil))),
            case ((not al_truthy(Local)) andalso
                ((Hn =:= "string-eq-at") orelse
                    (Hn =:= "mapp") orelse
                    (Hn =:= "listp") orelse
                    (Hn =:= "futurep") orelse
                    (Hn =:= "pidp") orelse
                    (Hn =:= "fnp") orelse
                    (Hn =:= "!=") orelse
                    (Hn =:= "fx!=") orelse
                    (Hn =:= "f64!=") orelse
                    (Hn =:= "/="))) of
                true -> true;
                false -> case ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
                    (not al_null(maps:get("__cpp_fn_bool", Stbl, nil)))) of
                    true -> Bfns = maps:get("__cpp_fn_bool", Stbl, nil),
                    Cm = xar_env_curmod(Env),
                    Low = string:lowercase(Hn),
                    (((not (Cm =:= nil orelse Cm =:= [])) andalso maps:is_key((Cm ++ "/" ++ Low), Bfns)) orelse
                        maps:is_key(Low, Bfns));
                    false -> nil
                end
            end
        end
    end.

%% Check whether every expression in a list statically yields C++20 `bool`.
xar_cpp_all_static_bool_p(Xs, Env, Stbl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case al_truthy(xar_cpp_static_bool_p(al_car(Xs), Env, Stbl)) of
                true -> xar_cpp_all_static_bool_p(al_cdr(Xs), Env, Stbl);
                false -> nil
            end
        end
    end.

%% Return true iff an Alien type expression resolves through aliases and optional `?` to a `list` type.
xar_cpp_alien_ty_is_list_p(Ty, Env, Stbl) ->
    T1 = xar_canon_or_nil_ty(xar_expand_ty_alias(Ty, Env, Stbl, 8)),
    case is_atom(T1) of
        true -> {values, _B, Nm} = xar_strip_bang(string:lowercase(al_str(T1))),
        (Nm =:= "list");
        false -> case ((is_list(T1) andalso T1 =/= []) andalso is_atom(al_car(T1))) of
            true -> {values, _B_1, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(T1)))),
            case (Hn =:= "list") of
                true -> true;
                false -> case ((Hn =:= "?") andalso al_pairp(al_cdr(T1))) of
                    true -> xar_cpp_alien_ty_is_list_p(al_car(al_cdr(T1)), Env, Stbl);
                    false -> nil
                end
            end;
            false -> nil
        end
    end.

%% Return true iff an Alien expression statically yields a `list`-typed value (distinct from `vec`/`pvec`).
xar_cpp_expr_is_list_p(Expr, Env, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> case (Expr =:= nil orelse Expr =:= []) of
            true -> nil;
            false -> case is_atom(Expr) of
                true -> Nm = xar_cpp_env_lookup(al_str(Expr), Env, Stbl),
                (not al_null(maps:get(("__cpp_is_list_" ++ Nm), Stbl, nil)));
                false -> case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr))) of
                    true -> Hn = al_str(al_car(Expr)),
                    Args = al_cdr(Expr),
                    N = xar_proper_list_len(Args),
                    Local = (not al_null(maps:get(Hn, xar_env_rmap(Env), nil))),
                    case ((not al_truthy(Local)) andalso (Hn =:= "list")) of
                        true -> true;
                        false -> case ((not al_truthy(Local)) andalso
                            ((Hn =:= "map-keys") orelse (Hn =:= "map-vals")) andalso
                            (N =:= 1)) of
                            true -> true;
                            false -> case ((not al_truthy(Local)) andalso
                                ((Hn =:= "cdr") orelse (Hn =:= "cddr") orelse (Hn =:= "cdar") orelse (Hn =:= "reverse")) andalso
                                (N =:= 1)) of
                                true -> xar_cpp_expr_is_list_p(al_car(Args), Env, Stbl);
                                false -> case ((not al_truthy(Local)) andalso (Hn =:= "cons") andalso (N =:= 2)) of
                                    true -> xar_cpp_expr_is_list_p(al_car(al_cdr(Args)), Env, Stbl);
                                    false -> case ((not al_truthy(Local)) andalso (Hn =:= "append") andalso (N >= 2)) of
                                        true -> xar_cpp_expr_is_list_p(al_car(Args), Env, Stbl);
                                        false -> case ((not al_truthy(Local)) andalso (Hn =:= "if") andalso (N >= 2)) of
                                            true -> Th = al_car(al_cdr(Args)),
                                            El = case (N >= 3) of
                                                true -> al_car(al_cdr(al_cdr(Args)));
                                                false -> nil
                                            end,
                                            case case al_truthy(xar_cpp_expr_is_list_p(Th, Env, Stbl)) of
                                                true ->
                                                    case (El =:= nil orelse El =:= []) of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            xar_cpp_expr_is_list_p(El, Env, Stbl)
                                                    end;
                                                false -> nil
                                            end of
                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                _ ->
                                                    case (Th =:= nil orelse Th =:= []) of
                                                        true ->
                                                            xar_cpp_expr_is_list_p(El, Env, Stbl);
                                                        false -> nil
                                                    end
                                            end;
                                            false -> Lfns = maps:get("__cpp_fn_list", Stbl, nil),
                                            case (Lfns =:= nil orelse Lfns =:= []) of
                                                true -> nil;
                                                false ->
                                                    Cm = xar_env_curmod(Env),
                                                    Low = string:lowercase(Hn),
                                                    (((not (Cm =:= nil orelse Cm =:= [])) andalso maps:is_key((Cm ++ "/" ++ Low), Lfns)) orelse
                                                        maps:is_key(Low, Lfns))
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
    end.

%% Render each operand of a boolean `and`/`or` condition into C++20 boolean expressions.
xar_cpp_render_cond_list(Xs, Env, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xar_cpp_render_cond_list(
                al_cdr(Xs),
                Env,
                Stbl,
                al_cons(xar_cpp_render_cond(al_car(Xs), Env, Stbl), Acc)
            )
    end.

%% Render an expression in C++20 boolean context using native `!`/`&&`/`||` and `al_truthy(...)` when non-boolean.
xar_cpp_render_cond(Expr, Env, Stbl) ->
    Hn = case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr))) of
        true -> al_str(al_car(Expr));
        false -> ""
    end,
    Local = (not al_null(maps:get(Hn, xar_env_rmap(Env), nil))),
    Args = case (is_list(Expr) andalso Expr =/= []) of
        true -> al_cdr(Expr);
        false -> nil
    end,
    N = xar_proper_list_len(Args),
    case (Expr =:= nil orelse Expr =:= []) of
        true -> "false";
        false -> case ((not al_truthy(Local)) andalso (Hn =:= "not") andalso (N =:= 1)) of
            true -> ("(!" ++ xar_cpp_wrap_recv(xar_cpp_render_cond(al_car(Args), Env, Stbl)) ++ ")");
            false -> case ((not al_truthy(Local)) andalso (Hn =:= "and") andalso (N =:= 0)) of
                true -> "true";
                false -> case ((not al_truthy(Local)) andalso (Hn =:= "or") andalso (N =:= 0)) of
                    true -> "false";
                    false -> case ((not al_truthy(Local)) andalso al_truthy(xar_str_eq2(Hn, "and", "or")) andalso (N =:= 1)) of
                        true -> xar_cpp_render_cond(al_car(Args), Env, Stbl);
                        false -> case ((not al_truthy(Local)) andalso al_truthy(xar_str_eq2(Hn, "and", "or")) andalso (N >= 2)) of
                            true -> xar_fmt_bin_chain(
                                xar_cpp_render_cond_list(Args, Env, Stbl, nil),
                                case (Hn =:= "and") of
                                    true -> "&&";
                                    false -> "||"
                                end,
                                "  ",
                                92
                            );
                            false -> S = xar_cpp_render_expr(Expr, Env, Stbl),
                            case (al_truthy(xar_cpp_static_bool_p(Expr, Env, Stbl)) orelse
                                (is_atom(Expr) andalso
                                    (not (Stbl =:= nil orelse Stbl =:= [])) andalso
                                    (maps:get(("__cpp_ltype_" ++ S), Stbl, nil) =:= "bool"))) of
                                true -> S;
                                false -> case al_truthy(xar_cpp_expr_is_list_p(Expr, Env, Stbl)) of
                                    true -> ("(!al_list_empty(" ++ S ++ "))");
                                    false -> ("al_truthy(" ++ S ++ ")")
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Render value-producing `and`/`or` in C++20, using native `&&`/`||` when statically boolean and lazy `al_and`/`al_or` otherwise.
xar_cpp_render_andor(Hn, Args, Env, Stbl) ->
    N = xar_proper_list_len(Args),
    case (N =:= 0) of
        true -> case (Hn =:= "and") of
            true -> "true";
            false -> "nullptr"
        end;
        false -> case (N =:= 1) of
            true -> xar_cpp_render_expr(al_car(Args), Env, Stbl);
            false -> case al_truthy(xar_cpp_all_static_bool_p(Args, Env, Stbl)) of
                true -> Vals = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                xar_fmt_bin_chain(
                    Vals,
                    case (Hn =:= "and") of
                        true -> "&&";
                        false -> "||"
                    end,
                    "  ",
                    92
                );
                false -> Cap = xar_cpp_cap_ref(Stbl),
                StblIn = xar_cpp_stbl_in_fn(Stbl),
                FirstS = xar_cpp_render_expr(al_car(Args), Env, Stbl),
                RestS = xar_cpp_render_andor(Hn, al_cdr(Args), Env, StblIn),
                Fn = case (Hn =:= "and") of
                    true -> "al_and";
                    false -> "al_or"
                end,
                Inline = (Fn ++ "(" ++ FirstS ++ ", " ++ Cap ++ "() -> AlVal { return " ++ RestS ++ "; })"),
                case ((al_len(Inline) =< 92) andalso (string_find(Inline, "\n", 0) < 0)) of
                    true -> Inline;
                    false -> (Fn ++ "(\n  " ++ xar_indent_cont(FirstS, "  ") ++ ",\n  " ++ Cap ++ "() -> AlVal {\n    return " ++ xar_indent_cont(RestS, "    ") ++ ";\n  }\n)")
                end
            end
        end
    end.

%% Map Alien arithmetic, bitwise, and comparison primitives to their corresponding C++20 infix operator tokens.
xar_cpp_infix_op(Hn) ->
    case ((Hn =:= "+") orelse (Hn =:= "fx+") orelse (Hn =:= "f64+")) of
        true -> "+";
        false -> case ((Hn =:= "-") orelse (Hn =:= "fx-") orelse (Hn =:= "f64-")) of
            true -> "-";
            false -> case ((Hn =:= "*") orelse (Hn =:= "fx*") orelse (Hn =:= "f64*")) of
                true -> "*";
                false -> case ((Hn =:= "/") orelse (Hn =:= "fx/") orelse (Hn =:= "f64/")) of
                    true -> "/";
                    false -> case ((Hn =:= "mod") orelse (Hn =:= "fxmod") orelse (Hn =:= "rem") orelse (Hn =:= "%")) of
                        true -> "%";
                        false -> case ((Hn =:= "fxand") orelse (Hn =:= "bit-and")) of
                            true -> "&";
                            false -> case ((Hn =:= "fxor") orelse (Hn =:= "bit-or")) of
                                true -> "|";
                                false -> case ((Hn =:= "fxxor") orelse (Hn =:= "bit-xor")) of
                                    true -> "^";
                                    false -> case ((Hn =:= "fxshl") orelse (Hn =:= "shl") orelse (Hn =:= "bit-shl")) of
                                        true -> "<<";
                                        false -> case ((Hn =:= "fxshr") orelse (Hn =:= "shr") orelse (Hn =:= "bit-shr")) of
                                            true -> ">>";
                                            false -> case ((Hn =:= "<") orelse (Hn =:= "fx<") orelse (Hn =:= "f64<")) of
                                                true -> "<";
                                                false -> case ((Hn =:= "<=") orelse (Hn =:= "fx<=") orelse (Hn =:= "f64<=")) of
                                                    true -> "<=";
                                                    false -> case ((Hn =:= ">") orelse (Hn =:= "fx>") orelse (Hn =:= "f64>")) of
                                                        true -> ">";
                                                        false -> case ((Hn =:= ">=") orelse (Hn =:= "fx>=") orelse (Hn =:= "f64>=")) of
                                                            true -> ">=";
                                                            false -> case ((Hn =:= "=") orelse (Hn =:= "fx=") orelse (Hn =:= "f64=")) of
                                                                true -> "==";
                                                                false -> case ((Hn =:= "!=") orelse (Hn =:= "fx!=") orelse (Hn =:= "f64!=") orelse (Hn =:= "/=")) of
                                                                    true -> "!=";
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
                end
            end
        end
    end.

%% Check whether a C++20 infix operator is a comparison requiring chained `&&` expansion for 3+ operands.
xar_cpp_cmp_op_p(Op) ->
    ((Op =:= "<") orelse
        (Op =:= "<=") orelse
        (Op =:= ">") orelse
        (Op =:= ">=") orelse
        (Op =:= "==") orelse
        (Op =:= "!=")).

%% Check whether every AST argument in a list is a side-effect-free atom (literal or symbol).
xar_cpp_all_atoms_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case al_truthy(begin
                A = al_car(Xs),
                ((A =:= nil orelse A =:= []) orelse
                    (A =:= true) orelse
                    is_number(A) orelse
                    is_float(A) orelse
                    is_list(A) orelse
                    is_atom(A))
            end) of
                true -> xar_cpp_all_atoms_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% Expand variadic Alien comparisons into pairwise C++20 `&&` conjunctions.
xar_cpp_render_cmp_chain(Op, Vals, Acc) ->
    case ((Vals =:= nil orelse Vals =:= []) orelse al_null(al_cdr(Vals))) of
        true -> ("(" ++ string_join(lists:reverse(Acc), " && ") ++ ")");
        false ->
            xar_cpp_render_cmp_chain(
                Op,
                al_cdr(Vals),
                al_cons(("(" ++ al_car(Vals) ++ " " ++ Op ++ " " ++ al_car(al_cdr(Vals)) ++ ")"), Acc)
            )
    end.

%% Bind each operand of a 3+ arg comparison once into `xar_cN` temporaries so non-trivial operands are never evaluated twice.
xar_cpp_cmp_bind_loop(Vals, Idx, Env, AccDecls, AccNms) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> {values, bytes_concat(lists:reverse(AccDecls)), lists:reverse(AccNms)};
        false ->
            {values, Nm, Env2} = xar_cpp_env_alloc(al_sym(("xar_c" ++ al_str(Idx))), Env),
            xar_cpp_cmp_bind_loop(
                al_cdr(Vals),
                al_wrap((Idx + 1)),
                Env2,
                al_cons(("const auto " ++ Nm ++ " = " ++ al_car(Vals) ++ "; "), AccDecls),
                al_cons(Nm, AccNms)
            )
    end.

%% Render a 3+ operand comparison, evaluating non-trivial operands once inside a single-eval IIFE.
xar_cpp_render_cmp_chain_safe(Op, Args, Vals, Env, Stbl) ->
    case al_truthy(xar_cpp_all_atoms_p(Args)) of
        true -> xar_cpp_render_cmp_chain(Op, Vals, nil);
        false ->
            {values, Decls, Nms} = xar_cpp_cmp_bind_loop(Vals, 0, Env, nil, nil),
            (xar_cpp_cap_ref(Stbl) ++ "() -> bool { " ++ Decls ++ "return " ++ xar_cpp_render_cmp_chain(Op, Nms, nil) ++ "; }()")
    end.

%% Render an Alien infix call in C++20 with UB-free floored `al_div`/`al_mod`, masked `al_shl`/`al_shr`, unsigned-wrapping `fx*`, and single-eval comparisons.
xar_cpp_render_infix(Hn, Args, Env, Stbl) ->
    Op = xar_cpp_infix_op(Hn),
    N = xar_proper_list_len(Args),
    case (N =:= 0) of
        true -> case ((Hn =:= "+") orelse (Hn =:= "fx+")) of
            true -> "int64_t{0}";
            false -> case (Hn =:= "f64+") of
                true -> "0.0";
                false -> case ((Hn =:= "*") orelse (Hn =:= "fx*")) of
                    true -> "int64_t{1}";
                    false -> case (Hn =:= "f64*") of
                        true -> "1.0";
                        false -> (xar_cpp_sanitize_ident(Hn, xar_env_kw(Env)) ++ "()")
                    end
                end
            end
        end;
        false -> case (N =:= 1) of
            true -> A0 = xar_cpp_render_expr(al_car(Args), Env, Stbl),
            case (Hn =:= "f64-") of
                true -> ("(-" ++ xar_cpp_wrap_recv(A0) ++ ")");
                false -> case (Hn =:= "fx-") of
                    true -> ("al_fx_neg(" ++ A0 ++ ")");
                    false -> case (Hn =:= "-") of
                        true -> ("al_neg(" ++ A0 ++ ")");
                        false -> case ((Hn =:= "+") orelse
                            (Hn =:= "fx+") orelse
                            (Hn =:= "f64+") orelse
                            (Hn =:= "*") orelse
                            (Hn =:= "fx*") orelse
                            (Hn =:= "f64*")) of
                            true -> A0;
                            false -> (xar_cpp_sanitize_ident(Hn, xar_env_kw(Env)) ++ "(" ++ A0 ++ ")")
                        end
                    end
                end
            end;
            false -> case (Hn =:= "/") of
                true -> Vals = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                xar_render_helper_fold("al_div", al_cdr(Vals), al_car(Vals));
                false -> case (Hn =:= "fx/") of
                    true -> Vals_1 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                    xar_render_helper_fold("al_fx_div", al_cdr(Vals_1), al_car(Vals_1));
                    false -> case ((Hn =:= "mod") orelse (Hn =:= "fxmod") orelse (Hn =:= "%")) of
                        true -> Vals_2 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                        xar_render_helper_fold("al_mod", al_cdr(Vals_2), al_car(Vals_2));
                        false -> case ((Hn =:= "fxshl") orelse (Hn =:= "shl") orelse (Hn =:= "bit-shl")) of
                            true -> Vals_3 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                            xar_render_helper_fold("al_shl", al_cdr(Vals_3), al_car(Vals_3));
                            false -> case ((Hn =:= "fxshr") orelse (Hn =:= "shr") orelse (Hn =:= "bit-shr")) of
                                true -> Vals_4 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                xar_render_helper_fold("al_shr", al_cdr(Vals_4), al_car(Vals_4));
                                false -> case (Hn =:= "fx+") of
                                    true -> Vals_5 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                    xar_render_helper_fold("al_fx_add", al_cdr(Vals_5), al_car(Vals_5));
                                    false -> case (Hn =:= "fx-") of
                                        true -> Vals_6 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                        xar_render_helper_fold("al_fx_sub", al_cdr(Vals_6), al_car(Vals_6));
                                        false -> case (Hn =:= "fx*") of
                                            true -> Vals_7 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                            xar_render_helper_fold("al_fx_mul", al_cdr(Vals_7), al_car(Vals_7));
                                            false -> case (al_truthy(xar_cpp_cmp_op_p(Op)) andalso (N >= 3)) of
                                                true -> xar_cpp_render_cmp_chain_safe(Op, Args, xar_cpp_render_expr_list(Args, Env, Stbl, nil), Env, Stbl);
                                                false -> Vals_8 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                                ("(" ++ string_join(Vals_8, (" " ++ Op ++ " ")) ++ ")")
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

%% Render a list of argument expressions into C++20 expression strings, tolerating improper tails.
xar_cpp_render_expr_list(Xs, Env, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_cpp_render_expr_list(
                al_cdr(Xs),
                Env,
                Stbl,
                al_cons(xar_cpp_render_expr(al_car(Xs), Env, Stbl), Acc)
            );
            false -> lists:reverse(al_cons(xar_cpp_render_expr(Xs, Env, Stbl), Acc))
        end
    end.

%% Pair alternating key/value C++20 expressions into `{k, v}` entries for a map initializer list.
% -spec xar_cpp_render_map_pairs(xar_strlist(), xar_strlist()) -> xar_strlist().
xar_cpp_render_map_pairs(Vals, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Vals),
            V = al_list_head_or(al_cdr(Vals), "nullptr"),
            Rem = case al_pairp(al_cdr(Vals)) of
                true -> al_cdr(al_cdr(Vals));
                false -> nil
            end,
            xar_cpp_render_map_pairs(Rem, al_cons(("{" ++ K ++ ", " ++ V ++ "}"), Acc))
    end.

%% Render `(map k1 v1 ...)` as a C++20 `AlMap{{k1, v1}, ...}` initializer expression.
xar_cpp_render_map_expr(Args, Env, Stbl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> "AlMap{}";
        false ->
            Vals = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
            Pairs = xar_cpp_render_map_pairs(Vals, nil),
            xar_fmt_delim("AlMap{", "}", Pairs, "  ", true, 88)
    end.

%% Resolve a C++20 ADT variant struct name, applying any `<Name>Variant` rename for colliding multi-variant ADTs.
xar_cpp_adt_vname(Hn, Env, Stbl, Kw) ->
    {values, Ak, _Bk, _M, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
    Ren = case ((not (Ak =:= nil orelse Ak =:= [])) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__cpp_vrename_" ++ Ak), Stbl, nil);
        false -> nil
    end,
    case is_list(Ren) of
        true -> Ren;
        false -> xar_cpp_lookup_pascal(Hn, Env, Stbl, Kw)
    end.

%% Extract the `<T1, T2>` template argument suffix from an instantiated C++20 type string matching `adt-name<...>`.
xar_cpp_extract_targs(TyStr, AdtName) ->
    case (is_list(TyStr) andalso
        is_list(AdtName) andalso
        (al_len(TyStr) > al_len(AdtName)) andalso
        al_truthy(string_eq_at(TyStr, 0, (AdtName ++ "<")))) of
        true -> al_sub(TyStr, al_len(AdtName), al_len(TyStr));
        false -> ""
    end.

%% Return the unqualified trailing identifier after the last `::` in a C++20 qualified name.
xar_cpp_short_type_name(S) ->
    case (not is_list(S)) of
        true -> "";
        false ->
            Pos = xar_cpp_last_colons(S, 0, al_len(S), -1),
            case (Pos < 0) of
                true -> S;
                false -> al_sub(S, al_wrap((Pos + 2)), al_len(S))
            end
    end.

%% Find the last `::` offset in string `s`, or -1 if absent.
xar_cpp_last_colons(S, I, N, Last) ->
    case (al_wrap((I + 1)) >= N) of
        true -> Last;
        false -> case ((al_at(S, I) =:= 58) andalso (al_at(S, al_wrap((I + 1))) =:= 58)) of
            true -> xar_cpp_last_colons(S, al_wrap((I + 2)), N, I);
            false -> xar_cpp_last_colons(S, al_wrap((I + 1)), N, Last)
        end
    end.

%% Test whether C++20 type string `lt` matches `tname` (qualified or unqualified, optionally instantiated with `<...>`).
xar_cpp_type_matches_p(Lt, Tname) ->
    case (not (is_list(Lt) andalso is_list(Tname))) of
        true -> nil;
        false ->
            Short = xar_cpp_short_type_name(Tname),
            case (Lt =:= Tname) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case case (al_len(Lt) > al_len(Tname)) of
                        true ->
                            string_eq_at(Lt, 0, (Tname ++ "<"));
                        false -> nil
                    end of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (Lt =:= Short) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (al_len(Lt) > al_len(Short)) of
                                        true ->
                                            string_eq_at(Lt, 0, (Short ++ "<"));
                                        false -> nil
                                    end
                            end
                    end
            end
    end.

%% Extract `<T1, ...>` from `lt` against either qualified `tname` or its unqualified short name.
xar_cpp_extract_targs_any(Lt, Tname) ->
    T1 = xar_cpp_extract_targs(Lt, Tname),
    case (al_len(T1) > 0) of
        true -> T1;
        false -> xar_cpp_extract_targs(Lt, xar_cpp_short_type_name(Tname))
    end.

%% Build a default `<AlVal, ...>` template argument list of arity `n` for uninstantiated zero-field generic variants.
xar_cpp_default_targs_loop(N, Acc) ->
    case (N =< 0) of
        true -> ("<" ++ string_join(Acc, ", ") ++ ">");
        false -> xar_cpp_default_targs_loop(al_wrap((N - 1)), al_cons("AlVal", Acc))
    end.

%% Map generic ADT type parameter names (`tps`) to concrete C++20 type argument strings (`targs`).
xar_cpp_zip_tmap(Tps, Targs, Acc) ->
    case ((Tps =:= nil orelse Tps =:= []) orelse (Targs =:= nil orelse Targs =:= [])) of
        true -> Acc;
        false -> xar_cpp_zip_tmap(al_cdr(Tps), al_cdr(Targs), al_put(Acc, al_car(Tps), al_car(Targs)))
    end.

%% Render ADT constructor field expressions while propagating substituted concrete field types into nested constructors and `if`s, preventing move-ctor hijacking on 1-field self-nested variants.
xar_cpp_render_adt_fields(CtorHn, IsUnary, Args, Ftys, Tmap, Env, Stbl, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Args) andalso Args =/= []) of
            true -> A = al_car(Args),
            Ft = case (is_list(Ftys) andalso Ftys =/= []) of
                true -> al_car(Ftys);
                false -> nil
            end,
            RemFt = case (is_list(Ftys) andalso Ftys =/= []) of
                true -> al_cdr(Ftys);
                false -> nil
            end,
            ExpF = case (Ft =:= nil orelse Ft =:= []) of
                true -> nil;
                false -> case (is_atom(Ft) andalso
                    (not (Tmap =:= nil orelse Tmap =:= [])) andalso
                    maps:is_key(string:lowercase(al_str(Ft)), Tmap)) of
                    true -> maps:get(string:lowercase(al_str(Ft)), Tmap, nil);
                    false -> case (not (Tmap =:= nil orelse Tmap =:= [])) of
                        true -> xar_cpp_render_type_tp(Ft, xar_env_kw(Env), Env, Stbl, Tmap);
                        false -> xar_cpp_render_type(Ft, xar_env_kw(Env), Env, Stbl)
                    end
                end
            end,
            S0 = case (is_list(ExpF) andalso (al_len(ExpF) > 0)) of
                true -> xar_cpp_render_typed_expr(A, ExpF, Env, Stbl);
                false -> xar_cpp_render_expr(A, Env, Stbl)
            end,
            S = case (al_truthy(IsUnary) andalso
                is_list(ExpF) andalso
                (al_len(ExpF) > 0) andalso
                (is_list(A) andalso A =/= []) andalso
                is_atom(al_car(A)) andalso
                (al_str(al_car(A)) =:= CtorHn)) of
                true -> (ExpF ++ "(" ++ S0 ++ ")");
                false -> S0
            end,
            xar_cpp_render_adt_fields(CtorHn, nil, al_cdr(Args), RemFt, Tmap, Env, Stbl, al_cons(S, Acc));
            false -> lists:reverse(al_cons(xar_cpp_render_expr(Args, Env, Stbl), Acc))
        end
    end.

%% Render an ADT variant constructor call as a C++20 aggregate brace initialization `Variant<T>{args...}`.
xar_cpp_render_adt_lit_ty(Hn, Args, Env, Stbl, ExpTy) ->
    {values, Ak, _Bk, _M, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
    Kw = xar_env_kw(Env),
    Vname0 = xar_cpp_adt_vname(Hn, Env, Stbl, Kw),
    AdtTname = case ((not (Ak =:= nil orelse Ak =:= [])) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__cpp_vgeneric_" ++ Ak), Stbl, nil);
        false -> nil
    end,
    Tarity = case ((not (Ak =:= nil orelse Ak =:= [])) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__cpp_vtarity_" ++ Ak), Stbl, nil);
        false -> nil
    end,
    Targs0 = case (not (AdtTname =:= nil orelse AdtTname =:= [])) of
        true -> xar_cpp_extract_targs_any(ExpTy, AdtTname);
        false -> xar_cpp_extract_targs_any(ExpTy, Vname0)
    end,
    Vinfo = case ((not (Ak =:= nil orelse Ak =:= [])) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__cpp_vinfo_" ++ Ak), Stbl, nil);
        false -> nil
    end,
    Tmap = case ((not (Vinfo =:= nil orelse Vinfo =:= [])) andalso (al_len(Targs0) > 0)) of
        true -> xar_cpp_zip_tmap(al_car(Vinfo), xar_cpp_split_targs(Targs0), #{});
        false -> nil
    end,
    Ftys = case (Vinfo =:= nil orelse Vinfo =:= []) of
        true -> nil;
        false -> al_cdr(Vinfo)
    end,
    IsU = ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))),
    Vals = case ((not (Ftys =:= nil orelse Ftys =:= [])) andalso (not (Args =:= nil orelse Args =:= []))) of
        true -> xar_cpp_render_adt_fields(Hn, IsU, Args, Ftys, Tmap, Env, Stbl, nil);
        false -> xar_cpp_render_expr_list(Args, Env, Stbl, nil)
    end,
    Targs = case ((al_len(Targs0) =:= 0) andalso
        (Vals =:= nil orelse Vals =:= []) andalso
        is_number(Tarity) andalso
        (Tarity > 0)) of
        true -> xar_cpp_default_targs_loop(Tarity, nil);
        false -> Targs0
    end,
    Vname = (Vname0 ++ Targs),
    case (Vals =:= nil orelse Vals =:= []) of
        true -> (Vname ++ "{}");
        false -> (Vname ++ "{" ++ string_join(Vals, ", ") ++ "}")
    end.

%% Render an ADT variant constructor call as a C++20 aggregate literal without an expected type.
xar_cpp_render_adt_lit(Hn, Args, Env, Stbl) ->
    xar_cpp_render_adt_lit_ty(Hn, Args, Env, Stbl, nil).

%% Overlay a callee module's declared names into `env`'s unqualified import map so cross-module parameter types qualify properly.
xar_cpp_env_for_callee_mod(Env, CalleeMod, Stbl) ->
    case ((CalleeMod =:= nil orelse CalleeMod =:= []) orelse
        (Stbl =:= nil orelse Stbl =:= []) orelse
        (CalleeMod =:= xar_env_curmod(Env))) of
        true -> Env;
        false ->
            Mdefs = maps:get(("__mod_defs_" ++ CalleeMod), Stbl, nil),
            case (Mdefs =:= nil orelse Mdefs =:= []) of
                true -> Env;
                false ->
                    Uq0 = begin
                        M = xar_env_unqual(Env),
                        case (M =:= nil orelse M =:= []) of
                            true -> #{};
                            false -> M
                        end
                    end,
                    Uq1 = xar_env_add_keys(Uq0, CalleeMod, maps:keys(Mdefs)),
                    xar_env_with_mod(Env, xar_env_curmod(Env), xar_env_aliases(Env), Uq1)
            end
    end.

%% Test whether a type AST expression mentions any generic type parameter in `tpset` (so call sites never emit unbound callee type params).
xar_cpp_ty_mentions_tpset_p(Ty, Tpset) ->
    case (Tpset =:= nil orelse Tpset =:= []) of
        true -> nil;
        false -> case is_atom(Ty) of
            true -> {values, _B, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
            maps:is_key(Nm, Tpset);
            false -> case (is_list(Ty) andalso Ty =/= []) of
                true -> case xar_cpp_ty_mentions_tpset_p(al_car(Ty), Tpset) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xar_cpp_ty_mentions_tpset_p(al_cdr(Ty), Tpset)
                end;
                false -> nil
            end
        end
    end.

%% Render function call arguments in C++20 while propagating expected parameter types into `nil`, tuples, lists, and generic ADT constructors.
xar_cpp_render_call_args(Xs, Ptys, CalleeTpset, Env, TyEnv, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> A = al_car(Xs),
            Et0 = case (is_list(Ptys) andalso Ptys =/= []) of
                true -> al_car(Ptys);
                false -> nil
            end,
            RemPt = case (is_list(Ptys) andalso Ptys =/= []) of
                true -> al_cdr(Ptys);
                false -> nil
            end,
            EtHead = case ((is_list(Et0) andalso Et0 =/= []) andalso is_atom(al_car(Et0))) of
                true -> string:lowercase(al_str(al_car(Et0)));
                false -> ""
            end,
            EtIsTup = (EtHead =:= "tuple"),
            NilGeneric = case (A =:= nil orelse A =:= []) of
                true ->
                    case (not (Et0 =:= nil orelse Et0 =:= [])) of
                        true ->
                            case al_truthy(xar_cpp_ty_mentions_tpset_p(Et0, CalleeTpset)) of
                                true ->
                                    case ((EtHead =:= "list") orelse
                                        (EtHead =:= "vec") orelse
                                        (EtHead =:= "pvec") orelse
                                        (EtHead =:= "map")) of
                                        true -> "{}";
                                        false -> case (EtHead =:= "?") of
                                            true -> "std::nullopt";
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Et = case ((not (Et0 =:= nil orelse Et0 =:= [])) andalso
                (not al_truthy(EtIsTup)) andalso
                al_truthy(xar_cpp_ty_mentions_tpset_p(Et0, CalleeTpset))) of
                true -> nil;
                false -> Et0
            end,
            EtStr = case (Et =:= nil orelse Et =:= []) of
                true -> nil;
                false -> xar_cpp_render_type(Et, xar_env_kw(Env), TyEnv, Stbl)
            end,
            S = case is_list(NilGeneric) of
                true -> NilGeneric;
                false -> case (is_list(EtStr) andalso (al_len(EtStr) > 0)) of
                    true -> xar_cpp_render_typed_expr(A, EtStr, Env, Stbl);
                    false -> xar_cpp_render_expr(A, Env, Stbl)
                end
            end,
            xar_cpp_render_call_args(al_cdr(Xs), RemPt, CalleeTpset, Env, TyEnv, Stbl, al_cons(S, Acc));
            false -> lists:reverse(al_cons(xar_cpp_render_expr(Xs, Env, Stbl), Acc))
        end
    end.

%% Check whether an expression produces a boxed `AlBox<T>` value (either a boxed struct accessor call or a local var with `AlBox<` type).
xar_cpp_expr_is_boxed_p(Arg, Env, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> case is_atom(Arg) of
            true -> S = xar_cpp_env_lookup(al_str(Arg), Env, Stbl),
            Lt = maps:get(("__cpp_ltype_" ++ S), Stbl, nil),
            case is_list(Lt) of
                true ->
                    case string_eq_at(Lt, 0, "AlBox<") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            string_eq_at(Lt, 0, "std::shared_ptr<")
                    end;
                false -> nil
            end;
            false -> case ((is_list(Arg) andalso Arg =/= []) andalso
                is_atom(al_car(Arg)) andalso
                (xar_proper_list_len(al_cdr(Arg)) =:= 1)) of
                true -> Bx = maps:get("__cpp_acc_boxed", Stbl, nil),
                Hn = al_str(al_car(Arg)),
                case ((Bx =:= nil orelse Bx =:= []) orelse (not al_null(maps:get(Hn, xar_env_rmap(Env), nil)))) of
                    true -> nil;
                    false ->
                        {values, Tmod, Mem} = xar_resolve_mod_sym(Hn, nil, Env, Stbl),
                        Low = case (not (Tmod =:= nil orelse Tmod =:= [])) of
                            true -> (Tmod ++ "/" ++ string:lowercase(Mem));
                            false ->
                                Cm = xar_env_curmod(Env),
                                L0 = string:lowercase(Hn),
                                case ((not (Cm =:= nil orelse Cm =:= [])) andalso maps:is_key((Cm ++ "/" ++ L0), Bx)) of
                                    true -> (Cm ++ "/" ++ L0);
                                    false -> L0
                                end
                        end,
                        maps:is_key(Low, Bx)
                end;
                false -> nil
            end
        end
    end.

%% Try to resolve a 1-arg `(struct-field x)` call into idiomatic C++20 member access `x.field` (or `x->field` for `AlBox<T>`).
xar_cpp_try_struct_acc(Hn, Arg, Env, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse (not al_null(maps:get(Hn, xar_env_rmap(Env), nil)))) of
        true -> nil;
        false ->
            Accs = maps:get("__cpp_accs", Stbl, nil),
            case (Accs =:= nil orelse Accs =:= []) of
                true -> nil;
                false ->
                    {values, Tmod, Mem} = xar_resolve_mod_sym(Hn, nil, Env, Stbl),
                    Low = case (not (Tmod =:= nil orelse Tmod =:= [])) of
                        true -> (Tmod ++ "/" ++ string:lowercase(Mem));
                        false ->
                            Cm = xar_env_curmod(Env),
                            L0 = string:lowercase(Hn),
                            case ((not (Cm =:= nil orelse Cm =:= [])) andalso maps:is_key((Cm ++ "/" ++ L0), Accs)) of
                                true -> (Cm ++ "/" ++ L0);
                                false -> L0
                            end
                    end,
                    Fld = maps:get(Low, Accs, nil),
                    case is_list(Fld) of
                        true ->
                            Op = case al_truthy(xar_cpp_expr_is_boxed_p(Arg, Env, Stbl)) of
                                true -> "->";
                                false -> "."
                            end,
                            (xar_cpp_wrap_recv(xar_cpp_render_expr(Arg, Env, Stbl)) ++ Op ++ Fld);
                        false -> nil
                    end
            end
    end.

%% Try to resolve a 1-arg `(struct-p x)` or `(variant-p x)` predicate call into `al_is<Type>(x)` with proper namespace qualification.
xar_cpp_try_type_pred(Hn, Arg, Env, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse (not al_null(maps:get(Hn, xar_env_rmap(Env), nil)))) of
        true -> nil;
        false ->
            Preds = maps:get("__cpp_preds", Stbl, nil),
            case (Preds =:= nil orelse Preds =:= []) of
                true -> nil;
                false ->
                    {values, Tmod, Mem} = xar_resolve_mod_sym(Hn, nil, Env, Stbl),
                    Cm = xar_env_curmod(Env),
                    Low = case (not (Tmod =:= nil orelse Tmod =:= [])) of
                        true -> (Tmod ++ "/" ++ string:lowercase(Mem));
                        false ->
                            L0 = string:lowercase(Hn),
                            case ((not (Cm =:= nil orelse Cm =:= [])) andalso maps:is_key((Cm ++ "/" ++ L0), Preds)) of
                                true -> (Cm ++ "/" ++ L0);
                                false -> L0
                            end
                    end,
                    Entry = maps:get(Low, Preds, nil),
                    case (is_list(Entry) andalso Entry =/= []) of
                        true ->
                            Pm = al_car(Entry),
                            Pshort = al_cdr(Entry),
                            Tname = case ((Pm =:= nil orelse Pm =:= []) orelse ((not (Cm =:= nil orelse Cm =:= [])) andalso (Cm =:= Pm))) of
                                true -> Pshort;
                                false -> (xar_cpp_fmt_mod_path(Pm, xar_env_kw(Env)) ++ "::" ++ Pshort)
                            end,
                            ("al_is<" ++ Tname ++ ">(" ++ xar_cpp_render_expr(Arg, Env, Stbl) ++ ")");
                        false -> nil
                    end
            end
    end.

%% Identify special form heads that local variables must not shadow as ordinary C++20 function calls.
xar_cpp_special_head_p(Hn) ->
    case xar_special_head_p(Hn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Hn =:= "quasiquote") orelse
                (Hn =:= "unquote") orelse
                (Hn =:= "unquote-splicing") orelse
                (Hn =:= "catch-return") orelse
                (Hn =:= "return-val") orelse
                (Hn =:= "values"))
    end.

%% Detect statement-like compound forms so expression contexts wrap them in an immediately invoked C++20 lambda.
xar_cpp_compound_form_p(E) ->
    case (is_list(E) andalso E =/= []) of
        true ->
            case is_atom(al_car(E)) of
                true ->
                    begin
                        Hn = al_str(al_car(E)),
                        ((Hn =:= "let") orelse
                            (Hn =:= "par-let") orelse
                            (Hn =:= "let*") orelse
                            (Hn =:= "mv-let") orelse
                            (Hn =:= "bind") orelse
                            (Hn =:= "progn") orelse
                            (Hn =:= "with-arena") orelse
                            (Hn =:= "if") orelse
                            (Hn =:= "cond") orelse
                            (Hn =:= "case") orelse
                            (Hn =:= "match") orelse
                            (Hn =:= "recv-match") orelse
                            (Hn =:= "error") orelse
                            (Hn =:= "catch-return") orelse
                            (Hn =:= "return-val") orelse
                            (Hn =:= "setq") orelse
                            (Hn =:= "while") orelse
                            (Hn =:= "->>"))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda returning `ret-ty` (`AlVal` or `std::tuple<AlVal, ...>`).
xar_cpp_render_iife_ret(Expr, RetTy, MultiRet, Env, Stbl) ->
    Cap = xar_cpp_cap_ref(Stbl),
    Rmode = case al_truthy(MultiRet) of
        true -> "ret-typed";
        false -> "ret"
    end,
    StblAny = al_put(xar_cpp_stbl_in_fn(Stbl), "__cpp_cur_ret_ty", case al_truthy(MultiRet) of
    true -> RetTy;
    false -> nil
end),
    Bstr = xar_cpp_render_stmts([Expr], Rmode, 1, Env, StblAny, MultiRet, nil),
    (Cap ++ "() -> " ++ RetTy ++ " {\n" ++ Bstr ++ "}()").

%% Wrap a statement-oriented Alien form in an immediately invoked C++20 lambda (`[&]` locally, `[]` at namespace scope).
xar_cpp_render_iife(Expr, Env, Stbl) ->
    xar_cpp_render_iife_ret(Expr, "AlVal", nil, Env, Stbl).

%% Check whether any `setq` inside `forms` mutates a symbol in `outer-rmap` that is not shadowed by `local-set`.
xar_cpp_mutates_outer_p(Forms, OuterRmap, LocalSet) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false -> case (is_atom(al_car(Forms)) andalso
            ((al_car(Forms) =:= quote) orelse (al_car(Forms) =:= quasiquote))) of
            true -> nil;
            false -> case (is_atom(al_car(Forms)) andalso
                (al_car(Forms) =:= setq) andalso
                al_pairp(al_cdr(Forms)) andalso
                is_atom(al_car(al_cdr(Forms)))) of
                true -> Nm = al_str(al_car(al_cdr(Forms))),
                case (maps:is_key(Nm, OuterRmap) andalso (not maps:is_key(Nm, LocalSet))) of
                    true -> true;
                    false -> xar_cpp_mutates_outer_p(al_cdr(al_cdr(Forms)), OuterRmap, LocalSet)
                end;
                false -> case xar_cpp_mutates_outer_p(al_car(Forms), OuterRmap, LocalSet) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xar_cpp_mutates_outer_p(al_cdr(Forms), OuterRmap, LocalSet)
                end
            end
        end
    end.

%% Extract raw parameter name strings into a set for checking whether a lambda mutates outer captured variables.
xar_cpp_param_raw_set(Ps, IsMacro, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> case ((is_list(Ps) andalso Ps =/= []) andalso
            is_atom(al_car(Ps)) andalso
            (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> case al_pairp(al_cdr(Ps)) of
                true ->
                    {values, Sym, _Ht, _Ty, _Hp, _Pr} = xar_split_typed_param(al_car(al_cdr(Ps))),
                    case is_atom(Sym) of
                        true -> al_put(Acc, al_str(Sym), true);
                        false -> Acc
                    end;
                false -> Acc
            end;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> {values, Sym_1, _Ht_1, _Ty_1, _Hp_1, _Pr_1} = xar_split_typed_param(al_car(Ps)),
                xar_cpp_param_raw_set(
                    al_cdr(Ps),
                    IsMacro,
                    case is_atom(Sym_1) of
                        true -> al_put(Acc, al_str(Sym_1), true);
                        false -> Acc
                    end
                );
                false -> case is_atom(Ps) of
                    true -> al_put(Acc, al_str(Ps), true);
                    false -> Acc
                end
            end
        end
    end.

%% Render a `(lambda ((x T) y) [-> RetType] body...)` form as a C++20 `[=](...)` lambda (`[]` at namespace scope, `[&]` only when mutating outer vars via `setq`).
xar_cpp_render_lambda_expr(Params, Rest, Env, Stbl) ->
    {values, HasRet, RawRet, Body} = xar_split_defun_body(Rest),
    {values, Pnames, Ptypes, HasRest, _Preqs, _Uniqs, Env2} = xar_cpp_bind_params(Params, nil, Env, Stbl),
    {values, RetTyExpr, _Hrp, _Rpred} = case al_truthy(HasRet) of
        true -> xar_split_ret_refinement_tp(RawRet, Stbl, xar_eff_tpset(nil, Stbl), xar_env_to_mod_ctx(Env));
        false -> {values, nil, nil, nil}
    end,
    Kw = xar_env_kw(Env),
    B1 = case (Body =:= nil orelse Body =:= []) of
        true -> [nil];
        false -> Body
    end,
    Muts0 = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__cpp_muts", Stbl, nil)
    end,
    LamMuts = case (Muts0 =:= nil orelse Muts0 =:= []) of
        true -> xar_cpp_collect_muts(B1, #{});
        false -> Muts0
    end,
    PmSet = case (Params =:= nil orelse Params =:= []) of
        true -> nil;
        false -> xar_cpp_param_raw_set(Params, nil, #{})
    end,
    NeedRef = case al_truthy(xar_cpp_in_fn_p(Stbl)) of
        true ->
            case (not (LamMuts =:= nil orelse LamMuts =:= [])) of
                true ->
                    case (al_len(maps:keys(LamMuts)) > 0) of
                        true ->
                            xar_cpp_mutates_outer_p(
                                B1,
                                xar_env_rmap(Env),
                                case (PmSet =:= nil orelse PmSet =:= []) of
                                    true -> #{};
                                    false -> PmSet
                                end
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Cap = case (not al_truthy(xar_cpp_in_fn_p(Stbl))) of
        true -> "[]";
        false -> case al_truthy(NeedRef) of
            true -> "[&]";
            false -> "[=]"
        end
    end,
    UsedSyms = case (PmSet =:= nil orelse PmSet =:= []) of
        true -> #{};
        false -> xar_cpp_collect_form_refs_in(B1, PmSet, #{})
    end,
    Pstr = xar_cpp_fmt_params_def(Pnames, Ptypes, Params, HasRest, UsedSyms, nil),
    MultiRet = case al_truthy(HasRet) of true -> xar_cpp_multi_ret_ty_p(RetTyExpr); false -> nil end,
    RetAnn = case al_truthy(HasRet) of
        true -> xar_cpp_render_ret_type_tp(RetTyExpr, Kw, Env2, Stbl, nil);
        false -> "AlVal"
    end,
    RetMode = case ((RetAnn =:= "AlVal") orelse (al_len(RetAnn) =:= 0)) of
        true -> "ret";
        false -> "ret-typed"
    end,
    StblFn0 = xar_cpp_record_param_types(Pnames, Ptypes, xar_cpp_stbl_in_fn(Stbl)),
    StblFn = xar_cpp_record_param_lists(Pnames, Params, nil, Env2, StblFn0),
    StblM = al_put(StblFn, "__cpp_muts", case (al_len(maps:keys(LamMuts)) =:= 0) of
    true -> nil;
    false -> LamMuts
end),
    StblBody = case ((RetMode =:= "ret-typed") andalso (not al_truthy(MultiRet))) of
        true -> al_put(StblM, "__cpp_cur_ret_ty", RetAnn);
        false -> al_put(StblM, "__cpp_cur_ret_ty", nil)
    end,
    Bstr = xar_cpp_render_stmts(B1, RetMode, 1, Env2, StblBody, MultiRet, nil),
    (Cap ++ "(" ++ Pstr ++ ") -> " ++ RetAnn ++ " {\n" ++ Bstr ++ "}").

%% Check whether an expression unconditionally yields `int64_t` regardless of operand types so matching `if` branches can emit bare `?:`.
xar_cpp_static_int_expr_p(E, Env) ->
    case is_number(E) of
        true -> ((E =< 9223372036854775807) andalso (E >= -9223372036854775808));
        false -> case ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E))) of
            true -> Hn = al_str(al_car(E)),
            (al_null(maps:get(Hn, xar_env_rmap(Env), nil)) andalso
                ((Hn =:= "len") orelse
                    (Hn =:= "string-length") orelse
                    (Hn =:= "vec-len") orelse
                    (Hn =:= "i64-vec-len") orelse
                    (Hn =:= "i32-vec-len") orelse
                    (Hn =:= "u8-vec-len") orelse
                    (Hn =:= "string-find") orelse
                    (Hn =:= "bytes-find-byte") orelse
                    (Hn =:= "bytes-skip-ws") orelse
                    (Hn =:= "bytes-u32-at") orelse
                    (Hn =:= "int") orelse
                    (Hn =:= "f64->int")));
            false -> nil
        end
    end.

%% Infer a statically known non-`AlVal` C++20 type for `e` when guaranteed identical across branches (preventing `AlVal` ternary ambiguity).
xar_cpp_static_ty(E, Env, Stbl) ->
    case al_truthy(xar_cpp_static_int_expr_p(E, Env)) of
        true -> "int64_t";
        false -> case al_truthy(xar_cpp_static_bool_p(E, Env, Stbl)) of
            true -> "bool";
            false -> case is_float(E) of
                true -> "double";
                false -> case ((is_list(E) andalso E =/= []) andalso (al_car(E) =:= quote) andalso is_atom(al_car(al_cdr(E)))) of
                    true -> "AlSym";
                    false -> case (is_atom(E) andalso
                        (not (E =:= nil orelse E =:= [])) andalso
                        (not (E =:= true)) andalso
                        (not (Stbl =:= nil orelse Stbl =:= []))) of
                        true -> Lt = xar_cpp_resolve_alias(
                            maps:get(("__cpp_ltype_" ++ xar_cpp_env_lookup(al_str(E), Env, Stbl)), Stbl, nil),
                            Env,
                            Stbl
                        ),
                        case (is_list(Lt) andalso
                            (not (Lt =:= "AlVal")) andalso
                            (not (Lt =:= "auto")) andalso
                            (not al_truthy(string_eq_at(Lt, 0, "AlBox<")))) of
                            true -> Lt;
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Check whether two simple inline `if` branches have guaranteed-identical non-`AlVal` C++20 types safe for bare `?:`.
xar_cpp_ternary_same_kind_p(A, B, Env, Stbl) ->
    case (is_list(A) andalso is_list(B)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Ta = xar_cpp_static_ty(A, Env, Stbl),
                Tb = xar_cpp_static_ty(B, Env, Stbl),
                (is_list(Ta) andalso is_list(Tb) andalso (Ta =:= Tb))
            end
    end.

%% Render each element of a `(vec ...)` expression using matching tuple element types when known.
xar_cpp_render_tuple_args(Xs, Etys, Env, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> Et = case (is_list(Etys) andalso Etys =/= []) of
                true -> al_car(Etys);
                false -> nil
            end,
            RemEt = case (is_list(Etys) andalso Etys =/= []) of
                true -> al_cdr(Etys);
                false -> nil
            end,
            S = case (is_list(Et) andalso (al_len(Et) > 0)) of
                true -> xar_cpp_render_typed_expr(al_car(Xs), Et, Env, Stbl);
                false -> xar_cpp_render_expr(al_car(Xs), Env, Stbl)
            end,
            xar_cpp_render_tuple_args(al_cdr(Xs), RemEt, Env, Stbl, al_cons(S, Acc));
            false -> lists:reverse(al_cons(xar_cpp_render_expr(Xs, Env, Stbl), Acc))
        end
    end.

%% Render a C++20 expression in typed value/return position, adapting `nil`, `bool`, strings, lists, tuples, pairs, optional narrowing, and generic ADT constructors.
xar_cpp_render_typed_expr(Expr, Rty, Env, Stbl) ->
    RtyRes = xar_cpp_resolve_alias(Rty, Env, Stbl),
    IsOpt = case is_list(RtyRes) of true -> string_eq_at(RtyRes, 0, "std::optional<"); false -> nil end,
    IsVec = case is_list(RtyRes) of true -> string_eq_at(RtyRes, 0, "std::vector<"); false -> nil end,
    IsMap = case is_list(RtyRes) of
        true ->
            case (RtyRes =:= "AlMap") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    string_eq_at(RtyRes, 0, "std::unordered_map<")
            end;
        false -> nil
    end,
    IsPair = case is_list(RtyRes) of true -> string_eq_at(RtyRes, 0, "std::pair<"); false -> nil end,
    TupEts = xar_cpp_tuple_elem_tys(RtyRes),
    case ((Expr =:= nil orelse Expr =:= []) andalso al_truthy(IsOpt)) of
        true -> "std::nullopt";
        false -> case ((Expr =:= nil orelse Expr =:= []) andalso (RtyRes =:= "bool")) of
            true -> "false";
            false -> case ((Expr =:= nil orelse Expr =:= []) andalso (al_truthy(IsVec) orelse al_truthy(IsMap))) of
                true -> "{}";
                false -> case (al_truthy(IsMap) andalso
                    (is_list(Expr) andalso Expr =/= []) andalso
                    is_atom(al_car(Expr)) andalso
                    (((al_str(al_car(Expr)) =:= "make-map") andalso al_null(al_cdr(Expr))) orelse
                        ((al_str(al_car(Expr)) =:= "map") andalso al_null(al_cdr(Expr))))) of
                    true -> "{}";
                    false -> case ((RtyRes =:= "bool") andalso
                        (not ((is_list(Expr) andalso Expr =/= []) andalso
                            is_atom(al_car(Expr)) andalso
                            al_truthy(xar_cpp_compound_form_p(Expr))))) of
                        true -> xar_cpp_render_cond(Expr, Env, Stbl);
                        false -> case ((not (TupEts =:= nil orelse TupEts =:= [])) andalso
                            (is_list(Expr) andalso Expr =/= []) andalso
                            is_atom(al_car(Expr)) andalso
                            al_truthy(xar_str_eq2(al_str(al_car(Expr)), "vec", "__xa_vec_lit"))) of
                            true -> Vals = xar_cpp_render_tuple_args(al_cdr(Expr), TupEts, Env, Stbl, nil),
                            xar_fmt_delim("std::make_tuple(", ")", Vals, "  ", nil, 88);
                            false -> case (al_truthy(IsPair) andalso
                                (is_list(Expr) andalso Expr =/= []) andalso
                                is_atom(al_car(Expr)) andalso
                                (al_str(al_car(Expr)) =:= "cons") andalso
                                (xar_proper_list_len(al_cdr(Expr)) =:= 2)) of
                                true -> (Rty ++ "{" ++ xar_cpp_render_expr(al_car(al_cdr(Expr)), Env, Stbl) ++ ", " ++ xar_cpp_render_expr(al_car(al_cdr(al_cdr(Expr))), Env, Stbl) ++ "}");
                                false -> case (al_truthy(IsVec) andalso
                                    (is_list(Expr) andalso Expr =/= []) andalso
                                    is_atom(al_car(Expr)) andalso
                                    ((al_str(al_car(Expr)) =:= "list") orelse
                                        (al_str(al_car(Expr)) =:= "vec") orelse
                                        (al_str(al_car(Expr)) =:= "__xa_vec_lit"))) of
                                    true -> Vals_1 = xar_cpp_render_expr_list(al_cdr(Expr), Env, Stbl, nil),
                                    case (Vals_1 =:= nil orelse Vals_1 =:= []) of
                                        true -> (Rty ++ "{}");
                                        false -> xar_fmt_delim((Rty ++ "{"), "}", Vals_1, "  ", true, 88)
                                    end;
                                    false -> case ((RtyRes =:= "std::string") andalso
                                        (is_list(Expr) andalso Expr =/= []) andalso
                                        is_atom(al_car(Expr)) andalso
                                        (al_str(al_car(Expr)) =:= "if") andalso
                                        (xar_proper_list_len(al_cdr(Expr)) >= 2)) of
                                        true -> Args = al_cdr(Expr),
                                        ATh = al_car(al_cdr(Args)),
                                        AEl = case al_pairp(al_cdr(al_cdr(Args))) of
                                            true -> al_car(al_cdr(al_cdr(Args)));
                                            false -> nil
                                        end,
                                        C = xar_cpp_render_cond(al_car(Args), Env, Stbl),
                                        Th = xar_cpp_render_expr(ATh, Env, Stbl),
                                        El = case al_pairp(al_cdr(al_cdr(Args))) of
                                            true -> xar_cpp_render_expr(AEl, Env, Stbl);
                                            false -> "\"\""
                                        end,
                                        case (al_truthy(xar_str_contains_p(C, "\n")) orelse
                                            al_truthy(xar_str_contains_p(Th, "\n")) orelse
                                            al_truthy(xar_str_contains_p(El, "\n")) orelse
                                            al_truthy(xar_cpp_compound_form_p(ATh)) orelse
                                            al_truthy(xar_cpp_compound_form_p(AEl))) of
                                            true -> xar_cpp_render_expr(Expr, Env, Stbl);
                                            false -> ("(" ++ C ++ " ? al_str(" ++ Th ++ ") : al_str(" ++ El ++ "))")
                                        end;
                                        false -> case (is_list(RtyRes) andalso
                                            (al_len(RtyRes) > 0) andalso
                                            (is_list(Expr) andalso Expr =/= []) andalso
                                            is_atom(al_car(Expr)) andalso
                                            al_truthy(xar_adt_ctor_head_p(al_str(al_car(Expr)), Env, Stbl))) of
                                            true -> xar_cpp_render_adt_lit_ty(al_str(al_car(Expr)), al_cdr(Expr), Env, Stbl, RtyRes);
                                            false -> case (is_list(RtyRes) andalso
                                                (al_len(RtyRes) > 0) andalso
                                                is_atom(Expr) andalso
                                                al_null(maps:get(al_str(Expr), xar_env_rmap(Env), nil)) andalso
                                                al_truthy(xar_adt_zero_field_in_p(Expr, Env, Stbl))) of
                                                true -> xar_cpp_render_adt_lit_ty(al_str(Expr), nil, Env, Stbl, RtyRes);
                                                false -> case (is_atom(Expr) andalso
                                                    is_list(RtyRes) andalso
                                                    (al_len(RtyRes) > 0) andalso
                                                    (not (Stbl =:= nil orelse Stbl =:= []))) of
                                                    true -> V = xar_cpp_render_expr(Expr, Env, Stbl),
                                                    Lt0 = xar_cpp_binding_ty(V, Stbl),
                                                    Lt = xar_cpp_resolve_alias(Lt0, Env, Stbl),
                                                    RtyC = xar_strip_blk_cmts(RtyRes),
                                                    LtC = case is_list(Lt) of
                                                        true -> xar_strip_blk_cmts(Lt);
                                                        false -> nil
                                                    end,
                                                    case ((not al_truthy(IsOpt)) andalso
                                                        (not (RtyC =:= "AlVal")) andalso
                                                        is_list(LtC) andalso
                                                        al_truthy(string_eq_at(LtC, 0, "std::optional<"))) of
                                                        true -> case ((LtC =:= "std::optional<>") orelse (LtC =:= ("std::optional<" ++ RtyC ++ ">"))) of
                                                            true -> ("(*" ++ V ++ ")");
                                                            false -> ("al_narrow<" ++ Rty ++ ">(" ++ V ++ ")")
                                                        end;
                                                        false -> case (al_truthy(IsVec) andalso
                                                            is_list(LtC) andalso
                                                            al_truthy(string_eq_at(LtC, 0, "std::vector<")) andalso
                                                            (not (LtC =:= RtyC))) of
                                                            true -> ("al_narrow<" ++ Rty ++ ">(" ++ V ++ ")");
                                                            false -> case (al_truthy(IsOpt) andalso
                                                                is_list(LtC) andalso
                                                                ((al_truthy(string_eq_at(LtC, 0, "std::optional<")) andalso
                                                                        (not (LtC =:= "std::optional<>")) andalso
                                                                        (not (LtC =:= RtyC))) orelse
                                                                    (LtC =:= "AlVal") orelse
                                                                    (LtC =:= "auto"))) of
                                                                true -> ("al_narrow<" ++ Rty ++ ">(" ++ V ++ ")");
                                                                false -> case ((LtC =:= "auto") andalso
                                                                    (not (RtyC =:= "auto")) andalso
                                                                    (not (RtyC =:= "void")) andalso
                                                                    (not (RtyC =:= "AlVal"))) of
                                                                    true -> ("al_narrow<" ++ Rty ++ ">(" ++ V ++ ")");
                                                                    false -> V
                                                                end
                                                            end
                                                        end
                                                    end;
                                                    false -> xar_cpp_render_expr(Expr, Env, Stbl)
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

%% Render a C++20 expression in tail return position, propagating the enclosing function's concrete return type.
xar_cpp_render_ret_expr(Expr, Env, Stbl) ->
    Rty = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__cpp_cur_ret_ty", Stbl, nil)
    end,
    S = xar_cpp_render_typed_expr(Expr, Rty, Env, Stbl),
    case al_truthy(xar_cpp_ret_needs_narrow_p(Expr, Rty, S, Env, Stbl)) of
        true -> ("al_narrow<" ++ Rty ++ ">(" ++ S ++ ")");
        false -> S
    end.

%% Declared C++20 type of a bound name, preferring the `match`-visible local type and falling back to
%% the parameter type recorded for the dynamic `AlVal` bindings `match` deliberately skips.
xar_cpp_binding_ty(Nm, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse (not is_list(Nm))) of
        true -> nil;
        false ->
            Lt = maps:get(("__cpp_ltype_" ++ Nm), Stbl, nil),
            case is_list(Lt) of
                true -> Lt;
                false -> maps:get(("__cpp_vty_" ++ Nm), Stbl, nil)
            end
    end.

%% True when a rendered C++20 type name is a declared alias of a closed union, so its spelling is an
%% `AlVal` whose scalar conversions are `explicit` even though the alias name hides that.
xar_cpp_dyn_alias_p(Lt, Stbl) ->
    case is_list(Lt) of
        true ->
            case (not (Stbl =:= nil orelse Stbl =:= [])) of
                true ->
                    begin
                        Tgt = maps:get(("__type_target_" ++ string:lowercase(Lt)), Stbl, nil),
                        case (not (Tgt =:= nil orelse Tgt =:= [])) of
                            true ->
                                begin
                                    C = xar_canon_or_nil_ty(Tgt),
                                    case xar_ty_opt_p(C) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            ((is_list(C) andalso C =/= []) andalso
                                                is_atom(al_car(C)) andalso
                                                (not al_null(al_car(C))) andalso
                                                (string:lowercase(al_str(al_car(C))) =:= "or"))
                                    end
                                end;
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when a tail `return <name>;` needs an explicit `al_narrow<R>` conversion: C++20 declares the
%% `AlVal` scalar conversions `explicit` and `std::optional<T>` never converts to `T` at all, so a
%% union or nullable binding that a preceding predicate test narrowed would not compile bare.
xar_cpp_ret_needs_narrow_p(Expr, Rty, S, Env, Stbl) ->
    case is_list(Rty) of
        true ->
            case (al_len(Rty) > 0) of
                true ->
                    case (not (Rty =:= "auto")) of
                        true ->
                            case (not (Rty =:= "void")) of
                                true ->
                                    case (not al_truthy(string_eq_at(Rty, 0, "AlVal"))) of
                                        true ->
                                            case (not (Expr =:= nil orelse Expr =:= [])) of
                                                true ->
                                                    case is_atom(Expr) of
                                                        true ->
                                                            case (S =:= xar_cpp_env_lookup(al_str(Expr), Env, Stbl)) of
                                                                true ->
                                                                    begin
                                                                        Lt = xar_cpp_binding_ty(S, Stbl),
                                                                        case is_list(Lt) of
                                                                            true ->
                                                                                case (not (Lt =:= Rty)) of
                                                                                    true ->
                                                                                        case (Lt =:= "auto") of
                                                                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                            _ ->
                                                                                                case string_eq_at(Lt, 0, "AlVal") of
                                                                                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                                                    _ ->
                                                                                                        case string_eq_at(Lt, 0, "std::optional<") of
                                                                                                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                                                                            _ ->
                                                                                                                xar_cpp_dyn_alias_p(Lt, Stbl)
                                                                                                        end
                                                                                                end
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Split rendered C++20 call arguments into `k` fixed leading arguments plus one braced
%% `{...}` tail, so a call to a variadic `&rest` function matches the single
%% `const std::vector<T>&` parameter its rendered signature declares.
xar_cpp_pack_args_loop(Vals, K, Acc) ->
    case (K =< 0) of
        true -> lists:reverse(al_cons(("{" ++ string_join(Vals, ", ") ++ "}"), Acc));
        false -> xar_cpp_pack_args_loop(al_cdr(Vals), al_wrap((K - 1)), al_cons(al_car(Vals), Acc))
    end.

%% Pack a C++20 call's variadic tail, leaving the arguments untouched for fixed-arity callees and for
%% calls that supply fewer arguments than the callee's fixed parameters.
xar_cpp_pack_args(Vals, K) ->
    case ((K < 0) orelse (xar_proper_list_len(Vals) < K)) of
        true -> Vals;
        false -> xar_cpp_pack_args_loop(Vals, K, nil)
    end.

%% Render a call to a user-defined function, resolving the callee's prescanned parameter types (in
%% callee module scope) so bare ADT variant arguments and variadic `&rest` tails render against the
%% signature they target.
xar_cpp_render_user_call(Hn, Args, Env, Stbl) ->
    Fn = xar_cpp_env_lookup(Hn, Env, Stbl),
    Ptmap = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__cpp_fn_ptys", Stbl, nil)
    end,
    Entry = case (Ptmap =:= nil orelse Ptmap =:= []) of
        true -> nil;
        false ->
            Cm = xar_env_curmod(Env),
            case ((bytes_find_byte(Hn, 0, 47) < 0) andalso
                al_truthy(begin
                    Uq = xar_env_unqual(Env),
                    ((Uq =:= nil orelse Uq =:= []) orelse (not maps:is_key(string:lowercase(Hn), Uq)))
                end)) of
                true ->
                    Low = string:lowercase(Hn),
                    H1 = case (Cm =:= nil orelse Cm =:= []) of
                        true -> nil;
                        false -> maps:get((Cm ++ "/" ++ Low), Ptmap, nil)
                    end,
                    case (not (H1 =:= nil orelse H1 =:= [])) of
                        true -> H1;
                        false -> maps:get(Low, Ptmap, nil)
                    end;
                false ->
                    {values, Tmod, Mem} = xar_resolve_mod_sym(Hn, nil, Env, Stbl),
                    case (not (Tmod =:= nil orelse Tmod =:= [])) of
                        true -> maps:get((Tmod ++ "/" ++ string:lowercase(Mem)), Ptmap, nil);
                        false ->
                            Low_1 = string:lowercase(Hn),
                            H1_1 = case (Cm =:= nil orelse Cm =:= []) of
                                true -> nil;
                                false -> maps:get((Cm ++ "/" ++ Low_1), Ptmap, nil)
                            end,
                            case (not (H1_1 =:= nil orelse H1_1 =:= [])) of
                                true -> H1_1;
                                false -> maps:get(Low_1, Ptmap, nil)
                            end
                    end
            end
    end,
    Vals0 = case (Entry =:= nil orelse Entry =:= []) of
        true -> xar_cpp_render_expr_list(Args, Env, Stbl, nil);
        false ->
            TyEnv = xar_cpp_env_for_callee_mod(Env, al_at(Entry, 0), Stbl),
            xar_cpp_render_call_args(Args, al_at(Entry, 2), al_at(Entry, 1), Env, TyEnv, Stbl, nil)
    end,
    Vals = xar_cpp_pack_args(Vals0, xar_varfn_call_k(Hn, Env, Stbl, "cpp")),
    xar_fmt_delim((Fn ++ "("), ")", Vals, "  ", nil, 88).

%% Render an indexed lookup (`at`/`vec-ref`/`nth`), emitting compile-time `al_at_c<K>(c)` for non-negative integer literals (supporting `std::tuple`).
xar_cpp_render_index_call(FnDyn, CAst, IAst, Env, Stbl) ->
    Cs = xar_cpp_render_expr(CAst, Env, Stbl),
    case (is_number(IAst) andalso (IAst >= 0) andalso (IAst =< 64)) of
        true -> ("al_at_c<" ++ al_str(IAst) ++ ">(" ++ Cs ++ ")");
        false -> (FnDyn ++ "(" ++ Cs ++ ", " ++ xar_cpp_render_expr(IAst, Env, Stbl) ++ ")")
    end.

%% Dispatch symbol-headed call expressions to C++20 special forms, infix operators, runtime helpers, ADT constructors, or function calls.
xar_cpp_render_builtin_expr(Expr, Env, Stbl) ->
    Hd = al_car(Expr),
    Args = al_cdr(Expr),
    Hn = al_str(Hd),
    N = xar_proper_list_len(Args),
    case ((not al_truthy(xar_cpp_special_head_p(Hn))) andalso
        (not al_null(maps:get(Hn, xar_env_rmap(Env), nil)))) of
        true -> xar_cpp_render_user_call(Hn, Args, Env, Stbl);
        false -> case (Hn =:= "quote") of
            true -> case (is_list(Args) andalso Args =/= []) of
                true -> xar_cpp_render_quote(al_car(Args));
                false -> "nullptr"
            end;
            false -> case (Hn =:= "quasiquote") of
                true -> case (is_list(Args) andalso Args =/= []) of
                    true -> ("al_quasiquote(" ++ xar_cpp_render_qq(al_car(Args), Env, Stbl, 1) ++ ")");
                    false -> "nullptr"
                end;
                false -> case ((Hn =:= "unquote") andalso (N =:= 1)) of
                    true -> ("al_unquote(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                    false -> case ((Hn =:= "unquote-splicing") andalso (N =:= 1)) of
                        true -> ("al_unquote_splice(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                        false -> case (Hn =:= "->>") of
                            true -> xar_cpp_render_expr(xar_desugar_thread(Args, Env), Env, Stbl);
                            false -> case (Hn =:= "__xa_vec_lit") of
                                true -> xar_fmt_delim(
                                    "std::vector<AlVal>{",
                                    "}",
                                    xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                    "  ",
                                    true,
                                    88
                                );
                                false -> case al_truthy(xar_str_eq2(Hn, "and", "or")) of
                                    true -> xar_cpp_render_andor(Hn, Args, Env, Stbl);
                                    false -> case ((Hn =:= "eq") andalso (N =:= 2)) of
                                        true -> ("al_eq(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                        false -> case ((Hn =:= "equal") andalso (N =:= 2)) of
                                            true -> ("al_equal(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                            false -> case (al_truthy(xar_str_eq2(Hn, "fxnot", "bit-not")) andalso (N =:= 1)) of
                                                true -> ("(~" ++ xar_cpp_wrap_recv(xar_cpp_render_expr(al_car(Args), Env, Stbl)) ++ ")");
                                                false -> case al_truthy(xar_cpp_infix_op(Hn)) of
                                                    true -> xar_cpp_render_infix(Hn, Args, Env, Stbl);
                                                    false -> case ((Hn =:= "not") andalso (N =:= 1)) of
                                                        true -> xar_cpp_render_cond(Expr, Env, Stbl);
                                                        false -> case ((Hn =:= "null") andalso (N =:= 1)) of
                                                            true -> Arg = al_car(Args),
                                                            (case al_truthy(xar_cpp_expr_is_list_p(Arg, Env, Stbl)) of
    true -> "al_list_empty(";
    false -> "al_is_null("
end ++ xar_cpp_render_expr(Arg, Env, Stbl) ++ ")");
                                                            false -> case ((Hn =:= "if") andalso (N >= 2)) of
                                                                true -> ATh = al_car(al_cdr(Args)),
                                                                AEl = case (N >= 3) of
                                                                    true -> al_car(al_cdr(al_cdr(Args)));
                                                                    false -> nil
                                                                end,
                                                                C = xar_cpp_render_cond(al_car(Args), Env, Stbl),
                                                                Th = xar_cpp_render_expr(ATh, Env, Stbl),
                                                                El = case (N >= 3) of
                                                                    true -> xar_cpp_render_expr(AEl, Env, Stbl);
                                                                    false -> "nullptr"
                                                                end,
                                                                case (al_truthy(xar_str_contains_p(C, "\n")) orelse
                                                                    al_truthy(xar_str_contains_p(Th, "\n")) orelse
                                                                    al_truthy(xar_str_contains_p(El, "\n")) orelse
                                                                    al_truthy(xar_cpp_compound_form_p(ATh)) orelse
                                                                    al_truthy(xar_cpp_compound_form_p(AEl))) of
                                                                    true -> xar_cpp_render_iife(Expr, Env, Stbl);
                                                                    false -> case ((N >= 3) andalso al_truthy(xar_cpp_ternary_same_kind_p(ATh, AEl, Env, Stbl))) of
                                                                        true -> ("(" ++ C ++ " ? " ++ Th ++ " : " ++ El ++ ")");
                                                                        false -> Cap = xar_cpp_cap_ref(Stbl),
                                                                        ("al_if(" ++ C ++ ", " ++ Cap ++ "() { return " ++ Th ++ "; }, " ++ Cap ++ "() { return " ++ El ++ "; })")
                                                                    end
                                                                end;
                                                                false -> case (((Hn =:= "at") orelse (Hn =:= "char-code-at") orelse (Hn =:= "byte") orelse (Hn =:= "elt")) andalso
                                                                    (N =:= 2)) of
                                                                    true -> xar_cpp_render_index_call("al_at", al_car(Args), al_car(al_cdr(Args)), Env, Stbl);
                                                                    false -> case ((Hn =:= "char-code") andalso (N =:= 1)) of
                                                                        true -> ("al_at_c<0>(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                        false -> case ((Hn =:= "string-ref") andalso (N =:= 2)) of
                                                                            true -> ("al_string_ref(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_cpp_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                            false -> case ((Hn =:= "nth") andalso (N =:= 2)) of
                                                                                true -> xar_cpp_render_index_call("al_nth", al_car(Args), al_car(al_cdr(Args)), Env, Stbl);
                                                                                false -> case (((Hn =:= "vec-ref") orelse
                                                                                        (Hn =:= "pvec-ref") orelse
                                                                                        (Hn =:= "xa-pvec-ref") orelse
                                                                                        (Hn =:= "i64-vec-ref") orelse
                                                                                        (Hn =:= "f64-vec-ref") orelse
                                                                                        (Hn =:= "f32-vec-ref") orelse
                                                                                        (Hn =:= "i32-vec-ref") orelse
                                                                                        (Hn =:= "u8-vec-ref")) andalso
                                                                                    (N =:= 2)) of
                                                                                    true -> xar_cpp_render_index_call("al_vec_ref", al_car(Args), al_car(al_cdr(Args)), Env, Stbl);
                                                                                    false -> case ((Hn =:= "i64-vec-from-list") andalso (N =:= 1)) of
                                                                                        true -> ("al_i64_vec_from_list(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                        false -> case ((Hn =:= "f64-vec-from-list") andalso (N =:= 1)) of
                                                                                            true -> ("al_f64_vec_from_list(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                            false -> case ((Hn =:= "f32-vec-from-list") andalso (N =:= 1)) of
                                                                                                true -> ("al_f32_vec_from_list(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                false -> case ((Hn =:= "i32-vec-from-list") andalso (N =:= 1)) of
                                                                                                    true -> ("al_i32_vec_from_list(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                    false -> case ((Hn =:= "u8-vec-from-list") andalso (N =:= 1)) of
                                                                                                        true -> ("al_u8_vec_from_list(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                        false -> case (((Hn =:= "i64-vec-sum") orelse
                                                                                                                (Hn =:= "f64-vec-sum") orelse
                                                                                                                (Hn =:= "f32-vec-sum") orelse
                                                                                                                (Hn =:= "i32-vec-sum") orelse
                                                                                                                (Hn =:= "u8-vec-sum")) andalso
                                                                                                            (N =:= 1)) of
                                                                                                            true -> ("al_vec_sum(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                            false -> case ((Hn =:= "i32-vec-make") andalso (N =:= 2)) of
                                                                                                                true -> ("al_i32_vec_make(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                false -> case ((Hn =:= "i64-vec-make") andalso (N =:= 2)) of
                                                                                                                    true -> ("al_i64_vec_make(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                    false -> case ((Hn =:= "f64-vec-make") andalso (N =:= 2)) of
                                                                                                                        true -> ("al_f64_vec_make(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                        false -> case ((Hn =:= "f32-vec-make") andalso (N =:= 2)) of
                                                                                                                            true -> ("al_f32_vec_make(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                            false -> case ((Hn =:= "u8-vec-make") andalso (N =:= 2)) of
                                                                                                                                true -> ("al_u8_vec_make(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                false -> case ((Hn =:= "vec-make") andalso (N =:= 2)) of
                                                                                                                                    true -> ("al_vec_make(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                    false -> case (((Hn =:= "vec-set") orelse
                                                                                                                                            (Hn =:= "pvec-set") orelse
                                                                                                                                            (Hn =:= "i32-vec-set") orelse
                                                                                                                                            (Hn =:= "i64-vec-set") orelse
                                                                                                                                            (Hn =:= "f64-vec-set") orelse
                                                                                                                                            (Hn =:= "f32-vec-set") orelse
                                                                                                                                            (Hn =:= "u8-vec-set")) andalso
                                                                                                                                        (N =:= 3)) of
                                                                                                                                        true -> ("al_vec_set(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                        false -> case (((Hn =:= "vec-push") orelse (Hn =:= "pvec-push")) andalso (N =:= 2)) of
                                                                                                                                            true -> ("al_vec_push(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                            false -> case (((Hn =:= "i32-vec-dot") orelse
                                                                                                                                                    (Hn =:= "i64-vec-dot") orelse
                                                                                                                                                    (Hn =:= "f64-vec-dot") orelse
                                                                                                                                                    (Hn =:= "f32-vec-dot")) andalso
                                                                                                                                                (N =:= 2)) of
                                                                                                                                                true -> ("al_vec_dot(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                false -> case ((Hn =:= "u8-vec-find") andalso (N =:= 3)) of
                                                                                                                                                    true -> ("al_u8_vec_find(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                    false -> case (al_truthy(xar_str_eq2(Hn, "map-get", "get")) andalso (N =:= 2)) of
                                                                                                                                                        true -> ("al_get(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_cpp_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                                                                        false -> case (al_truthy(xar_str_eq2(Hn, "map-get-or", "get-or")) andalso (N =:= 3)) of
                                                                                                                                                            true -> ("al_map_get_or(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                            false -> case (al_truthy(xar_str_eq2(Hn, "vec-get-or", "pvec-get-or")) andalso (N =:= 3)) of
                                                                                                                                                                true -> ("al_vec_get_or(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                false -> case ((Hn =:= "list-head-or") andalso (N =:= 2)) of
                                                                                                                                                                    true -> ("al_list_head_or(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_cpp_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                                                                                    false -> case (al_truthy(xar_str_eq2(Hn, "map-has", "has")) andalso (N =:= 2)) of
                                                                                                                                                                        true -> ("al_has(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_cpp_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                                                                                        false -> case (al_truthy(xar_str_eq2(Hn, "map-put", "put")) andalso (N =:= 3)) of
                                                                                                                                                                            true -> ("al_put(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                            false -> case (al_truthy(xar_str_eq2(Hn, "map-del", "del")) andalso (N =:= 2)) of
                                                                                                                                                                                true -> ("al_del(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                false -> case ((Hn =:= "map-keys") andalso (N =:= 1)) of
                                                                                                                                                                                    true -> ("al_map_keys(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                    false -> case ((Hn =:= "map-vals") andalso (N =:= 1)) of
                                                                                                                                                                                        true -> ("al_map_vals(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                        false -> case (((Hn =:= "slice") orelse (Hn =:= "substring") orelse (Hn =:= "sub") orelse (Hn =:= "vec-slice")) andalso
                                                                                                                                                                                            (N =:= 3)) of
                                                                                                                                                                                            true -> ("al_sub(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                            false -> case (((Hn =:= "string-length") orelse
                                                                                                                                                                                                    (Hn =:= "vec-len") orelse
                                                                                                                                                                                                    (Hn =:= "pvec-len") orelse
                                                                                                                                                                                                    (Hn =:= "xa-pvec-len") orelse
                                                                                                                                                                                                    (Hn =:= "map-len") orelse
                                                                                                                                                                                                    (Hn =:= "length") orelse
                                                                                                                                                                                                    (Hn =:= "slice-len") orelse
                                                                                                                                                                                                    (Hn =:= "bytes-len") orelse
                                                                                                                                                                                                    (Hn =:= "i64-vec-len") orelse
                                                                                                                                                                                                    (Hn =:= "f64-vec-len") orelse
                                                                                                                                                                                                    (Hn =:= "f32-vec-len") orelse
                                                                                                                                                                                                    (Hn =:= "i32-vec-len") orelse
                                                                                                                                                                                                    (Hn =:= "u8-vec-len") orelse
                                                                                                                                                                                                    (Hn =:= "len")) andalso
                                                                                                                                                                                                (N =:= 1)) of
                                                                                                                                                                                                true -> ("al_len(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                false -> case al_truthy(xar_str_eq2(Hn, "string-append", "cat")) of
                                                                                                                                                                                                    true -> Vals = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                    case (Vals =:= nil orelse Vals =:= []) of
                                                                                                                                                                                                        true -> "std::string{}";
                                                                                                                                                                                                        false -> case al_null(al_cdr(Vals)) of
                                                                                                                                                                                                            true -> al_car(Vals);
                                                                                                                                                                                                            false -> ("al_cat(" ++ string_join(Vals, ", ") ++ ")")
                                                                                                                                                                                                        end
                                                                                                                                                                                                    end;
                                                                                                                                                                                                    false -> case (((Hn =:= "str") orelse
                                                                                                                                                                                                            (Hn =:= "number-to-string") orelse
                                                                                                                                                                                                            (Hn =:= "symbol-to-string") orelse
                                                                                                                                                                                                            (Hn =:= "f64->str") orelse
                                                                                                                                                                                                            (Hn =:= "f64-to-str")) andalso
                                                                                                                                                                                                        (N =:= 1)) of
                                                                                                                                                                                                        true -> ("al_str(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                        false -> case (al_truthy(xar_str_eq2(Hn, "string-to-symbol", "sym")) andalso (N =:= 1)) of
                                                                                                                                                                                                            true -> ("al_sym(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                            false -> case (((Hn =:= "int") orelse
                                                                                                                                                                                                                    (Hn =:= "string-to-number") orelse
                                                                                                                                                                                                                    (Hn =:= "f64->int") orelse
                                                                                                                                                                                                                    (Hn =:= "f64-to-int")) andalso
                                                                                                                                                                                                                (N =:= 1)) of
                                                                                                                                                                                                                true -> ("al_int(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                false -> case (((Hn =:= "f64") orelse (Hn =:= "int->f64") orelse (Hn =:= "int-to-f64")) andalso (N =:= 1)) of
                                                                                                                                                                                                                    true -> ("al_f64(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                    false -> case ((Hn =:= "pairp") andalso (N =:= 1)) of
                                                                                                                                                                                                                        true -> ("al_is_pair(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                        false -> case (((Hn =:= "vecp") orelse
                                                                                                                                                                                                                                (Hn =:= "pvecp") orelse
                                                                                                                                                                                                                                (Hn =:= "i64-vecp") orelse
                                                                                                                                                                                                                                (Hn =:= "f64-vecp") orelse
                                                                                                                                                                                                                                (Hn =:= "f32-vecp") orelse
                                                                                                                                                                                                                                (Hn =:= "i32-vecp") orelse
                                                                                                                                                                                                                                (Hn =:= "u8-vecp")) andalso
                                                                                                                                                                                                                            (N =:= 1)) of
                                                                                                                                                                                                                            true -> ("al_is_vec(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                            false -> case ((Hn =:= "symbolp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                true -> ("al_is_sym(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                false -> case ((Hn =:= "stringp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                    true -> ("al_is_str(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                    false -> case ((Hn =:= "numberp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                        true -> ("al_is_int(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                        false -> case ((Hn =:= "f64p") andalso (N =:= 1)) of
                                                                                                                                                                                                                                            true -> ("al_is_f64(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                            false -> case ((Hn =:= "mapp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                true -> ("al_is_map(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                false -> case ((Hn =:= "listp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                    true -> ("al_is_list(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                    false -> case ((Hn =:= "futurep") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                        true -> ("al_is_future(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                        false -> case ((Hn =:= "pidp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                            true -> ("al_is_pid(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                            false -> case ((Hn =:= "fnp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                true -> ("al_is_fn(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                false -> case ((Hn =:= "reverse") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                    true -> ("al_reverse(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "append") andalso (N >= 2)) of
                                                                                                                                                                                                                                                                        true -> Vals_1 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                        xar_render_helper_fold("al_append", al_cdr(Vals_1), al_car(Vals_1));
                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "sha256") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                            true -> ("al_sha256(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "hmac-sha256") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                true -> ("al_hmac_sha256(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "member") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                    true -> ("al_member(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "assoc") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                        true -> ("al_assoc(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "format-sexp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                            true -> ("al_format_sexp(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "string-join") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                true -> ("al_string_join(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_cpp_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "string-downcase") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                    true -> ("al_string_downcase(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "string-find") andalso (N =:= 3)) of
                                                                                                                                                                                                                                                                                                        true -> ("al_string_find(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "string-eq-at") andalso (N =:= 3)) of
                                                                                                                                                                                                                                                                                                            true -> ("al_string_eq_at(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "bytes-concat") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                true -> ("al_bytes_concat(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "bytes-byte") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                    true -> ("al_bytes_byte(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "bytes-find-byte") andalso (N =:= 3)) of
                                                                                                                                                                                                                                                                                                                        true -> ("al_bytes_find_byte(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "bytes-skip-ws") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                            true -> ("al_bytes_skip_ws(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "bytes-scan-atom") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                true -> ("al_bytes_scan_atom(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "bytes-u32-at") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                    true -> ("al_bytes_u32_at(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "bytes-u32") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                        true -> ("al_bytes_u32(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "bytes-u64") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                            true -> ("al_bytes_u64(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "bytes-u16") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                true -> ("al_bytes_u16(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "bytes-i64") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                    true -> ("al_bytes_i64(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "bytes-write-file") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                        true -> ("al_bytes_write_file(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "bytes-read-file") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                            true -> ("al_bytes_read_file(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "xa-try") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                true -> ("al_try(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "parse-lisp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_parse_lisp(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                    false -> case (((Hn =:= "try-parse-lisp") orelse (Hn =:= "xa-std-parse-lisp-try")) andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_try_parse_lisp(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                        false -> case (((Hn =:= "read-file") orelse (Hn =:= "mmap-file")) andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_read_file(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "xa-jit-call") andalso (N >= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                true -> ("al_jit_call(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "write-file") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_write_file(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "write-stdout") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_write_stdout(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "write-stderr") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_write_stderr(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "print-err") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                true -> ("al_print_err(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "sys-exec") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_sys_exec(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "sys-time-ns") andalso (N =:= 0)) of
                                                                                                                                                                                                                                                                                                                                                                                                        true -> "al_sys_time_ns()";
                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "sys-stat") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_sys_stat(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "sys-argv") andalso (N =:= 0)) of
                                                                                                                                                                                                                                                                                                                                                                                                                true -> "al_sys_argv()";
                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "sys-env") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_sys_env(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "sys-mkdir") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_sys_mkdir(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "sys-unlink") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_sys_unlink(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "sys-rmdir") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                true -> ("al_sys_rmdir(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "sys-exit") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_sys_exit(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "sys-getpid") andalso (N =:= 0)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> "al_sys_getpid()";
                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "sys-sleep-ms") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_sys_sleep_ms(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "self") andalso (N =:= 0)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> "al_self()";
                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "make-pid") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_make_pid(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "spawn") andalso (N >= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_spawn(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "send") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_send(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "recv") andalso (N =:= 0)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> "al_recv()";
                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "monitor") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_monitor(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "node-listen") andalso (N >= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_node_listen(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "node-connect") andalso (N >= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_node_connect(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "node-send") andalso (N >= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> ("al_node_send(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case (((Hn =:= "pmap") orelse (Hn =:= "pmap-vec")) andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_pmap(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "pfold") andalso (N =:= 3)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_pfold(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "abs") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_abs(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "min") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> ("al_min(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "max") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_max(" ++ string_join(xar_cpp_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "sqrt") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_sqrt(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "floor") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_floor(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "ceil") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> ("al_ceil(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "round") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_round(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "print") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_print(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "cons") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_cons(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_cpp_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "car") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> ("al_head(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "cdr") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_tail(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "cadr") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_head(al_tail(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ "))");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "cddr") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_tail(al_tail(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ "))");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "caar") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> ("al_head(al_head(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ "))");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "cdar") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> ("al_tail(al_head(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ "))");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "caddr") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_head(al_tail(al_tail(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")))");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "list") andalso (N =:= 0)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> "nullptr";
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case (Hn =:= "list") of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> xar_fmt_delim("al_list(", ")", xar_cpp_render_expr_list(Args, Env, Stbl, nil), "  ", nil, 88);
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "vec") orelse (Hn =:= "pvec")) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> xar_fmt_delim(
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        "std::vector<AlVal>{",
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        "}",
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        "  ",
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        88
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    );
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "make-map") andalso (N =:= 0)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> "AlMap{}";
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case (Hn =:= "map") of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> xar_cpp_render_map_expr(Args, Env, Stbl);
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "funcall") andalso (N >= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> F = xar_cpp_wrap_recv(xar_cpp_render_expr(al_car(Args), Env, Stbl)),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                Vals0 = xar_cpp_render_expr_list(al_cdr(Args), Env, Stbl, nil),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                RestVals = xar_cpp_pack_args(Vals0, xar_lamvar_call_k(al_car(Args), Stbl)),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (F ++ "(" ++ string_join(RestVals, ", ") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "apply") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> case (is_atom(al_car(Args)) andalso
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (al_str(al_car(Args)) =:= "vec") andalso
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        al_null(maps:get("vec", xar_env_rmap(Env), nil))) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> ("al_vec_from_list(" ++ xar_cpp_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> ("al_apply(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_cpp_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "future") andalso (N >= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> Cap_1 = xar_cpp_cap_val(Stbl),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        StblIn = al_put(xar_cpp_stbl_in_fn(Stbl), "__cpp_cur_ret_ty", nil),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        Bstr = xar_cpp_render_stmts(Args, "ret", 1, Env, StblIn, nil, nil),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        ("al_future(" ++ Cap_1 ++ "() -> AlVal {\n" ++ Bstr ++ "})");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "force") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_force(" ++ xar_cpp_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case (Hn =:= "values") of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> Vals_2 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                case (Vals_2 =:= nil orelse Vals_2 =:= []) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> "nullptr";
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case al_null(al_cdr(Vals_2)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> al_car(Vals_2);
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> ("al_values(" ++ string_join(Vals_2, ", ") ++ ")")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case (Hn =:= "lambda") of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> xar_cpp_render_lambda_expr(al_car(Args), al_cdr(Args), Env, Stbl);
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> xar_cpp_render_lambda_expr(nil, nil, Env, Stbl)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case (Hn =:= "catch-return") of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> Cap_2 = xar_cpp_cap_ref(Stbl),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        StblIn_1 = al_put(xar_cpp_stbl_in_fn(Stbl), "__cpp_cur_ret_ty", nil),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        Bstr_1 = xar_cpp_render_stmts(
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            case (Args =:= nil orelse Args =:= []) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> [nil];
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> Args
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            "ret",
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            1,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            Env,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            StblIn_1,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            nil,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            nil
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        ),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        ("al_catch_return(" ++ Cap_2 ++ "() -> AlVal {\n" ++ Bstr_1 ++ "})");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case (Hn =:= "return-val") of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> ("al_return_val(" ++ case (Args =:= nil orelse Args =:= []) of
    true -> "nullptr";
    false -> xar_cpp_render_expr(al_car(Args), Env, Stbl)
end ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case (Hn =:= "error") of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                true -> Vals_3 = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                ("al_error(" ++ al_list_head_or(Vals_3, "\"error\"") ++ ")");
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "let") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "par-let") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "let*") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "mv-let") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "bind") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "progn") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "with-arena") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "cond") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "case") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "match") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "recv-match") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "setq") orelse
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "while")) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> xar_cpp_render_iife(Expr, Env, Stbl);
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case al_truthy(xar_adt_ctor_head_p(Hn, Env, Stbl)) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> xar_cpp_render_adt_lit(Hn, Args, Env, Stbl);
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> AccHit = case (N =:= 1) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> xar_cpp_try_struct_acc(Hn, al_car(Args), Env, Stbl);
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false -> nil
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        case (not (AccHit =:= nil orelse AccHit =:= [])) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            true -> AccHit;
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                PredHit = case (N =:= 1) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> xar_cpp_try_type_pred(Hn, al_car(Args), Env, Stbl);
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                case (not (PredHit =:= nil orelse PredHit =:= [])) of
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> PredHit;
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> xar_cpp_render_user_call(Hn, Args, Env, Stbl)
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

%% Render any Alien expression in value position to a C++20 expression string.
xar_cpp_render_expr(Expr, Env, Stbl) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> "nullptr";
        false -> case ((Expr =:= true) andalso al_null(maps:get("t", xar_env_rmap(Env), nil))) of
            true -> "true";
            false -> case is_number(Expr) of
                true -> xar_cpp_int_lit(Expr);
                false -> case is_float(Expr) of
                    true -> xar_cpp_f64_lit(Expr);
                    false -> case is_list(Expr) of
                        true -> xar_cpp_escape_str(Expr);
                        false -> case is_atom(Expr) of
                            true -> Raw = al_str(Expr),
                            case (al_truthy(xar_cpp_keyword_sym_p(Raw)) andalso al_null(maps:get(Raw, xar_env_rmap(Env), nil))) of
                                true -> ("al_sym(" ++ xar_cpp_escape_str(Raw) ++ ")");
                                false -> case (al_null(maps:get(Raw, xar_env_rmap(Env), nil)) andalso
                                    al_truthy(xar_adt_zero_field_in_p(Expr, Env, Stbl))) of
                                    true -> xar_cpp_render_adt_lit(Raw, nil, Env, Stbl);
                                    false -> xar_cpp_env_lookup(Raw, Env, Stbl)
                                end
                            end;
                            false -> case (is_tuple(Expr) andalso element(1, Expr) =:= al_vec) of
                                true -> xar_fmt_delim(
                                    "std::vector<AlVal>{",
                                    "}",
                                    xar_cpp_render_expr_list(xar_vec_to_list(Expr), Env, Stbl, nil),
                                    "  ",
                                    true,
                                    88
                                );
                                false -> case (is_list(Expr) andalso Expr =/= []) of
                                    true -> Hd = al_car(Expr),
                                    case is_atom(Hd) of
                                        true -> xar_cpp_render_builtin_expr(Expr, Env, Stbl);
                                        false ->
                                            F = xar_cpp_wrap_recv(xar_cpp_render_expr(Hd, Env, Stbl)),
                                            Vals = xar_cpp_render_expr_list(al_cdr(Expr), Env, Stbl, nil),
                                            (F ++ "(" ++ string_join(Vals, ", ") ++ ")")
                                    end;
                                    false -> xar_cpp_escape_str(format_sexp(Expr))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Compile an `(or p1 p2 ...)` match pattern into a parenthesized C++20 `||` disjunction of sub-pattern predicates.
xar_cpp_pat_or(Pats, Scrut, Env, Stbl, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "false";
                false -> ("(" ++ string_join(lists:reverse(Acc), " || ") ++ ")")
            end;
        false ->
            xar_cpp_pat_or(
                al_cdr(Pats),
                Scrut,
                Env,
                Stbl,
                al_cons(xar_cpp_pat_cond(al_car(Pats), Scrut, Env, Stbl), Acc)
            )
    end.

%% Compile a fixed-length `(list ...)` match pattern into nested C++20 `al_is_pair`/`al_head`/`al_tail` checks.
xar_cpp_pat_list(Pats, Scrut, Env, Stbl) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> ("al_is_null(" ++ Scrut ++ ")");
        false ->
            C0 = xar_cpp_pat_cond(al_car(Pats), ("al_head(" ++ Scrut ++ ")"), Env, Stbl),
            C1 = xar_cpp_pat_list(al_cdr(Pats), ("al_tail(" ++ Scrut ++ ")"), Env, Stbl),
            Parts = case (C0 =:= "true") of
                true -> [("al_is_pair(" ++ Scrut ++ ")"), C1];
                false -> [("al_is_pair(" ++ Scrut ++ ")"), C0, C1]
            end,
            xar_fmt_bin_chain(Parts, "&&", "  ", 92)
    end.

%% Compile a `(vec ...)` match pattern into a C++20 `al_is_vec` + length check conjoined with element predicates.
xar_cpp_pat_vec(Pats, Idx, N, Scrut, Env, Stbl, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true ->
            Hdr = ("al_is_vec(" ++ Scrut ++ ") && (al_len(" ++ Scrut ++ ") == " ++ xar_cpp_int_lit(N) ++ ")"),
            ("(" ++ string_join(al_cons(Hdr, lists:reverse(Acc)), " && ") ++ ")");
        false ->
            xar_cpp_pat_vec(
                al_cdr(Pats),
                al_wrap((Idx + 1)),
                N,
                Scrut,
                Env,
                Stbl,
                al_cons(xar_cpp_pat_cond(al_car(Pats), ("al_at_c<" ++ al_str(Idx) ++ ">(" ++ Scrut ++ ")"), Env, Stbl), Acc)
            )
    end.

%% Check whether a C++20 scrutinee variable has a known static struct type matching `sname`.
xar_cpp_scrut_is_struct_p(Scrut, Sname, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false ->
            Lt = maps:get(("__cpp_ltype_" ++ Scrut), Stbl, nil),
            case is_list(Lt) of
                true ->
                    case (Lt =:= Sname) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (al_len(Lt) > al_len(Sname)) of
                                true ->
                                    string_eq_at(Lt, 0, (Sname ++ "<"));
                                false -> nil
                            end
                    end;
                false -> nil
            end
    end.

%% Check whether a C++20 scrutinee variable has a known static `std::variant` ADT type owning variant `hn`.
xar_cpp_scrut_is_variant_p(Scrut, Hn, Env, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false ->
            {values, Ak, _Bk, _M, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
            AdtTname = case (Ak =:= nil orelse Ak =:= []) of
                true -> nil;
                false -> maps:get(("__cpp_vowner_" ++ Ak), Stbl, nil)
            end,
            Lt = maps:get(("__cpp_ltype_" ++ Scrut), Stbl, nil),
            case is_list(AdtTname) of
                true ->
                    case is_list(Lt) of
                        true ->
                            case (not maps:is_key(("__cpp_single_" ++ Ak), Stbl)) of
                                true ->
                                    xar_cpp_type_matches_p(Lt, AdtTname);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Check whether an ADT variant belongs to a single-variant same-name ADT emitted as a concrete C++20 struct.
xar_cpp_single_adt_p(Hn, Env, Stbl) ->
    {values, Ak, _Bk, _M, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
    ((not (Ak =:= nil orelse Ak =:= [])) andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        maps:is_key(("__cpp_single_" ++ Ak), Stbl)).

%% Resolve the C++20 struct/variant type name for a `match` pattern, propagating generic `<T>` arguments from scrutinee (or leaving bare template name for `al_get_if<V>`).
xar_cpp_pat_struct_name(Hn, Scrut, Env, Stbl, Kw) ->
    Vname0 = xar_cpp_adt_vname(Hn, Env, Stbl, Kw),
    {values, Ak, _Bk, _M, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
    AdtTname = case ((not (Ak =:= nil orelse Ak =:= [])) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__cpp_vgeneric_" ++ Ak), Stbl, nil);
        false -> nil
    end,
    Lt = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get(("__cpp_ltype_" ++ Scrut), Stbl, nil)
    end,
    Targs = case ((not (AdtTname =:= nil orelse AdtTname =:= [])) andalso is_list(Lt)) of
        true -> xar_cpp_extract_targs_any(Lt, AdtTname);
        false -> ""
    end,
    (Vname0 ++ Targs).

%% Format a C++20 field access over a pointer `v->field` or value `v.field`.
xar_cpp_field_access(Base, IsPtr, RawField, Kw) ->
    (Base ++ case al_truthy(IsPtr) of
    true -> "->";
    false -> "."
end ++ xar_cpp_sanitize_ident(RawField, Kw)).

%% Test whether field `raw-field` on struct/variant `hn` was boxed in `AlBox<T>` during prescan.
xar_cpp_pat_field_boxed_p(Hn, RawField, Env, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse (Hn =:= nil orelse Hn =:= [])) of
        true -> nil;
        false ->
            Bx = maps:get("__cpp_acc_boxed", Stbl, nil),
            case (Bx =:= nil orelse Bx =:= []) of
                true -> nil;
                false ->
                    Flow = string:lowercase(RawField),
                    Cm = xar_env_curmod(Env),
                    {values, Tmod, Mem} = xar_resolve_mod_sym(Hn, true, Env, Stbl),
                    Base = case (not (Tmod =:= nil orelse Tmod =:= [])) of
                        true -> (Tmod ++ "/" ++ string:lowercase(Mem) ++ "-" ++ Flow);
                        false -> (string:lowercase(Hn) ++ "-" ++ Flow)
                    end,
                    CmKey = case ((not (Tmod =:= nil orelse Tmod =:= [])) orelse (Cm =:= nil orelse Cm =:= [])) of
                        true -> nil;
                        false -> (Cm ++ "/" ++ Base)
                    end,
                    (maps:is_key(Base, Bx) orelse
                        ((not (CmKey =:= nil orelse CmKey =:= [])) andalso maps:is_key(CmKey, Bx)))
            end
    end.

%% Compile struct/ADT pattern sub-patterns into C++20 field predicates over a bound pointer or direct struct.
xar_cpp_pat_struct_fields_direct(Fields, Args, Base, IsPtr, Env, Stbl, Acc) ->
    case ((Fields =:= nil orelse Fields =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            Facc = xar_cpp_field_access(Base, IsPtr, al_str(al_car(Fields)), xar_cpp_stbl_kw(Stbl)),
            Sub = xar_cpp_pat_cond(al_car(Args), Facc, Env, Stbl),
            xar_cpp_pat_struct_fields_direct(
                al_cdr(Fields),
                al_cdr(Args),
                Base,
                IsPtr,
                Env,
                Stbl,
                case (Sub =:= "true") of
                    true -> Acc;
                    false -> al_cons(Sub, Acc)
                end
            )
    end.

%% Compile a nested struct/ADT variant pattern into a C++20 `al_get_if<T>` predicate conjoined with field predicates.
xar_cpp_pat_struct(Hn, Fields, Args, Scrut, Env, Stbl) ->
    Kw = xar_cpp_stbl_kw(Stbl),
    Sname = xar_cpp_pat_struct_name(Hn, Scrut, Env, Stbl, Kw),
    IsSingle = xar_cpp_single_adt_p(Hn, Env, Stbl),
    Direct = case al_truthy(IsSingle) of
        true ->
            xar_cpp_scrut_is_struct_p(Scrut, Sname, Stbl);
        false -> nil
    end,
    UseStd = xar_cpp_scrut_is_variant_p(Scrut, Hn, Env, Stbl),
    GetExpr = case al_truthy(UseStd) of
        true -> ("std::get_if<" ++ Sname ++ ">(&" ++ Scrut ++ ")");
        false -> ("al_get_if<" ++ Sname ++ ">(" ++ Scrut ++ ")")
    end,
    Hdr = case al_truthy(Direct) of
        true -> "true";
        false -> ("(" ++ GetExpr ++ " != nullptr)")
    end,
    Base = case al_truthy(Direct) of
        true -> Scrut;
        false -> ("(*" ++ GetExpr ++ ")")
    end,
    Subs = xar_cpp_pat_struct_fields_direct(Fields, Args, Base, nil, Env, Stbl, nil),
    case (Subs =:= nil orelse Subs =:= []) of
        true -> Hdr;
        false -> case al_truthy(Direct) of
            true -> case al_null(al_cdr(Subs)) of
                true -> al_car(Subs);
                false -> ("(" ++ string_join(Subs, " && ") ++ ")")
            end;
            false -> ("(" ++ string_join(al_cons(Hdr, Subs), " && ") ++ ")")
        end
    end.

%% Compile a quoted literal pattern into a C++20 equality test.
xar_cpp_pat_quote_eq(Q, Scrut) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> ("al_is_null(" ++ Scrut ++ ")");
        false -> case (Q =:= true) of
            true -> ("al_eq(" ++ Scrut ++ ", true)");
            false -> case (is_number(Q) orelse al_truthy(xar_finite_f64_p(Q)) orelse is_list(Q) orelse is_atom(Q)) of
                true -> ("al_eq(" ++ Scrut ++ ", " ++ xar_cpp_render_quote(Q) ++ ")");
                false -> ("al_equal(" ++ Scrut ++ ", " ++ xar_cpp_render_quote(Q) ++ ")")
            end
        end
    end.

%% Compile a single Alien `match` pattern into a C++20 boolean predicate expression over `scrut`, using `al_eq` for literal arms.
xar_cpp_pat_cond(Pat, Scrut, Env, Stbl) ->
    NullFn = case ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
        al_truthy(maps:get(("__cpp_is_list_" ++ Scrut), Stbl, nil))) of
        true -> "al_list_empty(";
        false -> "al_is_null("
    end,
    case (Pat =:= nil orelse Pat =:= []) of
        true -> (NullFn ++ Scrut ++ ")");
        false -> case (Pat =:= true) of
            true -> ("al_eq(" ++ Scrut ++ ", true)");
            false -> case is_number(Pat) of
                true -> ("al_eq(" ++ Scrut ++ ", " ++ xar_cpp_int_lit(Pat) ++ ")");
                false -> case is_float(Pat) of
                    true -> case al_truthy(xar_finite_f64_p(Pat)) of
                        true -> ("al_eq(" ++ Scrut ++ ", " ++ xar_cpp_f64_lit(Pat) ++ ")");
                        false -> ("al_equal(" ++ Scrut ++ ", " ++ xar_cpp_f64_lit(Pat) ++ ")")
                    end;
                    false -> case is_list(Pat) of
                        true -> ("al_equal(" ++ Scrut ++ ", " ++ xar_cpp_escape_str(Pat) ++ ")");
                        false -> case is_atom(Pat) of
                            true -> Nm = al_str(Pat),
                            case (Nm =:= "nil") of
                                true -> (NullFn ++ Scrut ++ ")");
                                false -> case (Nm =:= "t") of
                                    true -> ("al_eq(" ++ Scrut ++ ", true)");
                                    false -> case al_truthy(xar_cpp_keyword_sym_p(Nm)) of
                                        true -> ("al_eq(" ++ Scrut ++ ", al_sym(" ++ xar_cpp_escape_str(Nm) ++ "))");
                                        false -> case al_truthy(xar_adt_zero_field_in_p(Pat, Env, Stbl)) of
                                            true -> xar_cpp_pat_struct(Nm, nil, nil, Scrut, Env, Stbl);
                                            false -> "true"
                                        end
                                    end
                                end
                            end;
                            false -> case (not (is_list(Pat) andalso Pat =/= [])) of
                                true -> "true";
                                false -> case (is_atom(al_car(Pat)) andalso (al_car(Pat) =:= quote)) of
                                    true -> case al_null(al_car(al_cdr(Pat))) of
                                        true -> (NullFn ++ Scrut ++ ")");
                                        false -> xar_cpp_pat_quote_eq(al_car(al_cdr(Pat)), Scrut)
                                    end;
                                    false -> case (is_atom(al_car(Pat)) andalso (al_car(Pat) =:= '__xa_vec_lit')) of
                                        true -> ("al_equal(" ++ Scrut ++ ", " ++ xar_cpp_render_quote(Pat) ++ ")");
                                        false -> case is_atom(al_car(Pat)) of
                                            true -> Hn = al_str(al_car(Pat)),
                                            Args = al_cdr(Pat),
                                            case (Hn =:= "or") of
                                                true -> xar_cpp_pat_or(Args, Scrut, Env, Stbl, nil);
                                                false -> case (Hn =:= "cons") of
                                                    true -> case (xar_proper_list_len(Args) =:= 2) of
                                                        true -> ("(al_is_pair(" ++ Scrut ++ ") && " ++ xar_cpp_pat_cond(al_car(Args), ("al_head(" ++ Scrut ++ ")"), Env, Stbl) ++ " && " ++ xar_cpp_pat_cond(al_car(al_cdr(Args)), ("al_tail(" ++ Scrut ++ ")"), Env, Stbl) ++ ")");
                                                        false -> "false"
                                                    end;
                                                    false -> case (Hn =:= "list") of
                                                        true -> xar_cpp_pat_list(Args, Scrut, Env, Stbl);
                                                        false -> case (Hn =:= "vec") of
                                                            true -> xar_cpp_pat_vec(Args, 0, xar_proper_list_len(Args), Scrut, Env, Stbl, nil);
                                                            false -> case al_truthy(xar_stbl_has_in_p(Hn, Env, Stbl)) of
                                                                true -> xar_cpp_pat_struct(Hn, xar_stbl_get_fields_in(Hn, Env, Stbl), Args, Scrut, Env, Stbl);
                                                                false -> "false"
                                                            end
                                                        end
                                                    end
                                                end
                                            end;
                                            false -> "false"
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

%% Collect pattern variable bindings from a `(list ...)` pattern by walking nested `al_head`/`al_tail` accessors.
xar_cpp_pat_collect_list_binds(Pats, Access, Env, Stbl, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> Acc;
        false ->
            xar_cpp_pat_collect_list_binds(
                al_cdr(Pats),
                ("al_tail(" ++ Access ++ ")"),
                Env,
                Stbl,
                xar_cpp_pat_collect_binds(al_car(Pats), ("al_head(" ++ Access ++ ")"), Env, Stbl, Acc)
            )
    end.

%% Collect pattern variable bindings from a `(vec ...)` pattern using indexed `al_at_c<idx>(scrut)` accessors.
xar_cpp_pat_collect_vec_binds(Pats, Idx, Access, Env, Stbl, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> Acc;
        false ->
            xar_cpp_pat_collect_vec_binds(
                al_cdr(Pats),
                al_wrap((Idx + 1)),
                Access,
                Env,
                Stbl,
                xar_cpp_pat_collect_binds(
                    al_car(Pats),
                    ("al_at_c<" ++ al_str(Idx) ++ ">(" ++ Access ++ ")"),
                    Env,
                    Stbl,
                    Acc
                )
            )
    end.

%% Collect pattern variable bindings from struct/ADT fields over a bound pointer (`v->f`) or value (`v.f`), marking boxed fields.
xar_cpp_pat_collect_struct_binds_direct(Hn, Fields, Args, Base, IsPtr, Env, Stbl, Acc) ->
    case ((Fields =:= nil orelse Fields =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> Acc;
        false ->
            Fraw = al_str(al_car(Fields)),
            Facc = xar_cpp_field_access(Base, IsPtr, Fraw, xar_cpp_stbl_kw(Stbl)),
            P = al_car(Args),
            Acc2 = case (is_atom(P) andalso
                (not (al_str(P) =:= "_")) andalso
                (not (al_str(P) =:= "nil")) andalso
                (not (al_str(P) =:= "t")) andalso
                (not al_truthy(xar_cpp_keyword_sym_p(al_str(P)))) andalso
                (not al_truthy(xar_adt_zero_field_in_p(P, Env, Stbl)))) of
                true -> al_cons(al_vec([P, Facc, xar_cpp_pat_field_boxed_p(Hn, Fraw, Env, Stbl)]), Acc);
                false -> xar_cpp_pat_collect_binds(P, Facc, Env, Stbl, Acc)
            end,
            xar_cpp_pat_collect_struct_binds_direct(
                Hn,
                al_cdr(Fields),
                al_cdr(Args),
                Base,
                IsPtr,
                Env,
                Stbl,
                Acc2
            )
    end.

%% Walk a `match` pattern and accumulate `#(var access-expr is-boxed)` triples for every non-wildcard pattern variable.
xar_cpp_pat_collect_binds(Pat, Access, Env, Stbl, Acc) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse
        (Pat =:= true) orelse
        is_number(Pat) orelse
        is_float(Pat) orelse
        is_list(Pat)) of
        true -> Acc;
        false -> case is_atom(Pat) of
            true -> Nm = al_str(Pat),
            case ((Nm =:= "_") orelse
                (Nm =:= "nil") orelse
                (Nm =:= "t") orelse
                al_truthy(xar_cpp_keyword_sym_p(Nm)) orelse
                al_truthy(xar_adt_zero_field_in_p(Pat, Env, Stbl))) of
                true -> Acc;
                false -> al_cons(al_vec([Pat, Access, nil]), Acc)
            end;
            false -> case (not (is_list(Pat) andalso Pat =/= [])) of
                true -> Acc;
                false -> case (is_atom(al_car(Pat)) andalso
                    ((al_car(Pat) =:= quote) orelse (al_car(Pat) =:= '__xa_vec_lit') orelse (al_car(Pat) =:= 'or'))) of
                    true -> Acc;
                    false -> case is_atom(al_car(Pat)) of
                        true -> Hn = al_str(al_car(Pat)),
                        Args = al_cdr(Pat),
                        case ((Hn =:= "cons") andalso (xar_proper_list_len(Args) =:= 2)) of
                            true -> xar_cpp_pat_collect_binds(
                                al_car(al_cdr(Args)),
                                ("al_tail(" ++ Access ++ ")"),
                                Env,
                                Stbl,
                                xar_cpp_pat_collect_binds(al_car(Args), ("al_head(" ++ Access ++ ")"), Env, Stbl, Acc)
                            );
                            false -> case (Hn =:= "list") of
                                true -> xar_cpp_pat_collect_list_binds(Args, Access, Env, Stbl, Acc);
                                false -> case (Hn =:= "vec") of
                                    true -> xar_cpp_pat_collect_vec_binds(Args, 0, Access, Env, Stbl, Acc);
                                    false -> case al_truthy(xar_stbl_has_in_p(Hn, Env, Stbl)) of
                                        true -> Sname = xar_cpp_pat_struct_name(Hn, Access, Env, Stbl, xar_cpp_stbl_kw(Stbl)),
                                        IsSingle = xar_cpp_single_adt_p(Hn, Env, Stbl),
                                        Direct = case al_truthy(IsSingle) of
                                            true ->
                                                xar_cpp_scrut_is_struct_p(Access, Sname, Stbl);
                                            false -> nil
                                        end,
                                        UseStd = xar_cpp_scrut_is_variant_p(Access, Hn, Env, Stbl),
                                        Base = case al_truthy(Direct) of
                                            true -> Access;
                                            false -> case al_truthy(UseStd) of
                                                true -> ("(*std::get_if<" ++ Sname ++ ">(&" ++ Access ++ "))");
                                                false -> ("(*al_get_if<" ++ Sname ++ ">(" ++ Access ++ "))")
                                            end
                                        end,
                                        xar_cpp_pat_collect_struct_binds_direct(
                                            Hn,
                                            xar_stbl_get_fields_in(Hn, Env, Stbl),
                                            Args,
                                            Base,
                                            nil,
                                            Env,
                                            Stbl,
                                            Acc
                                        );
                                        false -> Acc
                                    end
                                end
                            end
                        end;
                        false -> Acc
                    end
                end
            end
        end
    end.

%% Test whether raw symbol name starts with `_` (intentional unused binder convention) so C++20 emits `[[maybe_unused]]`.
xar_cpp_under_prefixed_p(Sym) ->
    case is_atom(Sym) of
        true ->
            begin
                S = al_str(Sym),
                ((al_len(S) > 1) andalso (al_at(S, 0) =:= 95))
            end;
        false -> nil
    end.

%% Emit pattern variable bindings for a C++20 `match` arm, unwrapping `AlBox<std::variant<...>>` via `al_unbox` and respecting `setq` mutability and `[[maybe_unused]]`.
xar_cpp_emit_pat_binds(Bnds, Lvl, Env, Stbl, BodyRefs, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, Env, Stbl, bytes_concat(lists:reverse(Acc))};
        false ->
            B = al_car(Bnds),
            Sym = al_at(B, 0),
            Rhs0 = al_at(B, 1),
            IsBox = al_at(B, 2),
            Rhs = case al_truthy(IsBox) of
                true -> ("al_unbox(" ++ Rhs0 ++ ")");
                false -> Rhs0
            end,
            Pad = xar_cpp_indent(Lvl),
            IsMut = xar_cpp_sym_mut_in_p(Sym, Stbl),
            IsUnused = case xar_cpp_under_prefixed_p(Sym) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((not (BodyRefs =:= nil orelse BodyRefs =:= [])) andalso
                        is_atom(Sym) andalso
                        (not maps:is_key(al_str(Sym), BodyRefs)))
            end,
            MuPfx = case al_truthy(IsUnused) of
                true -> "[[maybe_unused]] ";
                false -> ""
            end,
            CPfx = case al_truthy(IsMut) of
                true -> "";
                false -> "const "
            end,
            {values, Nm, Env2} = xar_cpp_env_alloc(Sym, Env),
            Stbl2 = case (al_truthy(IsBox) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
                true -> al_put(Stbl, ("__cpp_ltype_" ++ Nm), "AlBox<>");
                false -> Stbl
            end,
            xar_cpp_emit_pat_binds(
                al_cdr(Bnds),
                Lvl,
                Env2,
                Stbl2,
                BodyRefs,
                al_cons((Pad ++ MuPfx ++ CPfx ++ "auto " ++ Nm ++ " = " ++ Rhs ++ ";\n"), Acc)
            )
    end.

%% Inspect whether a top-level `match` pattern is a direct struct or ADT variant pattern for `std::get_if`/`al_get_if`.
xar_cpp_match_struct_pat_info(Pat, Scrut, Env, Stbl) ->
    Kw = xar_cpp_stbl_kw(Stbl),
    case (is_atom(Pat) andalso al_truthy(xar_adt_zero_field_in_p(Pat, Env, Stbl))) of
        true -> Hn = al_str(Pat),
        Sname = xar_cpp_pat_struct_name(Hn, Scrut, Env, Stbl, Kw),
        IsSingle = xar_cpp_single_adt_p(Hn, Env, Stbl),
        Direct = case al_truthy(IsSingle) of
            true ->
                xar_cpp_scrut_is_struct_p(Scrut, Sname, Stbl);
            false -> nil
        end,
        UseStd = xar_cpp_scrut_is_variant_p(Scrut, Hn, Env, Stbl),
        {values, true, Hn, Sname, nil, nil, Direct, UseStd};
        false -> case ((is_list(Pat) andalso Pat =/= []) andalso
            is_atom(al_car(Pat)) andalso
            al_truthy(xar_stbl_has_in_p(al_str(al_car(Pat)), Env, Stbl))) of
            true -> Hn_1 = al_str(al_car(Pat)),
            Sname_1 = xar_cpp_pat_struct_name(Hn_1, Scrut, Env, Stbl, Kw),
            Fields = xar_stbl_get_fields_in(Hn_1, Env, Stbl),
            IsSingle_1 = xar_cpp_single_adt_p(Hn_1, Env, Stbl),
            Direct_1 = case al_truthy(IsSingle_1) of
                true ->
                    xar_cpp_scrut_is_struct_p(Scrut, Sname_1, Stbl);
                false -> nil
            end,
            UseStd_1 = xar_cpp_scrut_is_variant_p(Scrut, Hn_1, Env, Stbl),
            {values, true, Hn_1, Sname_1, Fields, al_cdr(Pat), Direct_1, UseStd_1};
            false -> {values, nil, nil, nil, nil, nil, nil, nil}
        end
    end.

%% Non-truncating whitespace flattener for inline C++20 guard lambdas that preserves spaces inside string literals.
xar_cpp_flatten_ws_loop(S, I, N, Seg, InStr, Esc, InWs, Acc) ->
    case (I >= N) of
        true ->
            Acc2 = case ((not al_truthy(InWs)) andalso (I > Seg)) of
                true -> al_cons(al_sub(S, Seg, I), Acc);
                false -> Acc
            end,
            Acc3 = case ((is_list(Acc2) andalso Acc2 =/= []) andalso (al_car(Acc2) =:= " ")) of
                true -> al_cdr(Acc2);
                false -> Acc2
            end,
            bytes_concat(lists:reverse(Acc3));
        false ->
            Cc = al_at(S, I),
            case al_truthy(InStr) of
                true -> case al_truthy(Esc) of
                    true -> xar_cpp_flatten_ws_loop(S, al_wrap((I + 1)), N, Seg, true, nil, nil, Acc);
                    false -> case (Cc =:= 92) of
                        true -> xar_cpp_flatten_ws_loop(S, al_wrap((I + 1)), N, Seg, true, true, nil, Acc);
                        false -> case (Cc =:= 34) of
                            true -> xar_cpp_flatten_ws_loop(S, al_wrap((I + 1)), N, Seg, nil, nil, nil, Acc);
                            false -> xar_cpp_flatten_ws_loop(S, al_wrap((I + 1)), N, Seg, true, nil, nil, Acc)
                        end
                    end
                end;
                false -> case (Cc =:= 34) of
                    true -> xar_cpp_flatten_ws_loop(S, al_wrap((I + 1)), N, Seg, true, nil, nil, Acc);
                    false -> case ((Cc =:= 10) orelse (Cc =:= 13)) of
                        true -> Acc2_1 = case ((not al_truthy(InWs)) andalso (I > Seg)) of
                            true -> al_cons(al_sub(S, Seg, I), Acc);
                            false -> Acc
                        end,
                        Acc3_1 = case (al_truthy(InWs) orelse (Acc2_1 =:= nil orelse Acc2_1 =:= [])) of
                            true -> Acc2_1;
                            false -> al_cons(" ", Acc2_1)
                        end,
                        xar_cpp_flatten_ws_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), nil, nil, true, Acc3_1);
                        false -> case (al_truthy(InWs) andalso ((Cc =:= 32) orelse (Cc =:= 9))) of
                            true -> xar_cpp_flatten_ws_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), nil, nil, true, Acc);
                            false -> xar_cpp_flatten_ws_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                case al_truthy(InWs) of
                                    true -> I;
                                    false -> Seg
                                end,
                                nil,
                                nil,
                                nil,
                                Acc
                            )
                        end
                    end
                end
            end
    end.

%% Flatten multi-line C++20 statements onto a single line without any length truncation.
xar_cpp_flatten_ws(S) ->
    xar_cpp_flatten_ws_loop(S, 0, al_len(S), 0, nil, nil, true, nil).

%% Render a `:when` guard expression with pattern bindings available inside a non-truncating C++20 IIFE predicate.
xar_cpp_render_guard_with_binds(Guard, Bnds, Env, Stbl) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xar_cpp_render_cond(Guard, Env, Stbl);
        false ->
            Grefs = xar_cpp_collect_form_refs(Guard, #{}),
            Cap = xar_cpp_cap_ref(Stbl),
            StblIn = xar_cpp_stbl_in_fn(Stbl),
            {values, Env2, Stbl2, BndS} = xar_cpp_emit_pat_binds(Bnds, 0, Env, StblIn, Grefs, nil),
            Gstr = xar_cpp_render_cond(Guard, Env2, Stbl2),
            (Cap ++ "() -> bool { " ++ xar_cpp_flatten_ws(BndS) ++ " return " ++ Gstr ++ "; }()")
    end.

%% Emit a C++20 fallback statement when a `match`, `cond`, or `if` block ends without matching in return mode.
xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, _MultiRet) ->
    Pad = xar_cpp_indent(Lvl),
    Rty0 = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__cpp_cur_ret_ty", Stbl, nil)
    end,
    Rty = xar_cpp_resolve_alias(Rty0, Env, Stbl),
    case (Mode =:= "void") of
        true -> "";
        false -> case (is_list(Rty) andalso al_truthy(string_eq_at(Rty, 0, "std::optional<"))) of
            true -> (Pad ++ "return std::nullopt;\n");
            false -> case (is_list(Rty) andalso (Rty =:= "bool")) of
                true -> (Pad ++ "return false;\n");
                false -> case (Mode =:= "ret-typed") of
                    true -> (Pad ++ "return {};\n");
                    false -> (Pad ++ "return nullptr;\n")
                end
            end
        end
    end.

%% Emit C++20 `if` arms for expanded alternatives of a guarded `(or ...)` pattern.
xar_cpp_render_match_or_guarded(Scrut, Alts, Guard, Body, Rem, Mode, Lvl, Env, Stbl, First, IsAdt, MultiRet, DoneVar, PrevConds, Acc) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true ->
            Acc2 = case al_truthy(First) of
                true -> Acc;
                false -> al_cons((xar_cpp_indent(Lvl) ++ "}\n"), Acc)
            end,
            xar_cpp_render_match_clauses_loop(Scrut, Rem, Mode, Lvl, Env, Stbl, IsAdt, MultiRet, DoneVar, Acc2);
        false ->
            Pat = al_car(Alts),
            IsWild = case (Pat =:= '_') of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(IsAdt) of true -> (Pat =:= true); false -> nil end
            end,
            CondBase = case al_truthy(IsWild) of
                true -> "true";
                false -> xar_cpp_pat_cond(Pat, Scrut, Env, Stbl)
            end,
            BaseTrue = (CondBase =:= "true"),
            Pad = xar_cpp_indent(Lvl),
            Bnds = case al_truthy(IsWild) of
                true -> nil;
                false -> lists:reverse(xar_cpp_pat_collect_binds(Pat, Scrut, Env, Stbl, nil))
            end,
            Brefs = xar_cpp_collect_form_refs(Body, #{}),
            {values, Env2, Stbl2, BndS} = xar_cpp_emit_pat_binds(Bnds, al_wrap((Lvl + 1)), Env, Stbl, Brefs, nil),
            Gstr = xar_cpp_render_guard_with_binds(Guard, Bnds, Env, Stbl),
            C1 = case al_truthy(BaseTrue) of
                true -> Gstr;
                false -> (CondBase ++ " && " ++ Gstr)
            end,
            C2 = xar_prepend_prev_negs(PrevConds, C1, "go"),
            C3 = case (DoneVar =:= nil orelse DoneVar =:= []) of
                true -> C2;
                false -> ("!" ++ DoneVar ++ " && (" ++ C2 ++ ")")
            end,
            CondS = xar_indent_cont(C3, Pad),
            Mark = case (DoneVar =:= nil orelse DoneVar =:= []) of
                true -> "";
                false -> (xar_cpp_indent(al_wrap((Lvl + 1))) ++ DoneVar ++ " = true;\n")
            end,
            Bstr = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2, Stbl2, MultiRet, nil),
            Hdr = (Pad ++ case al_truthy(First) of
    true -> "if (";
    false -> "} else if ("
end ++ CondS ++ ") {\n"),
            xar_cpp_render_match_or_guarded(
                Scrut,
                al_cdr(Alts),
                Guard,
                Body,
                Rem,
                Mode,
                Lvl,
                Env,
                Stbl,
                nil,
                IsAdt,
                MultiRet,
                DoneVar,
                al_cons(CondBase, PrevConds),
                [Bstr | [Mark | [BndS | al_cons(Hdr, Acc)]]]
            )
    end.

%% Check whether any clause in a `match` clause list carries a `:when` guard (used to add `done` flag in void mode).
xar_cpp_match_has_guard_p(Clauses) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> nil;
        false -> case (not al_pairp(al_car(Clauses))) of
            true -> xar_cpp_match_has_guard_p(al_cdr(Clauses));
            false -> {values, _P, HasG, _G, _B} = xar_split_match_clause(al_car(Clauses)),
            case al_truthy(HasG) of
                true -> true;
                false -> xar_cpp_match_has_guard_p(al_cdr(Clauses))
            end
        end
    end.

%% Emit sequential C++20 `if` blocks for `match` clauses using `std::get_if<...>(&scrut)` / `al_get_if<...>(scrut)`.
xar_cpp_render_match_clauses_loop(Scrut, Clauses, Mode, Lvl, Env, Stbl, IsAdt, MultiRet, DoneVar, Acc) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> bytes_concat(lists:reverse(al_cons(xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, MultiRet), Acc)));
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_cpp_render_match_clauses_loop(Scrut, Rem, Mode, Lvl, Env, Stbl, IsAdt, MultiRet, DoneVar, Acc);
                false ->
                    {values, Pat, HasG, Guard, RawBody} = xar_split_match_clause(Cl),
                    Body = case (RawBody =:= nil orelse RawBody =:= []) of
                        true -> [nil];
                        false -> RawBody
                    end,
                    case al_truthy(xar_pat_has_or_binds_in_p(Pat, Env, Stbl)) of
                        true ->
                            Alts = xar_pat_expand_ors_in(Pat, Env, Stbl),
                            case al_truthy(HasG) of
                                true ->
                                    xar_cpp_render_match_or_guarded(
                                        Scrut,
                                        Alts,
                                        Guard,
                                        Body,
                                        Rem,
                                        Mode,
                                        Lvl,
                                        Env,
                                        Stbl,
                                        true,
                                        IsAdt,
                                        MultiRet,
                                        DoneVar,
                                        nil,
                                        Acc
                                    );
                                false ->
                                    xar_cpp_render_match_clauses_loop(
                                        Scrut,
                                        xar_or_plain_clauses(Alts, Body, Rem),
                                        Mode,
                                        Lvl,
                                        Env,
                                        Stbl,
                                        IsAdt,
                                        MultiRet,
                                        DoneVar,
                                        Acc
                                    )
                            end;
                        false ->
                            IsWild = case (Pat =:= '_') of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case al_truthy(IsAdt) of true -> (Pat =:= true); false -> nil end
                            end,
                            Pad = xar_cpp_indent(Lvl),
                            Pad1 = xar_cpp_indent(al_wrap((Lvl + 1))),
                            Pad2 = xar_cpp_indent(al_wrap((Lvl + 2))),
                            Mark1 = case (DoneVar =:= nil orelse DoneVar =:= []) of
                                true -> "";
                                false -> (Pad1 ++ DoneVar ++ " = true;\n")
                            end,
                            Mark2 = case (DoneVar =:= nil orelse DoneVar =:= []) of
                                true -> "";
                                false -> (Pad2 ++ DoneVar ++ " = true;\n")
                            end,
                            DonePfx = case (DoneVar =:= nil orelse DoneVar =:= []) of
                                true -> "";
                                false -> ("!" ++ DoneVar ++ " && ")
                            end,
                            Brefs = case al_truthy(IsWild) of
                                true -> #{};
                                false -> case al_truthy(HasG) of
                                    true -> xar_cpp_collect_form_refs(Guard, xar_cpp_collect_form_refs(Body, #{}));
                                    false -> xar_cpp_collect_form_refs(Body, #{})
                                end
                            end,
                            {values, IsSp, SpHn, Sname, Fields, Pargs, Direct, UseStd} = case al_truthy(IsWild) of
                                true -> {values, nil, nil, nil, nil, nil, nil, nil};
                                false -> xar_cpp_match_struct_pat_info(Pat, Scrut, Env, Stbl)
                            end,
                            case al_truthy(IsSp) of
                                true -> case al_truthy(Direct) of
                                    true ->
                                        SubConds = xar_cpp_pat_struct_fields_direct(Fields, Pargs, Scrut, nil, Env, Stbl, nil),
                                        Bnds = lists:reverse(xar_cpp_pat_collect_struct_binds_direct(SpHn, Fields, Pargs, Scrut, nil, Env, Stbl, nil)),
                                        case ((SubConds =:= nil orelse SubConds =:= []) andalso
                                            (not al_truthy(HasG)) andalso
                                            (DoneVar =:= nil orelse DoneVar =:= [])) of
                                            true -> {values, Env2, Stbl2, Bs0} = xar_cpp_emit_pat_binds(Bnds, Lvl, Env, Stbl, Brefs, nil),
                                            B0 = xar_cpp_render_stmts(Body, Mode, Lvl, Env2, Stbl2, MultiRet, nil),
                                            bytes_concat(lists:reverse([B0 | al_cons(Bs0, Acc)]));
                                            false -> SubC = case (SubConds =:= nil orelse SubConds =:= []) of
                                                true -> "true";
                                                false -> string_join(SubConds, " && ")
                                            end,
                                            FullC = case (DoneVar =:= nil orelse DoneVar =:= []) of
                                                true -> SubC;
                                                false -> case (SubC =:= "true") of
                                                    true -> ("!" ++ DoneVar);
                                                    false -> ("!" ++ DoneVar ++ " && (" ++ SubC ++ ")")
                                                end
                                            end,
                                            {values, Env2_1, Stbl2_1, BndS} = xar_cpp_emit_pat_binds(Bnds, al_wrap((Lvl + 1)), Env, Stbl, Brefs, nil),
                                            Inner = case al_truthy(HasG) of
                                                true ->
                                                    Gstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(Guard, Env2_1, Stbl2_1)), Pad1),
                                                    Bstr = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_1, Stbl2_1, MultiRet, nil),
                                                    (BndS ++ Pad1 ++ "if (" ++ Gstr ++ ") {\n" ++ Mark2 ++ Bstr ++ Pad1 ++ "}\n");
                                                false -> (BndS ++ Mark1 ++ xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2_1, Stbl2_1, MultiRet, nil))
                                            end,
                                            Blk = (Pad ++ "if (" ++ xar_indent_cont(FullC, Pad) ++ ") {\n" ++ Inner ++ Pad ++ "}\n"),
                                            xar_cpp_render_match_clauses_loop(
                                                Scrut,
                                                Rem,
                                                Mode,
                                                Lvl,
                                                Env,
                                                Stbl,
                                                IsAdt,
                                                MultiRet,
                                                DoneVar,
                                                al_cons(Blk, Acc)
                                            )
                                        end;
                                    false ->
                                        {values, Sv, EnvS} = xar_cpp_env_alloc(xar_v, Env),
                                        GetCall = case al_truthy(UseStd) of
                                            true -> ("std::get_if<" ++ Sname ++ ">(&" ++ Scrut ++ ")");
                                            false -> ("al_get_if<" ++ Sname ++ ">(" ++ Scrut ++ ")")
                                        end,
                                        SubConds_1 = xar_cpp_pat_struct_fields_direct(Fields, Pargs, Sv, true, Env, Stbl, nil),
                                        Bnds_1 = lists:reverse(xar_cpp_pat_collect_struct_binds_direct(SpHn, Fields, Pargs, Sv, true, Env, Stbl, nil)),
                                        NeedVoid = ((SubConds_1 =:= nil orelse SubConds_1 =:= []) andalso (Bnds_1 =:= nil orelse Bnds_1 =:= [])),
                                        CondTail = case ((DoneVar =:= nil orelse DoneVar =:= []) andalso (SubConds_1 =:= nil orelse SubConds_1 =:= [])) of
                                            true -> "";
                                            false -> case (SubConds_1 =:= nil orelse SubConds_1 =:= []) of
                                                true -> ("; !" ++ DoneVar ++ " && " ++ Sv ++ " != nullptr");
                                                false -> ("; " ++ DonePfx ++ Sv ++ " != nullptr && " ++ case al_null(al_cdr(SubConds_1)) of
    true -> al_car(SubConds_1);
    false -> ("(" ++ string_join(SubConds_1, " && ") ++ ")")
end)
                                            end
                                        end,
                                        Hdr = (Pad ++ "if (const auto* " ++ Sv ++ " = " ++ GetCall ++ CondTail ++ ") {\n"),
                                        {values, Env2_2, Stbl2_2, BndS_1} = xar_cpp_emit_pat_binds(Bnds_1, al_wrap((Lvl + 1)), EnvS, Stbl, Brefs, nil),
                                        Vvoid = case al_truthy(NeedVoid) of
                                            true -> (Pad1 ++ "(void)" ++ Sv ++ ";\n");
                                            false -> ""
                                        end,
                                        Inner_1 = case al_truthy(HasG) of
                                            true ->
                                                Gstr_1 = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(Guard, Env2_2, Stbl2_2)), Pad1),
                                                Bstr_1 = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_2, Stbl2_2, MultiRet, nil),
                                                (Vvoid ++ BndS_1 ++ Pad1 ++ "if (" ++ Gstr_1 ++ ") {\n" ++ Mark2 ++ Bstr_1 ++ Pad1 ++ "}\n");
                                            false -> (Vvoid ++ BndS_1 ++ Mark1 ++ xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2_2, Stbl2_2, MultiRet, nil))
                                        end,
                                        Blk_1 = (Hdr ++ Inner_1 ++ Pad ++ "}\n"),
                                        xar_cpp_render_match_clauses_loop(
                                            Scrut,
                                            Rem,
                                            Mode,
                                            Lvl,
                                            Env,
                                            Stbl,
                                            IsAdt,
                                            MultiRet,
                                            DoneVar,
                                            al_cons(Blk_1, Acc)
                                        )
                                end;
                                false -> CondBase = case al_truthy(IsWild) of
                                    true -> "true";
                                    false -> xar_cpp_pat_cond(Pat, Scrut, Env, Stbl)
                                end,
                                BaseTrue = (CondBase =:= "true"),
                                Bnds_2 = case al_truthy(IsWild) of
                                    true -> nil;
                                    false -> lists:reverse(xar_cpp_pat_collect_binds(Pat, Scrut, Env, Stbl, nil))
                                end,
                                case (al_truthy(BaseTrue) andalso
                                    (not al_truthy(HasG)) andalso
                                    (DoneVar =:= nil orelse DoneVar =:= [])) of
                                    true -> {values, Env2_3, Stbl2_3, Bs0_1} = xar_cpp_emit_pat_binds(Bnds_2, Lvl, Env, Stbl, Brefs, nil),
                                    B0_1 = xar_cpp_render_stmts(Body, Mode, Lvl, Env2_3, Stbl2_3, MultiRet, nil),
                                    bytes_concat(lists:reverse([B0_1 | al_cons(Bs0_1, Acc)]));
                                    false -> case (al_truthy(BaseTrue) andalso (not al_truthy(HasG))) of
                                        true -> {values, Env2_4, Stbl2_4, BndS_2} = xar_cpp_emit_pat_binds(Bnds_2, al_wrap((Lvl + 1)), Env, Stbl, Brefs, nil),
                                        Bstr_2 = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2_4, Stbl2_4, MultiRet, nil),
                                        Blk_2 = (Pad ++ "if (!" ++ DoneVar ++ ") {\n" ++ BndS_2 ++ Mark1 ++ Bstr_2 ++ Pad ++ "}\n"),
                                        bytes_concat(lists:reverse(al_cons(Blk_2, Acc)));
                                        false -> case al_truthy(BaseTrue) of
                                            true -> {values, Env2_5, Stbl2_5, BndS_3} = xar_cpp_emit_pat_binds(Bnds_2, al_wrap((Lvl + 1)), Env, Stbl, Brefs, nil),
                                            Gstr_2 = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(Guard, Env2_5, Stbl2_5)), Pad1),
                                            Bstr_3 = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_5, Stbl2_5, MultiRet, nil),
                                            Blk_3 = case (DoneVar =:= nil orelse DoneVar =:= []) of
                                                true -> (Pad ++ "{\n" ++ BndS_3 ++ Pad1 ++ "if (" ++ Gstr_2 ++ ") {\n" ++ Bstr_3 ++ Pad1 ++ "}\n" ++ Pad ++ "}\n");
                                                false -> (Pad ++ "if (!" ++ DoneVar ++ ") {\n" ++ BndS_3 ++ Pad1 ++ "if (" ++ Gstr_2 ++ ") {\n" ++ Mark2 ++ Bstr_3 ++ Pad1 ++ "}\n" ++ Pad ++ "}\n")
                                            end,
                                            xar_cpp_render_match_clauses_loop(
                                                Scrut,
                                                Rem,
                                                Mode,
                                                Lvl,
                                                Env,
                                                Stbl,
                                                IsAdt,
                                                MultiRet,
                                                DoneVar,
                                                al_cons(Blk_3, Acc)
                                            );
                                            false -> FullC_1 = case (DoneVar =:= nil orelse DoneVar =:= []) of
                                                true -> CondBase;
                                                false -> ("!" ++ DoneVar ++ " && (" ++ CondBase ++ ")")
                                            end,
                                            {values, Env2_6, Stbl2_6, BndS_4} = xar_cpp_emit_pat_binds(Bnds_2, al_wrap((Lvl + 1)), Env, Stbl, Brefs, nil),
                                            Inner_2 = case al_truthy(HasG) of
                                                true ->
                                                    Gstr_3 = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(Guard, Env2_6, Stbl2_6)), Pad1),
                                                    Bstr_4 = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_6, Stbl2_6, MultiRet, nil),
                                                    (BndS_4 ++ Pad1 ++ "if (" ++ Gstr_3 ++ ") {\n" ++ Mark2 ++ Bstr_4 ++ Pad1 ++ "}\n");
                                                false -> (BndS_4 ++ Mark1 ++ xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2_6, Stbl2_6, MultiRet, nil))
                                            end,
                                            Blk_4 = (Pad ++ "if (" ++ xar_indent_cont(xar_cpp_strip_outer_parens(FullC_1), Pad) ++ ") {\n" ++ Inner_2 ++ Pad ++ "}\n"),
                                            xar_cpp_render_match_clauses_loop(
                                                Scrut,
                                                Rem,
                                                Mode,
                                                Lvl,
                                                Env,
                                                Stbl,
                                                IsAdt,
                                                MultiRet,
                                                DoneVar,
                                                al_cons(Blk_4, Acc)
                                            )
                                        end
                                    end
                                end
                            end
                    end
            end
    end.

%% Emit all clauses for a C++20 `match` statement, introducing a `done` flag when in void mode.
xar_cpp_render_match_clauses(Scrut, Clauses, Mode, Lvl, Env, Stbl, IsAdt, MultiRet) ->
    case ((Mode =:= "void") andalso
        (al_pairp(al_cdr(Clauses)) orelse al_truthy(xar_cpp_match_has_guard_p(Clauses)))) of
        true ->
            {values, Dv, Env2} = xar_cpp_env_alloc(xar_mdone, Env),
            (xar_cpp_indent(Lvl) ++ "bool " ++ Dv ++ " = false;\n" ++ xar_cpp_render_match_clauses_loop(Scrut, Clauses, Mode, Lvl, Env2, Stbl, IsAdt, MultiRet, Dv, nil));
        false -> xar_cpp_render_match_clauses_loop(Scrut, Clauses, Mode, Lvl, Env, Stbl, IsAdt, MultiRet, nil, nil)
    end.

%% Pre-scan an AST body once to collect every `(setq sym ...)` target symbol string into a HAMT map for O(1) mutability checks.
xar_cpp_collect_muts(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            A = al_car(Forms),
            case is_atom(A) of
                true -> case ((A =:= quote) orelse (A =:= quasiquote)) of
                    true -> Acc;
                    false -> case ((A =:= setq) andalso al_pairp(al_cdr(Forms)) andalso is_atom(al_car(al_cdr(Forms)))) of
                        true -> S = al_str(al_car(al_cdr(Forms))),
                        Acc1 = case maps:is_key(S, Acc) of
                            true -> Acc;
                            false -> al_put(Acc, S, true)
                        end,
                        xar_cpp_collect_muts(al_cdr(al_cdr(Forms)), Acc1);
                        false -> xar_cpp_collect_muts(al_cdr(Forms), Acc)
                    end
                end;
                false -> case (is_list(A) andalso A =/= []) of
                    true -> xar_cpp_collect_muts(al_cdr(Forms), xar_cpp_collect_muts(A, Acc));
                    false -> xar_cpp_collect_muts(al_cdr(Forms), Acc)
                end
            end
    end.

%% O(1) mutability lookup against the function body's pre-scanned `setq` target map stored in `stbl`.
xar_cpp_sym_mut_in_p(Sym, Stbl) ->
    case is_atom(Sym) of
        true ->
            case (not (Stbl =:= nil orelse Stbl =:= [])) of
                true ->
                    begin
                        M = maps:get("__cpp_muts", Stbl, nil),
                        ((not (M =:= nil orelse M =:= [])) andalso maps:is_key(al_str(Sym), M))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Emit a rendered C++20 expression as a `return expr;` statement or a void statement.
xar_cpp_emit_ret_str(S, Mode, Lvl, _MultiRet) ->
    Pad = xar_cpp_indent(Lvl),
    S2 = xar_indent_cont(S, Pad),
    case (Mode =:= "void") of
        true -> (Pad ++ "(void)(" ++ S2 ++ ");\n");
        false -> (Pad ++ "return " ++ S2 ++ ";\n")
    end.

%% Format a single C++20 local binding, widening mutable `nullptr` to `AlVal` and marking `_`-prefixed bindings `[[maybe_unused]]`.
xar_cpp_emit_let_line(Nm, Rstr, TyS, IsMut, IsU, IsUnused, Pad) ->
    R2 = xar_indent_cont(Rstr, Pad),
    MuPfx = case al_truthy(IsUnused) of
        true -> "[[maybe_unused]] ";
        false -> ""
    end,
    CPfx = case al_truthy(IsMut) of
        true -> "";
        false -> "const "
    end,
    Ucmt = case al_truthy(IsU) of
        true -> " // !unique";
        false -> ""
    end,
    case (Nm =:= "_") of
        true -> (Pad ++ "(void)(" ++ R2 ++ ");" ++ Ucmt ++ "\n");
        false -> case (not (TyS =:= nil orelse TyS =:= [])) of
            true -> (Pad ++ MuPfx ++ CPfx ++ TyS ++ " " ++ Nm ++ " = " ++ R2 ++ ";" ++ Ucmt ++ "\n");
            false -> case (al_truthy(IsMut) andalso (Rstr =:= "nullptr")) of
                true -> (Pad ++ MuPfx ++ "AlVal " ++ Nm ++ " = nullptr;" ++ Ucmt ++ "\n");
                false -> (Pad ++ MuPfx ++ CPfx ++ "auto " ++ Nm ++ " = " ++ R2 ++ ";" ++ Ucmt ++ "\n")
            end
        end
    end.

%% Check whether an expression is a call to a prescanned `-> (? T)` function so unannotated `let` bindings track `std::optional<>` for narrowing.
xar_cpp_expr_is_opt_call_p(E, Env, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse
        (not ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E))))) of
        true -> nil;
        false ->
            Ofns = maps:get("__cpp_fn_opt", Stbl, nil),
            case (Ofns =:= nil orelse Ofns =:= []) of
                true -> nil;
                false ->
                    Hn = al_str(al_car(E)),
                    Cm = xar_env_curmod(Env),
                    Low = string:lowercase(Hn),
                    (((not (Cm =:= nil orelse Cm =:= [])) andalso maps:is_key((Cm ++ "/" ++ Low), Ofns)) orelse
                        maps:is_key(Low, Ofns))
            end
    end.

%% Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh C++20 names.
xar_cpp_let_prep_loop(Bnds, _Body, OuterEnv, Env, Stbl, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, lists:reverse(Acc), Env, Stbl};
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
            TyS = case al_truthy(HasTy) of
                true -> xar_cpp_render_type(Ty, xar_env_kw(Env), OuterEnv, Stbl);
                false -> nil
            end,
            Rstr = case (not (TyS =:= nil orelse TyS =:= [])) of
                true -> xar_cpp_render_typed_expr(Rhs, TyS, OuterEnv, Stbl);
                false -> xar_cpp_render_expr(Rhs, OuterEnv, Stbl)
            end,
            IsMut = xar_cpp_sym_mut_in_p(Sym, Stbl),
            IsU = case al_truthy(HasTy) of true -> xar_ty_is_unique_p(Ty); false -> nil end,
            IsUnused = xar_cpp_under_prefixed_p(Sym),
            IsBx = case (TyS =:= nil orelse TyS =:= []) of
                true ->
                    xar_cpp_expr_is_boxed_p(Rhs, OuterEnv, Stbl);
                false -> nil
            end,
            IsOpt = case (TyS =:= nil orelse TyS =:= []) of
                true ->
                    case (not al_truthy(IsBx)) of
                        true ->
                            xar_cpp_expr_is_opt_call_p(Rhs, OuterEnv, Stbl);
                        false -> nil
                    end;
                false -> nil
            end,
            IsLst = case al_truthy(HasTy) of
                true -> xar_cpp_alien_ty_is_list_p(Ty, OuterEnv, Stbl);
                false -> xar_cpp_expr_is_list_p(Rhs, OuterEnv, Stbl)
            end,
            {values, Nm, Env2} = xar_cpp_env_alloc_wild(Sym, Env),
            Stbl1 = case ((not (Nm =:= "_")) andalso is_list(TyS) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
                true -> al_put(Stbl, ("__cpp_ltype_" ++ Nm), TyS);
                false -> case ((not (Nm =:= "_")) andalso al_truthy(IsBx) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
                    true -> al_put(Stbl, ("__cpp_ltype_" ++ Nm), "AlBox<>");
                    false -> case ((not (Nm =:= "_")) andalso al_truthy(IsOpt) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
                        true -> al_put(Stbl, ("__cpp_ltype_" ++ Nm), "std::optional<>");
                        false -> Stbl
                    end
                end
            end,
            Stbl2 = case ((not (Nm =:= "_")) andalso al_truthy(IsLst) andalso (not (Stbl1 =:= nil orelse Stbl1 =:= []))) of
                true -> al_put(Stbl1, ("__cpp_is_list_" ++ Nm), true);
                false -> Stbl1
            end,
            xar_cpp_let_prep_loop(
                al_cdr(Bnds),
                _Body,
                OuterEnv,
                Env2,
                Stbl2,
                al_cons(al_vec([Nm, Rstr, TyS, IsMut, IsU, IsUnused]), Acc)
            )
    end.

%% Emit prepared `let`/`par-let` variable declarations at the requested C++20 indentation level.
xar_cpp_emit_let_bnds(Pbnds, Lvl, Acc) ->
    case (Pbnds =:= nil orelse Pbnds =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            B = al_car(Pbnds),
            Line = xar_cpp_emit_let_line(
                al_at(B, 0),
                al_at(B, 1),
                al_at(B, 2),
                al_at(B, 3),
                al_at(B, 4),
                al_at(B, 5),
                xar_cpp_indent(Lvl)
            ),
            xar_cpp_emit_let_bnds(al_cdr(Pbnds), Lvl, al_cons(Line, Acc))
    end.

%% Emit sequential `let*` bindings in C++20, extending the lexical scope and local type table after each binding.
xar_cpp_letstar_emit_loop(Bnds, _Body, Lvl, Env, Stbl, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, Env, Stbl, bytes_concat(lists:reverse(Acc))};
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
            TyS = case al_truthy(HasTy) of
                true -> xar_cpp_render_type(Ty, xar_env_kw(Env), Env, Stbl);
                false -> nil
            end,
            Rstr = case (not (TyS =:= nil orelse TyS =:= [])) of
                true -> xar_cpp_render_typed_expr(Rhs, TyS, Env, Stbl);
                false -> xar_cpp_render_expr(Rhs, Env, Stbl)
            end,
            IsMut = xar_cpp_sym_mut_in_p(Sym, Stbl),
            IsU = case al_truthy(HasTy) of true -> xar_ty_is_unique_p(Ty); false -> nil end,
            IsUnused = xar_cpp_under_prefixed_p(Sym),
            IsBx = case (TyS =:= nil orelse TyS =:= []) of
                true ->
                    xar_cpp_expr_is_boxed_p(Rhs, Env, Stbl);
                false -> nil
            end,
            IsOpt = case (TyS =:= nil orelse TyS =:= []) of
                true ->
                    case (not al_truthy(IsBx)) of
                        true ->
                            xar_cpp_expr_is_opt_call_p(Rhs, Env, Stbl);
                        false -> nil
                    end;
                false -> nil
            end,
            IsLst = case al_truthy(HasTy) of
                true -> xar_cpp_alien_ty_is_list_p(Ty, Env, Stbl);
                false -> xar_cpp_expr_is_list_p(Rhs, Env, Stbl)
            end,
            {values, Nm, Env2} = xar_cpp_env_alloc_wild(Sym, Env),
            Stbl1 = case ((not (Nm =:= "_")) andalso is_list(TyS) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
                true -> al_put(Stbl, ("__cpp_ltype_" ++ Nm), TyS);
                false -> case ((not (Nm =:= "_")) andalso al_truthy(IsBx) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
                    true -> al_put(Stbl, ("__cpp_ltype_" ++ Nm), "AlBox<>");
                    false -> case ((not (Nm =:= "_")) andalso al_truthy(IsOpt) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
                        true -> al_put(Stbl, ("__cpp_ltype_" ++ Nm), "std::optional<>");
                        false -> Stbl
                    end
                end
            end,
            Stbl2 = case ((not (Nm =:= "_")) andalso al_truthy(IsLst) andalso (not (Stbl1 =:= nil orelse Stbl1 =:= []))) of
                true -> al_put(Stbl1, ("__cpp_is_list_" ++ Nm), true);
                false -> Stbl1
            end,
            Line = xar_cpp_emit_let_line(Nm, Rstr, TyS, IsMut, IsU, IsUnused, xar_cpp_indent(Lvl)),
            xar_cpp_letstar_emit_loop(al_cdr(Bnds), _Body, Lvl, Env2, Stbl2, al_cons(Line, Acc))
    end.

%% Allocate unique C++20 target variable names for `mv-let`/`bind` structured bindings, tracking mutability and discarded `_` slots.
xar_cpp_mvlet_bind_loop(Vars, Env, Stbl, AccN, AccM, AccU, AccDisc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> {values, lists:reverse(AccN), lists:reverse(AccM), lists:reverse(AccU), lists:reverse(AccDisc), Env};
        false ->
            {values, Sym, _Ht, _Ty} = xar_split_let_lhs(al_car(Vars)),
            IsWild = (is_atom(Sym) andalso (al_str(Sym) =:= "_")),
            AllocSym = case al_truthy(IsWild) of
                true -> xar_unused;
                false -> Sym
            end,
            IsMut = case (not al_truthy(IsWild)) of true -> xar_cpp_sym_mut_in_p(Sym, Stbl); false -> nil end,
            IsUn = case IsWild of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xar_cpp_under_prefixed_p(Sym)
            end,
            {values, Nm, Env2} = xar_cpp_env_alloc(AllocSym, Env),
            xar_cpp_mvlet_bind_loop(
                al_cdr(Vars),
                Env2,
                Stbl,
                al_cons(Nm, AccN),
                al_cons(IsMut, AccM),
                al_cons(IsUn, AccU),
                case al_truthy(IsWild) of
                    true -> al_cons(Nm, AccDisc);
                    false -> AccDisc
                end
            )
    end.

%% Check whether any boolean in a list is truthy.
xar_cpp_any_true_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(al_car(Xs)) of
            true -> true;
            false -> xar_cpp_any_true_p(al_cdr(Xs))
        end
    end.

%% Emit `(void)nm;` suppression lines for discarded `_` structured-binding slots so `-Werror=unused-variable` never triggers.
xar_cpp_emit_void_lines(Nms, Pad, Acc) ->
    case (Nms =:= nil orelse Nms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xar_cpp_emit_void_lines(al_cdr(Nms), Pad, al_cons((Pad ++ "(void)" ++ al_car(Nms) ++ ";\n"), Acc))
    end.

%% Emit individual `const auto v = e;` (or `auto v = e;`) bindings when `mv-let`/`bind` unpacks a direct `(values ...)` producer, evaluating any surplus values for side effects.
xar_cpp_emit_mvlet_direct(Nms, Muts, Unuses, Vars, Exprs, Pad, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> case (Nms =:= nil orelse Nms =:= []) of
            true -> xar_cpp_emit_mvlet_direct(
                nil,
                nil,
                nil,
                nil,
                al_cdr(Exprs),
                Pad,
                al_cons((Pad ++ "(void)(" ++ xar_indent_cont(al_car(Exprs), Pad) ++ ");\n"), Acc)
            );
            false -> {values, Sym, _Ht, _Ty} = xar_split_let_lhs(al_car(Vars)),
            IsWild = (is_atom(Sym) andalso (al_str(Sym) =:= "_")),
            E2 = xar_indent_cont(al_car(Exprs), Pad),
            Line = case al_truthy(IsWild) of
                true -> (Pad ++ "(void)(" ++ E2 ++ ");\n");
                false ->
                    Mu = case al_truthy(al_car(Unuses)) of
                        true -> "[[maybe_unused]] ";
                        false -> ""
                    end,
                    Cp = case al_truthy(al_car(Muts)) of
                        true -> "";
                        false -> "const "
                    end,
                    case (al_truthy(al_car(Muts)) andalso (al_car(Exprs) =:= "nullptr")) of
                        true -> (Pad ++ Mu ++ "AlVal " ++ al_car(Nms) ++ " = nullptr;\n");
                        false -> (Pad ++ Mu ++ Cp ++ "auto " ++ al_car(Nms) ++ " = " ++ E2 ++ ";\n")
                    end
            end,
            xar_cpp_emit_mvlet_direct(
                al_cdr(Nms),
                al_cdr(Muts),
                al_cdr(Unuses),
                al_cdr(Vars),
                al_cdr(Exprs),
                Pad,
                al_cons(Line, Acc)
            )
        end
    end.

%% Test whether `prod` is a scalar literal that can never evaluate to a multi-value `std::tuple`.
xar_cpp_scalar_lit_p(Prod) ->
    ((Prod =:= nil orelse Prod =:= []) orelse
        (Prod =:= true) orelse
        is_number(Prod) orelse
        is_float(Prod) orelse
        is_list(Prod)).

%% Emit a C++20 `bind`/`mv-let` binding: 1-var `bind` unwraps `std::tuple` via `al_first_val` while passing scalars through, direct bindings for `(values ...)`, or structured binding with `setq` mutability.
xar_cpp_emit_mvlet(Vars, Prod, Lvl, Env, Stbl) ->
    Pad = xar_cpp_indent(Lvl),
    case ((Vars =:= nil orelse Vars =:= []) orelse (not al_truthy(xar_proper_list_p(Vars)))) of
        true -> {values, Env, Stbl, xar_cpp_emit_ret_str(xar_cpp_render_expr(Prod, Env, Stbl), "void", Lvl, nil)};
        false -> case al_null(al_cdr(Vars)) of
            true -> {values, Sym, HasTy, Ty} = xar_split_let_lhs(al_car(Vars)),
            TyS = case al_truthy(HasTy) of
                true -> xar_cpp_render_type(Ty, xar_env_kw(Env), Env, Stbl);
                false -> nil
            end,
            IsMut = xar_cpp_sym_mut_in_p(Sym, Stbl),
            IsU = case al_truthy(HasTy) of true -> xar_ty_is_unique_p(Ty); false -> nil end,
            IsUn = xar_cpp_under_prefixed_p(Sym),
            {values, Nm, Env2} = xar_cpp_env_alloc_wild(Sym, Env),
            Stbl2 = case ((not (Nm =:= "_")) andalso is_list(TyS) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
                true -> al_put(Stbl, ("__cpp_ltype_" ++ Nm), TyS);
                false -> Stbl
            end,
            case ((is_list(Prod) andalso Prod =/= []) andalso
                is_atom(al_car(Prod)) andalso
                (al_car(Prod) =:= values)) of
                true ->
                    Vargs = al_cdr(Prod),
                    E0 = case (is_list(Vargs) andalso Vargs =/= []) of
                        true -> case (not (TyS =:= nil orelse TyS =:= [])) of
                            true -> xar_cpp_render_typed_expr(al_car(Vargs), TyS, Env, Stbl);
                            false -> xar_cpp_render_expr(al_car(Vargs), Env, Stbl)
                        end;
                        false -> case (not (TyS =:= nil orelse TyS =:= [])) of
                            true -> xar_cpp_render_typed_expr(nil, TyS, Env, Stbl);
                            false -> "nullptr"
                        end
                    end,
                    Extras = case ((is_list(Vargs) andalso Vargs =/= []) andalso al_pairp(al_cdr(Vargs))) of
                        true ->
                            xar_cpp_emit_mvlet_direct(
                                nil,
                                nil,
                                nil,
                                nil,
                                xar_cpp_render_expr_list(al_cdr(Vargs), Env, Stbl, nil),
                                Pad,
                                nil
                            );
                        false -> ""
                    end,
                    {values, Env2, Stbl2, (xar_cpp_emit_let_line(Nm, E0, TyS, IsMut, IsU, IsUn, Pad) ++ Extras)};
                false ->
                    Rstr0 = case (not (TyS =:= nil orelse TyS =:= [])) of
                        true -> xar_cpp_render_typed_expr(Prod, TyS, Env, Stbl);
                        false -> xar_cpp_render_expr(Prod, Env, Stbl)
                    end,
                    NoWrap = case xar_cpp_scalar_lit_p(Prod) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            ((Rstr0 =:= "{}") orelse (Rstr0 =:= "std::nullopt"))
                    end,
                    Rstr = case al_truthy(NoWrap) of
                        true -> Rstr0;
                        false -> ("al_first_val(" ++ Rstr0 ++ ")")
                    end,
                    {values, Env2, Stbl2, xar_cpp_emit_let_line(Nm, Rstr, TyS, IsMut, IsU, IsUn, Pad)}
            end;
            false -> {values, Nms, Muts, Unuses, Discs, Env2_1} = xar_cpp_mvlet_bind_loop(Vars, Env, Stbl, nil, nil, nil, nil),
            case ((is_list(Prod) andalso Prod =/= []) andalso
                is_atom(al_car(Prod)) andalso
                (al_car(Prod) =:= values) andalso
                (xar_proper_list_len(al_cdr(Prod)) >= xar_proper_list_len(Nms))) of
                true ->
                    {values, Env2_1, Stbl, xar_cpp_emit_mvlet_direct(
    Nms,
    Muts,
    Unuses,
    Vars,
    xar_cpp_render_expr_list(al_cdr(Prod), Env, Stbl, nil),
    Pad,
    nil
)};
                false ->
                    RawRhs = case al_truthy(xar_cpp_compound_form_p(Prod)) of
                        true ->
                            xar_cpp_render_iife_ret(
                                Prod,
                                xar_cpp_tuple_alval_loop(xar_proper_list_len(Nms), nil),
                                true,
                                Env,
                                Stbl
                            );
                        false -> xar_cpp_render_expr(Prod, Env, Stbl)
                    end,
                    Rhs = xar_indent_cont(RawRhs, Pad),
                    AnyMut = xar_cpp_any_true_p(Muts),
                    CPfx = case al_truthy(AnyMut) of
                        true -> "";
                        false -> "const "
                    end,
                    Voids = xar_cpp_emit_void_lines(Discs, Pad, nil),
                    {values, Env2_1, Stbl, (Pad ++ CPfx ++ "auto [" ++ string_join(Nms, ", ") ++ "] = " ++ Rhs ++ ";\n" ++ Voids)}
            end
        end
    end.

%% Check whether an outer `(...)` pair spans the entire string `s` (matching depth stays > 0 until the final byte).
xar_cpp_wrapped_parens_loop(S, I, Last, Depth, InStr, Esc) ->
    case (I >= Last) of
        true -> (Depth =:= 1);
        false ->
            C = al_at(S, I),
            case al_truthy(InStr) of
                true -> case al_truthy(Esc) of
                    true -> xar_cpp_wrapped_parens_loop(S, al_wrap((I + 1)), Last, Depth, true, nil);
                    false -> case (C =:= 92) of
                        true -> xar_cpp_wrapped_parens_loop(S, al_wrap((I + 1)), Last, Depth, true, true);
                        false -> case (C =:= 34) of
                            true -> xar_cpp_wrapped_parens_loop(S, al_wrap((I + 1)), Last, Depth, nil, nil);
                            false -> xar_cpp_wrapped_parens_loop(S, al_wrap((I + 1)), Last, Depth, true, nil)
                        end
                    end
                end;
                false -> case (C =:= 34) of
                    true -> xar_cpp_wrapped_parens_loop(S, al_wrap((I + 1)), Last, Depth, true, nil);
                    false -> case (C =:= 40) of
                        true -> xar_cpp_wrapped_parens_loop(S, al_wrap((I + 1)), Last, al_wrap((Depth + 1)), nil, nil);
                        false -> case (C =:= 41) of
                            true -> Nd = al_wrap((Depth - 1)),
                            case (Nd =< 0) of
                                true -> nil;
                                false -> xar_cpp_wrapped_parens_loop(S, al_wrap((I + 1)), Last, Nd, nil, nil)
                            end;
                            false -> xar_cpp_wrapped_parens_loop(S, al_wrap((I + 1)), Last, Depth, nil, nil)
                        end
                    end
                end
            end
    end.

%% Strip redundant outermost `(...)` around an `if`/`while` condition so Clang `-Werror=parentheses-equality` never triggers.
xar_cpp_strip_outer_parens(S) ->
    N = al_len(S),
    case ((N >= 2) andalso
        (al_at(S, 0) =:= 40) andalso
        (al_at(S, al_wrap((N - 1))) =:= 41) andalso
        al_truthy(xar_cpp_wrapped_parens_loop(S, 1, al_wrap((N - 1)), 1, nil, nil))) of
        true -> xar_cpp_strip_outer_parens(al_sub(S, 1, al_wrap((N - 1))));
        false -> S
    end.

%% Render nested `(if ...)` trees as flat C++20 `if (...) { ... } else if (...) { ... } else { ... }` chains.
xar_cpp_render_if_chain(Tst, Thn, Els, Mode, Lvl, Env, Stbl, IsFirst, MultiRet, Acc) ->
    Pad = xar_cpp_indent(Lvl),
    Cstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(Tst, Env, Stbl)), Pad),
    Hdr = (Pad ++ case al_truthy(IsFirst) of
    true -> "if (";
    false -> "} else if ("
end ++ Cstr ++ ") {\n"),
    ThnS = xar_cpp_render_stmts([Thn], Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
    Acc1 = [ThnS | al_cons(Hdr, Acc)],
    case ((is_list(Els) andalso Els =/= []) andalso
        is_atom(al_car(Els)) andalso
        (al_car(Els) =:= 'if') andalso
        (xar_proper_list_len(al_cdr(Els)) >= 2)) of
        true -> Ea = al_cdr(Els),
        Et = al_car(Ea),
        Eth = al_car(al_cdr(Ea)),
        Eel = case al_pairp(al_cdr(al_cdr(Ea))) of
            true -> al_car(al_cdr(al_cdr(Ea)));
            false -> nil
        end,
        xar_cpp_render_if_chain(Et, Eth, Eel, Mode, Lvl, Env, Stbl, nil, MultiRet, Acc1);
        false -> case ((Els =:= nil orelse Els =:= []) andalso (Mode =:= "void")) of
            true -> bytes_concat(lists:reverse(al_cons((Pad ++ "}\n"), Acc1)));
            false -> case ((Els =:= nil orelse Els =:= []) andalso (Mode =:= "ret-typed")) of
                true -> Ehdr = (Pad ++ "} else {\n"),
                bytes_concat(lists:reverse([(Pad ++ "}\n") | [xar_cpp_emit_nil_fallback(Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet) | al_cons(Ehdr, Acc1)]]));
                false -> Ehdr_1 = (Pad ++ "} else {\n"),
                ElsS = xar_cpp_render_stmts([Els], Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                bytes_concat(lists:reverse([(Pad ++ "}\n") | [ElsS | al_cons(Ehdr_1, Acc1)]]))
            end
        end
    end.

%% Render `(cond ...)` clauses as C++20 `if / else if / else` statements, preserving single-eval test-only clauses.
xar_cpp_render_cond_chain(Clauses, Mode, Lvl, Env, Stbl, IsFirst, MultiRet, Acc) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true ->
            case (not (Mode =:= "void")) of
                true -> Pad = xar_cpp_indent(Lvl),
                Tail = case al_truthy(IsFirst) of
                    true -> xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, MultiRet);
                    false -> (Pad ++ "} else {\n" ++ xar_cpp_emit_nil_fallback(Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet) ++ Pad ++ "}\n")
                end,
                bytes_concat(lists:reverse(al_cons(Tail, Acc)));
                false -> case al_truthy(IsFirst) of
                    true -> bytes_concat(lists:reverse(Acc));
                    false -> bytes_concat(lists:reverse(al_cons((xar_cpp_indent(Lvl) ++ "}\n"), Acc)))
                end
            end;
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_cpp_render_cond_chain(Rem, Mode, Lvl, Env, Stbl, IsFirst, MultiRet, Acc);
                false ->
                    Tst = al_car(Cl),
                    NoBody = al_null(al_cdr(Cl)),
                    Body = case al_truthy(NoBody) of
                        true -> [Tst];
                        false -> al_cdr(Cl)
                    end,
                    IsElse = (((Tst =:= true) andalso al_null(maps:get("t", xar_env_rmap(Env), nil))) orelse
                        ((is_list(Tst) andalso Tst =/= []) andalso
                            (al_car(Tst) =:= quote) andalso
                            (al_car(al_cdr(Tst)) =:= true))),
                    Pad_1 = xar_cpp_indent(Lvl),
                    case al_truthy(IsElse) of
                        true -> case al_truthy(IsFirst) of
                            true -> bytes_concat(lists:reverse(al_cons(xar_cpp_render_stmts(Body, Mode, Lvl, Env, Stbl, MultiRet, nil), Acc)));
                            false ->
                                Hdr = (Pad_1 ++ "} else {\n"),
                                Bstr = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                                bytes_concat(lists:reverse([(Pad_1 ++ "}\n") | [Bstr | al_cons(Hdr, Acc)]]))
                        end;
                        false -> case al_truthy(NoBody) of
                            true -> {values, Cv, Env2} = xar_cpp_env_alloc(xar_cond, Env),
                            Tstr = xar_indent_cont(xar_cpp_render_expr(Tst, Env, Stbl), Pad_1),
                            Tchk = case al_truthy(xar_cpp_expr_is_list_p(Tst, Env, Stbl)) of
                                true -> ("!al_list_empty(" ++ Cv ++ ")");
                                false -> ("al_truthy(" ++ Cv ++ ")")
                            end,
                            Hdr_1 = (Pad_1 ++ case al_truthy(IsFirst) of
    true -> "if (";
    false -> "} else if ("
end ++ "const auto " ++ Cv ++ " = " ++ Tstr ++ "; " ++ Tchk ++ ") {\n"),
                            Bstr_1 = xar_cpp_emit_ret_str(Cv, Mode, al_wrap((Lvl + 1)), MultiRet),
                            xar_cpp_render_cond_chain(Rem, Mode, Lvl, Env2, Stbl, nil, MultiRet, [Bstr_1 | al_cons(Hdr_1, Acc)]);
                            false -> Cstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(Tst, Env, Stbl)), Pad_1),
                            Hdr_2 = (Pad_1 ++ case al_truthy(IsFirst) of
    true -> "if (";
    false -> "} else if ("
end ++ Cstr ++ ") {\n"),
                            Bstr_2 = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                            xar_cpp_render_cond_chain(Rem, Mode, Lvl, Env, Stbl, nil, MultiRet, [Bstr_2 | al_cons(Hdr_2, Acc)])
                        end
                    end
            end
    end.

%% Check whether every non-default key in a `(case ...)` clause list is a unique 64-bit integer safe for C++ `switch`.
xar_cpp_case_keys_int_p(Ks, Seen) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> {values, true, Seen};
        false -> case (not (is_list(Ks) andalso Ks =/= [])) of
            true -> {values, nil, Seen};
            false -> case (is_number(al_car(Ks)) andalso
                (al_car(Ks) =< 9223372036854775807) andalso
                (al_car(Ks) >= -9223372036854775808) andalso
                (not maps:is_key(al_str(al_car(Ks)), Seen))) of
                true -> xar_cpp_case_keys_int_p(al_cdr(Ks), al_put(Seen, al_str(al_car(Ks)), true));
                false -> {values, nil, Seen}
            end
        end
    end.

%% Check whether all clauses in a `(case ...)` expression can be lowered to a native C++ `switch`.
xar_cpp_case_all_int_p(Clauses, Seen, HasKey) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> HasKey;
        false ->
            Cl = al_car(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_cpp_case_all_int_p(al_cdr(Clauses), Seen, HasKey);
                false ->
                    Kpat = al_car(Cl),
                    case al_truthy(xar_case_default_p(Kpat)) of
                        true -> HasKey;
                        false ->
                            Keys = xar_case_keys(Kpat),
                            {values, Ok, Seen2} = xar_cpp_case_keys_int_p(Keys, Seen),
                            case al_truthy(Ok) of
                                true ->
                                    xar_cpp_case_all_int_p(
                                        al_cdr(Clauses),
                                        Seen2,
                                        case HasKey of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                (not (Keys =:= nil orelse Keys =:= []))
                                        end
                                    );
                                false -> nil
                            end
                    end
            end
    end.

%% Emit `case K:` labels for a list of integer keys inside a C++20 `switch` statement.
xar_cpp_switch_case_labels(Ks, Pad, Acc) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xar_cpp_switch_case_labels(
                al_cdr(Ks),
                Pad,
                al_cons((Pad ++ "case " ++ xar_cpp_int_lit(al_car(Ks)) ++ ":\n"), Acc)
            )
    end.

%% Split `(case ...)` clauses into non-default integer clauses and an optional default clause body.
xar_cpp_split_case_default(Clauses, Acc) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> {values, lists:reverse(Acc), nil, nil};
        false ->
            Cl = al_car(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_cpp_split_case_default(al_cdr(Clauses), Acc);
                false -> case al_truthy(xar_case_default_p(al_car(Cl))) of
                    true -> {values, lists:reverse(Acc), true, case al_null(al_cdr(Cl)) of
    true -> [nil];
    false -> al_cdr(Cl)
end};
                    false -> xar_cpp_split_case_default(al_cdr(Clauses), al_cons(Cl, Acc))
                end
            end
    end.

%% Emit C++20 `switch` `case`/`default` arms with `{ ... break; }` scoping and optional `hit-var` tracking.
xar_cpp_render_switch_clauses_opt(Clauses, Mode, Lvl, Env, Stbl, HasDef, MultiRet, HitVar, EmitBreakDef, Acc) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true ->
            Acc2 = case al_truthy(EmitBreakDef) of
                true -> al_cons((xar_cpp_indent(Lvl) ++ "default: break;\n"), Acc);
                false -> case ((not al_truthy(HasDef)) andalso (not (Mode =:= "void"))) of
                    true -> al_cons((xar_cpp_indent(Lvl) ++ "default: {\n" ++ xar_cpp_emit_nil_fallback(Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet) ++ xar_cpp_indent(Lvl) ++ "}\n"), Acc);
                    false -> Acc
                end
            end,
            bytes_concat(lists:reverse(Acc2));
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true ->
                    xar_cpp_render_switch_clauses_opt(
                        Rem,
                        Mode,
                        Lvl,
                        Env,
                        Stbl,
                        HasDef,
                        MultiRet,
                        HitVar,
                        EmitBreakDef,
                        Acc
                    );
                false ->
                    Kpat = al_car(Cl),
                    Body = case al_null(al_cdr(Cl)) of
                        true -> [nil];
                        false -> al_cdr(Cl)
                    end,
                    IsElse = xar_case_default_p(Kpat),
                    Pad = xar_cpp_indent(Lvl),
                    Pad1 = xar_cpp_indent(al_wrap((Lvl + 1))),
                    Keys = case al_truthy(IsElse) of
                        true -> nil;
                        false -> xar_case_keys(Kpat)
                    end,
                    case ((not al_truthy(IsElse)) andalso (Keys =:= nil orelse Keys =:= [])) of
                        true -> xar_cpp_render_switch_clauses_opt(
                            Rem,
                            Mode,
                            Lvl,
                            Env,
                            Stbl,
                            HasDef,
                            MultiRet,
                            HitVar,
                            EmitBreakDef,
                            Acc
                        );
                        false -> case (al_truthy(IsElse) andalso al_truthy(HasDef)) of
                            true -> xar_cpp_render_switch_clauses_opt(
                                nil,
                                Mode,
                                Lvl,
                                Env,
                                Stbl,
                                HasDef,
                                MultiRet,
                                HitVar,
                                EmitBreakDef,
                                Acc
                            );
                            false -> Lbl = case al_truthy(IsElse) of
                                true -> (Pad ++ "default: {\n");
                                false -> (xar_cpp_switch_case_labels(Keys, Pad, nil) ++ Pad ++ "{\n")
                            end,
                            Mark = case (HitVar =:= nil orelse HitVar =:= []) of
                                true -> "";
                                false -> (Pad1 ++ HitVar ++ " = true;\n")
                            end,
                            Bstr = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                            Brk = case (Mode =:= "void") of
                                true -> (Pad1 ++ "break;\n");
                                false -> ""
                            end,
                            Arm = (Lbl ++ Mark ++ Bstr ++ Brk ++ Pad ++ "}\n"),
                            xar_cpp_render_switch_clauses_opt(
                                case al_truthy(IsElse) of
                                    true -> nil;
                                    false -> Rem
                                end,
                                Mode,
                                Lvl,
                                Env,
                                Stbl,
                                case HasDef of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> IsElse end,
                                MultiRet,
                                HitVar,
                                EmitBreakDef,
                                al_cons(Arm, Acc)
                            )
                        end
                    end
            end
    end.

%% Build an `||`-joined C++20 equality test comparing `kv` against each non-integer `case` key.
xar_cpp_case_if_cond(Kv, Keys, Acc) ->
    case (not (is_list(Keys) andalso Keys =/= [])) of
        true -> string_join(lists:reverse(Acc), " || ");
        false ->
            xar_cpp_case_if_cond(
                Kv,
                al_cdr(Keys),
                al_cons(("al_equal(" ++ Kv ++ ", " ++ xar_cpp_render_quote(al_car(Keys)) ++ ")"), Acc)
            )
    end.

%% Emit C++20 `if / else if / else` arms for `(case ...)` forms with symbol, string, or mixed keys.
xar_cpp_render_case_if_clauses(Kv, Clauses, Mode, Lvl, Env, Stbl, IsFirst, MultiRet, Acc) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true ->
            case (not (Mode =:= "void")) of
                true -> Pad = xar_cpp_indent(Lvl),
                Tail = case al_truthy(IsFirst) of
                    true -> xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, MultiRet);
                    false -> (Pad ++ "} else {\n" ++ xar_cpp_emit_nil_fallback(Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet) ++ Pad ++ "}\n")
                end,
                bytes_concat(lists:reverse(al_cons(Tail, Acc)));
                false -> case al_truthy(IsFirst) of
                    true -> bytes_concat(lists:reverse(Acc));
                    false -> bytes_concat(lists:reverse(al_cons((xar_cpp_indent(Lvl) ++ "}\n"), Acc)))
                end
            end;
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_cpp_render_case_if_clauses(Kv, Rem, Mode, Lvl, Env, Stbl, IsFirst, MultiRet, Acc);
                false ->
                    Kpat = al_car(Cl),
                    Body = case al_null(al_cdr(Cl)) of
                        true -> [nil];
                        false -> al_cdr(Cl)
                    end,
                    IsElse = xar_case_default_p(Kpat),
                    Pad_1 = xar_cpp_indent(Lvl),
                    Keys = case al_truthy(IsElse) of
                        true -> nil;
                        false -> xar_case_keys(Kpat)
                    end,
                    case ((not al_truthy(IsElse)) andalso (Keys =:= nil orelse Keys =:= [])) of
                        true -> xar_cpp_render_case_if_clauses(Kv, Rem, Mode, Lvl, Env, Stbl, IsFirst, MultiRet, Acc);
                        false -> case al_truthy(IsElse) of
                            true -> case al_truthy(IsFirst) of
                                true -> bytes_concat(lists:reverse(al_cons(xar_cpp_render_stmts(Body, Mode, Lvl, Env, Stbl, MultiRet, nil), Acc)));
                                false ->
                                    Hdr = (Pad_1 ++ "} else {\n"),
                                    Bstr = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                                    bytes_concat(lists:reverse([(Pad_1 ++ "}\n") | [Bstr | al_cons(Hdr, Acc)]]))
                            end;
                            false -> Cstr = xar_cpp_case_if_cond(Kv, Keys, nil),
                            Hdr_1 = (Pad_1 ++ case al_truthy(IsFirst) of
    true -> "if (";
    false -> "} else if ("
end ++ Cstr ++ ") {\n"),
                            Bstr_1 = xar_cpp_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                            xar_cpp_render_case_if_clauses(
                                Kv,
                                Rem,
                                Mode,
                                Lvl,
                                Env,
                                Stbl,
                                nil,
                                MultiRet,
                                [Bstr_1 | al_cons(Hdr_1, Acc)]
                            )
                        end
                    end
            end
    end.

%% Check whether a `case` key expression is statically known to have a C++20 integral type (no `al_is_int` runtime guard needed).
xar_cpp_static_int_key_p(Key, Kstr, Env, Stbl) ->
    case is_number(Key) of
        true -> true;
        false -> case (is_atom(Key) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
            true -> Lt = xar_cpp_resolve_alias(maps:get(("__cpp_ltype_" ++ Kstr), Stbl, nil), Env, Stbl),
            ((Lt =:= "int64_t") orelse
                (Lt =:= "int32_t") orelse
                (Lt =:= "uint32_t") orelse
                (Lt =:= "uint64_t") orelse
                (Lt =:= "uint8_t"));
            false -> nil
        end
    end.

%% Render `(case ...)` as a native C++20 `switch` for integer keys (guarded by `al_is_int` on dynamic `AlVal` keys) or `if`/`else if`.
xar_cpp_render_case_stmt(Key, Clauses, Mode, Lvl, Env, Stbl, MultiRet) ->
    Pad = xar_cpp_indent(Lvl),
    Pad1 = xar_cpp_indent(al_wrap((Lvl + 1))),
    Kstr = xar_indent_cont(xar_cpp_render_expr(Key, Env, Stbl), Pad),
    {values, Kv, Env2} = xar_cpp_env_alloc(xar_case_k, Env),
    case al_truthy(xar_cpp_case_all_int_p(Clauses, #{}, nil)) of
        true ->
            case al_truthy(xar_cpp_static_int_key_p(Key, Kstr, Env, Stbl)) of
                true ->
                    (Pad ++ "const auto " ++ Kv ++ " = " ++ Kstr ++ ";\n" ++ Pad ++ "switch (al_int(" ++ Kv ++ ")) {\n" ++ xar_cpp_render_switch_clauses_opt(
    Clauses,
    Mode,
    al_wrap((Lvl + 1)),
    Env2,
    Stbl,
    nil,
    MultiRet,
    nil,
    nil,
    nil
) ++ Pad ++ "}\n");
                false ->
                    {values, IntCls, HasDef, DefBody} = xar_cpp_split_case_default(Clauses, nil),
                    case (Mode =:= "void") of
                        true ->
                            case al_truthy(HasDef) of
                                true ->
                                    {values, Hv, Env3} = xar_cpp_env_alloc(xar_case_hit, Env2),
                                    (Pad ++ "const auto " ++ Kv ++ " = " ++ Kstr ++ ";\n" ++ Pad ++ "bool " ++ Hv ++ " = false;\n" ++ Pad ++ "if (al_is_int(" ++ Kv ++ ")) {\n" ++ Pad1 ++ "switch (al_int(" ++ Kv ++ ")) {\n" ++ xar_cpp_render_switch_clauses_opt(
    IntCls,
    Mode,
    al_wrap((Lvl + 2)),
    Env3,
    Stbl,
    true,
    MultiRet,
    Hv,
    true,
    nil
) ++ Pad1 ++ "}\n" ++ Pad ++ "}\n" ++ Pad ++ "if (!" ++ Hv ++ ") {\n" ++ xar_cpp_render_stmts(DefBody, Mode, al_wrap((Lvl + 1)), Env3, Stbl, MultiRet, nil) ++ Pad ++ "}\n");
                                false ->
                                    (Pad ++ "const auto " ++ Kv ++ " = " ++ Kstr ++ ";\n" ++ Pad ++ "if (al_is_int(" ++ Kv ++ ")) {\n" ++ Pad1 ++ "switch (al_int(" ++ Kv ++ ")) {\n" ++ xar_cpp_render_switch_clauses_opt(
    IntCls,
    Mode,
    al_wrap((Lvl + 2)),
    Env2,
    Stbl,
    true,
    MultiRet,
    nil,
    true,
    nil
) ++ Pad1 ++ "}\n" ++ Pad ++ "}\n")
                            end;
                        false ->
                            (Pad ++ "const auto " ++ Kv ++ " = " ++ Kstr ++ ";\n" ++ Pad ++ "if (al_is_int(" ++ Kv ++ ")) {\n" ++ Pad1 ++ "switch (al_int(" ++ Kv ++ ")) {\n" ++ xar_cpp_render_switch_clauses_opt(
    IntCls,
    Mode,
    al_wrap((Lvl + 2)),
    Env2,
    Stbl,
    true,
    MultiRet,
    nil,
    true,
    nil
) ++ Pad1 ++ "}\n" ++ Pad ++ "}\n" ++ case al_truthy(HasDef) of
    true -> xar_cpp_render_stmts(DefBody, Mode, Lvl, Env2, Stbl, MultiRet, nil);
    false -> xar_cpp_emit_nil_fallback(Mode, Lvl, Env2, Stbl, MultiRet)
end)
                    end
            end;
        false -> (Pad ++ "const auto " ++ Kv ++ " = " ++ Kstr ++ ";\n" ++ xar_cpp_render_case_if_clauses(Kv, Clauses, Mode, Lvl, Env2, Stbl, true, MultiRet, nil))
    end.

%% Render `(match ...)` in C++20 by binding the scrutinee once by value (`const auto`) and emitting `std::get_if`/`al_get_if` chains.
xar_cpp_render_match_stmt(Scrut, Clauses, Mode, Lvl, Env, Stbl, MultiRet) ->
    Pad = xar_cpp_indent(Lvl),
    Sstr = xar_indent_cont(xar_cpp_render_expr(Scrut, Env, Stbl), Pad),
    IsAdt = xar_match_adt_in_p(Clauses, Env, Stbl),
    {values, Mv, Env2} = xar_cpp_env_alloc(xar_m, Env),
    Slt = case (is_atom(Scrut) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__cpp_ltype_" ++ Sstr), Stbl, nil);
        false -> nil
    end,
    Stbl1 = case is_list(Slt) of
        true -> al_put(Stbl, ("__cpp_ltype_" ++ Mv), Slt);
        false -> Stbl
    end,
    Stbl2 = case ((not (Stbl1 =:= nil orelse Stbl1 =:= [])) andalso
        al_truthy(xar_cpp_expr_is_list_p(Scrut, Env, Stbl))) of
        true -> al_put(Stbl1, ("__cpp_is_list_" ++ Mv), true);
        false -> Stbl1
    end,
    Mstr = xar_cpp_render_match_clauses(Mv, Clauses, Mode, Lvl, Env2, Stbl2, IsAdt, MultiRet),
    BindS = case (not al_truthy(xar_str_contains_p(Mstr, Mv))) of
        true -> (Pad ++ "(void)(" ++ Sstr ++ ");\n");
        false -> (Pad ++ "const auto " ++ Mv ++ " = " ++ Sstr ++ ";\n")
    end,
    (BindS ++ Mstr).

%% Render `(recv-match ...)` in C++20 using `al_recv()` or `al_recv_timeout(...)`.
xar_cpp_render_recv_match_stmt(Clauses, Mode, Lvl, Env, Stbl, MultiRet) ->
    {values, Pcls, HasAfter, ToE, Abody} = xar_split_recv_clauses(Clauses, nil),
    Pad = xar_cpp_indent(Lvl),
    IsAdt = xar_match_adt_in_p(Pcls, Env, Stbl),
    case (not al_truthy(HasAfter)) of
        true ->
            {values, Mv, Env2} = xar_cpp_env_alloc(xar_msg, Env),
            (Pad ++ "const auto " ++ Mv ++ " = al_recv(); // recv-match\n" ++ case (Pcls =:= nil orelse Pcls =:= []) of
    true -> xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, MultiRet);
    false -> xar_cpp_render_match_clauses(Mv, Pcls, Mode, Lvl, Env2, Stbl, IsAdt, MultiRet)
end);
        false ->
            {values, Msgv, Env1} = xar_cpp_env_alloc(xar_msg, Env),
            {values, Mv_1, Env2_1} = xar_cpp_env_alloc(xar_m, Env1),
            Tstr = xar_cpp_render_expr(ToE, Env, Stbl),
            Pad1 = xar_cpp_indent(al_wrap((Lvl + 1))),
            Astr = xar_cpp_render_stmts(Abody, Mode, al_wrap((Lvl + 1)), Env1, Stbl, MultiRet, nil),
            Mstr = case (Pcls =:= nil orelse Pcls =:= []) of
                true -> xar_cpp_emit_nil_fallback(Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet);
                false -> xar_cpp_render_match_clauses(Mv_1, Pcls, Mode, al_wrap((Lvl + 1)), Env2_1, Stbl, IsAdt, MultiRet)
            end,
            (Pad ++ "const auto " ++ Msgv ++ " = al_recv_timeout(" ++ Tstr ++ "); // recv-match\n" ++ Pad ++ "if (al_is_null(" ++ Msgv ++ ")) {\n" ++ Astr ++ Pad ++ "} else {\n" ++ case (Pcls =:= nil orelse Pcls =:= []) of
    true -> "";
    false -> (Pad1 ++ "const auto " ++ Mv_1 ++ " = al_at_c<1>(" ++ Msgv ++ ");\n")
end ++ Mstr ++ Pad ++ "}\n")
    end.

%% Render a sequence of Alien body forms into C++20 statements in `ret`, `ret-typed`, or `void` mode.
xar_cpp_render_stmts(Stmts, Mode, Lvl, Env, Stbl, MultiRet, Acc) ->
    case (Stmts =:= nil orelse Stmts =:= []) of
        true -> bytes_concat(lists:reverse(al_cons(xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, MultiRet), Acc)));
        false ->
            Cur = al_car(Stmts),
            Rem = al_cdr(Stmts),
            case (is_list(Rem) andalso Rem =/= []) of
                true -> S1 = case al_truthy(xar_stmt_needs_block_p(Cur, true)) of
                    true ->
                        Pad = xar_cpp_indent(Lvl),
                        (Pad ++ "{\n" ++ xar_cpp_render_stmts([Cur], "void", al_wrap((Lvl + 1)), Env, Stbl, nil, nil) ++ Pad ++ "}\n");
                    false -> xar_cpp_render_stmts([Cur], "void", Lvl, Env, Stbl, nil, nil)
                end,
                xar_cpp_render_stmts(Rem, Mode, Lvl, Env, Stbl, MultiRet, al_cons(S1, Acc));
                false -> case ((is_list(Cur) andalso Cur =/= []) andalso is_atom(al_car(Cur))) of
                    true -> Hn = al_str(al_car(Cur)),
                    Args = al_cdr(Cur),
                    case (Hn =:= "progn") of
                        true -> case (Args =:= nil orelse Args =:= []) of
                            true -> bytes_concat(lists:reverse(al_cons(xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, MultiRet), Acc)));
                            false -> xar_cpp_render_stmts(Args, Mode, Lvl, Env, Stbl, MultiRet, Acc)
                        end;
                        false -> case (Hn =:= "with-arena") of
                            true -> Pad_1 = xar_cpp_indent(Lvl),
                            Cbody = case (Args =:= nil orelse Args =:= []) of
                                true -> [nil];
                                false -> Args
                            end,
                            bytes_concat(lists:reverse(al_cons((Pad_1 ++ "// with-arena\n" ++ xar_cpp_render_stmts(Cbody, Mode, Lvl, Env, Stbl, MultiRet, nil)), Acc)));
                            false -> case (al_truthy(xar_str_eq2(Hn, "let", "par-let")) andalso (is_list(Args) andalso Args =/= [])) of
                                true -> Bnds = al_car(Args),
                                Body = case al_null(al_cdr(Args)) of
                                    true -> [nil];
                                    false -> al_cdr(Args)
                                end,
                                IsPar = (Hn =:= "par-let"),
                                Pad_2 = xar_cpp_indent(Lvl),
                                case (not al_truthy(xar_proper_list_p(Bnds))) of
                                    true -> xar_cpp_render_stmts(Body, Mode, Lvl, Env, Stbl, MultiRet, Acc);
                                    false ->
                                        {values, Pbnds, Env2, Stbl2} = xar_cpp_let_prep_loop(Bnds, Body, Env, Env, Stbl, nil),
                                        Cmt = case al_truthy(IsPar) of
                                            true -> (Pad_2 ++ "// par-let\n");
                                            false -> ""
                                        end,
                                        Bstr = (Cmt ++ xar_cpp_emit_let_bnds(Pbnds, Lvl, nil)),
                                        xar_cpp_render_stmts(Body, Mode, Lvl, Env2, Stbl2, MultiRet, al_cons(Bstr, Acc))
                                end;
                                false -> case ((Hn =:= "let*") andalso (is_list(Args) andalso Args =/= [])) of
                                    true -> Bnds_1 = al_car(Args),
                                    Body_1 = case al_null(al_cdr(Args)) of
                                        true -> [nil];
                                        false -> al_cdr(Args)
                                    end,
                                    case (not al_truthy(xar_proper_list_p(Bnds_1))) of
                                        true -> xar_cpp_render_stmts(Body_1, Mode, Lvl, Env, Stbl, MultiRet, Acc);
                                        false ->
                                            {values, Env2_1, Stbl2_1, Bstr_1} = xar_cpp_letstar_emit_loop(Bnds_1, Body_1, Lvl, Env, Stbl, nil),
                                            xar_cpp_render_stmts(Body_1, Mode, Lvl, Env2_1, Stbl2_1, MultiRet, al_cons(Bstr_1, Acc))
                                    end;
                                    false -> case (al_truthy(xar_str_eq2(Hn, "mv-let", "bind")) andalso
                                        (is_list(Args) andalso Args =/= []) andalso
                                        al_pairp(al_cdr(Args))) of
                                        true -> Vars = al_car(Args),
                                        Prod = al_car(al_cdr(Args)),
                                        Body_2 = case al_null(al_cdr(al_cdr(Args))) of
                                            true -> [nil];
                                            false -> al_cdr(al_cdr(Args))
                                        end,
                                        {values, Env2_2, Stbl2_2, Bstr_2} = xar_cpp_emit_mvlet(Vars, Prod, Lvl, Env, Stbl),
                                        xar_cpp_render_stmts(Body_2, Mode, Lvl, Env2_2, Stbl2_2, MultiRet, al_cons(Bstr_2, Acc));
                                        false -> case (Hn =:= "if") of
                                            true -> N = xar_proper_list_len(Args),
                                            case (N < 2) of
                                                true -> bytes_concat(lists:reverse(al_cons(xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, MultiRet), Acc)));
                                                false ->
                                                    Tst = al_car(Args),
                                                    Thn = al_car(al_cdr(Args)),
                                                    Els = case (N >= 3) of
                                                        true -> al_car(al_cdr(al_cdr(Args)));
                                                        false -> nil
                                                    end,
                                                    S = xar_cpp_render_if_chain(Tst, Thn, Els, Mode, Lvl, Env, Stbl, true, MultiRet, nil),
                                                    bytes_concat(lists:reverse(al_cons(S, Acc)))
                                            end;
                                            false -> case (Hn =:= "cond") of
                                                true -> bytes_concat(lists:reverse(al_cons(xar_cpp_render_cond_chain(Args, Mode, Lvl, Env, Stbl, true, MultiRet, nil), Acc)));
                                                false -> case (Hn =:= "->>") of
                                                    true -> xar_cpp_render_stmts([xar_desugar_thread(Args, Env)], Mode, Lvl, Env, Stbl, MultiRet, Acc);
                                                    false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                                                        true -> bytes_concat(lists:reverse(al_cons(xar_cpp_render_case_stmt(al_car(Args), al_cdr(Args), Mode, Lvl, Env, Stbl, MultiRet), Acc)));
                                                        false -> case ((Hn =:= "match") andalso (is_list(Args) andalso Args =/= [])) of
                                                            true -> bytes_concat(lists:reverse(al_cons(xar_cpp_render_match_stmt(al_car(Args), al_cdr(Args), Mode, Lvl, Env, Stbl, MultiRet), Acc)));
                                                            false -> case ((Hn =:= "recv-match") andalso (is_list(Args) andalso Args =/= [])) of
                                                                true -> bytes_concat(lists:reverse(al_cons(xar_cpp_render_recv_match_stmt(Args, Mode, Lvl, Env, Stbl, MultiRet), Acc)));
                                                                false -> case (Hn =:= "error") of
                                                                    true -> Pad_3 = xar_cpp_indent(Lvl),
                                                                    Vals = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
                                                                    ArgS = al_list_head_or(Vals, "\"error\""),
                                                                    bytes_concat(lists:reverse(al_cons((Pad_3 ++ "throw std::runtime_error(al_str(" ++ ArgS ++ "));\n"), Acc)));
                                                                    false -> case ((Hn =:= "setq") andalso (xar_proper_list_len(Args) =:= 2) andalso is_atom(al_car(Args))) of
                                                                        true -> Pad_4 = xar_cpp_indent(Lvl),
                                                                        Vnm = xar_cpp_env_lookup(al_str(al_car(Args)), Env, Stbl),
                                                                        Val = xar_indent_cont(xar_cpp_render_expr(al_car(al_cdr(Args)), Env, Stbl), Pad_4),
                                                                        Asgn = (Pad_4 ++ Vnm ++ " = " ++ Val ++ ";\n"),
                                                                        Tail = case (Mode =:= "void") of
                                                                            true -> "";
                                                                            false -> (Pad_4 ++ "return " ++ Vnm ++ ";\n")
                                                                        end,
                                                                        bytes_concat(lists:reverse(al_cons((Asgn ++ Tail), Acc)));
                                                                        false -> case ((Hn =:= "while") andalso (is_list(Args) andalso Args =/= [])) of
                                                                            true -> Pad_5 = xar_cpp_indent(Lvl),
                                                                            Cstr = xar_indent_cont(xar_cpp_strip_outer_parens(xar_cpp_render_cond(al_car(Args), Env, Stbl)), Pad_5),
                                                                            Bstr_3 = xar_cpp_render_stmts(al_cdr(Args), "void", al_wrap((Lvl + 1)), Env, Stbl, nil, nil),
                                                                            LoopS = (Pad_5 ++ "while (" ++ Cstr ++ ") {\n" ++ Bstr_3 ++ Pad_5 ++ "}\n"),
                                                                            Tail_1 = case (Mode =:= "void") of
                                                                                true -> "";
                                                                                false -> xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, MultiRet)
                                                                            end,
                                                                            bytes_concat(lists:reverse(al_cons((LoopS ++ Tail_1), Acc)));
                                                                            false -> case (Hn =:= "catch-return") of
                                                                                true -> Pad_6 = xar_cpp_indent(Lvl),
                                                                                Cap = xar_cpp_cap_ref(Stbl),
                                                                                Cbody_1 = case (Args =:= nil orelse Args =:= []) of
                                                                                    true -> [nil];
                                                                                    false -> Args
                                                                                end,
                                                                                StblAny = al_put(xar_cpp_stbl_in_fn(Stbl), "__cpp_cur_ret_ty", nil),
                                                                                Bstr_4 = xar_cpp_render_stmts(Cbody_1, "ret", al_wrap((Lvl + 1)), Env, StblAny, nil, nil),
                                                                                Call = ("al_catch_return(" ++ Cap ++ "() -> AlVal {\n" ++ Bstr_4 ++ Pad_6 ++ "})"),
                                                                                bytes_concat(lists:reverse(al_cons(xar_cpp_emit_ret_str(Call, Mode, Lvl, MultiRet), Acc)));
                                                                                false -> case (Hn =:= "return-val") of
                                                                                    true -> Pad_7 = xar_cpp_indent(Lvl),
                                                                                    Vstr = case (Args =:= nil orelse Args =:= []) of
                                                                                        true -> "nullptr";
                                                                                        false -> xar_indent_cont(xar_cpp_render_expr(al_car(Args), Env, Stbl), Pad_7)
                                                                                    end,
                                                                                    bytes_concat(lists:reverse(al_cons((Pad_7 ++ "al_return_val(" ++ Vstr ++ ");\n"), Acc)));
                                                                                    false -> case (Hn =:= "values") of
                                                                                        true -> RtyCur = case ((not al_truthy(MultiRet)) orelse (Stbl =:= nil orelse Stbl =:= [])) of
                                                                                            true -> nil;
                                                                                            false -> xar_cpp_resolve_alias(maps:get("__cpp_cur_ret_ty", Stbl, nil), Env, Stbl)
                                                                                        end,
                                                                                        TupEts = xar_cpp_tuple_elem_tys(RtyCur),
                                                                                        Vals_1 = case (al_truthy(MultiRet) andalso (not (TupEts =:= nil orelse TupEts =:= []))) of
                                                                                            true -> xar_cpp_render_tuple_args(Args, TupEts, Env, Stbl, nil);
                                                                                            false -> xar_cpp_render_expr_list(Args, Env, Stbl, nil)
                                                                                        end,
                                                                                        N_1 = xar_proper_list_len(Vals_1),
                                                                                        Pad_8 = xar_cpp_indent(Lvl),
                                                                                        case (Mode =:= "void") of
                                                                                            true -> bytes_concat(lists:reverse(al_cons((Pad_8 ++ "(void)al_values(" ++ xar_indent_cont(string_join(Vals_1, ", "), Pad_8) ++ ");\n"), Acc)));
                                                                                            false -> case (N_1 =:= 0) of
                                                                                                true -> bytes_concat(lists:reverse(al_cons(xar_cpp_emit_nil_fallback(Mode, Lvl, Env, Stbl, MultiRet), Acc)));
                                                                                                false -> case (N_1 =:= 1) of
                                                                                                    true -> bytes_concat(lists:reverse(al_cons((Pad_8 ++ "return " ++ xar_indent_cont(al_car(Vals_1), Pad_8) ++ ";\n"), Acc)));
                                                                                                    false -> case al_truthy(MultiRet) of
                                                                                                        true -> bytes_concat(lists:reverse(al_cons((Pad_8 ++ "return std::make_tuple(" ++ xar_indent_cont(string_join(Vals_1, ", "), Pad_8) ++ ");\n"), Acc)));
                                                                                                        false -> bytes_concat(lists:reverse(al_cons((Pad_8 ++ "return al_values(" ++ xar_indent_cont(string_join(Vals_1, ", "), Pad_8) ++ ");\n"), Acc)))
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end;
                                                                                        false -> Estr = case (Mode =:= "void") of
                                                                                            true -> xar_cpp_render_expr(Cur, Env, Stbl);
                                                                                            false -> xar_cpp_render_ret_expr(Cur, Env, Stbl)
                                                                                        end,
                                                                                        bytes_concat(lists:reverse(al_cons(xar_cpp_emit_ret_str(Estr, Mode, Lvl, MultiRet), Acc)))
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
                    false -> Estr_1 = case (Mode =:= "void") of
                        true -> xar_cpp_render_expr(Cur, Env, Stbl);
                        false -> xar_cpp_render_ret_expr(Cur, Env, Stbl)
                    end,
                    bytes_concat(lists:reverse(al_cons(xar_cpp_emit_ret_str(Estr_1, Mode, Lvl, MultiRet), Acc)))
                end
            end
    end.

%% Extract raw parameter name strings matching `xar-cpp-bind-params-loop` order (its `&rest` tail binds one name, macro or not) for unused-parameter detection.
xar_cpp_raw_param_names_loop(Ps, IsMacro, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((is_list(Ps) andalso Ps =/= []) andalso
            is_atom(al_car(Ps)) andalso
            (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> case al_pairp(al_cdr(Ps)) of
                true ->
                    {values, Sym, _Ht, _Ty, _Hp, _Pr} = xar_split_typed_param(al_car(al_cdr(Ps))),
                    lists:reverse(al_cons(case is_atom(Sym) of
    true -> al_str(Sym);
    false -> "_"
end, Acc));
                false -> lists:reverse(Acc)
            end;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> {values, Sym_1, _Ht_1, _Ty_1, _Hp_1, _Pr_1} = xar_split_typed_param(al_car(Ps)),
                xar_cpp_raw_param_names_loop(
                    al_cdr(Ps),
                    IsMacro,
                    al_cons(case is_atom(Sym_1) of
                        true -> al_str(Sym_1);
                        false -> "_"
                    end, Acc)
                );
                false -> case is_atom(Ps) of
                    true -> lists:reverse(al_cons(al_str(Ps), Acc));
                    false -> lists:reverse(Acc)
                end
            end
        end
    end.

%% Check whether any type expression in a list mentions a template parameter in `tpset`.
% -spec xar_ty_list_mentions_tpset_p(any(), any()) -> boolean().
xar_ty_list_mentions_tpset_p(Xs, Tpset) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xar_ty_mentions_tpset_p(al_car(Xs), Tpset)) of
            true -> true;
            false -> xar_ty_list_mentions_tpset_p(al_cdr(Xs), Tpset)
        end
    end.

%% Check whether a raw type expression mentions any template type parameter in `tpset`, used by
%% C++20 to wrap generic `std::function<...>` parameters in `std::type_identity_t<...>` so lambdas
%% do not block template argument deduction.
% -spec xar_ty_mentions_tpset_p(any(), any()) -> boolean().
xar_ty_mentions_tpset_p(Ty, Tpset) ->
    case (Tpset =:= nil orelse Tpset =:= []) of
        true -> nil;
        false -> case is_atom(Ty) of
            true -> {values, _Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
            maps:is_key(Nm, Tpset);
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
                true -> {values, _Isb_1, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
                case al_truthy(xar_str_eq2(Hn, "fn", "function")) of
                    true ->
                        Args = al_cdr(Ty),
                        case case (is_list(Args) andalso Args =/= []) of
                            true ->
                                xar_ty_list_mentions_tpset_p(al_car(Args), Tpset);
                            false -> nil
                        end of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case (is_list(Args) andalso Args =/= []) of
                                    true ->
                                        case al_pairp(al_cdr(Args)) of
                                            true ->
                                                xar_ty_mentions_tpset_p(al_car(al_cdr(Args)), Tpset);
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                        end;
                    false -> xar_ty_list_mentions_tpset_p(al_cdr(Ty), Tpset)
                end;
                false -> case (is_list(Ty) andalso Ty =/= []) of
                    true -> xar_ty_list_mentions_tpset_p(Ty, Tpset);
                    false -> nil
                end
            end
        end
    end.

%% Render a C++20 parameter type, wrapping `std::function<...>` in `std::type_identity_t<...>` when
%% it references an enclosing template parameter so callers can pass lambdas directly.
% -spec xar_cpp_render_param_type(any(), any(), any(), any()) -> string().
xar_cpp_render_param_type(Ty, Kw, Env, Stbl) ->
    Base = xar_cpp_render_type(Ty, Kw, Env, Stbl),
    Tpset = xar_eff_tpset(nil, Stbl),
    case (al_truthy(xar_ty_is_fn_p(Ty)) andalso
        (not (Tpset =:= nil orelse Tpset =:= [])) andalso
        al_truthy(xar_ty_mentions_tpset_p(Ty, Tpset))) of
        true -> ("std::type_identity_t<" ++ Base ++ ">");
        false -> Base
    end.

%% Bind function or lambda parameters into C++20 scope, emitting `auto` for untyped params, typed
%% C++20 names when annotated, and the per-element type of a `&rest` tail its `std::vector<T>`
%% parameter is built from.
xar_cpp_bind_params_loop(Ps, IsMacro, Env, Stbl, AccN, AccT, AccP, AccU) ->
    Kw = xar_env_kw(Env),
    case (Ps =:= nil orelse Ps =:= []) of
        true -> {values, lists:reverse(AccN), lists:reverse(AccT), nil, lists:reverse(AccP), lists:reverse(AccU), Env};
        false -> case ((is_list(Ps) andalso Ps =/= []) andalso
            is_atom(al_car(Ps)) andalso
            (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> case al_pairp(al_cdr(Ps)) of
                true ->
                    {values, Sym, HasTy, Ty, HasPred, Pred} = xar_split_typed_param(al_car(al_cdr(Ps))),
                    {values, Nm, Env2} = xar_cpp_env_alloc_wild(Sym, Env),
                    Tys = case al_truthy(HasTy) of
                        true -> xar_cpp_render_type(xar_rest_elem_ty(Ty, Env, Stbl), Kw, Env, Stbl);
                        false -> "AlVal"
                    end,
                    NaccP = case al_truthy(HasPred) of
                        true -> al_cons(Pred, AccP);
                        false -> AccP
                    end,
                    {values, lists:reverse(al_cons(Nm, AccN)), lists:reverse(al_cons(Tys, AccT)), true, lists:reverse(NaccP), lists:reverse(AccU), Env2};
                false -> {values, lists:reverse(AccN), lists:reverse(AccT), nil, lists:reverse(AccP), lists:reverse(AccU), Env}
            end;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> {values, Sym_1, HasTy_1, Ty_1, HasPred_1, Pred_1} = xar_split_typed_param(al_car(Ps)),
                {values, Nm_1, Env2_1} = xar_cpp_env_alloc_wild(Sym_1, Env),
                Tys_1 = case al_truthy(HasTy_1) of
                    true -> xar_cpp_render_param_type(Ty_1, Kw, Env, Stbl);
                    false -> "auto"
                end,
                NaccP_1 = case al_truthy(HasPred_1) of
                    true -> al_cons(Pred_1, AccP);
                    false -> AccP
                end,
                NaccU = case (al_truthy(HasTy_1) andalso al_truthy(xar_ty_is_unique_p(Ty_1))) of
                    true -> al_cons((Nm_1 ++ ": " ++ al_str(Ty_1)), AccU);
                    false -> AccU
                end,
                xar_cpp_bind_params_loop(
                    al_cdr(Ps),
                    IsMacro,
                    Env2_1,
                    Stbl,
                    al_cons(Nm_1, AccN),
                    al_cons(Tys_1, AccT),
                    NaccP_1,
                    NaccU
                );
                false -> case is_atom(Ps) of
                    true -> {values, Nm_2, Env2_2} = xar_cpp_env_alloc_wild(Ps, Env),
                    {values, lists:reverse(al_cons(Nm_2, AccN)), lists:reverse(al_cons("auto", AccT)), IsMacro, lists:reverse(AccP), lists:reverse(AccU), Env2_2};
                    false -> {values, lists:reverse(AccN), lists:reverse(AccT), nil, lists:reverse(AccP), lists:reverse(AccU), Env}
                end
            end
        end
    end.

%% Bind a parameter list in a fresh local used-set and merge those few param names into `top-used` (O(|params|) instead of O(|globals|)).
xar_cpp_bind_params(Params, IsMacro, Env0, Stbl) ->
    TopUsed = xar_env_used(Env0),
    ParamEnv0 = xar_env_with_used(Env0, #{}),
    {values, Pnames, Ptypes, HasRest, Preqs, UniqPs, Env1Raw} = xar_cpp_bind_params_loop(Params, IsMacro, ParamEnv0, Stbl, nil, nil, nil, nil),
    Env1 = xar_env_with_used(Env1Raw, xar_merge_used_loop(maps:keys(xar_env_used(Env1Raw)), TopUsed)),
    {values, Pnames, Ptypes, HasRest, Preqs, UniqPs, Env1}.

%% Record rendered C++20 parameter types in `stbl` so `match` knows static `std::variant` and struct scrutinees.
xar_cpp_record_param_types(Pnames, Ptypes, Stbl) ->
    case ((Pnames =:= nil orelse Pnames =:= []) orelse (Ptypes =:= nil orelse Ptypes =:= [])) of
        true -> Stbl;
        false ->
            Nm = al_car(Pnames),
            Ty = al_car(Ptypes),
            xar_cpp_record_param_types(
                al_cdr(Pnames),
                al_cdr(Ptypes),
                case (is_list(Ty) andalso (not (Nm =:= "_"))) of
                    true ->
                        case ((Ty =:= "AlVal") orelse (Ty =:= "auto")) of
                            true -> al_put(Stbl, ("__cpp_vty_" ++ Nm), Ty);
                            false -> al_put(al_put(Stbl, ("__cpp_ltype_" ++ Nm), Ty), ("__cpp_vty_" ++ Nm), Ty)
                        end;
                    false -> Stbl
                end
            )
    end.

%% Record which bound parameters have static Alien `list` types (including `&rest` tails) so `(null xs)` distinguishes empty lists from empty vectors.
xar_cpp_record_param_lists(Pnames, RawParams, IsMacro, Env, Stbl) ->
    case ((Pnames =:= nil orelse Pnames =:= []) orelse (RawParams =:= nil orelse RawParams =:= [])) of
        true -> Stbl;
        false -> case ((is_list(RawParams) andalso RawParams =/= []) andalso
            is_atom(al_car(RawParams)) andalso
            (string:lowercase(al_str(al_car(RawParams))) =:= "&rest")) of
            true -> Nm = al_car(Pnames),
            case (Nm =:= "_") of
                true -> Stbl;
                false -> al_put(Stbl, ("__cpp_is_list_" ++ Nm), true)
            end;
            false -> case (is_list(RawParams) andalso RawParams =/= []) of
                true -> {values, _Sym, HasTy, Ty, _Hp, _Pr} = xar_split_typed_param(al_car(RawParams)),
                Nm_1 = al_car(Pnames),
                St2 = case ((not (Nm_1 =:= "_")) andalso
                    al_truthy(HasTy) andalso
                    al_truthy(xar_cpp_alien_ty_is_list_p(Ty, Env, Stbl))) of
                    true -> al_put(Stbl, ("__cpp_is_list_" ++ Nm_1), true);
                    false -> Stbl
                end,
                xar_cpp_record_param_lists(al_cdr(Pnames), al_cdr(RawParams), IsMacro, Env, St2);
                false -> case (is_atom(RawParams) andalso al_truthy(IsMacro)) of
                    true -> Nm_2 = al_car(Pnames),
                    case (Nm_2 =:= "_") of
                        true -> Stbl;
                        false -> al_put(Stbl, ("__cpp_is_list_" ++ Nm_2), true)
                    end;
                    false -> Stbl
                end
            end
        end
    end.

%% Format bound parameter names and C++20 types for forward prototypes, collecting a variadic `&rest`
%% tail into one `const std::vector<T>& nm` parameter (`T` is `AlVal` when the tail is untyped) and
%% emitting unnamed types for `_`.
xar_cpp_fmt_params(Pnames, Ptypes, HasRest, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            Nm = al_car(Pnames),
            Ty = al_car(Ptypes),
            IsLast = al_null(al_cdr(Pnames)),
            RestTy = case ((Ty =:= nil orelse Ty =:= []) orelse (Ty =:= "auto")) of
                true -> "AlVal";
                false -> Ty
            end,
            Entry = case (al_truthy(HasRest) andalso al_truthy(IsLast)) of
                true -> ("const std::vector<" ++ RestTy ++ ">&" ++ case (Nm =:= "_") of
    true -> "";
    false -> (" " ++ Nm)
end);
                false -> case (Nm =:= "_") of
                    true -> Ty;
                    false -> (Ty ++ " " ++ Nm)
                end
            end,
            xar_cpp_fmt_params(al_cdr(Pnames), al_cdr(Ptypes), HasRest, al_cons(Entry, Acc))
    end.

%% Format parameter declarations for function/lambda definitions, marking unused parameters `[[maybe_unused]]` for `-Werror=unused-parameter` and keeping the typed `&rest` element type the prototype declares.
xar_cpp_fmt_params_def_loop(Pnames, Ptypes, Raws, HasRest, UsedSyms, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            Nm = al_car(Pnames),
            Ty = al_car(Ptypes),
            Raw = case (is_list(Raws) andalso Raws =/= []) of
                true -> al_car(Raws);
                false -> "_"
            end,
            RemR = case (is_list(Raws) andalso Raws =/= []) of
                true -> al_cdr(Raws);
                false -> nil
            end,
            IsLast = al_null(al_cdr(Pnames)),
            RestTy = case ((Ty =:= nil orelse Ty =:= []) orelse (Ty =:= "auto")) of
                true -> "AlVal";
                false -> Ty
            end,
            IsUnused = ((not (Nm =:= "_")) andalso
                (not (UsedSyms =:= nil orelse UsedSyms =:= [])) andalso
                (not maps:is_key(Raw, UsedSyms))),
            Mu = case al_truthy(IsUnused) of
                true -> "[[maybe_unused]] ";
                false -> ""
            end,
            Entry = case (al_truthy(HasRest) andalso al_truthy(IsLast)) of
                true -> (case (Nm =:= "_") of
    true -> "";
    false -> Mu
end ++ "const std::vector<" ++ RestTy ++ ">&" ++ case (Nm =:= "_") of
    true -> "";
    false -> (" " ++ Nm)
end);
                false -> case (Nm =:= "_") of
                    true -> Ty;
                    false -> (Mu ++ Ty ++ " " ++ Nm)
                end
            end,
            xar_cpp_fmt_params_def_loop(
                al_cdr(Pnames),
                al_cdr(Ptypes),
                RemR,
                HasRest,
                UsedSyms,
                al_cons(Entry, Acc)
            )
    end.

%% Format function or lambda definition parameters with `[[maybe_unused]]` on parameters absent from `used-syms`.
xar_cpp_fmt_params_def(Pnames, Ptypes, RawParams, HasRest, UsedSyms, IsMacro) ->
    Raws = xar_cpp_raw_param_names_loop(RawParams, IsMacro, nil),
    xar_cpp_fmt_params_def_loop(Pnames, Ptypes, Raws, HasRest, UsedSyms, nil).

%% Emit `al_assert(..., kind);` statements for function `requires` preconditions or `ensures` postconditions.
xar_cpp_render_contract_asserts(Exprs, Kind, Env, Stbl, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Es = xar_cpp_render_cond(al_car(Exprs), Env, Stbl),
            Line = ("  al_assert(" ++ Es ++ ", \"" ++ Kind ++ "\");\n"),
            xar_cpp_render_contract_asserts(al_cdr(Exprs), Kind, Env, Stbl, al_cons(Line, Acc))
    end.

%% Emit C++20 `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts.
xar_cpp_render_contract_comments(Exprs, Kind, Env, Stbl, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Es = xar_cpp_sanitize_comment(xar_cpp_render_expr(al_car(Exprs), Env, Stbl), nil),
            Line = ("  // " ++ Kind ++ ": " ++ Es ++ "\n"),
            xar_cpp_render_contract_comments(al_cdr(Exprs), Kind, Env, Stbl, al_cons(Line, Acc))
    end.

%% Inspect a list of `cond`/`case`/`match` clauses for a multi-value `(values ...)` tail arity >= 2.
xar_cpp_clauses_values_arity(Clauses, IsMatch) ->
    case (not (is_list(Clauses) andalso Clauses =/= [])) of
        true -> 0;
        false ->
            Cl = al_car(Clauses),
            A = case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> 0;
                false -> case al_truthy(IsMatch) of
                    true -> {values, _P, _Hg, _G, B} = xar_split_match_clause(Cl),
                    xar_cpp_body_values_arity(B);
                    false -> case al_pairp(al_cdr(Cl)) of
                        true -> xar_cpp_body_values_arity(al_cdr(Cl));
                        false -> 0
                    end
                end
            end,
            case (A >= 2) of
                true -> A;
                false -> xar_cpp_clauses_values_arity(al_cdr(Clauses), IsMatch)
            end
    end.

%% Inspect a single expression in tail position to infer multi-return `(values ...)` arity (including `cond`/`case`/`match`).
xar_cpp_expr_values_arity(E) ->
    case (not ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E)))) of
        true -> 0;
        false ->
            Hn = al_str(al_car(E)),
            Args = al_cdr(E),
            case (Hn =:= "values") of
                true -> xar_proper_list_len(Args);
                false -> case ((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) of
                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                        true -> xar_cpp_body_values_arity(al_cdr(Args));
                        false -> 0
                    end;
                    false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                        true -> case ((is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args)) andalso
                            al_pairp(al_cdr(al_cdr(Args)))) of
                            true -> xar_cpp_body_values_arity(al_cdr(al_cdr(Args)));
                            false -> 0
                        end;
                        false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena")) of
                            true -> xar_cpp_body_values_arity(Args);
                            false -> case ((Hn =:= "if") andalso (xar_proper_list_len(Args) >= 2)) of
                                true -> A1 = xar_cpp_expr_values_arity(al_car(al_cdr(Args))),
                                case (A1 >= 2) of
                                    true -> A1;
                                    false -> case al_pairp(al_cdr(al_cdr(Args))) of
                                        true -> xar_cpp_expr_values_arity(al_car(al_cdr(al_cdr(Args))));
                                        false -> 0
                                    end
                                end;
                                false -> case (Hn =:= "cond") of
                                    true -> xar_cpp_clauses_values_arity(Args, nil);
                                    false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                                        true -> xar_cpp_clauses_values_arity(al_cdr(Args), nil);
                                        false -> case ((Hn =:= "match") andalso (is_list(Args) andalso Args =/= [])) of
                                            true -> xar_cpp_clauses_values_arity(al_cdr(Args), true);
                                            false -> 0
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated.
xar_cpp_body_values_arity(Body) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> 0;
        false -> case al_null(al_cdr(Body)) of
            true -> xar_cpp_expr_values_arity(al_car(Body));
            false -> xar_cpp_body_values_arity(al_cdr(Body))
        end
    end.

%% Render the prototype line for a C++20 function or macro, using concrete `std::tuple<AlVal, ...>` (never deduced `auto`) for inferred multi-return.
xar_cpp_render_defun_proto(Form, KindTag, Env0, Stbl) ->
    {values, _FnSym, FnRaw, Tparams0} = xar_split_fn_hdr(al_car(al_cdr(Form))),
    {values, Tparams, Evars} = xar_partition_tparams(Tparams0),
    Params = al_car(al_cdr(al_cdr(Form))),
    Rest = al_cdr(al_cdr(al_cdr(Form))),
    Kw = xar_env_kw(Env0),
    Cm = xar_env_curmod(Env0),
    FnName = xar_cpp_fn_name_for(FnRaw, Cm, Kw),
    ModCtx = xar_env_to_mod_ctx(Env0),
    case (not ((Params =:= nil orelse Params =:= []) orelse
        (is_list(Params) andalso Params =/= []) orelse
        is_atom(Params))) of
        true -> "";
        false ->
            {values, Tvars, Tpset} = xar_cpp_disambig_tparams(Tparams, Kw, Env0, Stbl, nil),
            Bounds = xar_tparam_bounds(Tparams, xar_hdr_constraints(al_car(al_cdr(Form))), nil),
            Tdecl = case al_truthy(xar_any_bounds_p(Bounds)) of
                true -> xar_cpp_tparams_decl_b(Tvars, Bounds, Stbl, Kw, nil, nil);
                false -> xar_cpp_fmt_tparams_decl_opts(Tvars, true, nil)
            end,
            Evset = case (Evars =:= nil orelse Evars =:= []) of
                true -> nil;
                false -> xar_tparam_strs_to_set(Evars, #{})
            end,
            StblTp = xar_stbl_with_evset(xar_stbl_with_tpset(Stbl, Tpset), Evset),
            {values, HasRet, RawRet, _Hc, _Cs, _Rq, _En, _Dc, Body} = xar_split_defun_parts_ev(Rest, Evset),
            {values, RetTyExpr, _Hrp, _Rpred} = case al_truthy(HasRet) of
                true -> xar_split_ret_refinement_tp(RawRet, StblTp, Tpset, ModCtx);
                false -> {values, nil, nil, nil}
            end,
            {values, Pnames, Ptypes, HasRest, _Pr, _Up, Env1} = xar_cpp_bind_params(Params, (KindTag =:= "macro"), Env0, StblTp),
            InferredMv = case al_truthy(HasRet) of
                true -> 0;
                false -> xar_cpp_body_values_arity(Body)
            end,
            RetAnn = case al_truthy(HasRet) of
                true -> xar_cpp_render_ret_type_tp(RetTyExpr, Kw, Env1, StblTp, Tpset);
                false -> case (InferredMv >= 2) of
                    true -> xar_cpp_tuple_alval_loop(InferredMv, nil);
                    false -> "AlVal"
                end
            end,
            Pstr = xar_cpp_fmt_params(Pnames, Ptypes, HasRest, nil),
            (Tdecl ++ "[[nodiscard]] " ++ RetAnn ++ " " ++ FnName ++ "(" ++ Pstr ++ ");\n")
    end.

%% Collect non-quoted symbols inside a quasiquote template matching `want` (or all when `want` is `nil`), skipping leaf atoms inline.
xar_cpp_collect_qq_refs_in(Expr, Depth, Want, Acc) ->
    case (not (is_list(Expr) andalso Expr =/= [])) of
        true -> Acc;
        false ->
            A = al_car(Expr),
            case (is_atom(A) andalso
                ((A =:= unquote) orelse (A =:= 'unquote-splicing')) andalso
                al_pairp(al_cdr(Expr))) of
                true -> case (Depth =:= 1) of
                    true -> xar_cpp_collect_form_refs_in(al_car(al_cdr(Expr)), Want, Acc);
                    false -> xar_cpp_collect_qq_refs_in(al_car(al_cdr(Expr)), al_wrap((Depth - 1)), Want, Acc)
                end;
                false -> case (is_atom(A) andalso (A =:= quasiquote) andalso al_pairp(al_cdr(Expr))) of
                    true -> xar_cpp_collect_qq_refs_in(al_car(al_cdr(Expr)), al_wrap((Depth + 1)), Want, Acc);
                    false -> case (is_list(A) andalso A =/= []) of
                        true -> xar_cpp_collect_qq_refs_in(
                            al_cdr(Expr),
                            Depth,
                            Want,
                            xar_cpp_collect_qq_refs_in(A, Depth, Want, Acc)
                        );
                        false -> xar_cpp_collect_qq_refs_in(al_cdr(Expr), Depth, Want, Acc)
                    end
                end
            end
    end.

%% Single-pass filtered symbol collector inserting referenced symbols matching `want` (or all when `nil`) into `acc`, handling leaf atoms inline.
xar_cpp_collect_form_refs_in(Expr, Want, Acc) ->
    case (is_list(Expr) andalso Expr =/= []) of
        true -> A = al_car(Expr),
        case is_atom(A) of
            true -> case (A =:= quote) of
                true -> Acc;
                false -> case (A =:= quasiquote) of
                    true -> case al_pairp(al_cdr(Expr)) of
                        true -> xar_cpp_collect_qq_refs_in(al_car(al_cdr(Expr)), 1, Want, Acc);
                        false -> Acc
                    end;
                    false -> S = al_str(A),
                    Acc1 = case (((Want =:= nil orelse Want =:= []) orelse maps:is_key(S, Want)) andalso
                        (not maps:is_key(S, Acc))) of
                        true -> al_put(Acc, S, true);
                        false -> Acc
                    end,
                    xar_cpp_collect_form_refs_in(al_cdr(Expr), Want, Acc1)
                end
            end;
            false -> case (is_list(A) andalso A =/= []) of
                true -> xar_cpp_collect_form_refs_in(al_cdr(Expr), Want, xar_cpp_collect_form_refs_in(A, Want, Acc));
                false -> xar_cpp_collect_form_refs_in(al_cdr(Expr), Want, Acc)
            end
        end;
        false -> case is_atom(Expr) of
            true -> S_1 = al_str(Expr),
            case (((Want =:= nil orelse Want =:= []) orelse maps:is_key(S_1, Want)) andalso
                (not maps:is_key(S_1, Acc))) of
                true -> al_put(Acc, S_1, true);
                false -> Acc
            end;
            false -> Acc
        end
    end.

%% Single-pass symbol collector inserting every referenced symbol name in `expr` into HAMT set `acc` (O(|expr|)).
xar_cpp_collect_form_refs(Expr, Acc) ->
    xar_cpp_collect_form_refs_in(Expr, nil, Acc).

%% Fused single-pass AST walk collecting both `(setq sym ...)` targets and referenced symbols in `want` (when non-nil).
xar_cpp_collect_muts_and_used(Expr, Want, Muts, Used) ->
    case (is_list(Expr) andalso Expr =/= []) of
        true -> A = al_car(Expr),
        case is_atom(A) of
            true -> case (A =:= quote) of
                true -> {values, Muts, Used};
                false -> case (A =:= quasiquote) of
                    true -> case ((not (Want =:= nil orelse Want =:= [])) andalso al_pairp(al_cdr(Expr))) of
                        true -> {values, Muts, xar_cpp_collect_qq_refs_in(al_car(al_cdr(Expr)), 1, Want, Used)};
                        false -> {values, Muts, Used}
                    end;
                    false -> case ((A =:= setq) andalso al_pairp(al_cdr(Expr)) andalso is_atom(al_car(al_cdr(Expr)))) of
                        true -> Sv = al_str(al_car(al_cdr(Expr))),
                        M1 = case maps:is_key(Sv, Muts) of
                            true -> Muts;
                            false -> al_put(Muts, Sv, true)
                        end,
                        U1 = case ((not (Want =:= nil orelse Want =:= [])) andalso
                            maps:is_key(Sv, Want) andalso
                            (not maps:is_key(Sv, Used))) of
                            true -> al_put(Used, Sv, true);
                            false -> Used
                        end,
                        U2 = case ((not (Want =:= nil orelse Want =:= [])) andalso
                            maps:is_key("setq", Want) andalso
                            (not maps:is_key("setq", U1))) of
                            true -> al_put(U1, "setq", true);
                            false -> U1
                        end,
                        xar_cpp_collect_muts_and_used(al_cdr(al_cdr(Expr)), Want, M1, U2);
                        false -> U1_1 = case (not (Want =:= nil orelse Want =:= [])) of
                            true ->
                                S = al_str(A),
                                case (maps:is_key(S, Want) andalso (not maps:is_key(S, Used))) of
                                    true -> al_put(Used, S, true);
                                    false -> Used
                                end;
                            false -> Used
                        end,
                        xar_cpp_collect_muts_and_used(al_cdr(Expr), Want, Muts, U1_1)
                    end
                end
            end;
            false -> case (is_list(A) andalso A =/= []) of
                true -> {values, M1_1, U1_2} = xar_cpp_collect_muts_and_used(A, Want, Muts, Used),
                xar_cpp_collect_muts_and_used(al_cdr(Expr), Want, M1_1, U1_2);
                false -> xar_cpp_collect_muts_and_used(al_cdr(Expr), Want, Muts, Used)
            end
        end;
        false -> case ((not (Want =:= nil orelse Want =:= [])) andalso is_atom(Expr)) of
            true -> S_1 = al_str(Expr),
            case (maps:is_key(S_1, Want) andalso (not maps:is_key(S_1, Used))) of
                true -> {values, Muts, al_put(Used, S_1, true)};
                false -> {values, Muts, Used}
            end;
            false -> {values, Muts, Used}
        end
    end.

%% Check whether a form is a `def`/`defun`/`def-`/`defun-local`/`defmacro` callable declaration.
xar_cpp_is_fn_or_macro_p(F) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case is_atom(al_car(F)) of
                true ->
                    case (xar_proper_list_len(F) >= 3) of
                        true ->
                            case case ((al_car(F) =:= def) orelse
                                (al_car(F) =:= defun) orelse
                                (al_car(F) =:= 'def-') orelse
                                (al_car(F) =:= 'defun-local')) of
                                true ->
                                    xar_fn_hdr_p(al_car(al_cdr(F)));
                                false -> nil
                            end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    ((al_car(F) =:= defmacro) andalso is_atom(al_car(al_cdr(F))))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Extract the raw name and kind tag of a `def`/`defmacro` form, or `nil`.
xar_cpp_fn_form_info(F) ->
    case (not al_truthy(xar_cpp_is_fn_or_macro_p(F))) of
        true -> {values, nil, nil};
        false ->
            Hn = al_car(F),
            case (Hn =:= defmacro) of
                true -> {values, al_str(al_car(al_cdr(F))), "macro"};
                false ->
                    {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    {values, Fraw, case ((Hn =:= 'def-') orelse (Hn =:= 'defun-local')) of
    true -> "local";
    false -> "pub"
end}
            end
    end.

%% Emit `struct Name;` forward declarations for surviving structs in `forms` right before function prototypes.
xar_cpp_collect_struct_fwds_loop(Forms, Idx, LastTy, Env, Stbl, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                ((al_car(F) =:= struct) orelse (al_car(F) =:= defstruct)) andalso
                al_pairp(al_cdr(F)) andalso
                (is_atom(al_car(al_cdr(F))) orelse
                    (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                true ->
                    {values, _Ssym, SnameRaw, Tparams} = xar_split_type_hdr(al_car(al_cdr(F))),
                    Kw = xar_env_kw(Env),
                    Cm = xar_env_curmod(Env),
                    Cname = xar_cpp_decl_pascal(SnameRaw, Cm, Stbl, Kw),
                    case (not (maps:get(Cname, LastTy, nil) =:= Idx)) of
                        true -> xar_cpp_collect_struct_fwds_loop(Rem, al_wrap((Idx + 1)), LastTy, Env, Stbl, Acc);
                        false ->
                            {values, Tvars, _Tpset} = xar_cpp_disambig_tparams(Tparams, Kw, Env, Stbl, [Cname]),
                            Tdecl = xar_cpp_fmt_tparams_decl(Tvars, nil),
                            xar_cpp_collect_struct_fwds_loop(
                                Rem,
                                al_wrap((Idx + 1)),
                                LastTy,
                                Env,
                                Stbl,
                                al_cons((Tdecl ++ "struct " ++ Cname ++ ";\n"), Acc)
                            )
                    end;
                false -> xar_cpp_collect_struct_fwds_loop(Rem, al_wrap((Idx + 1)), LastTy, Env, Stbl, Acc)
            end
    end.

%% Collect forward declarations and the set of forward-declared C++ function names in O(N).
xar_cpp_collect_fwd_decls_loop(Forms, Idx, LastVal, WantFns, SeenRefs, Env, Stbl, Acc, FwdSet) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true ->
            {values, case (Acc =:= nil orelse Acc =:= []) of
    true -> "";
    false -> (bytes_concat(lists:reverse(Acc)) ++ "\n")
end, FwdSet};
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            SkipSeen = ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                ((al_car(F) =:= export) orelse (al_car(F) =:= import))),
            Kw = xar_env_kw(Env),
            Cm = xar_env_curmod(Env),
            {values, Fraw, Ktag} = xar_cpp_fn_form_info(F),
            Cn = case (Fraw =:= nil orelse Fraw =:= []) of
                true -> nil;
                false -> xar_cpp_fn_name_for(Fraw, Cm, Kw)
            end,
            IsSurv = case (Fraw =:= nil orelse Fraw =:= []) of
                true -> true;
                false -> (maps:get(Cn, LastVal, nil) =:= Idx)
            end,
            NeedsFwd = case (not (Fraw =:= nil orelse Fraw =:= [])) of
                true ->
                    case al_truthy(IsSurv) of true -> maps:is_key(Fraw, SeenRefs); false -> nil end;
                false -> nil
            end,
            Proto = case al_truthy(NeedsFwd) of
                true -> xar_cpp_render_defun_proto(F, Ktag, Env, Stbl);
                false -> ""
            end,
            HasP = (al_len(Proto) > 0),
            Acc2 = case al_truthy(HasP) of
                true -> al_cons(Proto, Acc);
                false -> Acc
            end,
            Fwd2 = case al_truthy(HasP) of
                true -> al_put(FwdSet, Cn, true);
                false -> FwdSet
            end,
            Seen2 = case (al_truthy(SkipSeen) orelse (not al_truthy(IsSurv))) of
                true -> SeenRefs;
                false -> xar_cpp_collect_form_refs_in(F, WantFns, SeenRefs)
            end,
            xar_cpp_collect_fwd_decls_loop(
                Rem,
                al_wrap((Idx + 1)),
                LastVal,
                WantFns,
                Seen2,
                Env,
                Stbl,
                Acc2,
                Fwd2
            )
    end.

%% Render a top-level or namespace `def`/`defun`/`def-`/`defmacro` as a clean C++20 function or `inline const auto`.
xar_cpp_render_defun_env(Form, KindTag, Env0, Stbl) ->
    {values, _FnSym, FnRaw, Tparams0} = xar_split_fn_hdr(al_car(al_cdr(Form))),
    {values, Tparams, Evars} = xar_partition_tparams(Tparams0),
    Params = al_car(al_cdr(al_cdr(Form))),
    Rest = al_cdr(al_cdr(al_cdr(Form))),
    Kw = xar_env_kw(Env0),
    Cm = xar_env_curmod(Env0),
    FnName = xar_cpp_fn_name_for(FnRaw, Cm, Kw),
    ModCtx = xar_env_to_mod_ctx(Env0),
    FwdFns = maps:get("__cpp_fwd_fns", Stbl, nil),
    WasFwd = ((not (FwdFns =:= nil orelse FwdFns =:= [])) andalso maps:is_key(FnName, FwdFns)),
    {values, Tvars, Tpset} = xar_cpp_disambig_tparams(Tparams, Kw, Env0, Stbl, nil),
    Bounds = xar_tparam_bounds(Tparams, xar_hdr_constraints(al_car(al_cdr(Form))), nil),
    Tdecl = case al_truthy(xar_any_bounds_p(Bounds)) of
        true -> xar_cpp_tparams_decl_b(Tvars, Bounds, Stbl, Kw, nil, nil);
        false -> xar_cpp_fmt_tparams_decl_opts(Tvars, (not al_truthy(WasFwd)), nil)
    end,
    Evset = case (Evars =:= nil orelse Evars =:= []) of
        true -> nil;
        false -> xar_tparam_strs_to_set(Evars, #{})
    end,
    StblTp = xar_stbl_with_evset(xar_stbl_with_tpset(Stbl, Tpset), Evset),
    case (not ((Params =:= nil orelse Params =:= []) orelse
        (is_list(Params) andalso Params =/= []) orelse
        is_atom(Params))) of
        true -> ("inline const auto " ++ FnName ++ " = " ++ xar_cpp_render_expr(Params, Env0, Stbl) ++ ";\n\n");
        false ->
            {values, HasRet, RawRet, HasCap, CapSpec, Reqs0, Ens0, Decs, Body} = xar_split_defun_parts_ev(Rest, Evset),
            {values, RetTyExpr, HasRpred, Rpred} = case al_truthy(HasRet) of
                true -> xar_split_ret_refinement_tp(RawRet, StblTp, Tpset, ModCtx);
                false -> {values, nil, nil, nil}
            end,
            {values, Pnames, Ptypes, HasRest, ParamReqs, UniqPs, Env1} = xar_cpp_bind_params(Params, (KindTag =:= "macro"), Env0, StblTp),
            IsMac = (KindTag =:= "macro"),
            Reqs = xar_append_fast(ParamReqs, Reqs0),
            Ens = case al_truthy(HasRpred) of
                true -> al_cons(Rpred, Ens0);
                false -> Ens0
            end,
            WantPs = case (Params =:= nil orelse Params =:= []) of
                true -> nil;
                false -> xar_cpp_param_raw_set(Params, IsMac, #{})
            end,
            {values, Muts0, Used0} = xar_cpp_collect_muts_and_used(Body, WantPs, #{}, #{}),
            Muts = case (al_len(maps:keys(Muts0)) =:= 0) of
                true -> nil;
                false -> Muts0
            end,
            StblIn = al_put(al_put(xar_cpp_stbl_in_fn(StblTp), "__cpp_muts", Muts), "__cpp_cur_ret_ty", nil),
            StblFn0 = xar_cpp_record_param_types(Pnames, Ptypes, StblIn),
            StblFn = xar_cpp_record_param_lists(Pnames, Params, IsMac, Env1, StblFn0),
            InferredMv = case al_truthy(HasRet) of
                true -> 0;
                false -> xar_cpp_body_values_arity(Body)
            end,
            MultiRet = case case al_truthy(HasRet) of true -> xar_cpp_multi_ret_ty_p(RetTyExpr); false -> nil end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (InferredMv >= 2)
            end,
            RetAnn = case al_truthy(HasRet) of
                true -> xar_cpp_render_ret_type_tp(RetTyExpr, Kw, Env1, StblFn, Tpset);
                false -> case (InferredMv >= 2) of
                    true -> xar_cpp_tuple_alval_loop(InferredMv, nil);
                    false -> "AlVal"
                end
            end,
            RetMode = case ((RetAnn =:= "AlVal") orelse (al_len(RetAnn) =:= 0)) of
                true -> "ret";
                false -> "ret-typed"
            end,
            StblBody = case (RetMode =:= "ret-typed") of
                true -> al_put(StblFn, "__cpp_cur_ret_ty", RetAnn);
                false -> al_put(StblFn, "__cpp_cur_ret_ty", nil)
            end,
            UniqAll = case (al_truthy(HasRet) andalso al_truthy(xar_ty_is_unique_p(RetTyExpr))) of
                true -> xar_append_fast(UniqPs, [("-> " ++ al_str(RetTyExpr))]);
                false -> UniqPs
            end,
            CapS = case al_truthy(HasCap) of
                true -> xar_fmt_cap_spec(CapSpec);
                false -> case (not (Evars =:= nil orelse Evars =:= [])) of
                    true -> string_join(Evars, " ");
                    false -> nil
                end
            end,
            KindCmt = case (KindTag =:= "local") of
                true -> "// local\n";
                false -> case al_truthy(IsMac) of
                    true -> "// macro\n";
                    false -> ""
                end
            end,
            CapCmt = case (CapS =:= nil orelse CapS =:= []) of
                true -> "";
                false -> ("// effects: " ++ xar_cpp_sanitize_comment(CapS, nil) ++ "\n")
            end,
            UniqCmt = case (UniqAll =:= nil orelse UniqAll =:= []) of
                true -> "";
                false -> ("// !unique: " ++ xar_cpp_sanitize_comment(string_join(UniqAll, ", "), nil) ++ "\n")
            end,
            Used1 = case ((WantPs =:= nil orelse WantPs =:= []) orelse (Reqs =:= nil orelse Reqs =:= [])) of
                true -> Used0;
                false -> xar_cpp_collect_form_refs_in(Reqs, WantPs, Used0)
            end,
            Used2 = case ((WantPs =:= nil orelse WantPs =:= []) orelse (Ens =:= nil orelse Ens =:= [])) of
                true -> Used1;
                false -> xar_cpp_collect_form_refs_in(Ens, WantPs, Used1)
            end,
            UsedSyms = case ((WantPs =:= nil orelse WantPs =:= []) orelse (Decs =:= nil orelse Decs =:= [])) of
                true -> Used2;
                false -> xar_cpp_collect_form_refs_in(Decs, WantPs, Used2)
            end,
            DecS = xar_cpp_render_contract_comments(Decs, "decreases", Env1, StblFn, nil),
            ReqS = xar_cpp_render_contract_asserts(Reqs, "requires", Env1, StblFn, nil),
            Pstr = xar_cpp_fmt_params_def(Pnames, Ptypes, Params, HasRest, UsedSyms, IsMac),
            Bstr = case (Ens =:= nil orelse Ens =:= []) of
                true -> xar_cpp_render_stmts(Body, RetMode, 1, Env1, StblBody, MultiRet, nil);
                false -> case al_truthy(MultiRet) of
                    true -> (xar_cpp_render_contract_comments(Ens, "ensures", Env1, StblFn, nil) ++ xar_cpp_render_stmts(Body, RetMode, 1, Env1, StblBody, MultiRet, nil));
                    false -> {values, ResNm, EnvEns} = xar_cpp_env_alloc(result, Env1),
                    StblEns = case (is_list(RetAnn) andalso (not (RetAnn =:= "AlVal"))) of
                        true -> al_put(StblFn, ("__cpp_ltype_" ++ ResNm), RetAnn);
                        false -> StblFn
                    end,
                    ResBind = case ((is_list(Body) andalso Body =/= []) andalso
                        al_null(al_cdr(Body)) andalso
                        (not al_truthy(xar_cpp_compound_form_p(al_car(Body))))) of
                        true -> ("  const " ++ RetAnn ++ " " ++ ResNm ++ " = " ++ xar_cpp_render_ret_expr(al_car(Body), Env1, StblBody) ++ ";\n");
                        false -> ("  const " ++ RetAnn ++ " " ++ ResNm ++ " = [&]() -> " ++ RetAnn ++ " {\n" ++ xar_cpp_render_stmts(Body, RetMode, 2, Env1, StblBody, nil, nil) ++ "  }();\n")
                    end,
                    (ResBind ++ xar_cpp_render_contract_asserts(Ens, "ensures", EnvEns, StblEns, nil) ++ "  return " ++ ResNm ++ ";\n")
                end
            end,
            (KindCmt ++ CapCmt ++ UniqCmt ++ Tdecl ++ "[[nodiscard]] " ++ RetAnn ++ " " ++ FnName ++ "(" ++ Pstr ++ ") {\n" ++ DecS ++ ReqS ++ Bstr ++ "}\n\n")
    end.

%% Prepare deduplicated C++20 struct field names, constructor param names, and field types (boxing recursive/incomplete types in `AlBox<T>`).
xar_cpp_prep_struct_fields(Fields, Env, Stbl, Kw, Tpset, BoxSet, AccFn, AccPn, AccT, SeenF) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> {values, lists:reverse(AccFn), lists:reverse(AccPn), lists:reverse(AccT)};
        false ->
            {values, Fsym, HasTy, Ty} = xar_split_typed_item(al_car(Fields)),
            Fbase = xar_cpp_sanitize_ident(al_str(Fsym), Kw),
            Fnm = case maps:is_key(Fbase, SeenF) of
                true -> xar_mangle_fresh(Fbase, 2, SeenF, SeenF);
                false -> Fbase
            end,
            Pnm = Fnm,
            StblB = case ((BoxSet =:= nil orelse BoxSet =:= []) orelse (Stbl =:= nil orelse Stbl =:= [])) of
                true -> Stbl;
                false -> al_put(Stbl, "__cpp_box_types", BoxSet)
            end,
            Fty = case al_truthy(HasTy) of
                true -> xar_cpp_render_type_tp(Ty, Kw, Env, StblB, Tpset);
                false -> "AlVal"
            end,
            xar_cpp_prep_struct_fields(
                al_cdr(Fields),
                Env,
                Stbl,
                Kw,
                Tpset,
                BoxSet,
                al_cons(Fnm, AccFn),
                al_cons(Pnm, AccPn),
                al_cons(Fty, AccT),
                al_put(SeenF, Fnm, true)
            )
    end.

%% Format C++20 struct member declarations as 2-space indented `Type field;` lines.
xar_cpp_struct_field_lines(Fnames, Ftypes, Acc) ->
    case (Fnames =:= nil orelse Fnames =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xar_cpp_struct_field_lines(
                al_cdr(Fnames),
                al_cdr(Ftypes),
                al_cons(("  " ++ al_car(Ftypes) ++ " " ++ al_car(Fnames) ++ ";\n"), Acc)
            )
    end.

%% Format constructor parameter declarations as comma-separated `Type name` pairs for C++20 `make_*` helpers.
xar_cpp_ctor_params(Pnames, Ftypes, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            xar_cpp_ctor_params(
                al_cdr(Pnames),
                al_cdr(Ftypes),
                al_cons((al_car(Ftypes) ++ " " ++ al_car(Pnames)), Acc)
            )
    end.

%% Format brace-initializer arguments as comma-separated `std::move(param)` items for C++20 constructors.
xar_cpp_ctor_inits(Pnames, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false -> xar_cpp_ctor_inits(al_cdr(Pnames), al_cons(("std::move(" ++ al_car(Pnames) ++ ")"), Acc))
    end.

%% Render `(struct ...)` / `(defstruct ...)` as a C++20 `struct Name { ... };` plus an inline `make_name` constructor unless user-defined.
xar_cpp_render_defstruct_env(Form, Env, Stbl, FwdTypes, BoxSet) ->
    {values, _Ssym, SnameRaw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    Kw = xar_env_kw(Env),
    Cm = xar_env_curmod(Env),
    Slow = string:lowercase(SnameRaw),
    Cname = xar_cpp_decl_pascal(SnameRaw, Cm, Stbl, Kw),
    WasFwd = ((not (FwdTypes =:= nil orelse FwdTypes =:= [])) andalso maps:is_key(Slow, FwdTypes)),
    {values, Tvars, Tpset} = xar_cpp_disambig_tparams(Tparams, Kw, Env, Stbl, [Cname]),
    Tdecl = xar_cpp_fmt_tparams_decl_opts(Tvars, (not al_truthy(WasFwd)), nil),
    TdeclCtor = xar_cpp_fmt_tparams_decl(Tvars, nil),
    Tuse = xar_cpp_fmt_tparams_use(Tvars),
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    Fields = xar_struct_fields_ctx(
        Form,
        StblTp,
        case (Tpset =:= nil orelse Tpset =:= []) of
            true -> #{};
            false -> Tpset
        end,
        xar_env_to_mod_ctx(Env)
    ),
    Bset = al_put(case (BoxSet =:= nil orelse BoxSet =:= []) of
    true -> #{};
    false -> BoxSet
end, Slow, true),
    {values, Fnames, Pnames, Ftypes} = xar_cpp_prep_struct_fields(Fields, Env, StblTp, Kw, Tpset, Bset, nil, nil, nil, #{}),
    Sdef = case (Fnames =:= nil orelse Fnames =:= []) of
        true -> (Tdecl ++ "struct " ++ Cname ++ " {};\n\n");
        false -> (Tdecl ++ "struct " ++ Cname ++ " {\n" ++ xar_cpp_struct_field_lines(Fnames, Ftypes, nil) ++ "};\n\n")
    end,
    MakeRaw = ("make-" ++ SnameRaw),
    UserHasMake = (not al_null(maps:get(MakeRaw, xar_env_rmap(Env), nil))),
    MakeFn = xar_cpp_sanitize_ident(MakeRaw, Kw),
    Ctor = case al_truthy(UserHasMake) of
        true -> "";
        false -> (TdeclCtor ++ "[[nodiscard]] inline " ++ Cname ++ Tuse ++ " " ++ MakeFn ++ "(" ++ xar_cpp_ctor_params(Pnames, Ftypes, nil) ++ ") {\n" ++ "  return " ++ Cname ++ Tuse ++ "{" ++ xar_cpp_ctor_inits(Pnames, nil) ++ "};\n" ++ "}\n\n")
    end,
    (Sdef ++ Ctor).

%% Collect PascalCase names of a `data`/`deftype` ADT and all its variants for seeding template-parameter disambiguation.
xar_cpp_data_decl_names(Variants, Tname, Cm, Stbl, Kw, SingleSame, Acc) ->
    case (Variants =:= nil orelse Variants =:= []) of
        true -> al_cons(Tname, Acc);
        false ->
            V = al_car(Variants),
            Vraw = case (is_list(V) andalso V =/= []) of
                true -> al_str(al_car(V));
                false -> al_str(V)
            end,
            Vname0 = xar_cpp_decl_pascal(Vraw, Cm, Stbl, Kw),
            Vname = case ((not al_truthy(SingleSame)) andalso (Vname0 =:= Tname)) of
                true -> (Vname0 ++ "Variant");
                false -> Vname0
            end,
            xar_cpp_data_decl_names(
                al_cdr(Variants),
                Tname,
                Cm,
                Stbl,
                Kw,
                SingleSame,
                [Vname | al_cons(Vname0, Acc)]
            )
    end.

%% Check whether a type AST expression references any type name in `tset` (for recursive or forward-referenced types).
xar_cpp_ty_refs_set_p(Ty, Tset) ->
    case (Tset =:= nil orelse Tset =:= []) of
        true -> nil;
        false -> case is_atom(Ty) of
            true -> {values, _Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
            maps:is_key(Nm, Tset);
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
                true -> {values, _Isb_1, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
                case maps:is_key(Hn, Tset) of
                    true -> true;
                    false -> case ((Hn =:= "?") orelse (Hn =:= "tuple") orelse (Hn =:= "pair") orelse (Hn =:= "struct")) of
                        true -> xar_cpp_ty_list_refs_set_p(al_cdr(Ty), Tset);
                        false -> nil
                    end
                end;
                false -> nil
            end
        end
    end.

%% Check whether any type expression in a list references a type in `tset`.
xar_cpp_ty_list_refs_set_p(Tys, Tset) ->
    case (not (is_list(Tys) andalso Tys =/= [])) of
        true -> nil;
        false -> case al_truthy(xar_cpp_ty_refs_set_p(al_car(Tys), Tset)) of
            true -> true;
            false -> xar_cpp_ty_list_refs_set_p(al_cdr(Tys), Tset)
        end
    end.

%% Collect into `acc` every type name from `cand-set` referenced directly (or inside `?`/`pair`/`tuple`) by `ty`.
xar_cpp_collect_ty_refs(Ty, CandSet, Acc) ->
    case (CandSet =:= nil orelse CandSet =:= []) of
        true -> Acc;
        false -> case is_atom(Ty) of
            true -> {values, _Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
            case maps:is_key(Nm, CandSet) of
                true -> al_put(Acc, Nm, true);
                false -> Acc
            end;
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
                true -> {values, _Isb_1, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
                A1 = case maps:is_key(Hn, CandSet) of
                    true -> al_put(Acc, Hn, true);
                    false -> Acc
                end,
                xar_cpp_collect_ty_list_refs(al_cdr(Ty), CandSet, A1);
                false -> Acc
            end
        end
    end.

%% Collect type references across a list of type expressions.
xar_cpp_collect_ty_list_refs(Tys, CandSet, Acc) ->
    case (not (is_list(Tys) andalso Tys =/= [])) of
        true -> Acc;
        false ->
            xar_cpp_collect_ty_list_refs(
                al_cdr(Tys),
                CandSet,
                xar_cpp_collect_ty_refs(al_car(Tys), CandSet, Acc)
            )
    end.

%% Collect type references from a list of struct/variant field descriptors.
xar_cpp_collect_fields_ty_refs(Fields, CandSet, Acc) ->
    case (not (is_list(Fields) andalso Fields =/= [])) of
        true -> Acc;
        false ->
            {values, _Fs, HasTy, Ty} = xar_split_typed_item(al_car(Fields)),
            xar_cpp_collect_fields_ty_refs(
                al_cdr(Fields),
                CandSet,
                case al_truthy(HasTy) of
                    true -> xar_cpp_collect_ty_refs(Ty, CandSet, Acc);
                    false -> Acc
                end
            )
    end.

%% Collect type references across all variants of a `(data ...)` / `(deftype ...)` form.
xar_cpp_collect_variants_ty_refs(Vs, CandSet, Acc) ->
    case (not (is_list(Vs) andalso Vs =/= [])) of
        true -> Acc;
        false ->
            V = al_car(Vs),
            xar_cpp_collect_variants_ty_refs(
                al_cdr(Vs),
                CandSet,
                case (is_list(V) andalso V =/= []) of
                    true -> xar_cpp_collect_fields_ty_refs(al_cdr(V), CandSet, Acc);
                    false -> Acc
                end
            )
    end.

%% Test whether any variant field in a `(data ...)` / `(deftype ...)` form references `tlow` (self-recursive ADT).
xar_cpp_fields_ref_self_p(Fields, Tlow) ->
    case (not (is_list(Fields) andalso Fields =/= [])) of
        true -> nil;
        false ->
            {values, _Fs, HasTy, Ty} = xar_split_typed_item(al_car(Fields)),
            case (al_truthy(HasTy) andalso al_truthy(xar_cpp_ty_refs_set_p(Ty, al_put(#{}, Tlow, true)))) of
                true -> true;
                false -> xar_cpp_fields_ref_self_p(al_cdr(Fields), Tlow)
            end
    end.

%% Test whether any variant of an ADT is self-recursive.
xar_cpp_data_is_self_rec_p(Variants, Tlow) ->
    case (not (is_list(Variants) andalso Variants =/= [])) of
        true -> nil;
        false ->
            V = al_car(Variants),
            case ((is_list(V) andalso V =/= []) andalso al_truthy(xar_cpp_fields_ref_self_p(al_cdr(V), Tlow))) of
                true -> true;
                false -> xar_cpp_data_is_self_rec_p(al_cdr(Variants), Tlow)
            end
    end.

%% Collect variant type expressions (`Variant` or `Variant<A>`) for `using Name = std::variant<...>;`.
xar_cpp_data_variant_types(Variants, Tname, Tvars, Cm, Stbl, Kw, SingleSame, Acc) ->
    case (Variants =:= nil orelse Variants =:= []) of
        true -> lists:reverse(Acc);
        false ->
            V = al_car(Variants),
            Vraw = case (is_list(V) andalso V =/= []) of
                true -> al_str(al_car(V));
                false -> al_str(V)
            end,
            Vname0 = xar_cpp_decl_pascal(Vraw, Cm, Stbl, Kw),
            Vname = case ((not al_truthy(SingleSame)) andalso (Vname0 =:= Tname)) of
                true -> (Vname0 ++ "Variant");
                false -> Vname0
            end,
            Tuse = xar_cpp_fmt_tparams_use(Tvars),
            xar_cpp_data_variant_types(
                al_cdr(Variants),
                Tname,
                Tvars,
                Cm,
                Stbl,
                Kw,
                SingleSame,
                al_cons((Vname ++ Tuse), Acc)
            )
    end.

%% Emit forward `struct Variant;` declarations (with `= AlVal` defaults on first decl) for recursive or forward-referenced C++20 ADTs.
xar_cpp_render_data_fwd_decls(Variants, Tname, Tvars, Cm, Stbl, Kw, SingleSame, Acc) ->
    case (Variants =:= nil orelse Variants =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            V = al_car(Variants),
            Vraw = case (is_list(V) andalso V =/= []) of
                true -> al_str(al_car(V));
                false -> al_str(V)
            end,
            Vname0 = xar_cpp_decl_pascal(Vraw, Cm, Stbl, Kw),
            Vname = case ((not al_truthy(SingleSame)) andalso (Vname0 =:= Tname)) of
                true -> (Vname0 ++ "Variant");
                false -> Vname0
            end,
            Tdecl = xar_cpp_fmt_tparams_decl_opts(Tvars, true, nil),
            xar_cpp_render_data_fwd_decls(
                al_cdr(Variants),
                Tname,
                Tvars,
                Cm,
                Stbl,
                Kw,
                SingleSame,
                al_cons((Tdecl ++ "struct " ++ Vname ++ ";\n"), Acc)
            )
    end.

%% Render each `(data ...)` / `(deftype ...)` ADT variant as a C++20 `struct` definition.
xar_cpp_render_data_variants(Variants, Env, Tname, Tvars, Tpset, Stbl, Kw, SingleSame, WithDefs, BoxSet, Acc) ->
    case (Variants =:= nil orelse Variants =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            V = al_car(Variants),
            Vraw = case (is_list(V) andalso V =/= []) of
                true -> al_str(al_car(V));
                false -> al_str(V)
            end,
            Vname0 = xar_cpp_decl_pascal(Vraw, xar_env_curmod(Env), Stbl, Kw),
            Vname = case ((not al_truthy(SingleSame)) andalso (Vname0 =:= Tname)) of
                true -> (Vname0 ++ "Variant");
                false -> Vname0
            end,
            Fields = case (is_list(V) andalso V =/= []) of
                true -> al_cdr(V);
                false -> nil
            end,
            Tdecl = xar_cpp_fmt_tparams_decl_opts(Tvars, WithDefs, nil),
            {values, Fnames, _Pnames, Ftypes} = xar_cpp_prep_struct_fields(Fields, Env, Stbl, Kw, Tpset, BoxSet, nil, nil, nil, #{}),
            Vdef = case (Fnames =:= nil orelse Fnames =:= []) of
                true -> (Tdecl ++ "struct " ++ Vname ++ " {};\n\n");
                false -> (Tdecl ++ "struct " ++ Vname ++ " {\n" ++ xar_cpp_struct_field_lines(Fnames, Ftypes, nil) ++ "};\n\n")
            end,
            xar_cpp_render_data_variants(
                al_cdr(Variants),
                Env,
                Tname,
                Tvars,
                Tpset,
                Stbl,
                Kw,
                SingleSame,
                WithDefs,
                BoxSet,
                al_cons(Vdef, Acc)
            )
    end.

%% Render an algebraic `(data ...)` / `(deftype ...)` type as variant structs + `using Name = std::variant<...>;` (or `std::monostate` when empty).
xar_cpp_render_data_env(Form, Env, Stbl, FwdTypes, BoxSet) ->
    {values, _Tsym, TnameRaw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    Kw = xar_env_kw(Env),
    Cm = xar_env_curmod(Env),
    Tlow = string:lowercase(TnameRaw),
    Tname = xar_cpp_decl_pascal(TnameRaw, Cm, Stbl, Kw),
    Vs = al_cdr(al_cdr(Form)),
    SingleSame = case (is_list(Vs) andalso Vs =/= []) of
        true ->
            case al_null(al_cdr(Vs)) of
                true ->
                    begin
                        V0 = al_car(Vs),
                        Vraw = case (is_list(V0) andalso V0 =/= []) of
                            true -> al_str(al_car(V0));
                            false -> al_str(V0)
                        end,
                        (xar_cpp_decl_pascal(Vraw, Cm, Stbl, Kw) =:= Tname)
                    end;
                false -> nil
            end;
        false -> nil
    end,
    DeclNames = xar_cpp_data_decl_names(Vs, Tname, Cm, Stbl, Kw, SingleSame, nil),
    WasFwd = ((not (FwdTypes =:= nil orelse FwdTypes =:= [])) andalso maps:is_key(Tlow, FwdTypes)),
    {values, Tvars, Tpset} = xar_cpp_disambig_tparams(Tparams, Kw, Env, Stbl, DeclNames),
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    TdeclDef = xar_cpp_fmt_tparams_decl_opts(Tvars, true, nil),
    IsRec = case (not al_truthy(SingleSame)) of
        true ->
            case (not (Vs =:= nil orelse Vs =:= [])) of
                true ->
                    xar_cpp_data_is_self_rec_p(Vs, Tlow);
                false -> nil
            end;
        false -> nil
    end,
    Vtypes = xar_cpp_data_variant_types(Vs, Tname, Tvars, Cm, Stbl, Kw, SingleSame, nil),
    Bset = al_put(case (BoxSet =:= nil orelse BoxSet =:= []) of
    true -> #{};
    false -> BoxSet
end, Tlow, true),
    AliasDef = case al_truthy(SingleSame) of
        true -> "";
        false -> case (Vtypes =:= nil orelse Vtypes =:= []) of
            true -> (TdeclDef ++ "using " ++ Tname ++ " = std::monostate;\n\n");
            false -> (TdeclDef ++ "using " ++ Tname ++ " = std::variant<" ++ string_join(Vtypes, ", ") ++ ">;\n\n")
        end
    end,
    case al_truthy(WasFwd) of
        true -> xar_cpp_render_data_variants(Vs, Env, Tname, Tvars, Tpset, StblTp, Kw, SingleSame, nil, Bset, nil);
        false -> case al_truthy(IsRec) of
            true -> (xar_cpp_render_data_fwd_decls(Vs, Tname, Tvars, Cm, Stbl, Kw, SingleSame, nil) ++ AliasDef ++ xar_cpp_render_data_variants(Vs, Env, Tname, Tvars, Tpset, StblTp, Kw, SingleSame, nil, Bset, nil));
            false -> (xar_cpp_render_data_variants(Vs, Env, Tname, Tvars, Tpset, StblTp, Kw, SingleSame, true, Bset, nil) ++ AliasDef)
        end
    end.

%% Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a C++20 `using` alias.
xar_cpp_render_type_alias_env(Form, Env, Stbl) ->
    {values, _Tsym, TnameRaw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    Kw = xar_env_kw(Env),
    Cname = xar_cpp_decl_pascal(TnameRaw, xar_env_curmod(Env), Stbl, Kw),
    {values, Tvars, Tpset} = xar_cpp_disambig_tparams(Tparams, Kw, Env, Stbl, [Cname]),
    Tdecl = xar_cpp_fmt_tparams_decl_opts(Tvars, true, nil),
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    Rhs = xar_cpp_render_type_tp(al_car(al_cdr(al_cdr(Form))), Kw, Env, StblTp, Tpset),
    (Tdecl ++ "using " ++ Cname ++ " = " ++ Rhs ++ ";\n\n").

%% Render `(import ...)` forms as clean C++20 `// using ...` / `// namespace ...` comments.
xar_cpp_render_import(Args, Kw) ->
    case ((Args =:= nil orelse Args =:= []) orelse (not is_atom(al_car(Args)))) of
        true -> "";
        false ->
            Mraw = al_str(al_car(Args)),
            Ns = xar_cpp_fmt_mod_path(Mraw, Kw),
            {values, HasAl, Alias, HasOn, Onlys} = xar_parse_import_opts(al_cdr(Args), nil, nil, nil, nil),
            case (al_truthy(HasOn) andalso al_truthy(xar_proper_list_p(Onlys))) of
                true -> ("// using " ++ xar_cpp_sanitize_comment(
    (Ns ++ "::{" ++ string_join(xar_export_names(Onlys, nil), ", ") ++ "}"),
    nil
) ++ "\n");
                false -> case al_truthy(HasAl) of
                    true -> ("// namespace " ++ xar_cpp_sanitize_comment((xar_cpp_sanitize_ident(al_str(Alias), Kw) ++ " = " ++ Ns), nil) ++ "  (import " ++ xar_cpp_sanitize_comment(Mraw, nil) ++ ")\n");
                    false -> ("// using namespace " ++ xar_cpp_sanitize_comment(Ns, nil) ++ "  (import " ++ xar_cpp_sanitize_comment(Mraw, nil) ++ ")\n")
                end
            end
    end.

%% Compute last-definition indices for value/type deduplication plus the set of raw value names defined in this scope.
xar_cpp_scope_last_defs(Forms, Idx, Env, Stbl, LastVal, LastTy, AllTys, RawVals) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, LastVal, LastTy, AllTys, RawVals};
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            Kw = xar_env_kw(Env),
            Cm = xar_env_curmod(Env),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_cpp_scope_last_defs(Rem, al_wrap((Idx + 1)), Env, Stbl, LastVal, LastTy, AllTys, RawVals);
                false ->
                    Hn = al_str(al_car(F)),
                    Flen = xar_proper_list_len(F),
                    case al_truthy(xar_cpp_is_fn_or_macro_p(F)) of
                        true -> {values, Fraw, _Kt} = xar_cpp_fn_form_info(F),
                        Cn = xar_cpp_fn_name_for(Fraw, Cm, Kw),
                        xar_cpp_scope_last_defs(
                            Rem,
                            al_wrap((Idx + 1)),
                            Env,
                            Stbl,
                            al_put(LastVal, Cn, Idx),
                            LastTy,
                            AllTys,
                            al_put(RawVals, Fraw, true)
                        );
                        false -> case ((Hn =:= "defvar") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                            true -> Raw = al_str(al_car(al_cdr(F))),
                            Vn = xar_cpp_sanitize_ident(Raw, Kw),
                            xar_cpp_scope_last_defs(
                                Rem,
                                al_wrap((Idx + 1)),
                                Env,
                                Stbl,
                                al_put(LastVal, Vn, Idx),
                                LastTy,
                                AllTys,
                                al_put(RawVals, Raw, true)
                            );
                            false -> case ((al_truthy(xar_str_eq2(Hn, "struct", "defstruct")) orelse
                                    al_truthy(xar_str_eq2(Hn, "data", "deftype")) orelse
                                    (Hn =:= "type")) andalso
                                (Flen >= 2) andalso
                                (is_atom(al_car(al_cdr(F))) orelse
                                    (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                                true -> {values, _Ts, Traw, _Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                                Cn_1 = xar_cpp_decl_pascal(Traw, Cm, Stbl, Kw),
                                Tlow = string:lowercase(Traw),
                                xar_cpp_scope_last_defs(
                                    Rem,
                                    al_wrap((Idx + 1)),
                                    Env,
                                    Stbl,
                                    LastVal,
                                    al_put(LastTy, Cn_1, Idx),
                                    case (Hn =:= "type") of
                                        true -> AllTys;
                                        false -> al_put(AllTys, Tlow, true)
                                    end,
                                    RawVals
                                );
                                false -> xar_cpp_scope_last_defs(Rem, al_wrap((Idx + 1)), Env, Stbl, LastVal, LastTy, AllTys, RawVals)
                            end
                        end
                    end
            end
    end.

%% Collect raw names of functions, macros, and `defvar`s directly defined inside a module body.
xar_cpp_mod_local_vals(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case al_truthy(xar_cpp_is_fn_or_macro_p(F)) of
                true -> {values, Fraw, _Kt} = xar_cpp_fn_form_info(F),
                xar_cpp_mod_local_vals(Rem, al_put(Acc, Fraw, true));
                false -> case ((is_list(F) andalso F =/= []) andalso
                    is_atom(al_car(F)) andalso
                    (al_car(F) =:= defvar) andalso
                    al_pairp(al_cdr(F)) andalso
                    is_atom(al_car(al_cdr(F)))) of
                    true -> xar_cpp_mod_local_vals(Rem, al_put(Acc, al_str(al_car(al_cdr(F))), true));
                    false -> xar_cpp_mod_local_vals(Rem, Acc)
                end
            end
    end.

%% Check whether an expression references any symbol in `outer-vals` that is not shadowed by `local-vals`.
xar_cpp_expr_refs_outer_p(Expr, OuterVals, LocalVals) ->
    case is_atom(Expr) of
        true -> S = al_str(Expr),
        (maps:is_key(S, OuterVals) andalso (not maps:is_key(S, LocalVals)));
        false -> case (not (is_list(Expr) andalso Expr =/= [])) of
            true -> nil;
            false -> case (is_atom(al_car(Expr)) andalso ((al_car(Expr) =:= quote) orelse (al_car(Expr) =:= quasiquote))) of
                true -> nil;
                false -> case xar_cpp_expr_refs_outer_p(al_car(Expr), OuterVals, LocalVals) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xar_cpp_expr_refs_outer_p(al_cdr(Expr), OuterVals, LocalVals)
                end
            end
        end
    end.

%% Check whether an inline `(module ...)` body references any enclosing-scope `def`/`defmacro`/`defvar`.
xar_cpp_mod_refs_outer_p(ModBody, RawVals) ->
    case (al_len(maps:keys(RawVals)) =:= 0) of
        true -> nil;
        false ->
            Lvals = xar_cpp_mod_local_vals(ModBody, #{}),
            xar_cpp_expr_refs_outer_p(ModBody, RawVals, Lvals)
    end.

%% Test whether a top-level/module form is a type declaration (`struct`/`defstruct`/`data`/`deftype`/`type`).
xar_cpp_type_decl_form_p(F) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case is_atom(al_car(F)) of
                true ->
                    begin
                        Hn = al_str(al_car(F)),
                        Flen = xar_proper_list_len(F),
                        case case (al_truthy(xar_str_eq2(Hn, "struct", "defstruct")) orelse
                            al_truthy(xar_str_eq2(Hn, "data", "deftype"))) of
                            true ->
                                ((Flen >= 2) andalso
                                    (is_atom(al_car(al_cdr(F))) orelse
                                        (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F)))))));
                            false -> nil
                        end of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                ((Hn =:= "type") andalso
                                    (Flen >= 3) andalso
                                    (is_atom(al_car(al_cdr(F))) orelse
                                        (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F)))))))
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Identify sibling `struct`/`data` types referenced before their definition so they get forward declarations and `AlBox<T>` boxing.
xar_cpp_find_fwd_types(Forms, Idx, LastTy, AllTys, Defined, Env, Stbl, NeedFwd) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> NeedFwd;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            Kw = xar_env_kw(Env),
            Cm = xar_env_curmod(Env),
            case (not al_truthy(xar_cpp_type_decl_form_p(F))) of
                true -> xar_cpp_find_fwd_types(Rem, al_wrap((Idx + 1)), LastTy, AllTys, Defined, Env, Stbl, NeedFwd);
                false ->
                    Hn = al_str(al_car(F)),
                    {values, _Ts, Traw, _Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                    Cn = xar_cpp_decl_pascal(Traw, Cm, Stbl, Kw),
                    Tlow = string:lowercase(Traw),
                    case (not (maps:get(Cn, LastTy, nil) =:= Idx)) of
                        true -> xar_cpp_find_fwd_types(Rem, al_wrap((Idx + 1)), LastTy, AllTys, Defined, Env, Stbl, NeedFwd);
                        false ->
                            Refs = case al_truthy(xar_str_eq2(Hn, "struct", "defstruct")) of
                                true -> Fields = xar_struct_fields_ctx(F, Stbl, #{}, xar_env_to_mod_ctx(Env)),
                                xar_cpp_collect_fields_ty_refs(Fields, AllTys, #{});
                                false -> case al_truthy(xar_str_eq2(Hn, "data", "deftype")) of
                                    true -> xar_cpp_collect_variants_ty_refs(al_cdr(al_cdr(F)), AllTys, #{});
                                    false -> case (Hn =:= "type") of
                                        true -> xar_cpp_collect_ty_refs(al_car(al_cdr(al_cdr(F))), AllTys, #{});
                                        false -> #{}
                                    end
                                end
                            end,
                            Nf2 = xar_cpp_mark_undef_refs(maps:keys(Refs), Defined, Tlow, NeedFwd),
                            xar_cpp_find_fwd_types(
                                Rem,
                                al_wrap((Idx + 1)),
                                LastTy,
                                AllTys,
                                al_put(Defined, Tlow, true),
                                Env,
                                Stbl,
                                Nf2
                            )
                    end
            end
    end.

%% Add any referenced type in `ks` that is neither already defined nor equal to `self-low` into `need-fwd`.
xar_cpp_mark_undef_refs(Ks, Defined, SelfLow, NeedFwd) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> NeedFwd;
        false ->
            K = al_car(Ks),
            xar_cpp_mark_undef_refs(
                al_cdr(Ks),
                Defined,
                SelfLow,
                case ((K =:= SelfLow) orelse maps:is_key(K, Defined)) of
                    true -> NeedFwd;
                    false -> al_put(NeedFwd, K, true)
                end
            )
    end.

%% Emit forward declarations (`struct B;` or variant structs + `using B = std::variant<...>;`) for sibling types referenced before definition.
xar_cpp_emit_fwd_types_loop(Forms, Idx, LastTy, NeedFwd, Env, Stbl, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> (bytes_concat(lists:reverse(Acc)) ++ "\n")
            end;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            Kw = xar_env_kw(Env),
            Cm = xar_env_curmod(Env),
            case (not al_truthy(xar_cpp_type_decl_form_p(F))) of
                true -> xar_cpp_emit_fwd_types_loop(Rem, al_wrap((Idx + 1)), LastTy, NeedFwd, Env, Stbl, Acc);
                false ->
                    Hn = al_str(al_car(F)),
                    {values, _Ts, Traw, Tparams} = xar_split_type_hdr(al_car(al_cdr(F))),
                    Cn = xar_cpp_decl_pascal(Traw, Cm, Stbl, Kw),
                    Tlow = string:lowercase(Traw),
                    case ((not (maps:get(Cn, LastTy, nil) =:= Idx)) orelse (not maps:is_key(Tlow, NeedFwd))) of
                        true -> xar_cpp_emit_fwd_types_loop(Rem, al_wrap((Idx + 1)), LastTy, NeedFwd, Env, Stbl, Acc);
                        false -> case al_truthy(xar_str_eq2(Hn, "struct", "defstruct")) of
                            true -> {values, Tvars, _Tpset} = xar_cpp_disambig_tparams(Tparams, Kw, Env, Stbl, [Cn]),
                            Tdecl = xar_cpp_fmt_tparams_decl_opts(Tvars, true, nil),
                            xar_cpp_emit_fwd_types_loop(
                                Rem,
                                al_wrap((Idx + 1)),
                                LastTy,
                                NeedFwd,
                                Env,
                                Stbl,
                                al_cons((Tdecl ++ "struct " ++ Cn ++ ";\n"), Acc)
                            );
                            false -> case al_truthy(xar_str_eq2(Hn, "data", "deftype")) of
                                true -> Vs = al_cdr(al_cdr(F)),
                                SingleSame = case (is_list(Vs) andalso Vs =/= []) of
                                    true ->
                                        case al_null(al_cdr(Vs)) of
                                            true ->
                                                begin
                                                    V0 = al_car(Vs),
                                                    Vraw = case (is_list(V0) andalso V0 =/= []) of
                                                        true -> al_str(al_car(V0));
                                                        false -> al_str(V0)
                                                    end,
                                                    (xar_cpp_decl_pascal(Vraw, Cm, Stbl, Kw) =:= Cn)
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end,
                                DeclNames = xar_cpp_data_decl_names(Vs, Cn, Cm, Stbl, Kw, SingleSame, nil),
                                {values, Tvars_1, _Tpset_1} = xar_cpp_disambig_tparams(Tparams, Kw, Env, Stbl, DeclNames),
                                Tdecl_1 = xar_cpp_fmt_tparams_decl_opts(Tvars_1, true, nil),
                                Vtypes = xar_cpp_data_variant_types(Vs, Cn, Tvars_1, Cm, Stbl, Kw, SingleSame, nil),
                                Vfwds = xar_cpp_render_data_fwd_decls(Vs, Cn, Tvars_1, Cm, Stbl, Kw, SingleSame, nil),
                                Alias = case al_truthy(SingleSame) of
                                    true -> "";
                                    false -> case (Vtypes =:= nil orelse Vtypes =:= []) of
                                        true -> (Tdecl_1 ++ "using " ++ Cn ++ " = std::monostate;\n");
                                        false -> (Tdecl_1 ++ "using " ++ Cn ++ " = std::variant<" ++ string_join(Vtypes, ", ") ++ ">;\n")
                                    end
                                end,
                                xar_cpp_emit_fwd_types_loop(
                                    Rem,
                                    al_wrap((Idx + 1)),
                                    LastTy,
                                    NeedFwd,
                                    Env,
                                    Stbl,
                                    al_cons((Vfwds ++ Alias), Acc)
                                );
                                false -> xar_cpp_emit_fwd_types_loop(Rem, al_wrap((Idx + 1)), LastTy, NeedFwd, Env, Stbl, Acc)
                            end
                        end
                    end
            end
    end.

%% Partition `forms` into Pass 1 (exports, imports, types, and modules in source order) and Pass 2 (`def`/`defmacro`/`defvar`/split module values/exprs).
xar_cpp_partition_scope(Forms, Idx, RawVals, P1, P2, SplitMods) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, lists:reverse(P1), lists:reverse(P2), SplitMods};
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            IsPair = ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))),
            Hn = case al_truthy(IsPair) of
                true -> al_str(al_car(F));
                false -> ""
            end,
            Flen = case al_truthy(IsPair) of
                true -> xar_proper_list_len(F);
                false -> 0
            end,
            IsMod = case al_truthy(IsPair) of
                true ->
                    ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F))));
                false -> nil
            end,
            case al_truthy(IsMod) of
                true -> case al_truthy(xar_cpp_mod_refs_outer_p(al_cdr(al_cdr(F)), RawVals)) of
                    true ->
                        xar_cpp_partition_scope(
                            Rem,
                            al_wrap((Idx + 1)),
                            RawVals,
                            al_cons(al_cons(Idx, F), P1),
                            al_cons(al_cons(Idx, F), P2),
                            al_put(SplitMods, Idx, true)
                        );
                    false ->
                        xar_cpp_partition_scope(
                            Rem,
                            al_wrap((Idx + 1)),
                            RawVals,
                            al_cons(al_cons(Idx, F), P1),
                            P2,
                            SplitMods
                        )
                end;
                false -> case (al_truthy(xar_cpp_type_decl_form_p(F)) orelse
                    al_truthy(xar_trait_form_p(F)) orelse
                    (al_truthy(IsPair) andalso
                        ((Hn =:= "import") orelse
                            (Hn =:= "export") orelse
                            (Hn =:= "extern-c") orelse
                            (Hn =:= "export-c")))) of
                    true -> xar_cpp_partition_scope(
                        Rem,
                        al_wrap((Idx + 1)),
                        RawVals,
                        al_cons(al_cons(Idx, F), P1),
                        P2,
                        SplitMods
                    );
                    false -> xar_cpp_partition_scope(
                        Rem,
                        al_wrap((Idx + 1)),
                        RawVals,
                        P1,
                        al_cons(al_cons(Idx, F), P2),
                        SplitMods
                    )
                end
            end
    end.

%% Build the set of `all-tys` minus `defined` (i.e. types in this scope not yet defined at the current Pass-1 point).
xar_cpp_diff_sets(Ks, Defined, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            xar_cpp_diff_sets(
                al_cdr(Ks),
                Defined,
                case maps:is_key(K, Defined) of
                    true -> Acc;
                    false -> al_put(Acc, K, true)
                end
            )
    end.

%% Render the Pass 1 (type/import/export) half of a split `(module ...)` and return saved state for its Pass 2 half.
xar_cpp_render_module_p1(Form, Env, Stbl, Annotate, Docmap, DocPfx) ->
    Mname = al_str(al_car(al_cdr(Form))),
    Mlow = string:lowercase(Mname),
    Kw = xar_env_kw(Env),
    Ns = xar_cpp_fmt_mod_path(Mname, Kw),
    Body = al_cdr(al_cdr(Form)),
    Menv0 = xar_env_with_mod(xar_env_with_used(xar_cpp_env_empty(Stbl), xar_env_used(Env)), Mlow, #{}, #{}),
    Menv = xar_cpp_env_seed_top_defs(Body, Menv0),
    {values, LastVal, LastTy, AllTys, RawVals} = xar_cpp_scope_last_defs(Body, 0, Menv, Stbl, #{}, #{}, #{}, #{}),
    {values, Mp1, Mp2, Msplit} = xar_cpp_partition_scope(Body, 0, RawVals, nil, nil, #{}),
    NeedFwd = xar_cpp_find_fwd_types(Body, 0, LastTy, AllTys, #{}, Menv, Stbl, #{}),
    TypeFwds = xar_cpp_emit_fwd_types_loop(Body, 0, LastTy, NeedFwd, Menv, Stbl, nil),
    {values, Menv1, Mp1Str, MsplitSt} = xar_cpp_render_pass1(
        Mp1,
        LastTy,
        AllTys,
        NeedFwd,
        #{},
        Msplit,
        #{},
        Stbl,
        Annotate,
        Menv,
        Docmap,
        DocPfx,
        nil
    ),
    P1Inner = (TypeFwds ++ Mp1Str),
    P1Code = case (al_len(P1Inner) =:= 0) of
        true -> "";
        false -> ("namespace " ++ Ns ++ " {\n\n" ++ P1Inner ++ "}  // namespace " ++ Ns ++ "\n\n")
    end,
    State = al_vec([Ns, Body, Menv1, LastVal, Mp2, Msplit, MsplitSt, DocPfx, (al_len(P1Code) > 0)]),
    {values, P1Code, State}.

%% Render Pass 1 forms (exports, imports, types, and modules in source order) before function forward decls.
xar_cpp_render_pass1(Items, LastTy, AllTys, FwdTypes, Defined, SplitMods, SplitStates, Stbl, Annotate, Env, Docmap, DocPfx, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, Env, bytes_concat(lists:reverse(Acc)), SplitStates};
        false ->
            Item = al_car(Items),
            Idx = al_car(Item),
            F = al_cdr(Item),
            Rem = al_cdr(Items),
            Hn = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true -> al_str(al_car(F));
                false -> ""
            end,
            Kw = xar_env_kw(Env),
            Cm = xar_env_curmod(Env),
            case (Hn =:= "import") of
                true -> Env2 = xar_cpp_env_apply_import(Env, F, Stbl),
                Code = xar_cpp_render_import(al_cdr(F), Kw),
                NextIsImp = ((is_list(Rem) andalso Rem =/= []) andalso
                    al_pairp(al_cdr(al_car(Rem))) andalso
                    is_atom(al_car(al_cdr(al_car(Rem)))) andalso
                    (al_str(al_car(al_cdr(al_car(Rem)))) =:= "import")),
                Code2 = case ((not al_truthy(NextIsImp)) andalso (al_len(Code) > 0)) of
                    true -> (Code ++ "\n");
                    false -> Code
                end,
                Ann = case al_truthy(Annotate) of
                    true -> xar_cpp_annotate_line(F);
                    false -> ""
                end,
                xar_cpp_render_pass1(
                    Rem,
                    LastTy,
                    AllTys,
                    FwdTypes,
                    Defined,
                    SplitMods,
                    SplitStates,
                    Stbl,
                    Annotate,
                    Env2,
                    Docmap,
                    DocPfx,
                    [Code2 | al_cons(Ann, Acc)]
                );
                false -> case (Hn =:= "export") of
                    true -> Code_1 = ("// export: " ++ xar_cpp_sanitize_comment(string_join(xar_export_names(al_cdr(F), nil), ", "), nil) ++ "\n\n"),
                    Ann_1 = case al_truthy(Annotate) of
                        true -> xar_cpp_annotate_line(F);
                        false -> ""
                    end,
                    xar_cpp_render_pass1(
                        Rem,
                        LastTy,
                        AllTys,
                        FwdTypes,
                        Defined,
                        SplitMods,
                        SplitStates,
                        Stbl,
                        Annotate,
                        Env,
                        Docmap,
                        DocPfx,
                        [Code_1 | al_cons(Ann_1, Acc)]
                    );
                    false -> case (Hn =:= "extern-c") of
                        true -> Code_2 = xar_render_extern_c(F, Env, "cpp"),
                        Ann_2 = case al_truthy(Annotate) of
                            true -> xar_cpp_annotate_line(F);
                            false -> ""
                        end,
                        xar_cpp_render_pass1(
                            Rem,
                            LastTy,
                            AllTys,
                            FwdTypes,
                            Defined,
                            SplitMods,
                            SplitStates,
                            Stbl,
                            Annotate,
                            Env,
                            Docmap,
                            DocPfx,
                            [Code_2 | al_cons(Ann_2, Acc)]
                        );
                        false -> case (Hn =:= "export-c") of
                            true -> Code_3 = xar_render_export_c(F, Env, "cpp"),
                            Ann_3 = case al_truthy(Annotate) of
                                true -> xar_cpp_annotate_line(F);
                                false -> ""
                            end,
                            xar_cpp_render_pass1(
                                Rem,
                                LastTy,
                                AllTys,
                                FwdTypes,
                                Defined,
                                SplitMods,
                                SplitStates,
                                Stbl,
                                Annotate,
                                Env,
                                Docmap,
                                DocPfx,
                                [Code_3 | al_cons(Ann_3, Acc)]
                            );
                            false -> case al_truthy(xar_trait_form_p(F)) of
                                true -> Code_4 = xar_cpp_render_trait_env(F, Env, Stbl),
                                Ann_4 = case al_truthy(Annotate) of
                                    true -> xar_cpp_annotate_line(F);
                                    false -> ""
                                end,
                                Doc = xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx),
                                xar_cpp_render_pass1(
                                    Rem,
                                    LastTy,
                                    AllTys,
                                    FwdTypes,
                                    Defined,
                                    SplitMods,
                                    SplitStates,
                                    Stbl,
                                    Annotate,
                                    Env,
                                    Docmap,
                                    DocPfx,
                                    [Code_4 | [Doc | al_cons(Ann_4, Acc)]]
                                );
                                false -> case (Hn =:= "module") of
                                    true -> Cpfx = case (DocPfx =:= "t:") of
                                        true -> ("m:" ++ al_str(Idx) ++ ":");
                                        false -> ""
                                    end,
                                    case maps:is_key(Idx, SplitMods) of
                                        true ->
                                            {values, P1Code, Mstate} = xar_cpp_render_module_p1(F, Env, Stbl, Annotate, Docmap, Cpfx),
                                            Ann_5 = case (al_truthy(Annotate) andalso (al_len(P1Code) > 0)) of
                                                true -> xar_cpp_annotate_line(F);
                                                false -> ""
                                            end,
                                            Doc_1 = case (al_len(P1Code) > 0) of
                                                true -> xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx);
                                                false -> ""
                                            end,
                                            Acc2 = case (al_len(P1Code) > 0) of
                                                true -> [P1Code | [Doc_1 | al_cons(Ann_5, Acc)]];
                                                false -> Acc
                                            end,
                                            xar_cpp_render_pass1(
                                                Rem,
                                                LastTy,
                                                AllTys,
                                                FwdTypes,
                                                Defined,
                                                SplitMods,
                                                al_put(SplitStates, Idx, Mstate),
                                                Stbl,
                                                Annotate,
                                                Env,
                                                Docmap,
                                                DocPfx,
                                                Acc2
                                            );
                                        false ->
                                            Code_5 = xar_cpp_render_module_env(F, Env, Stbl, Annotate, Docmap, Cpfx),
                                            Ann_6 = case al_truthy(Annotate) of
                                                true -> xar_cpp_annotate_line(F);
                                                false -> ""
                                            end,
                                            Doc_2 = xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx),
                                            xar_cpp_render_pass1(
                                                Rem,
                                                LastTy,
                                                AllTys,
                                                FwdTypes,
                                                Defined,
                                                SplitMods,
                                                SplitStates,
                                                Stbl,
                                                Annotate,
                                                Env,
                                                Docmap,
                                                DocPfx,
                                                [Code_5 | [Doc_2 | al_cons(Ann_6, Acc)]]
                                            )
                                    end;
                                    false -> {values, _Ts, Traw, _Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                                    Cn = xar_cpp_decl_pascal(Traw, Cm, Stbl, Kw),
                                    Tlow = string:lowercase(Traw),
                                    case (not (maps:get(Cn, LastTy, nil) =:= Idx)) of
                                        true ->
                                            xar_cpp_render_pass1(
                                                Rem,
                                                LastTy,
                                                AllTys,
                                                FwdTypes,
                                                Defined,
                                                SplitMods,
                                                SplitStates,
                                                Stbl,
                                                Annotate,
                                                Env,
                                                Docmap,
                                                DocPfx,
                                                Acc
                                            );
                                        false ->
                                            UndefSet = xar_cpp_diff_sets(maps:keys(AllTys), Defined, #{}),
                                            Code_6 = case al_truthy(xar_str_eq2(Hn, "struct", "defstruct")) of
                                                true -> xar_cpp_render_defstruct_env(F, Env, Stbl, FwdTypes, UndefSet);
                                                false -> case al_truthy(xar_str_eq2(Hn, "data", "deftype")) of
                                                    true -> xar_cpp_render_data_env(F, Env, Stbl, FwdTypes, UndefSet);
                                                    false -> xar_cpp_render_type_alias_env(F, Env, Stbl)
                                                end
                                            end,
                                            Ann_7 = case al_truthy(Annotate) of
                                                true -> xar_cpp_annotate_line(F);
                                                false -> ""
                                            end,
                                            Doc_3 = xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx),
                                            xar_cpp_render_pass1(
                                                Rem,
                                                LastTy,
                                                AllTys,
                                                FwdTypes,
                                                al_put(Defined, Tlow, true),
                                                SplitMods,
                                                SplitStates,
                                                Stbl,
                                                Annotate,
                                                Env,
                                                Docmap,
                                                DocPfx,
                                                [Code_6 | [Doc_3 | al_cons(Ann_7, Acc)]]
                                            )
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Add both bare symbol and trailing `/member` suffix into `acc` so cross-module references match split-module forward decls.
xar_cpp_add_member_refs(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            S = al_car(Ks),
            Sl = xar_last_slash_loop(S, 0, al_len(S), -1),
            A1 = al_put(Acc, S, true),
            A2 = case ((Sl > 0) andalso (al_wrap((Sl + 1)) < al_len(S))) of
                true -> al_put(A1, al_sub(S, al_wrap((Sl + 1)), al_len(S)), true);
                false -> A1
            end,
            xar_cpp_add_member_refs(al_cdr(Ks), A2)
    end.

%% Collect prototypes for functions inside a split module referenced by any earlier form in the enclosing scope.
xar_cpp_collect_mod_needed_protos(Body, Idx, LastVal, WantRefs, Menv, Stbl, Acc) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            F = al_car(Body),
            Kw = xar_env_kw(Menv),
            Cm = xar_env_curmod(Menv),
            {values, Fraw, Ktag} = xar_cpp_fn_form_info(F),
            IsSurv = ((not (Fraw =:= nil orelse Fraw =:= [])) andalso
                (maps:get(xar_cpp_fn_name_for(Fraw, Cm, Kw), LastVal, nil) =:= Idx)),
            Proto = case (al_truthy(IsSurv) andalso maps:is_key(Fraw, WantRefs)) of
                true -> xar_cpp_render_defun_proto(F, Ktag, Menv, Stbl);
                false -> ""
            end,
            Acc2 = case (al_len(Proto) > 0) of
                true -> al_cons(Proto, Acc);
                false -> Acc
            end,
            xar_cpp_collect_mod_needed_protos(
                al_cdr(Body),
                al_wrap((Idx + 1)),
                LastVal,
                WantRefs,
                Menv,
                Stbl,
                Acc2
            )
    end.

%% Emit `namespace M { protos... }` forward decls for split modules whose functions are referenced by earlier enclosing forms.
xar_cpp_emit_split_mod_fwds(Forms, Idx, SplitMods, SplitStates, SeenRefs, Stbl, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case maps:is_key(Idx, SplitMods) of
                true ->
                    St = maps:get(Idx, SplitStates, nil),
                    Ns = al_at(St, 0),
                    Body = al_at(St, 1),
                    Menv1 = al_at(St, 2),
                    MlastVal = al_at(St, 3),
                    Want = xar_cpp_add_member_refs(maps:keys(SeenRefs), #{}),
                    Protos = xar_cpp_collect_mod_needed_protos(Body, 0, MlastVal, Want, Menv1, Stbl, nil),
                    Blk = case (al_len(Protos) =:= 0) of
                        true -> "";
                        false -> ("namespace " ++ Ns ++ " {\n" ++ Protos ++ "}  // namespace " ++ Ns ++ "\n\n")
                    end,
                    Seen2 = xar_cpp_collect_form_refs(F, SeenRefs),
                    xar_cpp_emit_split_mod_fwds(
                        Rem,
                        al_wrap((Idx + 1)),
                        SplitMods,
                        SplitStates,
                        Seen2,
                        Stbl,
                        case (al_len(Blk) > 0) of
                            true -> al_cons(Blk, Acc);
                            false -> Acc
                        end
                    );
                false ->
                    Skip = ((is_list(F) andalso F =/= []) andalso
                        is_atom(al_car(F)) andalso
                        ((al_car(F) =:= export) orelse (al_car(F) =:= import))),
                    Seen2_1 = case al_truthy(Skip) of
                        true -> SeenRefs;
                        false -> xar_cpp_collect_form_refs(F, SeenRefs)
                    end,
                    xar_cpp_emit_split_mod_fwds(Rem, al_wrap((Idx + 1)), SplitMods, SplitStates, Seen2_1, Stbl, Acc)
            end
    end.

%% Render the Pass 2 (value definitions, internal forward decls, and init blocks) half of a split `(module ...)`.
xar_cpp_render_module_p2(Mstate, Stbl, Annotate, Docmap) ->
    Ns = al_at(Mstate, 0),
    Body = al_at(Mstate, 1),
    Menv1 = al_at(Mstate, 2),
    MlastVal = al_at(Mstate, 3),
    Mp2 = al_at(Mstate, 4),
    Msplit = al_at(Mstate, 5),
    MsplitSt = al_at(Mstate, 6),
    Cpfx = al_at(Mstate, 7),
    {values, MfnFwds, MfwdSet} = xar_cpp_collect_fwd_decls_loop(Body, 0, MlastVal, nil, #{}, Menv1, Stbl, nil, #{}),
    MsplitFwds = case (al_len(maps:keys(Msplit)) =:= 0) of
        true -> "";
        false -> xar_cpp_emit_split_mod_fwds(Body, 0, Msplit, MsplitSt, #{}, Stbl, nil)
    end,
    Mp2Str = xar_cpp_render_pass2(
        Mp2,
        MlastVal,
        MsplitSt,
        al_put(Stbl, "__cpp_fwd_fns", MfwdSet),
        Annotate,
        Menv1,
        Docmap,
        Cpfx,
        nil
    ),
    Inner = (MfnFwds ++ MsplitFwds ++ Mp2Str),
    case (al_len(Inner) =:= 0) of
        true -> "";
        false -> ("namespace " ++ Ns ++ " {\n\n" ++ Inner ++ "}  // namespace " ++ Ns ++ "\n\n")
    end.

%% Render Pass 2 forms (`def`/`defmacro`/`defvar`/split module values/top-level exprs) skipping shadowed redefinitions.
xar_cpp_render_pass2(Items, LastVal, SplitStates, Stbl, Annotate, Env, Docmap, DocPfx, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Item = al_car(Items),
            Idx = al_car(Item),
            F = al_cdr(Item),
            Rem = al_cdr(Items),
            Kw = xar_env_kw(Env),
            Cm = xar_env_curmod(Env),
            case al_truthy(xar_impl_form_p(F)) of
                true -> Code = xar_cpp_render_impl_env(F, Env, Stbl),
                Ann = case al_truthy(Annotate) of
                    true -> xar_cpp_annotate_line(F);
                    false -> ""
                end,
                Doc = xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx),
                xar_cpp_render_pass2(
                    Rem,
                    LastVal,
                    SplitStates,
                    Stbl,
                    Annotate,
                    Env,
                    Docmap,
                    DocPfx,
                    [Code | [Doc | al_cons(Ann, Acc)]]
                );
                false -> case al_truthy(xar_cpp_is_fn_or_macro_p(F)) of
                    true -> {values, Fraw, Ktag} = xar_cpp_fn_form_info(F),
                    Cn = xar_cpp_fn_name_for(Fraw, Cm, Kw),
                    case (not (maps:get(Cn, LastVal, nil) =:= Idx)) of
                        true -> xar_cpp_render_pass2(Rem, LastVal, SplitStates, Stbl, Annotate, Env, Docmap, DocPfx, Acc);
                        false ->
                            Code_1 = xar_cpp_render_defun_env(F, Ktag, Env, Stbl),
                            Ann_1 = case al_truthy(Annotate) of
                                true -> xar_cpp_annotate_line(F);
                                false -> ""
                            end,
                            Doc_1 = xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx),
                            xar_cpp_render_pass2(
                                Rem,
                                LastVal,
                                SplitStates,
                                Stbl,
                                Annotate,
                                Env,
                                Docmap,
                                DocPfx,
                                [Code_1 | [Doc_1 | al_cons(Ann_1, Acc)]]
                            )
                    end;
                    false -> case ((is_list(F) andalso F =/= []) andalso
                        is_atom(al_car(F)) andalso
                        (al_str(al_car(F)) =:= "defvar") andalso
                        (xar_proper_list_len(F) >= 2) andalso
                        is_atom(al_car(al_cdr(F)))) of
                        true -> Vn = xar_cpp_sanitize_ident(al_str(al_car(al_cdr(F))), Kw),
                        case (not (maps:get(Vn, LastVal, nil) =:= Idx)) of
                            true -> xar_cpp_render_pass2(Rem, LastVal, SplitStates, Stbl, Annotate, Env, Docmap, DocPfx, Acc);
                            false ->
                                Vval = case (xar_proper_list_len(F) >= 3) of
                                    true -> xar_cpp_render_expr(al_car(al_cdr(al_cdr(F))), Env, Stbl);
                                    false -> "nullptr"
                                end,
                                Ann_2 = case al_truthy(Annotate) of
                                    true -> xar_cpp_annotate_line(F);
                                    false -> ""
                                end,
                                Doc_2 = xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx),
                                xar_cpp_render_pass2(
                                    Rem,
                                    LastVal,
                                    SplitStates,
                                    Stbl,
                                    Annotate,
                                    Env,
                                    Docmap,
                                    DocPfx,
                                    [("inline auto " ++ Vn ++ " = " ++ Vval ++ ";\n\n") | [Doc_2 | al_cons(Ann_2, Acc)]]
                                )
                        end;
                        false -> case ((is_list(F) andalso F =/= []) andalso
                            is_atom(al_car(F)) andalso
                            (al_str(al_car(F)) =:= "module") andalso
                            (xar_proper_list_len(F) >= 2) andalso
                            is_atom(al_car(al_cdr(F)))) of
                            true -> Mstate = case (SplitStates =:= nil orelse SplitStates =:= []) of
                                true -> nil;
                                false -> maps:get(Idx, SplitStates, nil)
                            end,
                            case (not (Mstate =:= nil orelse Mstate =:= [])) of
                                true ->
                                    Code_2 = xar_cpp_render_module_p2(Mstate, Stbl, Annotate, Docmap),
                                    HadP1 = al_at(Mstate, 8),
                                    Ann_3 = case (al_truthy(Annotate) andalso (not al_truthy(HadP1)) andalso (al_len(Code_2) > 0)) of
                                        true -> xar_cpp_annotate_line(F);
                                        false -> ""
                                    end,
                                    Doc_3 = case ((not al_truthy(HadP1)) andalso (al_len(Code_2) > 0)) of
                                        true -> xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx);
                                        false -> ""
                                    end,
                                    Acc2 = case (al_len(Code_2) > 0) of
                                        true -> [Code_2 | [Doc_3 | al_cons(Ann_3, Acc)]];
                                        false -> Acc
                                    end,
                                    xar_cpp_render_pass2(Rem, LastVal, SplitStates, Stbl, Annotate, Env, Docmap, DocPfx, Acc2);
                                false ->
                                    Cpfx = case (DocPfx =:= "t:") of
                                        true -> ("m:" ++ al_str(Idx) ++ ":");
                                        false -> ""
                                    end,
                                    Code_3 = xar_cpp_render_module_env(F, Env, Stbl, Annotate, Docmap, Cpfx),
                                    Ann_4 = case al_truthy(Annotate) of
                                        true -> xar_cpp_annotate_line(F);
                                        false -> ""
                                    end,
                                    Doc_4 = xar_cpp_render_docblock_for(F, Docmap, DocPfx, Idx),
                                    xar_cpp_render_pass2(
                                        Rem,
                                        LastVal,
                                        SplitStates,
                                        Stbl,
                                        Annotate,
                                        Env,
                                        Docmap,
                                        DocPfx,
                                        [Code_3 | [Doc_4 | al_cons(Ann_4, Acc)]]
                                    )
                            end;
                            false -> Muts0 = xar_cpp_collect_muts(F, #{}),
                            Muts = case (al_len(maps:keys(Muts0)) =:= 0) of
                                true -> nil;
                                false -> Muts0
                            end,
                            StblIn = al_put(xar_cpp_stbl_in_fn(Stbl), "__cpp_muts", Muts),
                            Code_4 = ("[[maybe_unused]] static const int xar_init_" ++ al_str(Idx) ++ " = []() -> int {\n" ++ xar_cpp_render_stmts([F], "void", 1, Env, StblIn, nil, nil) ++ "  return 0;\n}();\n\n"),
                            Ann_5 = case al_truthy(Annotate) of
                                true -> xar_cpp_annotate_line(F);
                                false -> ""
                            end,
                            xar_cpp_render_pass2(
                                Rem,
                                LastVal,
                                SplitStates,
                                Stbl,
                                Annotate,
                                Env,
                                Docmap,
                                DocPfx,
                                [Code_4 | al_cons(Ann_5, Acc)]
                            )
                        end
                    end
                end
            end
    end.

%% Render a full C++20 scope (top-level or namespace): type forward decls -> Pass 1 types/imports/modules -> O(N) struct/fn/macro/split-mod forward decls -> Pass 2 defs/inits.
xar_cpp_render_scope(Forms, Env, Stbl, Annotate, Docmap, DocPfx) ->
    {values, LastVal, LastTy, AllTys, RawVals} = xar_cpp_scope_last_defs(Forms, 0, Env, Stbl, #{}, #{}, #{}, #{}),
    {values, P1, P2, SplitMods} = xar_cpp_partition_scope(Forms, 0, RawVals, nil, nil, #{}),
    NeedFwd = xar_cpp_find_fwd_types(Forms, 0, LastTy, AllTys, #{}, Env, Stbl, #{}),
    TypeFwds = xar_cpp_emit_fwd_types_loop(Forms, 0, LastTy, NeedFwd, Env, Stbl, nil),
    {values, Env1, P1Str, SplitStates} = xar_cpp_render_pass1(
        P1,
        LastTy,
        AllTys,
        NeedFwd,
        #{},
        SplitMods,
        #{},
        Stbl,
        Annotate,
        Env,
        Docmap,
        DocPfx,
        nil
    ),
    {values, FnFwds0, FwdSet} = xar_cpp_collect_fwd_decls_loop(Forms, 0, LastVal, RawVals, #{}, Env1, Stbl, nil, #{}),
    FnFwds = case (al_len(FnFwds0) =:= 0) of
        true -> "";
        false -> (xar_cpp_collect_struct_fwds_loop(Forms, 0, LastTy, Env1, Stbl, nil) ++ FnFwds0)
    end,
    SplitFwds = case (al_len(maps:keys(SplitMods)) =:= 0) of
        true -> "";
        false -> xar_cpp_emit_split_mod_fwds(Forms, 0, SplitMods, SplitStates, #{}, Stbl, nil)
    end,
    P2Str = xar_cpp_render_pass2(
        P2,
        LastVal,
        SplitStates,
        al_put(Stbl, "__cpp_fwd_fns", FwdSet),
        Annotate,
        Env1,
        Docmap,
        DocPfx,
        nil
    ),
    (TypeFwds ++ P1Str ++ FnFwds ++ SplitFwds ++ P2Str).

%% Render a `(module ...)` block as a C++20 `namespace mod::path { ... }  // namespace mod::path` block.
xar_cpp_render_module_env(Form, Env, Stbl, Annotate, Docmap, DocPfx) ->
    Mname = al_str(al_car(al_cdr(Form))),
    Mlow = string:lowercase(Mname),
    Kw = xar_env_kw(Env),
    Ns = xar_cpp_fmt_mod_path(Mname, Kw),
    Body = al_cdr(al_cdr(Form)),
    Menv0 = xar_env_with_mod(xar_env_with_used(xar_cpp_env_empty(Stbl), xar_env_used(Env)), Mlow, #{}, #{}),
    Menv = xar_cpp_env_seed_top_defs(Body, Menv0),
    Bstr = xar_cpp_render_scope(Body, Menv, Stbl, Annotate, Docmap, DocPfx),
    ("namespace " ++ Ns ++ " {\n\n" ++ Bstr ++ "}  // namespace " ++ Ns ++ "\n\n").

%% Emit lightweight C++20 definitions only for the `Al*` types and `sexp`/`al_*` helpers referenced in the rendered body.
xar_cpp_prelude_code(Used) ->
    (case (maps:is_key("AlSym", Used) orelse maps:is_key("al_sym", Used)) of
    true -> ("struct AlSym {\n" ++ "  std::string name;\n" ++ "  bool operator==(const AlSym&) const = default;\n" ++ "};\n" ++ "template <> struct std::hash<AlSym> {\n" ++ "  std::size_t operator()(const AlSym& s) const noexcept { return std::hash<std::string>{}(s.name); }\n" ++ "};\n\n");
    false -> ""
end ++ case maps:is_key("AlPid", Used) of
    true -> ("template <typename M = void>\n" ++ "struct AlPid {\n" ++ "  int64_t id{};\n" ++ "  AlPid() = default;\n" ++ "  AlPid(int64_t v) : id(v) {}\n" ++ "  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>\n" ++ "  AlPid(const AlPid<U>& o) : id(o.id) {}\n" ++ "  operator int64_t() const { return id; }\n" ++ "  bool operator==(const AlPid&) const = default;\n" ++ "};\n\n");
    false -> ""
end ++ case (maps:is_key("AlBox", Used) orelse maps:is_key("al_unbox", Used)) of
    true -> ("template <typename T, typename U> struct al_box_accepts : std::is_same<T, U> {};\n" ++ "template <typename... Alts, typename U>\n" ++ "struct al_box_accepts<std::variant<Alts...>, U>\n" ++ "  : std::bool_constant<std::is_same_v<std::variant<Alts...>, U> || (std::is_same_v<Alts, U> || ...)> {};\n" ++ "template <typename T> struct AlBox {\n" ++ "  std::shared_ptr<T> ptr;\n" ++ "  AlBox() = default;\n" ++ "  AlBox(std::nullptr_t) : ptr(nullptr) {}\n" ++ "  AlBox(std::shared_ptr<T> p) : ptr(std::move(p)) {}\n" ++ "  template <typename U, std::enable_if_t<al_box_accepts<T, std::decay_t<U>>::value, int> = 0>\n" ++ "  AlBox(U&& v) : ptr(std::make_shared<T>(std::forward<U>(v))) {}\n" ++ "  const T& operator*() const { return *ptr; }\n" ++ "  T& operator*() { return *ptr; }\n" ++ "  const T* operator->() const { return ptr.get(); }\n" ++ "  T* operator->() { return ptr.get(); }\n" ++ "  explicit operator bool() const { return ptr != nullptr; }\n" ++ "  bool is_null() const { return ptr == nullptr; }\n" ++ "  operator const T&() const { return *ptr; }\n" ++ "};\n\n");
    false -> ""
end ++ case maps:is_key("AlVal", Used) of
    true ->
        ("struct AlVal {\n" ++ "  enum class Kind : uint8_t { Nil, Bool, Int, F64, Str, Sym, Other } kind = Kind::Nil;\n" ++ "  int64_t iv = 0;\n" ++ "  double fv = 0.0;\n" ++ "  std::string sv{};\n" ++ "  AlVal() = default;\n" ++ "  AlVal(std::nullptr_t) : kind(Kind::Nil) {}\n" ++ "  AlVal(bool b) : kind(b ? Kind::Bool : Kind::Nil), iv(b ? 1 : 0) {}\n" ++ "  template <typename T, std::enable_if_t<std::is_integral_v<std::decay_t<T>> && !std::is_same_v<std::decay_t<T>, bool>, int> = 0>\n" ++ "  AlVal(T x) : kind(Kind::Int), iv(static_cast<int64_t>(x)) {}\n" ++ "  template <typename T, std::enable_if_t<std::is_floating_point_v<std::decay_t<T>>, int> = 0>\n" ++ "  AlVal(T x) : kind(Kind::F64), fv(static_cast<double>(x)) {}\n" ++ "  AlVal(std::string s) : kind(Kind::Str), sv(std::move(s)) {}\n" ++ "  AlVal(const char* s) : kind(s ? Kind::Str : Kind::Nil), sv(s ? s : \"\") {}\n" ++ "  AlVal(const AlVal&) = default;\n" ++ "  AlVal(AlVal&&) = default;\n" ++ "  AlVal& operator=(const AlVal&) = default;\n" ++ "  AlVal& operator=(AlVal&&) = default;\n" ++ "  template <typename T, std::enable_if_t<\n" ++ "    !std::is_same_v<std::decay_t<T>, AlVal> &&\n" ++ "    !std::is_same_v<std::decay_t<T>, std::nullptr_t> &&\n" ++ "    !std::is_same_v<std::decay_t<T>, bool> &&\n" ++ "    !std::is_integral_v<std::decay_t<T>> &&\n" ++ "    !std::is_floating_point_v<std::decay_t<T>> &&\n" ++ "    !std::is_same_v<std::decay_t<T>, std::string> &&\n" ++ "    !std::is_same_v<std::decay_t<T>, const char*> &&\n" ++ "    !std::is_same_v<std::decay_t<T>, char*>, int> = 0>\n" ++ "  AlVal(T&& x) : kind(Kind::Other) {\n" ++ "    if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) {\n" ++ "      kind = Kind::Sym; sv = x.name;\n" ++ "    } else if constexpr (requires { x.has_value(); *x; }) {\n" ++ "      if (x.has_value()) *this = AlVal(*x);\n" ++ "      else kind = Kind::Nil;\n" ++ "    } else { (void)x; }\n" ++ "  }\n" ++ "  bool is_null() const { return kind == Kind::Nil; }\n" ++ "  bool is_int() const { return kind == Kind::Int; }\n" ++ "  bool is_f64() const { return kind == Kind::F64; }\n" ++ "  bool is_str() const { return kind == Kind::Str; }\n" ++ "  bool is_sym() const { return kind == Kind::Sym; }\n" ++ "  explicit operator bool() const { return !is_null(); }\n" ++ "  operator int64_t() const { return kind == Kind::Int ? iv : (kind == Kind::F64 ? static_cast<int64_t>(fv) : 0); }\n" ++ "  explicit operator double() const { return kind == Kind::F64 ? fv : (kind == Kind::Int ? static_cast<double>(iv) : 0.0); }\n" ++ "  operator std::string() const { return sv; }\n" ++ case (maps:is_key("AlSym", Used) orelse maps:is_key("al_sym", Used)) of
    true -> "  operator AlSym() const { return AlSym{sv}; }\n";
    false -> ""
end ++ "  template <typename T> operator std::vector<T>() const { return {}; }\n" ++ "  template <typename K, typename V> operator std::unordered_map<K, V>() const { return {}; }\n" ++ "  template <typename A, typename B> operator std::pair<A, B>() const { return {}; }\n" ++ "  template <typename... Ts> operator std::tuple<Ts...>() const { return {}; }\n" ++ "  template <typename T> const T* try_as() const { return nullptr; }\n" ++ "  template <typename... Args> AlVal operator()(Args&&...) const { return {}; }\n" ++ "  AlVal operator-() const {\n" ++ "    if (kind == Kind::Int) return AlVal(static_cast<int64_t>(0ULL - static_cast<uint64_t>(iv)));\n" ++ "    if (kind == Kind::F64) return AlVal(-fv);\n" ++ "    return {};\n" ++ "  }\n" ++ "  AlVal operator~() const { return kind == Kind::Int ? AlVal(~iv) : AlVal{}; }\n" ++ "  bool operator!() const { return is_null(); }\n" ++ "  template <typename T> static constexpr bool is_mix_v = std::is_arithmetic_v<std::decay_t<T>> || std::is_same_v<std::decay_t<T>, std::nullptr_t> || std::is_same_v<std::decay_t<T>, std::string> || std::is_same_v<std::decay_t<T>, const char*>;\n" ++ "  template <typename A, typename B> static constexpr bool is_mixed_pair_v = (std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>) || (is_mix_v<A> && std::is_same_v<std::decay_t<B>, AlVal>);\n" ++ "  friend AlVal operator+(const AlVal& a, const AlVal& b) {\n" ++ "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) + static_cast<uint64_t>(b.iv)));\n" ++ "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv + b.fv);\n" ++ "    return {};\n" ++ "  }\n" ++ "  friend AlVal operator-(const AlVal& a, const AlVal& b) {\n" ++ "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) - static_cast<uint64_t>(b.iv)));\n" ++ "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv - b.fv);\n" ++ "    return {};\n" ++ "  }\n" ++ "  friend AlVal operator*(const AlVal& a, const AlVal& b) {\n" ++ "    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) * static_cast<uint64_t>(b.iv)));\n" ++ "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv * b.fv);\n" ++ "    return {};\n" ++ "  }\n" ++ "  friend AlVal operator/(const AlVal& a, const AlVal& b) {\n" ++ "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv / b.fv);\n" ++ "    return {};\n" ++ "  }\n" ++ "  friend AlVal operator%(const AlVal&, const AlVal&) { return {}; }\n" ++ "  friend AlVal operator<<(const AlVal&, const AlVal&) { return {}; }\n" ++ "  friend AlVal operator>>(const AlVal&, const AlVal&) { return {}; }\n" ++ "  friend AlVal operator&(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv & b.iv) : AlVal{}; }\n" ++ "  friend AlVal operator|(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv | b.iv) : AlVal{}; }\n" ++ "  friend AlVal operator^(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv ^ b.iv) : AlVal{}; }\n" ++ "  friend bool operator==(const AlVal& a, const AlVal& b) {\n" ++ "    if (a.kind != b.kind) return false;\n" ++ "    switch (a.kind) {\n" ++ "      case Kind::Nil: return true;\n" ++ "      case Kind::Bool:\n" ++ "      case Kind::Int: return a.iv == b.iv;\n" ++ "      case Kind::F64: return a.fv == b.fv;\n" ++ "      case Kind::Str:\n" ++ "      case Kind::Sym: return a.sv == b.sv;\n" ++ "      default: return false;\n" ++ "    }\n" ++ "  }\n" ++ "  friend bool operator<(const AlVal& a, const AlVal& b) {\n" ++ "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv < b.iv;\n" ++ "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv < b.fv;\n" ++ "    return false;\n" ++ "  }\n" ++ "  friend bool operator<=(const AlVal& a, const AlVal& b) {\n" ++ "    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv <= b.iv;\n" ++ "    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv <= b.fv;\n" ++ "    return false;\n" ++ "  }\n" ++ "  friend bool operator>(const AlVal& a, const AlVal& b) { return b < a; }\n" ++ "  friend bool operator>=(const AlVal& a, const AlVal& b) { return b <= a; }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator+(const A& a, const B& b) { return AlVal(a) + AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator-(const A& a, const B& b) { return AlVal(a) - AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator*(const A& a, const B& b) { return AlVal(a) * AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator/(const A& a, const B& b) { return AlVal(a) / AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator%(const A& a, const B& b) { return AlVal(a) % AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator&(const A& a, const B& b) { return AlVal(a) & AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator|(const A& a, const B& b) { return AlVal(a) | AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator^(const A& a, const B& b) { return AlVal(a) ^ AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>, int> = 0> friend bool operator==(const A& a, const B& b) { return a == AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<(const A& a, const B& b) { return AlVal(a) < AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<=(const A& a, const B& b) { return AlVal(a) <= AlVal(b); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>(const A& a, const B& b) { return AlVal(b) < AlVal(a); }\n" ++ "  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>=(const A& a, const B& b) { return AlVal(b) <= AlVal(a); }\n" ++ "};\n" ++ "template <> struct std::hash<AlVal> {\n" ++ "  std::size_t operator()(const AlVal& v) const noexcept {\n" ++ "    return std::hash<int64_t>{}(v.iv) ^ std::hash<std::string>{}(v.sv);\n" ++ "  }\n" ++ "};\n\n");
    false -> ""
end ++ case maps:is_key("AlPair", Used) of
    true -> ("struct AlPair {\n" ++ "  AlVal head;\n" ++ "  AlVal tail;\n" ++ "  template <typename A, typename B>\n" ++ "  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }\n" ++ "};\n\n");
    false -> ""
end ++ case maps:is_key("AlMap", Used) of
    true -> "using AlMap = std::unordered_map<AlVal, AlVal>;\n\n";
    false -> ""
end ++ case maps:is_key("al_sym", Used) of
    true -> "inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }\n";
    false -> ""
end ++ case maps:is_key("sexp", Used) of
    true -> "template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_list", Used) of
    true -> "template <typename... Args> inline AlVal al_list(Args&&...) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_is_null", Used) of
    true -> ("template <typename T> inline bool al_is_null(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return true; }\n" ++ "  else if constexpr (std::is_same_v<D, bool>) return !x;\n" ++ "  else if constexpr (requires { x.is_null(); }) return x.is_null();\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_is_null(*x);\n" ++ "  else if constexpr (requires { x.has_value(); }) return !x.has_value();\n" ++ "  else if constexpr (std::is_pointer_v<std::remove_cv_t<std::remove_reference_t<T>>>) return x == nullptr;\n" ++ "  else { (void)x; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_list_empty", Used) of
    true -> ("template <typename T> inline bool al_list_empty(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);\n" ++ "  else if constexpr (!std::is_same_v<D, std::string> &&\n" ++ "                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();\n" ++ "  else return al_is_null(x);\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_truthy", Used) of
    true -> "template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }\n";
    false -> ""
end ++ case maps:is_key("al_narrow", Used) of
    true -> ("template <typename R, typename T> inline R al_narrow(T&& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (std::is_same_v<D, R>) return static_cast<T&&>(x);\n" ++ "  else if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return R{}; }\n" ++ "  else if constexpr (requires { typename R::value_type; std::declval<const R&>().has_value(); *std::declval<const R&>(); }) {\n" ++ "    if constexpr (requires { x.is_null(); }) return x.is_null() ? R{} : R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n" ++ "    else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? R(al_narrow<typename R::value_type>(*x)) : R{};\n" ++ "    else return R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));\n" ++ "  } else if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_narrow<R>(*x) : R{};\n" ++ "  else if constexpr (!std::is_pointer_v<D> && requires { static_cast<bool>(x); *x; }) return static_cast<bool>(x) ? al_narrow<R>(*x) : R{};\n" ++ "  else if constexpr (!std::is_same_v<R, std::string> && !std::is_same_v<D, std::string> &&\n" ++ "                     requires { typename R::value_type; std::declval<R&>().push_back(std::declval<typename R::value_type>()); } &&\n" ++ "                     requires { x.begin(); x.end(); x.size(); }) {\n" ++ "    R out;\n" ++ "    if constexpr (requires { out.reserve(x.size()); }) out.reserve(x.size());\n" ++ "    for (const auto& e : x) out.push_back(al_narrow<typename R::value_type>(e));\n" ++ "    return out;\n" ++ "  } else { (void)x; return R{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_and", Used) of
    true -> "template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }\n";
    false -> ""
end ++ case maps:is_key("al_or", Used) of
    true -> "template <typename A, typename F> inline AlVal al_or(const A& a, F&& b) { return al_truthy(a) ? AlVal(a) : AlVal(b()); }\n";
    false -> ""
end ++ case maps:is_key("al_if", Used) of
    true -> ("template <typename F1, typename F2> inline auto al_if(bool c, F1&& a, F2&& b) {\n" ++ "  using R1 = std::decay_t<std::invoke_result_t<F1>>;\n" ++ "  using R2 = std::decay_t<std::invoke_result_t<F2>>;\n" ++ "  if constexpr (std::is_same_v<R1, R2>) {\n" ++ "    return c ? a() : b();\n" ++ "  } else if constexpr ((std::is_same_v<R1, std::string> && !std::is_same_v<R2, std::nullptr_t> && std::is_convertible_v<R2, std::string_view>) ||\n" ++ "                       (std::is_same_v<R2, std::string> && !std::is_same_v<R1, std::nullptr_t> && std::is_convertible_v<R1, std::string_view>)) {\n" ++ "    return c ? std::string(a()) : std::string(b());\n" ++ "  } else if constexpr (std::is_integral_v<R1> && !std::is_same_v<R1, bool> &&\n" ++ "                       std::is_integral_v<R2> && !std::is_same_v<R2, bool>) {\n" ++ "    return c ? static_cast<int64_t>(a()) : static_cast<int64_t>(b());\n" ++ "  } else {\n" ++ "    return c ? AlVal(a()) : AlVal(b());\n" ++ "  }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_first_val", Used) of
    true -> ("template <typename T> struct al_is_tuple : std::false_type {};\n" ++ "template <typename... Ts> struct al_is_tuple<std::tuple<Ts...>> : std::true_type {};\n" ++ "template <typename T> inline auto al_first_val(T&& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (al_is_tuple<D>::value) {\n" ++ "    if constexpr (std::tuple_size_v<D> > 0) return std::get<0>(std::forward<T>(x));\n" ++ "    else return nullptr;\n" ++ "  } else {\n" ++ "    return std::forward<T>(x);\n" ++ "  }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_unbox", Used) of
    true -> ("template <typename T> inline const T& al_unbox(const T& x) { return x; }\n" ++ "template <typename... Alts> inline const std::variant<Alts...>& al_unbox(const AlBox<std::variant<Alts...>>& x) { return *x.ptr; }\n");
    false -> ""
end ++ case (maps:is_key("al_shl", Used) orelse
    maps:is_key("al_shr", Used) orelse
    maps:is_key("al_fx_add", Used) orelse
    maps:is_key("al_fx_sub", Used) orelse
    maps:is_key("al_fx_mul", Used) orelse
    maps:is_key("al_fx_div", Used) orelse
    maps:is_key("al_fx_neg", Used)) of
    true -> "inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }\n";
    false -> ""
end ++ case (maps:is_key("al_div", Used) orelse maps:is_key("al_fx_div", Used)) of
    true -> ("template <typename A, typename B> inline auto al_div(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n" ++ "    return static_cast<double>(a) / static_cast<double>(b);\n" ++ "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" ++ "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n" ++ "    if (y == 0) throw std::runtime_error(\"division by zero\");\n" ++ "    if (x == (-9223372036854775807LL - 1) && y == -1) return static_cast<int64_t>(-9223372036854775807LL - 1);\n" ++ "    const int64_t q = x / y, r = x % y;\n" ++ "    return (r != 0 && ((x < 0) != (y < 0))) ? (q - 1) : q;\n" ++ "  } else { (void)a; (void)b; return AlVal{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_fx_div", Used) of
    true -> ("template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" ++ "    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));\n" ++ "  } else { return al_div(a, b); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_mod", Used) of
    true -> ("template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" ++ "    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);\n" ++ "    if (y == 0) throw std::runtime_error(\"modulo by zero\");\n" ++ "    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};\n" ++ "    const int64_t m = x % y;\n" ++ "    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;\n" ++ "  } else { (void)a; (void)b; return AlVal{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_shl", Used) of
    true -> ("template <typename A, typename B> inline auto al_shl(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" ++ "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) << (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL));\n" ++ "  } else { (void)a; (void)b; return AlVal{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_shr", Used) of
    true -> ("template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" ++ "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);\n" ++ "  } else { (void)a; (void)b; return AlVal{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_fx_add", Used) of
    true -> ("template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" ++ "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));\n" ++ "  } else { return AlVal(a) + AlVal(b); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_fx_sub", Used) of
    true -> ("template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" ++ "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));\n" ++ "  } else { return AlVal(a) - AlVal(b); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_fx_mul", Used) of
    true -> ("template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {\n" ++ "    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));\n" ++ "  } else { return AlVal(a) * AlVal(b); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_fx_neg", Used) of
    true -> ("template <typename A> inline auto al_fx_neg(const A& a) {\n" ++ "  using DA = std::decay_t<A>;\n" ++ "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n" ++ "    return al_fx_wrap(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n" ++ "  } else if constexpr (std::is_floating_point_v<DA>) {\n" ++ "    return -static_cast<double>(a);\n" ++ "  } else { return -AlVal(a); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_neg", Used) of
    true -> ("template <typename A> inline auto al_neg(const A& a) {\n" ++ "  using DA = std::decay_t<A>;\n" ++ "  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool>) {\n" ++ "    return static_cast<int64_t>(0ULL - static_cast<uint64_t>(static_cast<int64_t>(a)));\n" ++ "  } else if constexpr (std::is_floating_point_v<DA>) {\n" ++ "    return -static_cast<double>(a);\n" ++ "  } else { return -AlVal(a); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_eq", Used) of
    true -> ("template <typename A, typename B> inline bool al_eq(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n" ++ "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n" ++ "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n" ++ "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n" ++ "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n" ++ "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n" ++ "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n" ++ "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n" ++ "    else { (void)a; (void)b; return false; }\n" ++ "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n" ++ "  else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n" ++ "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) return static_cast<double>(a) == static_cast<double>(b);\n" ++ "  else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) return std::string_view(a) == std::string_view(b);\n" ++ "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n" ++ "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n" ++ "  else { (void)a; (void)b; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_equal", Used) of
    true -> ("template <typename A, typename B> inline bool al_equal(const A& a, const B& b) {\n" ++ "  using DA = std::decay_t<A>; using DB = std::decay_t<B>;\n" ++ "  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }\n" ++ "  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {\n" ++ "    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }\n" ++ "    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }\n" ++ "    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }\n" ++ "    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }\n" ++ "    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }\n" ++ "    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }\n" ++ "    else { (void)a; (void)b; return false; }\n" ++ "  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;\n" ++ "  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {\n" ++ "    const double x = static_cast<double>(a), y = static_cast<double>(b);\n" ++ "    return ((x != x) && (y != y)) || x == y;\n" ++ "  } else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) {\n" ++ "    return std::string_view(a) == std::string_view(b);\n" ++ "  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);\n" ++ "  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;\n" ++ "  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);\n" ++ "  else { (void)a; (void)b; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_cons", Used) of
    true -> ("template <typename H, typename T> inline auto al_cons(H&& h, const T& t) {\n" ++ "  using DT = std::decay_t<T>;\n" ++ "  if constexpr (requires { t.begin(); t.end(); t.size(); typename DT::value_type; requires !std::is_same_v<DT, std::string>; }) {\n" ++ "    using E = typename DT::value_type;\n" ++ "    if constexpr (std::is_constructible_v<E, H>) {\n" ++ "      DT r; r.reserve(t.size() + 1); r.push_back(E(std::forward<H>(h))); r.insert(r.end(), t.begin(), t.end()); return r;\n" ++ "    } else if constexpr (requires { h.has_value(); *h; requires std::is_constructible_v<E, decltype(*h)>; }) {\n" ++ "      DT r; r.reserve(t.size() + 1); r.push_back(h.has_value() ? E(*h) : E{}); r.insert(r.end(), t.begin(), t.end()); return r;\n" ++ "    } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n" ++ "  } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_head", Used) of
    true -> ("template <typename C> inline auto al_head(const C& xs) {\n" ++ "  using D = std::decay_t<C>;\n" ++ "  if constexpr (requires { xs.first; xs.second; }) return xs.first;\n" ++ "  else if constexpr (requires { xs.head; }) return xs.head;\n" ++ "  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());\n" ++ "  else { (void)xs; return AlVal{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_tail", Used) of
    true -> ("template <typename C> inline auto al_tail(const C& xs) {\n" ++ "  using D = std::decay_t<C>;\n" ++ "  if constexpr (requires { xs.first; xs.second; }) return xs.second;\n" ++ "  else if constexpr (requires { xs.tail; }) return xs.tail;\n" ++ "  else if constexpr (requires { xs.begin(); xs.end(); xs.empty(); } && !std::is_same_v<D, std::string>) {\n" ++ "    if (xs.empty()) return D{};\n" ++ "    auto it = xs.begin(); ++it;\n" ++ "    return D(it, xs.end());\n" ++ "  } else { (void)xs; return AlVal{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_list_head_or", Used) of
    true -> ("template <typename C, typename D> inline auto al_list_head_or(const C& xs, const D& d) {\n" ++ "  using DC = std::decay_t<C>;\n" ++ "  if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<DC, std::string>) {\n" ++ "    using E = typename DC::value_type;\n" ++ "    return xs.empty() ? static_cast<E>(d) : xs.front();\n" ++ "  } else { (void)xs; return AlVal(d); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_is_pair", Used) of
    true -> ("template <typename T> inline bool al_is_pair(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }\n" ++ "  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);\n" ++ "  else { (void)x; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_is_vec", Used) of
    true -> ("template <typename T> inline bool al_is_vec(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);\n" ++ "  else { (void)x; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_is_sym", Used) of
    true -> ("template <typename T> inline bool al_is_sym(const T& x) {\n" ++ "  if constexpr (requires { x.is_sym(); }) return x.is_sym();\n" ++ "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);\n" ++ "  else { (void)x; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_is_str", Used) of
    true -> ("template <typename T> inline bool al_is_str(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }\n" ++ "  else if constexpr (requires { x.is_str(); }) return x.is_str();\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);\n" ++ "  else { (void)x; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_is_int", Used) of
    true -> ("template <typename T> inline bool al_is_int(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }\n" ++ "  else if constexpr (requires { x.is_int(); }) return x.is_int();\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);\n" ++ "  else { (void)x; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_is_f64", Used) of
    true -> ("template <typename T> inline bool al_is_f64(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }\n" ++ "  else if constexpr (requires { x.is_f64(); }) return x.is_f64();\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);\n" ++ "  else { (void)x; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_is_map", Used) of
    true -> ("template <typename T> inline bool al_is_map(const T& x) {\n" ++ "  if constexpr (requires { typename std::decay_t<T>::mapped_type; }) { (void)x; return true; }\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_map(*x);\n" ++ "  else { (void)x; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_is_list", Used) of
    true -> "template <typename T> inline bool al_is_list(const T& x) { return al_is_null(x) || al_is_pair(x); }\n";
    false -> ""
end ++ case maps:is_key("al_is_future", Used) of
    true -> "template <typename T> inline bool al_is_future(const T&) { return false; }\n";
    false -> ""
end ++ case maps:is_key("al_is_pid", Used) of
    true -> "template <typename T> inline bool al_is_pid(const T& x) { return al_is_int(x); }\n";
    false -> ""
end ++ case maps:is_key("al_is_fn", Used) of
    true -> "template <typename T> inline bool al_is_fn(const T&) { return false; }\n";
    false -> ""
end ++ case maps:is_key("al_int", Used) of
    true -> ("template <typename T> inline int64_t al_int(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);\n" ++ "  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);\n" ++ "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<int64_t>(x);\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;\n" ++ "  else { (void)x; return 0; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_f64", Used) of
    true -> ("template <typename T> inline double al_f64(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);\n" ++ "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;\n" ++ "  else { (void)x; return 0.0; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_str", Used) of
    true -> ("template <typename T> inline std::string al_str(const T& x) {\n" ++ "  using D = std::decay_t<T>;\n" ++ "  if constexpr (std::is_same_v<D, std::string>) return x;\n" ++ "  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>) return std::string(x);\n" ++ "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return x ? std::string(x) : std::string{};\n" ++ "  else if constexpr (std::is_same_v<D, std::string_view>) return std::string(x);\n" ++ "  else if constexpr (std::is_same_v<D, bool>) return x ? \"t\" : \"nil\";\n" ++ "  else if constexpr (std::is_integral_v<D>) return std::to_string(static_cast<int64_t>(x));\n" ++ "  else if constexpr (std::is_floating_point_v<D>) return std::to_string(static_cast<double>(x));\n" ++ "  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) return x.name;\n" ++ "  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<std::string>(x);\n" ++ "  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_str(*x) : std::string(\"nil\");\n" ++ "  else { (void)x; return {}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_at", Used) of
    true -> ("template <typename C, typename I> inline auto al_at(const C& c, const I& idx) {\n" ++ "  using D = std::decay_t<C>;\n" ++ "  const int64_t raw = al_int(idx);\n" ++ "  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {\n" ++ "    const int64_t n = static_cast<int64_t>(c.size());\n" ++ "    const int64_t k = raw < 0 ? raw + n : raw;\n" ++ "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n" ++ "    return static_cast<int64_t>(static_cast<unsigned char>(c[static_cast<std::size_t>(k)]));\n" ++ "  } else if constexpr (requires { c.size(); c[std::size_t{0}]; typename D::value_type; }) {\n" ++ "    const int64_t n = static_cast<int64_t>(c.size());\n" ++ "    const int64_t k = raw < 0 ? raw + n : raw;\n" ++ "    if (k < 0 || k >= n) throw std::out_of_range(\"al_at\");\n" ++ "    return c[static_cast<std::size_t>(k)];\n" ++ "  } else { (void)c; (void)raw; return AlVal{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_at_c", Used) of
    true -> ("template <std::size_t I, typename C> inline auto al_at_c(const C& c) {\n" ++ "  using D = std::decay_t<C>;\n" ++ "  if constexpr (requires { std::tuple_size<D>::value; }) {\n" ++ "    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);\n" ++ "    else return AlVal{};\n" ++ "  } else { return al_at(c, static_cast<int64_t>(I)); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_nth", Used) of
    true -> "template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }\n";
    false -> ""
end ++ case maps:is_key("al_vec_ref", Used) of
    true -> "template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }\n";
    false -> ""
end ++ case maps:is_key("al_vec_get_or", Used) of
    true -> ("template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {\n" ++ "  using DC = std::decay_t<C>;\n" ++ "  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {\n" ++ "    using E = typename DC::value_type;\n" ++ "    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;\n" ++ "    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);\n" ++ "  } else { (void)c; (void)idx; return AlVal(d); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_vec_from_list", Used) of
    true -> ("template <typename C> inline auto al_vec_from_list(const C& xs) {\n" ++ "  using D = std::decay_t<C>;\n" ++ "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<D, std::string>) return xs;\n" ++ "  else { (void)xs; return std::vector<AlVal>{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_i64_vec_from_list", Used) of
    true -> "template <typename C> inline std::vector<int64_t> al_i64_vec_from_list(const C&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_f64_vec_from_list", Used) of
    true -> "template <typename C> inline std::vector<double> al_f64_vec_from_list(const C&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_f32_vec_from_list", Used) of
    true -> "template <typename C> inline std::vector<float> al_f32_vec_from_list(const C&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_i32_vec_from_list", Used) of
    true -> "template <typename C> inline std::vector<int32_t> al_i32_vec_from_list(const C&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_u8_vec_from_list", Used) of
    true -> "template <typename C> inline std::vector<uint8_t> al_u8_vec_from_list(const C&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_vec_sum", Used) of
    true -> ("template <typename C> inline auto al_vec_sum(const C& xs) {\n" ++ "  using D = std::decay_t<C>;\n" ++ "  if constexpr (requires { xs.begin(); xs.end(); typename D::value_type; requires !std::is_same_v<D, std::string> && std::is_arithmetic_v<typename D::value_type>; }) {\n" ++ "    using R = std::conditional_t<std::is_floating_point_v<typename D::value_type>, double, int64_t>;\n" ++ "    R acc = 0; for (const auto& v : xs) acc += static_cast<R>(v); return acc;\n" ++ "  } else { (void)xs; return int64_t{0}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_i32_vec_make", Used) of
    true -> "inline std::vector<int32_t> al_i32_vec_make(int64_t n, int64_t v) { return std::vector<int32_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<int32_t>(v)); }\n";
    false -> ""
end ++ case maps:is_key("al_i64_vec_make", Used) of
    true -> "inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n";
    false -> ""
end ++ case maps:is_key("al_f64_vec_make", Used) of
    true -> "inline std::vector<double> al_f64_vec_make(int64_t n, double v) { return std::vector<double>(static_cast<std::size_t>(n > 0 ? n : 0), v); }\n";
    false -> ""
end ++ case maps:is_key("al_f32_vec_make", Used) of
    true -> "inline std::vector<float> al_f32_vec_make(int64_t n, double v) { return std::vector<float>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<float>(v)); }\n";
    false -> ""
end ++ case maps:is_key("al_u8_vec_make", Used) of
    true -> "inline std::vector<uint8_t> al_u8_vec_make(int64_t n, int64_t v) { return std::vector<uint8_t>(static_cast<std::size_t>(n > 0 ? n : 0), static_cast<uint8_t>(v)); }\n";
    false -> ""
end ++ case maps:is_key("al_vec_make", Used) of
    true -> "inline std::vector<AlVal> al_vec_make(int64_t n, AlVal v) { return std::vector<AlVal>(static_cast<std::size_t>(n > 0 ? n : 0), std::move(v)); }\n";
    false -> ""
end ++ case maps:is_key("al_vec_set", Used) of
    true -> ("template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {\n" ++ "  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {\n" ++ "    using E = typename C::value_type;\n" ++ "    const int64_t k = al_int(idx);\n" ++ "    if (k >= 0 && k < static_cast<int64_t>(c.size())) {\n" ++ "      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));\n" ++ "      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));\n" ++ "      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);\n" ++ "    }\n" ++ "  } else { (void)idx; (void)v; }\n" ++ "  return c;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_vec_push", Used) of
    true -> ("template <typename C, typename V> inline C al_vec_push(C c, V&& v) {\n" ++ "  if constexpr (requires { typename C::value_type; c.push_back(static_cast<typename C::value_type>(v)); }) c.push_back(static_cast<typename C::value_type>(std::forward<V>(v)));\n" ++ "  else { (void)v; }\n" ++ "  return c;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_vec_dot", Used) of
    true -> ("template <typename C> inline auto al_vec_dot(const C& a, const C& b) {\n" ++ "  using E = typename std::decay_t<C>::value_type;\n" ++ "  using R = std::conditional_t<std::is_floating_point_v<E>, double, int64_t>;\n" ++ "  R acc = 0; const std::size_t n = a.size() < b.size() ? a.size() : b.size();\n" ++ "  for (std::size_t i = 0; i < n; ++i) acc += static_cast<R>(a[i]) * static_cast<R>(b[i]);\n" ++ "  return acc;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_u8_vec_find", Used) of
    true -> ("template <typename C> inline int64_t al_u8_vec_find(const C& v, int64_t byte_val, int64_t start) {\n" ++ "  for (int64_t i = start < 0 ? 0 : start; i < static_cast<int64_t>(v.size()); ++i) {\n" ++ "    if (static_cast<int64_t>(v[static_cast<std::size_t>(i)]) == byte_val) return i;\n" ++ "  }\n" ++ "  return -1;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_append", Used) of
    true -> ("template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {\n" ++ "  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());\n" ++ "  else { (void)b; }\n" ++ "  return a;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_member", Used) of
    true -> ("template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {\n" ++ "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n" ++ "    for (const auto& e : xs) { if (al_equal(x, e)) return true; }\n" ++ "    return false;\n" ++ "  } else { (void)x; (void)xs; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_assoc", Used) of
    true -> "template <typename K, typename C> inline AlVal al_assoc(const K&, const C&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_len", Used) of
    true -> ("template <typename C> inline int64_t al_len(const C& c) {\n" ++ "  using D = std::decay_t<C>;\n" ++ "  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());\n" ++ "  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;\n" ++ "  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};\n" ++ "  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }\n" ++ "  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());\n" ++ "  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;\n" ++ "  else { (void)c; return 0; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_sub", Used) of
    true -> ("template <typename C, typename I1, typename I2> inline auto al_sub(const C& c, const I1& a, const I2& b) {\n" ++ "  using D = std::decay_t<C>;\n" ++ "  const int64_t lo0 = al_int(a), hi0 = al_int(b);\n" ++ "  if constexpr (std::is_same_v<D, std::string>) {\n" ++ "    const int64_t n = static_cast<int64_t>(c.size());\n" ++ "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n" ++ "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n" ++ "    return c.substr(static_cast<std::size_t>(lo), static_cast<std::size_t>(hi - lo));\n" ++ "  } else if constexpr (requires { c.begin(); c.size(); }) {\n" ++ "    const int64_t n = static_cast<int64_t>(c.size());\n" ++ "    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);\n" ++ "    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);\n" ++ "    return D(c.begin() + lo, c.begin() + hi);\n" ++ "  } else { (void)c; (void)lo0; (void)hi0; return AlVal{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_cat", Used) of
    true -> ("template <typename... Args> inline std::string al_cat(const Args&... args) {\n" ++ "  std::string out;\n" ++ "  (out.append(al_str(args)), ...);\n" ++ "  return out;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_get", Used) of
    true -> ("template <typename M, typename K> inline auto al_get(const M& m, const K& k) {\n" ++ "  using DM = std::decay_t<M>;\n" ++ "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" ++ "    auto it = m.find(static_cast<typename DM::key_type>(k));\n" ++ "    return it != m.end() ? it->second : typename DM::mapped_type{};\n" ++ "  } else { (void)m; (void)k; return AlVal{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_map_get_or", Used) of
    true -> ("template <typename M, typename K, typename D> inline auto al_map_get_or(const M& m, const K& k, const D& d) {\n" ++ "  using DM = std::decay_t<M>;\n" ++ "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" ++ "    auto it = m.find(static_cast<typename DM::key_type>(k));\n" ++ "    return it != m.end() ? it->second : static_cast<typename DM::mapped_type>(d);\n" ++ "  } else { (void)m; (void)k; return AlVal(d); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_put", Used) of
    true -> ("template <typename M, typename K, typename V> inline auto al_put(const M& m, const K& k, const V& v) {\n" ++ "  using DM = std::decay_t<M>;\n" ++ "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" ++ "    DM r = m; r[static_cast<typename DM::key_type>(k)] = static_cast<typename DM::mapped_type>(v); return r;\n" ++ "  } else if constexpr (requires { m.size(); m[std::size_t{0}]; typename DM::value_type; } && !std::is_same_v<DM, std::string>) {\n" ++ "    DM r = m; const int64_t idx = al_int(k);\n" ++ "    if (idx >= 0 && idx < static_cast<int64_t>(r.size())) r[static_cast<std::size_t>(idx)] = static_cast<typename DM::value_type>(v);\n" ++ "    return r;\n" ++ "  } else { (void)m; (void)k; (void)v; return AlMap{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_has", Used) of
    true -> ("template <typename M, typename K> inline bool al_has(const M& m, const K& k) {\n" ++ "  using DM = std::decay_t<M>;\n" ++ "  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {\n" ++ "    return m.find(static_cast<typename DM::key_type>(k)) != m.end();\n" ++ "  } else { (void)m; (void)k; return false; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_del", Used) of
    true -> ("template <typename M, typename K> inline auto al_del(const M& m, const K& k) {\n" ++ "  using DM = std::decay_t<M>;\n" ++ "  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {\n" ++ "    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;\n" ++ "  } else { (void)m; (void)k; return AlMap{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_map_keys", Used) of
    true -> ("template <typename M> inline auto al_map_keys(const M& m) {\n" ++ "  using DM = std::decay_t<M>;\n" ++ "  if constexpr (requires { typename DM::key_type; }) {\n" ++ "    std::vector<typename DM::key_type> out; out.reserve(m.size());\n" ++ "    for (const auto& kv : m) out.push_back(kv.first);\n" ++ "    return out;\n" ++ "  } else { (void)m; return std::vector<AlVal>{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_map_vals", Used) of
    true -> ("template <typename M> inline auto al_map_vals(const M& m) {\n" ++ "  using DM = std::decay_t<M>;\n" ++ "  if constexpr (requires { typename DM::mapped_type; }) {\n" ++ "    std::vector<typename DM::mapped_type> out; out.reserve(m.size());\n" ++ "    for (const auto& kv : m) out.push_back(kv.second);\n" ++ "    return out;\n" ++ "  } else { (void)m; return std::vector<AlVal>{}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_apply", Used) of
    true -> "inline AlVal al_apply(const AlVal&, const AlVal&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_assert", Used) of
    true -> "inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }\n";
    false -> ""
end ++ case maps:is_key("al_error", Used) of
    true -> "[[noreturn]] inline AlVal al_error(const AlVal& msg) { throw std::runtime_error(al_str(msg)); }\n";
    false -> ""
end ++ case maps:is_key("al_big_int", Used) of
    true -> "inline AlVal al_big_int(const char* s) { return std::string(s); }\n";
    false -> ""
end ++ case maps:is_key("al_nan", Used) of
    true -> "inline double al_nan() { return std::numeric_limits<double>::quiet_NaN(); }\n";
    false -> ""
end ++ case maps:is_key("al_inf", Used) of
    true -> "inline double al_inf(double sign) { return sign * std::numeric_limits<double>::infinity(); }\n";
    false -> ""
end ++ case maps:is_key("al_catch_return", Used) of
    true -> "template <typename F> inline AlVal al_catch_return(F&& fn) { try { return fn(); } catch (const AlVal& v) { return v; } }\n";
    false -> ""
end ++ case maps:is_key("al_return_val", Used) of
    true -> "[[noreturn]] inline AlVal al_return_val(AlVal v) { throw v; }\n";
    false -> ""
end ++ case maps:is_key("al_future", Used) of
    true -> "template <typename F> inline AlVal al_future(F&& fn) { return fn(); }\n";
    false -> ""
end ++ case maps:is_key("al_force", Used) of
    true -> "inline AlVal al_force(AlVal f) { return f; }\n";
    false -> ""
end ++ case maps:is_key("al_recv", Used) of
    true -> "inline AlVal al_recv() { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_recv_timeout", Used) of
    true -> "inline AlVal al_recv_timeout(const AlVal&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_quasiquote", Used) of
    true -> "inline AlVal al_quasiquote(AlVal x) { return x; }\n";
    false -> ""
end ++ case maps:is_key("al_unquote", Used) of
    true -> "inline AlVal al_unquote(AlVal x) { return x; }\n";
    false -> ""
end ++ case maps:is_key("al_unquote_splice", Used) of
    true -> "inline AlVal al_unquote_splice(AlVal x) { return x; }\n";
    false -> ""
end ++ case maps:is_key("al_values", Used) of
    true -> ("inline AlVal al_values() { return {}; }\n" ++ "template <typename First, typename... Rest> inline std::decay_t<First> al_values(First&& first, Rest&&...) { return std::forward<First>(first); }\n");
    false -> ""
end ++ case maps:is_key("al_reverse", Used) of
    true -> ("template <typename C> inline auto al_reverse(const C& xs) {\n" ++ "  using D = std::decay_t<C>;\n" ++ "  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());\n" ++ "  else return AlVal(xs);\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_format_sexp", Used) of
    true -> "inline std::string al_format_sexp(const AlVal&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_string_join", Used) of
    true -> ("template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {\n" ++ "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n" ++ "    std::string out; bool first = true;\n" ++ "    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }\n" ++ "    return out;\n" ++ "  } else { (void)xs; (void)sep; return {}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_string_downcase", Used) of
    true -> ("inline std::string al_string_downcase(std::string s) {\n" ++ "  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }\n" ++ "  return s;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_string_find", Used) of
    true -> ("inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {\n" ++ "  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;\n" ++ "  const auto pos = s.find(pat, static_cast<std::size_t>(start));\n" ++ "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_string_eq_at", Used) of
    true -> ("inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {\n" ++ "  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;\n" ++ "  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_string_ref", Used) of
    true -> ("inline std::string al_string_ref(const std::string& s, int64_t idx) {\n" ++ "  const int64_t n = static_cast<int64_t>(s.size()), k = idx < 0 ? idx + n : idx;\n" ++ "  if (k < 0 || k >= n) throw std::out_of_range(\"al_string_ref\");\n" ++ "  return std::string(1, s[static_cast<std::size_t>(k)]);\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_sha256", Used) of
    true -> "inline std::string al_sha256(const std::string&) { return std::string(32, '\\0'); }\n";
    false -> ""
end ++ case maps:is_key("al_hmac_sha256", Used) of
    true -> "inline std::string al_hmac_sha256(const std::string&, const std::string&) { return std::string(32, '\\0'); }\n";
    false -> ""
end ++ case maps:is_key("al_print", Used) of
    true -> "inline AlVal al_print(const AlVal&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_bytes_concat", Used) of
    true -> ("template <typename C> inline std::string al_bytes_concat(const C& xs) {\n" ++ "  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {\n" ++ "    std::string out; for (const auto& s : xs) out += al_str(s); return out;\n" ++ "  } else { (void)xs; return {}; }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_bytes_byte", Used) of
    true -> "inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }\n";
    false -> ""
end ++ case maps:is_key("al_bytes_find_byte", Used) of
    true -> ("inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {\n" ++ "  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;\n" ++ "  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));\n" ++ "  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_bytes_skip_ws", Used) of
    true -> ("inline int64_t al_bytes_skip_ws(const std::string& s, int64_t i) {\n" ++ "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n" ++ "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n" ++ "    if (c == 32 || c == 9 || c == 10 || c == 13) ++i; else break;\n" ++ "  }\n" ++ "  return i;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_bytes_scan_atom", Used) of
    true -> ("inline int64_t al_bytes_scan_atom(const std::string& s, int64_t i) {\n" ++ "  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {\n" ++ "    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);\n" ++ "    if (c <= 32 || c == '(' || c == ')' || c == '\"' || c == ';') break;\n" ++ "    ++i;\n" ++ "  }\n" ++ "  return i;\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_bytes_u32_at", Used) of
    true -> ("inline int64_t al_bytes_u32_at(const std::string& s, int64_t i) {\n" ++ "  if (i < 0 || static_cast<std::size_t>(i) + 4 > s.size()) return 0;\n" ++ "  const auto k = static_cast<std::size_t>(i);\n" ++ "  return static_cast<int64_t>(static_cast<uint32_t>(static_cast<unsigned char>(s[k])) |\n" ++ "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 1])) << 8) |\n" ++ "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 2])) << 16) |\n" ++ "    (static_cast<uint32_t>(static_cast<unsigned char>(s[k + 3])) << 24));\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_bytes_u32", Used) of
    true -> "inline std::string al_bytes_u32(int64_t) { return std::string(4, '\\0'); }\n";
    false -> ""
end ++ case maps:is_key("al_bytes_u64", Used) of
    true -> "inline std::string al_bytes_u64(int64_t) { return std::string(8, '\\0'); }\n";
    false -> ""
end ++ case maps:is_key("al_bytes_u16", Used) of
    true -> "inline std::string al_bytes_u16(int64_t) { return std::string(2, '\\0'); }\n";
    false -> ""
end ++ case maps:is_key("al_bytes_i64", Used) of
    true -> "inline std::string al_bytes_i64(int64_t) { return std::string(8, '\\0'); }\n";
    false -> ""
end ++ case maps:is_key("al_bytes_write_file", Used) of
    true -> "inline AlVal al_bytes_write_file(const std::string&, const std::string&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_bytes_read_file", Used) of
    true -> "inline std::string al_bytes_read_file(const std::string&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_try", Used) of
    true -> "template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }\n";
    false -> ""
end ++ case maps:is_key("al_parse_lisp", Used) of
    true -> "inline AlVal al_parse_lisp(const std::string&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_try_parse_lisp", Used) of
    true -> "inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_read_file", Used) of
    true -> "inline std::string al_read_file(const std::string&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_write_file", Used) of
    true -> "inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_write_stdout", Used) of
    true -> "inline AlVal al_write_stdout(const std::string&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_write_stderr", Used) of
    true -> "inline AlVal al_write_stderr(const std::string&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_print_err", Used) of
    true -> "inline AlVal al_print_err(const AlVal&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_exec", Used) of
    true -> "inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_time_ns", Used) of
    true -> "inline int64_t al_sys_time_ns() { return 0; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_stat", Used) of
    true -> "inline AlVal al_sys_stat(const std::string&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_argv", Used) of
    true -> "inline std::vector<std::string> al_sys_argv() { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_env", Used) of
    true -> "inline AlVal al_sys_env(const std::string&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_mkdir", Used) of
    true -> "inline int64_t al_sys_mkdir(const std::string&) { return 0; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_unlink", Used) of
    true -> "inline int64_t al_sys_unlink(const std::string&) { return 0; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_rmdir", Used) of
    true -> "inline int64_t al_sys_rmdir(const std::string&) { return 0; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_exit", Used) of
    true -> "[[noreturn]] inline void al_sys_exit(int64_t) { throw std::runtime_error(\"exit\"); }\n";
    false -> ""
end ++ case maps:is_key("al_sys_getpid", Used) of
    true -> "inline int64_t al_sys_getpid() { return 0; }\n";
    false -> ""
end ++ case maps:is_key("al_sys_sleep_ms", Used) of
    true -> "inline AlVal al_sys_sleep_ms(int64_t) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_self", Used) of
    true -> "inline AlPid<> al_self() { return 0; }\n";
    false -> ""
end ++ case maps:is_key("al_make_pid", Used) of
    true -> "inline AlPid<> al_make_pid(int64_t, int64_t) { return 0; }\n";
    false -> ""
end ++ case maps:is_key("al_spawn", Used) of
    true -> "template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }\n";
    false -> ""
end ++ case maps:is_key("al_send", Used) of
    true -> "inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_monitor", Used) of
    true -> "inline AlVal al_monitor(const AlVal&) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_node_listen", Used) of
    true -> "template <typename... Args> inline AlVal al_node_listen(Args&&...) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_node_connect", Used) of
    true -> "template <typename... Args> inline AlVal al_node_connect(Args&&...) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_node_send", Used) of
    true -> "template <typename... Args> inline AlVal al_node_send(Args&&...) { return nullptr; }\n";
    false -> ""
end ++ case maps:is_key("al_pmap", Used) of
    true -> "inline std::vector<AlVal> al_pmap(const AlVal&, const AlVal&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_pfold", Used) of
    true -> "inline AlVal al_pfold(const AlVal&, const AlVal&, const AlVal&) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_abs", Used) of
    true -> "template <typename T> inline auto al_abs(const T& x) { if constexpr (std::is_floating_point_v<std::decay_t<T>>) return std::fabs(x); else { const int64_t v = al_int(x); return v < 0 ? static_cast<int64_t>(0ULL - static_cast<uint64_t>(v)) : v; } }\n";
    false -> ""
end ++ case maps:is_key("al_min", Used) of
    true -> "template <typename A, typename B> inline auto al_min(const A& a, const B& b) { return a < b ? a : b; }\n";
    false -> ""
end ++ case maps:is_key("al_max", Used) of
    true -> "template <typename A, typename B> inline auto al_max(const A& a, const B& b) { return a > b ? a : b; }\n";
    false -> ""
end ++ case maps:is_key("al_sqrt", Used) of
    true -> "inline double al_sqrt(double x) { return std::sqrt(x); }\n";
    false -> ""
end ++ case maps:is_key("al_floor", Used) of
    true -> "inline double al_floor(double x) { return std::floor(x); }\n";
    false -> ""
end ++ case maps:is_key("al_ceil", Used) of
    true -> "inline double al_ceil(double x) { return std::ceil(x); }\n";
    false -> ""
end ++ case maps:is_key("al_round", Used) of
    true -> "inline double al_round(double x) { return std::round(x); }\n";
    false -> ""
end ++ case maps:is_key("al_jit_call", Used) of
    true -> "template <typename... Args> inline AlVal al_jit_call(Args&&...) { return {}; }\n";
    false -> ""
end ++ case maps:is_key("al_get_if", Used) of
    true -> ("template <template <typename...> class V, typename T> struct al_is_spec_of : std::false_type {};\n" ++ "template <template <typename...> class V, typename... Args> struct al_is_spec_of<V, V<Args...>> : std::true_type {};\n" ++ "template <template <typename...> class V, typename... Alts> struct al_find_spec { using type = void; };\n" ++ "template <template <typename...> class V, typename Head, typename... Tail>\n" ++ "struct al_find_spec<V, Head, Tail...> {\n" ++ "  using type = std::conditional_t<al_is_spec_of<V, Head>::value, Head, typename al_find_spec<V, Tail...>::type>;\n" ++ "};\n" ++ "template <typename T, typename U> inline const T* al_get_if(const U& x) {\n" ++ "  using D = std::decay_t<U>;\n" ++ "  if constexpr (std::is_same_v<D, T>) return &x;\n" ++ "  else if constexpr (requires { std::get_if<T>(&x); }) return std::get_if<T>(&x);\n" ++ "  else if constexpr (requires { x.ptr; std::get_if<T>(x.ptr.get()); }) return x.ptr ? std::get_if<T>(x.ptr.get()) : nullptr;\n" ++ "  else if constexpr (requires { x.ptr; requires std::is_same_v<decltype(x.ptr), std::shared_ptr<T>>; }) return x.ptr.get();\n" ++ "  else if constexpr (requires { x.template try_as<T>(); }) return x.template try_as<T>();\n" ++ "  else { (void)x; return nullptr; }\n" ++ "}\n" ++ "template <template <typename...> class V, typename... Alts>\n" ++ "inline auto al_get_if(const std::variant<Alts...>& x) {\n" ++ "  using Match = typename al_find_spec<V, Alts...>::type;\n" ++ "  if constexpr (std::is_void_v<Match>) return static_cast<const V<>*>(nullptr);\n" ++ "  else return std::get_if<Match>(&x);\n" ++ "}\n" ++ "template <template <typename...> class V, typename U>\n" ++ "inline auto al_get_if(const U& x) {\n" ++ "  using D = std::decay_t<U>;\n" ++ "  if constexpr (al_is_spec_of<V, D>::value) return &x;\n" ++ "  else if constexpr (requires { x.ptr; al_get_if<V>(*x.ptr); }) {\n" ++ "    return x.ptr ? al_get_if<V>(*x.ptr) : static_cast<decltype(al_get_if<V>(*x.ptr))>(nullptr);\n" ++ "  } else if constexpr (requires { x.template try_as<V<>>(); }) return x.template try_as<V<>>();\n" ++ "  else { (void)x; return static_cast<const V<>*>(nullptr); }\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("al_is", Used) of
    true -> ("template <typename T, typename U> inline bool al_is(const U& x) { return al_get_if<T>(x) != nullptr; }\n" ++ "template <template <typename...> class V, typename U> inline bool al_is(const U& x) { return al_get_if<V>(x) != nullptr; }\n");
    false -> ""
end).

%% Test whether byte `c` is a C++ identifier character (`[A-Za-z0-9_]`).
xar_cpp_ident_byte_p(C) ->
    (((C >= 97) andalso (C =< 122)) orelse
        ((C >= 65) andalso (C =< 90)) orelse
        ((C >= 48) andalso (C =< 57)) orelse
        (C =:= 95)).

%% Advance `i` past C++ identifier characters `[A-Za-z0-9_]` starting inside `s`.
xar_cpp_scan_ident_end(S, I, N) ->
    case ((I < N) andalso al_truthy(xar_cpp_ident_byte_p(al_at(S, I)))) of
        true -> xar_cpp_scan_ident_end(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Single linear scan over `body` jumping directly between `"al_"` tokens via `string-find` to detect all referenced `al_*` helpers in one pass.
xar_cpp_scan_al_loop(Body, Pos, N, Hset, Acc) ->
    Hit = string_find(Body, "al_", Pos),
    case (Hit < 0) of
        true -> Acc;
        false ->
            PrevOk = ((Hit =:= 0) orelse (not al_truthy(xar_cpp_ident_byte_p(al_at(Body, al_wrap((Hit - 1))))))),
            End = xar_cpp_scan_ident_end(Body, al_wrap((Hit + 3)), N),
            NextOk = case (End < N) of
                true ->
                    begin
                        C = al_at(Body, End),
                        ((C =:= 40) orelse (C =:= 60))
                    end;
                false -> nil
            end,
            Acc2 = case (al_truthy(PrevOk) andalso al_truthy(NextOk)) of
                true ->
                    Tok = al_sub(Body, Hit, End),
                    case maps:is_key(Tok, Hset) of
                        true -> al_put(Acc, Tok, true);
                        false -> Acc
                    end;
                false -> Acc
            end,
            xar_cpp_scan_al_loop(Body, End, N, Hset, Acc2)
    end.

%% Single linear scan over `body` jumping between `"Al"` prefixes to detect `AlVal`/`AlSym`/`AlPid`/`AlPair`/`AlMap`/`AlBox`.
xar_cpp_scan_altypes_loop(Body, Pos, N, Tset, Acc) ->
    Hit = string_find(Body, "Al", Pos),
    case (Hit < 0) of
        true -> Acc;
        false ->
            PrevOk = ((Hit =:= 0) orelse (not al_truthy(xar_cpp_ident_byte_p(al_at(Body, al_wrap((Hit - 1))))))),
            End = xar_cpp_scan_ident_end(Body, al_wrap((Hit + 2)), N),
            Acc2 = case al_truthy(PrevOk) of
                true ->
                    Tok = al_sub(Body, Hit, End),
                    case maps:is_key(Tok, Tset) of
                        true -> al_put(Acc, Tok, true);
                        false -> Acc
                    end;
                false -> Acc
            end,
            xar_cpp_scan_altypes_loop(Body, End, N, Tset, Acc2)
    end.

%% Compute transitive helper/type dependencies via single-pass linear scanning and emit the selective C++20 runtime prelude.
xar_cpp_render_prelude(Body) ->
    N = al_len(Body),
    Hset = xar_list_to_set(xar_cpp_helper_names()),
    Tset = xar_list_to_set(["AlVal", "AlSym", "AlPid", "AlPair", "AlMap", "AlBox"]),
    U0a = xar_cpp_scan_al_loop(Body, 0, N, Hset, #{}),
    U0b = case (string_find(Body, "sexp(", 0) >= 0) of
        true -> al_put(U0a, "sexp", true);
        false -> U0a
    end,
    U0 = xar_cpp_scan_altypes_loop(Body, 0, N, Tset, U0b),
    U1 = case maps:is_key("al_is", U0) of
        true -> al_put(U0, "al_get_if", true);
        false -> U0
    end,
    U2 = case (maps:is_key("al_and", U1) orelse maps:is_key("al_or", U1)) of
        true -> al_put(U1, "al_truthy", true);
        false -> U1
    end,
    U3 = case (maps:is_key("al_truthy", U2) orelse
        maps:is_key("al_is_list", U2) orelse
        maps:is_key("al_list_empty", U2)) of
        true -> al_put(U2, "al_is_null", true);
        false -> U2
    end,
    U3b = case maps:is_key("al_is_list", U3) of
        true -> al_put(U3, "al_is_pair", true);
        false -> U3
    end,
    U3c = case maps:is_key("al_is_pid", U3b) of
        true -> al_put(U3b, "al_is_int", true);
        false -> U3b
    end,
    U4 = case (maps:is_key("al_error", U3c) orelse
        maps:is_key("al_cat", U3c) orelse
        maps:is_key("al_string_join", U3c) orelse
        maps:is_key("al_bytes_concat", U3c)) of
        true -> al_put(U3c, "al_str", true);
        false -> U3c
    end,
    U4b = case (maps:is_key("al_at_c", U4) orelse
        maps:is_key("al_nth", U4) orelse
        maps:is_key("al_vec_ref", U4)) of
        true -> al_put(U4, "al_at", true);
        false -> U4
    end,
    U4c = case (maps:is_key("al_at", U4b) orelse
        maps:is_key("al_vec_get_or", U4b) orelse
        maps:is_key("al_vec_set", U4b) orelse
        maps:is_key("al_sub", U4b) orelse
        maps:is_key("al_abs", U4b) orelse
        maps:is_key("al_put", U4b)) of
        true -> al_put(U4b, "al_int", true);
        false -> U4b
    end,
    U4d = case maps:is_key("al_vec_set", U4c) of
        true -> al_put(U4c, "al_f64", true);
        false -> U4c
    end,
    U4e = case maps:is_key("al_member", U4d) of
        true -> al_put(U4d, "al_equal", true);
        false -> U4d
    end,
    U5 = case (maps:is_key("al_self", U4e) orelse
        maps:is_key("al_make_pid", U4e) orelse
        maps:is_key("al_spawn", U4e)) of
        true -> al_put(U4e, "AlPid", true);
        false -> U4e
    end,
    U6 = case maps:is_key("al_cons", U5) of
        true -> al_put(U5, "AlPair", true);
        false -> U5
    end,
    U7 = case (maps:is_key("al_put", U6) orelse maps:is_key("al_del", U6)) of
        true -> al_put(U6, "AlMap", true);
        false -> U6
    end,
    NeedsVal = (maps:is_key("AlVal", U7) orelse
        maps:is_key("AlPair", U7) orelse
        maps:is_key("AlMap", U7) orelse
        maps:is_key("sexp", U7) orelse
        maps:is_key("al_list", U7) orelse
        maps:is_key("al_is_null", U7) orelse
        maps:is_key("al_and", U7) orelse
        maps:is_key("al_or", U7) orelse
        maps:is_key("al_if", U7) orelse
        maps:is_key("al_div", U7) orelse
        maps:is_key("al_fx_div", U7) orelse
        maps:is_key("al_mod", U7) orelse
        maps:is_key("al_shl", U7) orelse
        maps:is_key("al_shr", U7) orelse
        maps:is_key("al_fx_add", U7) orelse
        maps:is_key("al_fx_sub", U7) orelse
        maps:is_key("al_fx_mul", U7) orelse
        maps:is_key("al_fx_neg", U7) orelse
        maps:is_key("al_neg", U7) orelse
        maps:is_key("al_eq", U7) orelse
        maps:is_key("al_equal", U7) orelse
        maps:is_key("al_cons", U7) orelse
        maps:is_key("al_head", U7) orelse
        maps:is_key("al_tail", U7) orelse
        maps:is_key("al_list_head_or", U7) orelse
        maps:is_key("al_at", U7) orelse
        maps:is_key("al_at_c", U7) orelse
        maps:is_key("al_vec_get_or", U7) orelse
        maps:is_key("al_vec_from_list", U7) orelse
        maps:is_key("al_vec_make", U7) orelse
        maps:is_key("al_sub", U7) orelse
        maps:is_key("al_int", U7) orelse
        maps:is_key("al_f64", U7) orelse
        maps:is_key("al_str", U7) orelse
        maps:is_key("al_get", U7) orelse
        maps:is_key("al_map_get_or", U7) orelse
        maps:is_key("al_map_keys", U7) orelse
        maps:is_key("al_map_vals", U7) orelse
        maps:is_key("al_apply", U7) orelse
        maps:is_key("al_error", U7) orelse
        maps:is_key("al_big_int", U7) orelse
        maps:is_key("al_catch_return", U7) orelse
        maps:is_key("al_return_val", U7) orelse
        maps:is_key("al_future", U7) orelse
        maps:is_key("al_force", U7) orelse
        maps:is_key("al_recv", U7) orelse
        maps:is_key("al_recv_timeout", U7) orelse
        maps:is_key("al_quasiquote", U7) orelse
        maps:is_key("al_unquote", U7) orelse
        maps:is_key("al_unquote_splice", U7) orelse
        maps:is_key("al_values", U7) orelse
        maps:is_key("al_reverse", U7) orelse
        maps:is_key("al_format_sexp", U7) orelse
        maps:is_key("al_print", U7) orelse
        maps:is_key("al_print_err", U7) orelse
        maps:is_key("al_bytes_write_file", U7) orelse
        maps:is_key("al_try", U7) orelse
        maps:is_key("al_parse_lisp", U7) orelse
        maps:is_key("al_try_parse_lisp", U7) orelse
        maps:is_key("al_write_file", U7) orelse
        maps:is_key("al_write_stdout", U7) orelse
        maps:is_key("al_write_stderr", U7) orelse
        maps:is_key("al_sys_exec", U7) orelse
        maps:is_key("al_sys_stat", U7) orelse
        maps:is_key("al_sys_env", U7) orelse
        maps:is_key("al_sys_sleep_ms", U7) orelse
        maps:is_key("al_send", U7) orelse
        maps:is_key("al_monitor", U7) orelse
        maps:is_key("al_node_listen", U7) orelse
        maps:is_key("al_node_connect", U7) orelse
        maps:is_key("al_node_send", U7) orelse
        maps:is_key("al_pmap", U7) orelse
        maps:is_key("al_pfold", U7) orelse
        maps:is_key("al_jit_call", U7) orelse
        maps:is_key("al_assoc", U7)),
    U8 = case al_truthy(NeedsVal) of
        true -> al_put(U7, "AlVal", true);
        false -> U7
    end,
    case (al_len(maps:keys(U8)) =:= 0) of
        true -> "";
        false -> ("// Alien C++20 lightweight runtime declarations\n" ++ xar_cpp_prelude_code(U8) ++ "\n")
    end.

%% Check whether `needle` appears in the tiny `prelude` first before scanning `body`.
xar_cpp_has_in_either(Prelude, Body, Needle) ->
    case xar_str_contains_p(Prelude, Needle) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xar_str_contains_p(Body, Needle)
    end.

%% Emit minimal standard C++20 `#include` headers, probing the small prelude before scanning `body`.
xar_cpp_render_includes(Prelude, Body) ->
    NeedCmath = case xar_str_contains_p(Prelude, "std::isnan") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xar_str_contains_p(Prelude, "std::sqrt") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xar_str_contains_p(Prelude, "std::floor") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xar_str_contains_p(Prelude, "std::ceil") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xar_str_contains_p(Prelude, "std::round") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            xar_str_contains_p(Prelude, "std::fabs")
                                    end
                            end
                    end
            end
    end,
    NeedCstddef = case xar_cpp_has_in_either(Prelude, Body, "std::size_t") of
        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
        _ ->
            xar_cpp_has_in_either(Prelude, Body, "std::nullptr_t")
    end,
    NeedLimits = xar_cpp_has_in_either(Prelude, Body, "std::numeric_limits"),
    NeedStdexcept = case xar_cpp_has_in_either(Prelude, Body, "std::runtime_error") of
        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
        _ ->
            xar_str_contains_p(Prelude, "std::out_of_range")
    end,
    NeedSv = xar_str_contains_p(Prelude, "std::string_view"),
    NeedTuple = case xar_cpp_has_in_either(Prelude, Body, "std::tuple") of
        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
        _ ->
            xar_str_contains_p(Body, "std::make_tuple")
    end,
    NeedTt = case xar_str_contains_p(Prelude, "std::is_") of
        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
        _ ->
            case xar_str_contains_p(Prelude, "std::decay_t") of
                AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                _ ->
                    case xar_str_contains_p(Prelude, "std::enable_if_t") of
                        AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                        _ ->
                            case xar_str_contains_p(Prelude, "std::conditional_t") of
                                AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                _ ->
                                    case xar_str_contains_p(Body, "std::type_identity_t") of
                                        AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                        _ ->
                                            xar_str_contains_p(Body, "std::decay_t")
                                    end
                            end
                    end
            end
    end,
    NeedConcepts = case xar_cpp_has_in_either(Prelude, Body, "std::convertible_to") of
        AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
        _ ->
            xar_cpp_has_in_either(Prelude, Body, "std::same_as")
    end,
    (case al_truthy(NeedCmath) of
    true -> "#include <cmath>\n";
    false -> ""
end ++ case al_truthy(NeedConcepts) of
    true -> "#include <concepts>\n";
    false -> ""
end ++ case al_truthy(NeedCstddef) of
    true -> "#include <cstddef>\n";
    false -> ""
end ++ "#include <cstdint>\n" ++ "#include <functional>\n" ++ case al_truthy(NeedLimits) of
    true -> "#include <limits>\n";
    false -> ""
end ++ "#include <memory>\n" ++ "#include <optional>\n" ++ case al_truthy(NeedStdexcept) of
    true -> "#include <stdexcept>\n";
    false -> ""
end ++ "#include <string>\n" ++ case al_truthy(NeedSv) of
    true -> "#include <string_view>\n";
    false -> ""
end ++ case al_truthy(NeedTuple) of
    true -> "#include <tuple>\n";
    false -> ""
end ++ case al_truthy(NeedTt) of
    true -> "#include <type_traits>\n";
    false -> ""
end ++ "#include <unordered_map>\n" ++ "#include <utility>\n" ++ "#include <variant>\n" ++ "#include <vector>\n\n").

%% Emit the C++20 view summary header comment and optional file-level effect summary.
xar_cpp_render_banner(Stats) ->
    Df = al_at(Stats, 0),
    St = al_at(Stats, 1),
    Ef = al_at(Stats, 2),
    Head = ("// [Alien pure view (cpp) | " ++ al_str(Df) ++ " fns, " ++ al_str(St) ++ " structs | " ++ al_str(Ef) ++ " effectful]\n"),
    Eff = xar_format_effects(Stats),
    EffLine = case (Eff =:= nil orelse Eff =:= []) of
        true -> "";
        false -> ("// effects: " ++ Eff ++ "\n")
    end,
    (Head ++ EffLine ++ "\n").

%% Record a PascalCase declared type name in `stbl`'s scope-keyed `__cpp_decl_types_*` set for C-C3 template-param disambiguation.
xar_cpp_record_decl_type(ModPfx, Pname, Stbl) ->
    Key = case (ModPfx =:= nil orelse ModPfx =:= []) of
        true -> "__cpp_decl_types_top";
        false -> ("__cpp_decl_types_" ++ ModPfx)
    end,
    Cur = maps:get(Key, Stbl, nil),
    M = case (Cur =:= nil orelse Cur =:= []) of
        true -> #{};
        false -> Cur
    end,
    al_put(Stbl, Key, al_put(M, Pname, true)).

%% Extract field type expressions (or `nil` for untyped fields) from a struct/variant field list.
xar_cpp_extract_field_tys(Fields, Acc) ->
    case (not (is_list(Fields) andalso Fields =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            {values, _Fs, HasTy, Ty} = xar_split_typed_item(al_car(Fields)),
            xar_cpp_extract_field_tys(
                al_cdr(Fields),
                al_cons(case al_truthy(HasTy) of
                    true -> Ty;
                    false -> nil
                end, Acc)
            )
    end.

%% Register `<struct>-<field>` accessor mappings (and boxed field flags for `->` access) in `stbl`.
xar_cpp_prescan_struct_accs(ModPfx, Slow, Fields, BoxSet, Kw, Stbl) ->
    case (not (is_list(Fields) andalso Fields =/= [])) of
        true -> Stbl;
        false ->
            {values, Fsym, HasTy, Ty} = xar_split_typed_item(al_car(Fields)),
            Fraw = al_str(Fsym),
            Flow = string:lowercase(Fraw),
            Akey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                true -> (Slow ++ "-" ++ Flow);
                false -> (ModPfx ++ "/" ++ Slow ++ "-" ++ Flow)
            end,
            Cfld = xar_cpp_sanitize_ident(Fraw, Kw),
            Accs0 = maps:get("__cpp_accs", Stbl, nil),
            Accs1 = al_put(case (Accs0 =:= nil orelse Accs0 =:= []) of
    true -> #{};
    false -> Accs0
end, Akey, Cfld),
            S1 = al_put(Stbl, "__cpp_accs", Accs1),
            IsBx = case al_truthy(HasTy) of
                true ->
                    case (not (BoxSet =:= nil orelse BoxSet =:= [])) of
                        true ->
                            case case is_atom(Ty) of
                                true ->
                                    begin
                                        {values, _B, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
                                        maps:is_key(Nm, BoxSet)
                                    end;
                                false -> nil
                            end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case (is_list(Ty) andalso Ty =/= []) of
                                        true ->
                                            case is_atom(al_car(Ty)) of
                                                true ->
                                                    begin
                                                        {values, _B_1, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
                                                        maps:is_key(Hn, BoxSet)
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            S2 = case al_truthy(IsBx) of
                true ->
                    Bx0 = maps:get("__cpp_acc_boxed", S1, nil),
                    al_put(S1, "__cpp_acc_boxed", al_put(case (Bx0 =:= nil orelse Bx0 =:= []) of
    true -> #{};
    false -> Bx0
end, Akey, true));
                false -> S1
            end,
            xar_cpp_prescan_struct_accs(ModPfx, Slow, al_cdr(Fields), BoxSet, Kw, S2)
    end.

%% Register a qualified predicate entry `(cons mod-pfx pshort)` under `pkey` in `stbl["__cpp_preds"]`.
xar_cpp_put_pred(Pkey, ModPfx, Pshort, Stbl) ->
    Pm0 = maps:get("__cpp_preds", Stbl, nil),
    al_put(Stbl, "__cpp_preds", al_put(case (Pm0 =:= nil orelse Pm0 =:= []) of
    true -> #{};
    false -> Pm0
end, Pkey, al_cons(ModPfx, Pshort))).

%% Collect lowercased names of all `struct`/`defstruct`/`data`/`deftype` declared in a scope for boxed-accessor prescan.
xar_cpp_prescan_scope_types(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (al_truthy(xar_str_eq2(al_str(al_car(F)), "struct", "defstruct")) orelse
                    al_truthy(xar_str_eq2(al_str(al_car(F)), "data", "deftype"))) andalso
                (xar_proper_list_len(F) >= 2) andalso
                (is_atom(al_car(al_cdr(F))) orelse
                    (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                true ->
                    {values, _Ts, Traw, _Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                    xar_cpp_prescan_scope_types(al_cdr(Forms), al_put(Acc, string:lowercase(Traw), true));
                false -> xar_cpp_prescan_scope_types(al_cdr(Forms), Acc)
            end
    end.

%% Record C++20 generic/single/renamed ADT variant metadata, owner types, field types, qualified predicates, and declared type names in `stbl`.
xar_cpp_prescan_data_variants(Vs, ModPfx, Tlow, Tname, Tps, IsMulti, Tarity, BoxSet, Kw, Stbl) ->
    case (not (is_list(Vs) andalso Vs =/= [])) of
        true -> Stbl;
        false ->
            V = al_car(Vs),
            Vraw = case (is_list(V) andalso V =/= []) of
                true -> al_str(al_car(V));
                false -> al_str(V)
            end,
            Vlow = string:lowercase(Vraw),
            Vkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                true -> Vlow;
                false -> (ModPfx ++ "/" ++ Vlow)
            end,
            Vshort0 = xar_cpp_decl_pascal(Vraw, ModPfx, Stbl, Kw),
            Same = ((Tlow =:= Vlow) orelse (xar_cpp_short_type_name(Tname) =:= Vshort0)),
            Vshort = case (al_truthy(Same) andalso al_truthy(IsMulti)) of
                true -> (Vshort0 ++ "Variant");
                false -> Vshort0
            end,
            S0 = xar_cpp_record_decl_type(
                ModPfx,
                Vshort,
                xar_cpp_record_decl_type(ModPfx, Vshort0, al_put(Stbl, ("__cpp_vowner___adt_" ++ Vkey), Tname))
            ),
            S1 = case (al_truthy(Same) andalso (not al_truthy(IsMulti))) of
                true -> al_put(S0, ("__cpp_single___adt_" ++ Vkey), true);
                false -> case (al_truthy(Same) andalso al_truthy(IsMulti)) of
                    true -> Ren = case (ModPfx =:= nil orelse ModPfx =:= []) of
                        true -> Vshort;
                        false -> (xar_cpp_fmt_mod_path(ModPfx, Kw) ++ "::" ++ Vshort)
                    end,
                    al_put(S0, ("__cpp_vrename___adt_" ++ Vkey), Ren);
                    false -> S0
                end
            end,
            S2 = case (Tarity > 0) of
                true -> al_put(al_put(S1, ("__cpp_vgeneric___adt_" ++ Vkey), Tname), ("__cpp_vtarity___adt_" ++ Vkey), Tarity);
                false -> S1
            end,
            Ftys = case (is_list(V) andalso V =/= []) of
                true -> xar_cpp_extract_field_tys(al_cdr(V), nil);
                false -> nil
            end,
            S2b = case ((is_list(V) andalso V =/= []) andalso (not (Ftys =:= nil orelse Ftys =:= []))) of
                true -> al_put(S2, ("__cpp_vinfo___adt_" ++ Vkey), al_cons(Tps, Ftys));
                false -> S2
            end,
            S3 = case (is_list(V) andalso V =/= []) of
                true -> xar_cpp_prescan_struct_accs(ModPfx, Vlow, al_cdr(V), BoxSet, Kw, S2b);
                false -> S2b
            end,
            Pkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                true -> (Vlow ++ "-p");
                false -> (ModPfx ++ "/" ++ Vlow ++ "-p")
            end,
            S4 = xar_cpp_put_pred(Pkey, ModPfx, Vshort, S3),
            xar_cpp_prescan_data_variants(al_cdr(Vs), ModPfx, Tlow, Tname, Tps, IsMulti, Tarity, BoxSet, Kw, S4)
    end.

%% Prescan C++20 structs, ADTs, type aliases, field accessors, qualified predicates, `-> bool` functions, and param types into `stbl`.
xar_cpp_prescan_extras_loop(Forms, ModPfx, Kw, Stbl, Cases, ScopeTys, DefinedTys) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Stbl;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_cpp_prescan_extras_loop(Rem, ModPfx, Kw, Stbl, Cases, ScopeTys, DefinedTys);
                false ->
                    Hn = al_str(al_car(F)),
                    Flen = xar_proper_list_len(F),
                    case ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> Mpfx = string:lowercase(al_str(al_car(al_cdr(F)))),
                        Mtys = xar_cpp_prescan_scope_types(al_cdr(al_cdr(F)), #{}),
                        S1 = xar_cpp_prescan_extras_loop(al_cdr(al_cdr(F)), Mpfx, Kw, Stbl, Cases, Mtys, #{}),
                        xar_cpp_prescan_extras_loop(Rem, ModPfx, Kw, S1, Cases, ScopeTys, DefinedTys);
                        false -> case (al_truthy(xar_str_eq2(Hn, "struct", "defstruct")) andalso
                            (Flen >= 2) andalso
                            (is_atom(al_car(al_cdr(F))) orelse
                                (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                            true -> {values, _Ssym, Sraw, _Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                            Slow = string:lowercase(Sraw),
                            Menv = xar_env_with_mod(xar_cpp_env_empty(Stbl), ModPfx, #{}, #{}),
                            Sshort = xar_cpp_decl_pascal(Sraw, ModPfx, Stbl, Kw),
                            Fields = xar_struct_fields_ctx(F, Stbl, #{}, xar_env_to_mod_ctx(Menv)),
                            UndefSet = al_put(xar_cpp_diff_sets(maps:keys(ScopeTys), DefinedTys, #{}), Slow, true),
                            S0 = xar_cpp_record_decl_type(ModPfx, Sshort, Stbl),
                            S1_1 = xar_cpp_prescan_struct_accs(ModPfx, Slow, Fields, UndefSet, Kw, S0),
                            Pkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                true -> (Slow ++ "-p");
                                false -> (ModPfx ++ "/" ++ Slow ++ "-p")
                            end,
                            S2 = xar_cpp_put_pred(Pkey, ModPfx, Sshort, S1_1),
                            xar_cpp_prescan_extras_loop(Rem, ModPfx, Kw, S2, Cases, ScopeTys, al_put(DefinedTys, Slow, true));
                            false -> case (al_truthy(xar_str_eq2(Hn, "data", "deftype")) andalso
                                (Flen >= 2) andalso
                                (is_atom(al_car(al_cdr(F))) orelse
                                    (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                                true -> {values, _Tsym, Traw, Tps0} = xar_split_type_hdr(al_car(al_cdr(F))),
                                {values, Vtps, _Evs} = xar_partition_tparams(Tps0),
                                Vs = al_cdr(al_cdr(F)),
                                Tlow = string:lowercase(Traw),
                                Stbl0 = case (Hn =:= "deftype") of
                                    true -> xar_prescan_data_variants(Tlow, Vs, Stbl, Cases, ModPfx);
                                    false -> Stbl
                                end,
                                Tshort = xar_cpp_decl_pascal(Traw, ModPfx, Stbl0, Kw),
                                Tname = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                    true -> Tshort;
                                    false -> (xar_cpp_fmt_mod_path(ModPfx, Kw) ++ "::" ++ Tshort)
                                end,
                                IsMulti = ((is_list(Vs) andalso Vs =/= []) andalso al_pairp(al_cdr(Vs))),
                                Tarity = xar_proper_list_len(Vtps),
                                UndefSet_1 = al_put(xar_cpp_diff_sets(maps:keys(ScopeTys), DefinedTys, #{}), Tlow, true),
                                S0_1 = xar_cpp_record_decl_type(ModPfx, Tshort, Stbl0),
                                S0b = case (Tarity =:= 0) of
                                    true ->
                                        xar_cpp_put_pred(
                                            case (ModPfx =:= nil orelse ModPfx =:= []) of
                                                true -> (Tlow ++ "-p");
                                                false -> (ModPfx ++ "/" ++ Tlow ++ "-p")
                                            end,
                                            ModPfx,
                                            Tshort,
                                            S0_1
                                        );
                                    false -> S0_1
                                end,
                                S1_2 = xar_cpp_prescan_data_variants(Vs, ModPfx, Tlow, Tname, Vtps, IsMulti, Tarity, UndefSet_1, Kw, S0b),
                                xar_cpp_prescan_extras_loop(Rem, ModPfx, Kw, S1_2, Cases, ScopeTys, al_put(DefinedTys, Tlow, true));
                                false -> case ((Hn =:= "type") andalso
                                    (Flen >= 3) andalso
                                    (is_atom(al_car(al_cdr(F))) orelse
                                        (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                                    true -> {values, _Tsym_1, Traw_1, Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                                    Cname = xar_cpp_decl_pascal(Traw_1, ModPfx, Stbl, Kw),
                                    S0_2 = xar_cpp_record_decl_type(ModPfx, Cname, Stbl),
                                    S1_3 = case (Tps =:= nil orelse Tps =:= []) of
                                        true ->
                                            Menv_1 = xar_env_with_mod(xar_cpp_env_empty(S0_2), ModPfx, #{}, #{}),
                                            Rhs = xar_cpp_render_type(al_car(al_cdr(al_cdr(F))), Kw, Menv_1, S0_2),
                                            Al0 = maps:get("__cpp_aliases", S0_2, nil),
                                            Al1 = case (Al0 =:= nil orelse Al0 =:= []) of
                                                true -> #{};
                                                false -> Al0
                                            end,
                                            Al2 = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                                true -> al_put(Al1, Cname, Rhs);
                                                false -> al_put(al_put(Al1, (ModPfx ++ "::" ++ Cname), Rhs), (xar_cpp_fmt_mod_path(ModPfx, Kw) ++ "::" ++ Cname), Rhs)
                                            end,
                                            al_put(S0_2, "__cpp_aliases", Al2);
                                        false -> S0_2
                                    end,
                                    xar_cpp_prescan_extras_loop(Rem, ModPfx, Kw, S1_3, Cases, ScopeTys, DefinedTys);
                                    false -> case ((Flen >= 3) andalso
                                        ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                                        al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                                        true -> {values, _Fsym, Fraw, Tps0_1} = xar_split_fn_hdr(al_car(al_cdr(F))),
                                        {values, Vtps_1, Evs} = xar_partition_tparams(Tps0_1),
                                        Params = al_car(al_cdr(al_cdr(F))),
                                        Rest = al_cdr(al_cdr(al_cdr(F))),
                                        Evset = case (Evs =:= nil orelse Evs =:= []) of
                                            true -> nil;
                                            false -> xar_tparam_strs_to_set(Evs, #{})
                                        end,
                                        Vtpset = case (Vtps_1 =:= nil orelse Vtps_1 =:= []) of
                                            true -> nil;
                                            false -> xar_tparam_strs_to_set(Vtps_1, #{})
                                        end,
                                        Ptys = case (is_list(Params) andalso Params =/= []) of
                                            true -> xar_go_extract_param_tys(Params, Stbl, nil);
                                            false -> nil
                                        end,
                                        Flow = string:lowercase(Fraw),
                                        Fkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                            true -> Flow;
                                            false -> (ModPfx ++ "/" ++ Flow)
                                        end,
                                        S1_4 = case (Ptys =:= nil orelse Ptys =:= []) of
                                            true -> Stbl;
                                            false ->
                                                Pm0 = maps:get("__cpp_fn_ptys", Stbl, nil),
                                                al_put(Stbl, "__cpp_fn_ptys", al_put(case (Pm0 =:= nil orelse Pm0 =:= []) of
    true -> #{};
    false -> Pm0
end, Fkey, al_vec([ModPfx, Vtpset, Ptys])))
                                        end,
                                        {values, HasRet, RawRet, _Hc, _Cs, _Rq, _En, _Dc, _Body} = xar_split_defun_parts_ev(Rest, Evset),
                                        IsBool = case al_truthy(HasRet) of
                                            true ->
                                                case is_atom(RawRet) of
                                                    true ->
                                                        xar_str_eq2(string:lowercase(al_str(RawRet)), "bool", "boolean");
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end,
                                        IsOpt = case al_truthy(HasRet) of
                                            true ->
                                                ((is_list(RawRet) andalso RawRet =/= []) andalso
                                                    is_atom(al_car(RawRet)) andalso
                                                    (string:lowercase(al_str(al_car(RawRet))) =:= "?"));
                                            false -> nil
                                        end,
                                        Menv_2 = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                            true -> xar_cpp_env_empty(S1_4);
                                            false -> xar_env_with_mod(xar_cpp_env_empty(S1_4), ModPfx, #{}, #{})
                                        end,
                                        IsLst = case al_truthy(HasRet) of
                                            true ->
                                                xar_cpp_alien_ty_is_list_p(RawRet, Menv_2, S1_4);
                                            false -> nil
                                        end,
                                        S2_1 = case al_truthy(IsBool) of
                                            true ->
                                                Bm0 = maps:get("__cpp_fn_bool", S1_4, nil),
                                                al_put(S1_4, "__cpp_fn_bool", al_put(case (Bm0 =:= nil orelse Bm0 =:= []) of
    true -> #{};
    false -> Bm0
end, Fkey, true));
                                            false -> S1_4
                                        end,
                                        S3 = case al_truthy(IsOpt) of
                                            true ->
                                                Om0 = maps:get("__cpp_fn_opt", S2_1, nil),
                                                al_put(S2_1, "__cpp_fn_opt", al_put(case (Om0 =:= nil orelse Om0 =:= []) of
    true -> #{};
    false -> Om0
end, Fkey, true));
                                            false -> S2_1
                                        end,
                                        S4 = case al_truthy(IsLst) of
                                            true ->
                                                Lm0 = maps:get("__cpp_fn_list", S3, nil),
                                                al_put(S3, "__cpp_fn_list", al_put(case (Lm0 =:= nil orelse Lm0 =:= []) of
    true -> #{};
    false -> Lm0
end, Fkey, true));
                                            false -> S3
                                        end,
                                        xar_cpp_prescan_extras_loop(Rem, ModPfx, Kw, S4, Cases, ScopeTys, DefinedTys);
                                        false -> xar_cpp_prescan_extras_loop(Rem, ModPfx, Kw, Stbl, Cases, ScopeTys, DefinedTys)
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Entrypoint for C++20 extra prescan collecting scope types, aliases, accessors, predicates, and function signatures.
xar_cpp_prescan_extras(Forms, ModPfx, Kw, Stbl, Cases) ->
    Stys = xar_cpp_prescan_scope_types(Forms, #{}),
    xar_cpp_prescan_extras_loop(Forms, ModPfx, Kw, Stbl, Cases, Stys, #{}).

%% Full C++20 rendering pipeline combining prescan, injective mangling, scope ordering, forward decls, single-pass prelude, includes, and UTF-8 hygiene.
xar_render_cpp_program_full(Forms, Annotate, Cases, Docs) ->
    R = begin
        % with-arena
        Stats = xar_prescan_with_cases(Forms, Cases),
        StblBase = al_at(Stats, 7),
        Kw = xar_cpp_build_mangle(Forms, StblBase),
        Stbl0 = xar_fix_pascal_collisions(al_put(StblBase, "__kw_cpp", Kw)),
        Stbl = xar_cpp_prescan_extras(Forms, nil, Kw, Stbl0, Cases),
        Banner = xar_cpp_render_banner(Stats),
        Env0 = xar_cpp_env_seed_top_defs(Forms, xar_cpp_env_empty(Stbl)),
        Body = xar_cpp_render_scope(Forms, Env0, Stbl, Annotate, Docs, "t:"),
        Prelude = xar_cpp_render_prelude(Body),
        Incs = xar_cpp_render_includes(Prelude, Body),
        Full = (Prelude ++ Body),
        Out = xar_cpp_fix_utf8(
            case (al_len(Body) =:= 0) of
                true -> (Banner ++ Incs);
                false -> (Banner ++ Incs ++ Full)
            end
        ),
        al_vec([Out, al_at(Stats, 0), al_at(Stats, 1), al_at(Stats, 2), xar_count_lines(Out)])
    end,
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3), al_at(R, 4)}.

%% Render parsed Alien forms to C++20 without raw-source docblocks.
xar_render_cpp_program(Forms, Annotate, Cases) ->
    xar_render_cpp_program_full(Forms, Annotate, Cases, #{}).

%% Render an Alien file to C++20 using raw source text to preserve declaration casing and `///` docblocks.
xar_render_cpp_program_src(Src, Forms, Annotate) ->
    xar_render_cpp_program_full(Forms, Annotate, xar_scan_decl_cases(Src), xar_scan_docblocks(Src)).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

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

al_equal(A, B) -> A =:= B.

al_eq(A, B) -> A =:= B.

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

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_vec_sum({al_vec, L}) -> lists:sum(L);
al_vec_sum(L) when is_list(L) -> lists:sum(L).

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_future(Thunk) ->
    Ref = make_ref(),
    Parent = self(),
    spawn(fun() -> Parent ! {Ref, Thunk()} end),
    {al_future, Ref}.

al_force({al_future, Ref}) ->
    receive {Ref, Val} -> Val end.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

