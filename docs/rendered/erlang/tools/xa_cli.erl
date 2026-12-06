% [Alien pure view (erlang) | 666 fns, 0 structs | 246 effectful]
% effects: sys-exec=66, io=3
-module(alien_mod).
-export([xac_write_stdout/1, xac_print_err_raw/2, xac_write_stderr/1, xac_err/1, xac_norm_rc/1, xac_forward_io/2, xac_hex_nibble/1, xac_json_esc_char/1, xac_cont_at_p/5, xac_utf8_len/3, xac_json_esc_loop/5, xac_json_esc/1, xac_json_str/1, xac_bad_ctrl_byte_p/1, xac_has_bad_ctrl_loop/3, xac_has_bad_ctrl_p/1, xac_bad_path_ctrl_byte_p/1, xac_has_bad_path_ctrl_loop/3, xac_has_bad_path_ctrl_p/1, xac_lisp_esc_char/1, xac_lisp_esc_loop/5, xac_lisp_esc/1, xac_lisp_str/1, xac_sh_quote_loop/5, xac_sh_quote/1, xac_list_contains_p/2, xac_ws_byte_p/1, xac_trim_left/3, xac_trim_right/3, xac_trim/1, xac_starts_with_p/2, xac_match_at_loop/5, xac_str_find_loop/5, xac_str_find_from/3, xac_str_contains_p/2, xac_find_nl/3, xac_skip_ws_nl/3, xac_first_err_line/1, xac_classify_err/1, xac_fn_end_loop/3, xac_extract_err_fn/1, xac_emit_json_err_fn/5, xac_emit_json_err/4, xac_err_opts/5, xac_pick_err_msg/3, xac_find_line_with/4, xac_pick_lean_err_msg/3, xac_format_ms/1, xac_parse_uint_loop/4, xac_parse_uint/1, xac_last_slash/2, xac_dirname/1, xac_path_join/2, xac_starts_with_dash/1, xac_try_stat/1, xac_try_lstat/1, xac_regular_file_p/1, xac_executable_p/1, xac_file_size/1, xac_abs_path_p/1, xac_regular_exec_p/1, xac_probe_exec/1, xac_which/1, xac_sh_trust_fns/0, xac_strip_trailing_slashes_loop/2, xac_strip_trailing_slashes/1, xac_lstat_symlink_p/1, xac_lstat_regular_p/1, xac_split_path_segs_loop/5, xac_split_path_segs/1, xac_path_parent/1, xac_realpath_loop/5, xac_realpath_core/2, xac_realpath/1, xac_realpath_missing/1, xac_real_self_dir/1, xac_host_is_macos_p/0, xac_apple_os_symlink_target/1, xac_sh_portable_fns/0, xac_abs_join/2, xac_join_all_loop/3, xac_join_all/2, xac_find_tool/2, xac_which_first/1, xac_mktemp_dir/1, xac_rm_temp_dir/1, xac_explicit_path/1, xac_exec_ok_p/1, xac_resolve_tool/6, xac_resolve_compiler/2, xac_resolve_xao_linker/2, xac_resolve_opt_bin/2, xac_resolve_lean_bin/2, xac_resolve_verify_bin/2, xac_resolve_render_bin/2, xac_resolve_fmt_bin/2, xac_rev_append/2, xac_safe_unlink/1, xac_print_help/0, xac_default_opts/0, xac_take_str/4, xac_validate_args/1, xac_take_uint/4, xac_take_gc_size/3, xac_set_runtime/3, xac_take_runtime/2, xac_set_acr_workers/3, xac_take_acr_workers/2, xac_target_name/1, xac_a64_target_p/1, xac_darwin_target_p/1, xac_ios_target_p/1, xac_apple_target_p/1, xac_non_x64_target_p/1, xac_obj_mode_p/1, xac_effective_lib_p/1, xac_target_table/0, xac_normalize_target_loop/2, xac_normalize_target/1, xac_target_expected_msg/0, xac_take_target/2, xac_take_android_api/2, xac_android_api/1, xac_android_target_p/1, xac_windows_target_p/1, xac_wasm_target_p/1, xac_elf_exe_target_p/1, xac_obj_only_hint/1, xac_c_ident_head_p/1, xac_c_ident_body_p/1, xac_c_ident_loop/3, xac_c_ident_p/1, xac_take_lib_prefix/2, xac_split_dots_loop/5, xac_apple_ver_part_ok_p/2, xac_valid_apple_ver_p/1, xac_take_apple_ver/4, xac_take_link_arg/4, xac_valid_render_lang_p/1, xac_take_render/2, xac_normalize_git_diff_lang/1, xac_take_git_diff/2, xac_caps_flag_name_ok_p/1, xac_caps_parts_valid_loop/4, xac_caps_valid_p/1, xac_take_caps/2, xac_take_assemble/2, xac_parse_args_loop/2, xac_pos_uint_str/1, xac_push_opt_kv/3, xac_push_opt_flag/3, xac_append_run_flags/2, xac_compiler_modules/0, xac_read_modules_loop/4, xac_do_assemble/4, xac_resolve_daemon_dir/2, xac_check_daemon_sock/2, xac_read_trusted_pid/1, xac_do_daemon/3, xac_ux_rpc_worker/3, xac_ux_rpc/4, xac_ux_rpc_control/2, xac_compiler_fingerprint/1, xac_daemon_identity_matches_p/2, xac_daemon_matches_p/2, xac_wait_daemon_loop/4, xac_emit_daemon_start_ok/5, xac_acquire_start_lock/2, xac_release_start_lock/1, xac_daemon_entry/0, xac_launch_daemon/5, xac_daemon_socket_id/1, xac_reap_stale_daemon_sock/2, xac_daemon_start_locked/5, xac_do_daemon_start/3, xac_stop_managed_daemon/2, xac_daemon_stop_locked/3, xac_do_daemon_stop/2, xac_do_daemon_status/2, xac_gitattributes_unsafe_p/0, xac_ensure_gitattributes/1, xac_in_git_work_tree_p/0, xac_do_setup_git_diff/3, xac_unsupported_sec_flags_err/2, xac_unsupported_xao_flags_err/2, xac_sjit_args_expr/2, xac_sjit_driver_src/8, xac_jit_host_a64_p/0, xac_host_darwin_p/0, xac_host_macos_arm64_p/0, xac_host_darwin_opts/1, xac_host_darwin_result/1, xac_jit_safe_exec_p/1, xac_jit_find_qemu_one/1, xac_jit_find_qemu/0, xac_jit_u16_at/2, xac_jit_u64_at/2, xac_jit_align4/1, xac_jit_collect_loads/6, xac_jit_in_loads_p/3, xac_jit_scan_note_entries/4, xac_jit_scan_note_phdrs/7, xac_jit_inspect_bin/1, xac_jit_resolve_comp_for/3, xac_jit_abs_comp/1, xac_jit_resolve_runner/2, xac_sjit_run_driver/12, xac_do_jit_sandboxed/4, xac_do_jit/3, xac_input_flags/1, xac_build_summary/4, xac_emit_build_ok/5, xac_build_staging_dir/1, xac_finish_build/6, xac_emit_build_fail/6, xac_build_xao/6, xac_air_full_prof_args/1, xac_run_elf_compile/3, xac_build_elf_as/6, xac_build_elf/5, xac_fast_eligible_p/1, xac_current_dir/0, xac_caller_path/2, xac_try_build_fast/3, xac_resolve_ext_bin/1, xac_run_built/5, xac_acr_obj_target_p/1, xac_acr_obj_kind/1, xac_apple_acr_obj_argv/3, xac_obj_compile_argv/3, xac_stock_obj_compile_argv/3, xac_prefix_link_args_loop/3, xac_find_host_bin/1, xac_android_clang_name/1, xac_ndk_env_probe/2, xac_find_android_clang/1, xac_find_win_linker/0, xac_llvm_ar_path_p/1, xac_find_apple_ar/0, xac_link_mode/1, xac_argv_quote_loop/2, xac_argv_to_cmdline/1, xac_preflight_link_tool/1, xac_wrap_link_args_loop/4, xac_build_win_link_argv/4, xac_build_host_link_argv/4, xac_staged_obj_name/1, xac_echo_cross_link_cmd/2, xac_do_compile_obj/3, xac_do_compile_with/4, xac_cleanup_opt_pair/1, xac_run_egraph_opt/3, xac_run_lean_on/5, xac_do_lean/3, xac_run_render_on/5, xac_do_render/3, xac_path_not_regular_p/1, xac_replace_all_loop/5, xac_replace_all/3, xac_do_fmt/3, xac_ensure_bundle_cached/2, xac_acr_no_needles_p/2, xac_acr_source_actor_free_p/1, xac_do_compile_file/5, xac_output_alias_st_p/3, xac_output_alias_p/2, xac_manifest_output_alias_loop/5, xac_build_output_alias_p/3, xac_dup_def_name/1, xac_dup_scan_forms/4, xac_dup_scan_files/3, xac_manifest_dup_paths/4, xac_manifest_dup_err/2, xac_top_def_name/1, xac_export_names_p/2, xac_run_shadow_scan/3, xac_run_shadowed_p/2, xac_validate_out_path/4, xac_validate_obj_outputs/2, xac_do_compile/3, xac_eval_limit_ok_p/1, xac_do_eval_fast/3, xac_probe_lean_exe/0, xac_count_byte_loop/4, xac_count_substr_loop/5, xac_count_substr/2, xac_count_lines/1, xac_lean_ident_start_p/1, xac_lean_ident_char_p/1, xac_lean_skip_char/3, xac_lean_forbidden_tok_p/1, xac_has_lean_warning_loop/3, xac_has_lean_warning_p/1, xac_lean_skip_line_comment/3, xac_lean_skip_block_comment/4, xac_lean_skip_str/3, xac_lean_skip_interp_str/3, xac_lean_count_hashes/4, xac_lean_match_hashes_p/4, xac_lean_skip_raw_str/4, xac_lean_scan_ident_end/3, xac_lc_first/1, xac_parse_lisp/1, xac_is_ws/1, xac_is_delim/1, xac_skip_comment/3, xac_skip_str_bytes/3, xac_ascii_tolower/1, xac_match_defmacro_at_p/3, xac_bar_unesc_char/1, xac_defmacro_byte/1, xac_scan_bar_defmacro/5, xac_may_have_defmacro_loop/4, xac_skip_shebang/2, xac_may_have_defmacro_p/1, xac_cleanup_mac/1, xac_maybe_expand_macros/4, xac_find_bad_opt_key/3, xac_expand_macros_allowed_key_p/1, xac_expand_macros_bad_key/2, xac_expand_macros_conflict_err/1, xac_validate_expand_out/3, xac_do_expand_macros/3, xac_emit_air_allowed_key_p/1, xac_emit_air_bad_key/2, xac_emit_air_conflict_err/1, xac_emit_air_args_str/1, xac_do_emit_air/3, xac_find_import_case/4, xac_skip_str_body/3, xac_src_may_have_import_code_p/1, xac_may_have_import_p/1, xac_mod_seg_start_p/1, xac_mod_seg_char_p/1, xac_valid_mod_name_loop/5, xac_valid_mod_name_p/1, xac_split_mod_segs_loop/5, xac_split_mod_segs/1, xac_symlink_p/1, xac_dir_p/1, xac_proc_env_find_loop/5, xac_getenv/1, xac_has_dot_seg_p/1, xac_logical_cwd/0, xac_walk_abs_symlink_stack/2, xac_walk_rel_symlink_stack/2, xac_check_abs_symlink_hit/1, xac_check_rel_symlink_hit/1, xac_mod_path_symlink_hit/1, xac_path_symlink_hit/1, xac_validate_lib_dir/1, xac_probe_mod_segs_loop/2, xac_probe_mod_in_root/2, xac_find_mod_file/3, xac_format_bad_mod_arg/1, xac_check_import_form/4, xac_scan_mod_children/4, xac_scan_ast_mods_loop/4, xac_scan_ast_mods_imports/1, xac_filter_ext_imports_loop/3, xac_format_cycle_loop/3, xac_push_visit_frames/3, xac_scan_file_imports/2, xac_resolve_dfs_loop/8, xac_module_output_alias_loop/3, xac_module_output_alias_p/2, xac_resolve_entry_deps/2, xac_concat_pair_contents_loop/2, xac_prepare_bundled_file/3, xac_cleanup_bundle/1, xac_proper_list_len_loop/2, xac_bang_sym_p/1, xac_unbang_str/1, xac_arrow_sym_p/1, xac_valid_cap_name_p/1, xac_valid_cap_sym_p/1, xac_valid_cap_list_p/1, xac_cap_form_p/1, xac_skip_cap_spec/1, xac_known_prim_type_p/1, xac_tparam_cnt/1, xac_type_hdr_name/1, xac_last_slash_idx/3, xac_parse_imp_alias_only/4, xac_bind_imported_tkeys/5, xac_sym_names_loop/2, xac_apply_imp_types/5, xac_collect_tdecls_loop/5, xac_resolve_imp_tmap_loop/5, xac_type_expr_list_p/2, xac_union_member_list_p/2, xac_or_type_expr_p/2, xac_fn_eff_sym_p/2, xac_fn_eff_list_p/1, xac_fn_eff_syntax_p/1, xac_vec_len_max/0, xac_vec_len_ok_p/1, xac_typed_vec_head_p/1, xac_targ_list_p/2, xac_type_expr_p/2, xac_ret_mentions_result_loop/1, xac_ret_pred_head_p/1, xac_ret_has_refinement_p/3, xac_hdr_result_tparam_p/1, xac_sym_list_has_result_p/1, xac_def_header_p/1, xac_split_contracts_has_ens_p/2, xac_defun_has_ensures_with/2, xac_defun_has_ensures_p/1, xac_is_impl_form_p/1, xac_impl_constrained_p/1, xac_impl_clauses/1, xac_def_clause_p/1, xac_super_kw_p/1, xac_is_trait_form_p/1, xac_trait_defs_loop/2, xac_trait_clauses/1, xac_count_contracts_loop/7, xac_collect_mod_tdecls_state/4, xac_count_contracts_file/1, xac_params_have_refinement_p/1, xac_split_contracts_has_any_p/2, xac_defun_has_any_contract_with/2, xac_is_law_form_p/1, xac_law_binders_valid_p/2, xac_law_form_valid_p/1, xac_verify_project_forms/4, xac_sym_base_name/1, xac_push_vec_elems/3, xac_prune_scan_syms/2, xac_prune_def_name/1, xac_prune_maybe_contract_p/1, xac_prune_candidate_p/1, xac_prune_split_loop/3, xac_prune_split_body/3, xac_prune_pass/5, xac_prune_fix/3, xac_prune_cand_names/2, xac_prune_export_syms/3, xac_prune_body/4, xac_prune_forms_loop/4, xac_prune_dropped/3, xac_prune_verify_forms/1, xac_prune_verify_file/3, xac_verify_runtime_source/2, xac_count_native_loop/8, xac_count_native_specs_and_laws_file/1, xac_scan_digits_end/3, xac_extract_stat_uint_loop/4, xac_extract_stat_uint/2, xac_extract_stat_uint_last_loop/5, xac_extract_stat_uint_last/2, xac_probe_regular/1, xac_resolve_opt_rules_lean/1, xac_str_list_contains_p/2, xac_str_ends_with_p/2, xac_str_starts_with_p/2, xac_list_count_p/3, xac_count_opt_sound_thms/2, xac_run_opt_for_verify/3, xac_lean_scan_loop/9, xac_spec_suffix_p/1, xac_prelude_thm_p/1, xac_spec_thm_p/1, xac_count_spec_thms/2, xac_count_user_thms/2, xac_count_law_thms/2, xac_count_spec_or_law_thms/2, xac_lean_scan_tokens/1, xac_build_print_axioms_loop/3, xac_allowed_axiom_p/1, xac_split_check_axioms_loop/4, xac_extract_quoted_thm/2, xac_scan_axiom_lines/4, xac_check_all_thms_reported/3, xac_verify_axioms_output/3, xac_verify_opt_cert/4, xac_emit_verify_ok/8, xac_verify_lean_kernel/10, xac_verify_file/11, xac_verify_snapshot/9, xac_run_opt_for_verify_native/4, xac_emit_verify_native_ok/11, xac_verify_native_file/12, xac_verify_native_snapshot/8, xac_verify_native_allowed_key_p/1, xac_verify_native_bad_key/2, xac_verify_native_conflict_err/1, xac_do_verify_native/3, xac_do_verify/3, xac_input_cap/0, xac_all_digits_p/1, xac_all_digits_loop/3, xac_has_prefix_p/2, xac_stream_fd/1, xac_read_stream/2, xac_mat_keys/3, xac_mat_keys_seen/5, xac_seen_key/2, xac_mat_note/3, xac_orig_label/2, xac_fmt_allowed_key_p/1, xac_flag_for_key/2, xac_fmt_bad_key/2, xac_fmt_only_opt_err/1, xac_fmt_conflict_err/1, xac_non_compile_mode_p/1, xac_has_action_after_assemble/1, xac_source_output_conflict_err/1, xac_dispatch/3, xac_dispatch_build/3, xac_rc_snippets/0, xac_rc_must_parse_p/0, xac_rc_must_parse_loop/1, xac_rc_form_count_ok_p/0, xac_rc_same/2, xac_rc_check/1, xac_rc_check_all/2, xac_rc_corpus_path/0, xac_reader_self_test/0, xac_strict_types_conflict_err/1, xac_acr_rt_qos_entry/1, xac_acr_conflict_err/1, xac_daemon_like_mode/1, xac_daemon_dropped_flag/2, xac_daemon_flags_conflict_err/1, xac_no_typecheck_conflict_err/1, xac_output_mode_count/1, xac_first_mt_flag/1, xac_active_non_compile_flag/1, xac_mt_conflict_err/1, xa_cli_main/0]).
-export_type([xac_strlist/0, xac_opts/0, xac_strset/0, xac_symset/0, xac_strintmap/0, xac_strmap/0, xac_modtypemap/0, xac_dupseenmap/0, xac_strpair/0, xac_result/1, xac_tagged/1]).

%% List of string tokens, paths, or lines.
-type xac_strlist() :: list(string()).

%% CLI options map keyed by option name.
-type xac_opts() :: #{string() => any()}.

%% String set represented as a map from key to boolean presence.
-type xac_strset() :: #{string() => boolean()}.

%% Symbol set represented as a map from symbol to boolean presence.
-type xac_symset() :: #{atom() => boolean()}.

%% String-to-integer map (e.g., declared type arity table).
-type xac_strintmap() :: #{string() => integer()}.

%% String-to-string map.
-type xac_strmap() :: #{string() => string()}.

%% Per-module exported type sets indexed by lowercased module name.
-type xac_modtypemap() :: #{string() => xac_strset()}.

%% Duplicate-definition tracker mapping symbol name to (first-path . public-path-or-nil).
-type xac_dupseenmap() :: #{string() => {string(), any()}}.

%% Pair of strings (e.g., (tmpdir . filepath) or (path . source)).
-type xac_strpair() :: {string(), string()}.

%% Standard (ok-flag . value-or-error) result pair.
-type xac_result(A) :: {boolean(), A}.

%% Tagged (tag . payload) result pair (e.g., 'ok/'err/'sec/'direct/'bundled/'expanded).
-type xac_tagged(A) :: {atom(), A}.

%% Short-circuiting Result binder: (cons t val) binds val, (cons nil err) returns early.
% @macro
xac_let_ok(Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> ([progn] ++ Body)
            end;
        false ->
            B = al_car(Bnds),
            ['let', [['res#', al_nth(1, B)]], ['if', [null, [car, 'res#']], 'res#', ['let', [[al_car(B), [cdr, 'res#']]], (['xac-let-ok'] ++ [al_cdr(Bnds)] ++ Body)]]]
    end.

%% Result binder with custom error handler (err-var err-expr) on (cons nil err).
% @macro
xac_let_ok_with(ErrSpec, Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> ([progn] ++ Body)
            end;
        false ->
            B = al_car(Bnds),
            Evar = al_car(ErrSpec),
            Ebody = al_car(al_cdr(ErrSpec)),
            ['let', [['res#', al_nth(1, B)]], ['if', [null, [car, 'res#']], ['let', [[Evar, [cdr, 'res#']]], Ebody], ['let', [[al_car(B), [cdr, 'res#']]], (['xac-let-ok-with'] ++ [ErrSpec] ++ [al_cdr(Bnds)] ++ Body)]]]
    end.

%% Tagged-error binder with custom error handler (err-var err-expr) on ('err . msg).
% @macro
xac_let_err_with(ErrSpec, Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> ([progn] ++ Body)
            end;
        false ->
            B = al_car(Bnds),
            Evar = al_car(ErrSpec),
            Ebody = al_car(al_cdr(ErrSpec)),
            ['let', [['res#', al_nth(1, B)]], ['if', [eq, [car, 'res#'], [quote, err]], ['let', [[Evar, [cdr, 'res#']]], Ebody], ['let', [[al_car(B), [cdr, 'res#']]], (['xac-let-err-with'] ++ [ErrSpec] ++ [al_cdr(Bnds)] ++ Body)]]]
    end.

%% Tagged-pair binder for ('err . msg) | (pair-tag . (pair . val)) | (_ . val).
% @macro
xac_let_tagged(ErrSpec, PairTag, ValVar, PairVar, Expr, Body) ->
    Evar = al_car(ErrSpec),
    Ebody = al_car(al_cdr(ErrSpec)),
    Bforms = case (Body =:= nil orelse Body =:= []) of
        true -> [nil];
        false -> Body
    end,
    ['let', [['res#', Expr]], ['if', [eq, [car, 'res#'], [quote, err]], ['let', [[Evar, [cdr, 'res#']]], Ebody], (['let*'] ++ [[['ptag#', PairTag], ['hit#', [eq, [car, 'res#'], 'ptag#']], [ValVar, ['if', 'hit#', [cdr, [cdr, 'res#']], [cdr, 'res#']]], [PairVar, ['if', 'hit#', [cdr, 'res#'], nil]]]] ++ Bforms)]].

%% Write non-empty text to stdout without duplicating a trailing newline.
% !caps: !io
% -spec xac_write_stdout(string()) -> any().
xac_write_stdout(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(S, -1) =:= 10) of
            true -> print(al_sub(S, 0, al_wrap((N - 1))));
            false -> print(S)
        end
    end.

%% print-err writes to fd 2 without truncating/seeking (unlike write-file on
%% /dev/stderr) and appends one newline; drop a trailing newline so the text
%% is emitted exactly once.
% !caps: !io
% -spec xac_print_err_raw(string(), integer()) -> any().
xac_print_err_raw(S, N) ->
    case (al_at(S, -1) =:= 10) of
        true -> print_err(al_sub(S, 0, al_wrap((N - 1))));
        false -> print_err(S)
    end.

%% Write text to stderr when /dev/stderr is present, falling back to stdout otherwise.
% !caps: (!io !fs)
% -spec xac_write_stderr(string()) -> any().
xac_write_stderr(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (not al_null(sys_stat("/dev/stderr"))) of
            true -> xac_print_err_raw(S, N);
            false -> xac_write_stdout(S)
        end
    end.

%% Print a formatted xa_cli error line to stderr and return exit code 1.
% !caps: (!io !fs)
% -spec xac_err(string()) -> integer().
xac_err(Msg) ->
    xac_write_stderr(("xa_cli: error: " ++ Msg ++ "\n")),
    1.

%% Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
% -spec xac_norm_rc(integer()) -> integer().
xac_norm_rc(Rc) ->
    case (Rc < 0) of
        true -> al_wrap((128 + al_wrap((0 - Rc))));
        false -> Rc
    end.

%% Relay captured child stdout and stderr verbatim to the CLI's own streams.
% !caps: (!io !fs)
% -spec xac_forward_io(string(), string()) -> any().
xac_forward_io(Out, Err) ->
    xac_write_stdout(Out),
    xac_write_stderr(Err),
    nil.

%% Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
% -spec xac_hex_nibble(integer()) -> string().
xac_hex_nibble(V) ->
    case (V < 10) of
        true -> bytes_byte(al_wrap((48 + V)));
        false -> bytes_byte(al_wrap((87 + V)))
    end.

%% Escape a single special or invalid byte into its JSON string escape sequence.
% -spec xac_json_esc_char(integer()) -> string().
xac_json_esc_char(Cc) ->
    case (Cc =:= 92) of
        true -> "\\\\";
        false -> case (Cc =:= 34) of
            true -> "\\\"";
            false -> case (Cc =:= 10) of
                true -> "\\n";
                false -> case (Cc =:= 13) of
                    true -> "\\r";
                    false -> case (Cc =:= 9) of
                        true -> "\\t";
                        false -> ("\\u00" ++ xac_hex_nibble(((Cc bsr 4) band 15)) ++ xac_hex_nibble((Cc band 15)))
                    end
                end
            end
        end
    end.

%% Check whether the byte at index i is in bounds and within the UTF-8 continuation range [lo, hi].
% -spec xac_cont_at_p(string(), integer(), integer(), integer(), integer()) -> boolean().
xac_cont_at_p(S, I, N, Lo, Hi) ->
    ((I < N) andalso (al_at(S, I) >= Lo) andalso (al_at(S, I) =< Hi)).

%% Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
%% byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
%% surrogate, > U+10FFFF, truncated, lone continuation).
% -spec xac_utf8_len(string(), integer(), integer()) -> integer().
xac_utf8_len(S, I, N) ->
    C = al_at(S, I),
    case ((C >= 194) andalso (C =< 223)) of
        true -> case al_truthy(xac_cont_at_p(S, al_wrap((I + 1)), N, 128, 191)) of
            true -> 2;
            false -> 0
        end;
        false -> case (C =:= 224) of
            true -> case (al_truthy(xac_cont_at_p(S, al_wrap((I + 1)), N, 160, 191)) andalso
                al_truthy(xac_cont_at_p(S, al_wrap((I + 2)), N, 128, 191))) of
                true -> 3;
                false -> 0
            end;
            false -> case (C =:= 237) of
                true -> case (al_truthy(xac_cont_at_p(S, al_wrap((I + 1)), N, 128, 159)) andalso
                    al_truthy(xac_cont_at_p(S, al_wrap((I + 2)), N, 128, 191))) of
                    true -> 3;
                    false -> 0
                end;
                false -> case ((C >= 225) andalso (C =< 239)) of
                    true -> case (al_truthy(xac_cont_at_p(S, al_wrap((I + 1)), N, 128, 191)) andalso
                        al_truthy(xac_cont_at_p(S, al_wrap((I + 2)), N, 128, 191))) of
                        true -> 3;
                        false -> 0
                    end;
                    false -> case (C =:= 240) of
                        true -> case (al_truthy(xac_cont_at_p(S, al_wrap((I + 1)), N, 144, 191)) andalso
                            al_truthy(xac_cont_at_p(S, al_wrap((I + 2)), N, 128, 191)) andalso
                            al_truthy(xac_cont_at_p(S, al_wrap((I + 3)), N, 128, 191))) of
                            true -> 4;
                            false -> 0
                        end;
                        false -> case (C =:= 244) of
                            true -> case (al_truthy(xac_cont_at_p(S, al_wrap((I + 1)), N, 128, 143)) andalso
                                al_truthy(xac_cont_at_p(S, al_wrap((I + 2)), N, 128, 191)) andalso
                                al_truthy(xac_cont_at_p(S, al_wrap((I + 3)), N, 128, 191))) of
                                true -> 4;
                                false -> 0
                            end;
                            false -> case ((C >= 241) andalso (C =< 243)) of
                                true -> case (al_truthy(xac_cont_at_p(S, al_wrap((I + 1)), N, 128, 191)) andalso
                                    al_truthy(xac_cont_at_p(S, al_wrap((I + 2)), N, 128, 191)) andalso
                                    al_truthy(xac_cont_at_p(S, al_wrap((I + 3)), N, 128, 191))) of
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
    end.

%% Valid UTF-8 passes through unchanged; every byte of an invalid sequence
%% becomes \u00XX; quote, backslash and controls are escaped.
% -spec xac_json_esc_loop(string(), integer(), integer(), integer(), xac_strlist()) -> string().
xac_json_esc_loop(S, I, N, Seg, Acc) ->
    case (I >= N) of
        true ->
            Acc2 = case (I > Seg) of
                true -> al_cons(al_sub(S, Seg, I), Acc);
                false -> Acc
            end,
            bytes_concat(lists:reverse(Acc2));
        false ->
            Cc = al_at(S, I),
            case (Cc < 128) of
                true ->
                    case ((Cc =:= 34) orelse (Cc =:= 92) orelse (Cc < 32)) of
                        true ->
                            Acc2_1 = case (I > Seg) of
                                true -> al_cons(al_sub(S, Seg, I), Acc);
                                false -> Acc
                            end,
                            xac_json_esc_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(xac_json_esc_char(Cc), Acc2_1));
                        false -> xac_json_esc_loop(S, al_wrap((I + 1)), N, Seg, Acc)
                    end;
                false ->
                    Ul = xac_utf8_len(S, I, N),
                    case (Ul > 0) of
                        true -> xac_json_esc_loop(S, al_wrap((I + Ul)), N, Seg, Acc);
                        false ->
                            Acc2_2 = case (I > Seg) of
                                true -> al_cons(al_sub(S, Seg, I), Acc);
                                false -> Acc
                            end,
                            xac_json_esc_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(xac_json_esc_char(Cc), Acc2_2))
                    end
            end
    end.

%% Escape an arbitrary byte string for safe inclusion inside a JSON string literal.
% -spec xac_json_esc(any()) -> string().
xac_json_esc(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> "";
        false ->
            N = al_len(S),
            case (N =:= 0) of
                true -> "";
                false -> xac_json_esc_loop(S, 0, N, 0, nil)
            end
    end.

%% Wrap a JSON-escaped string in double quotes.
% -spec xac_json_str(any()) -> string().
xac_json_str(S) ->
    ("\"" ++ xac_json_esc(S) ++ "\"").

%% Identify unsafe ASCII control bytes (NUL..US except tab/LF/CR, plus DEL) rejected in IPC/CLI inputs.
% -spec xac_bad_ctrl_byte_p(integer()) -> boolean().
xac_bad_ctrl_byte_p(Cc) ->
    ((Cc =:= 127) orelse
        ((Cc < 32) andalso (not ((Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13))))).

%% Tail-recursively scan a string for disallowed ASCII control bytes.
% -spec xac_has_bad_ctrl_loop(string(), integer(), integer()) -> boolean().
xac_has_bad_ctrl_loop(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xac_bad_ctrl_byte_p(al_at(S, I))) of
            true -> true;
            false -> xac_has_bad_ctrl_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return true if a string contains any unsafe control byte that could corrupt IPC or generated code.
% -spec xac_has_bad_ctrl_p(any()) -> boolean().
xac_has_bad_ctrl_p(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false -> xac_has_bad_ctrl_loop(S, 0, al_len(S))
    end.

%% Identify any ASCII control byte (NUL..US including tab/LF/CR, plus DEL) forbidden in filesystem paths.
% -spec xac_bad_path_ctrl_byte_p(integer()) -> boolean().
xac_bad_path_ctrl_byte_p(Cc) ->
    ((Cc < 32) orelse (Cc =:= 127)).

%% Tail-recursively scan a path string for disallowed ASCII control bytes (including tab/LF/CR).
% -spec xac_has_bad_path_ctrl_loop(string(), integer(), integer()) -> boolean().
xac_has_bad_path_ctrl_loop(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xac_bad_path_ctrl_byte_p(al_at(S, I))) of
            true -> true;
            false -> xac_has_bad_path_ctrl_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return true if a filesystem path contains any ASCII control byte (NUL..US or DEL).
% -spec xac_has_bad_path_ctrl_p(any()) -> boolean().
xac_has_bad_path_ctrl_p(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false -> xac_has_bad_path_ctrl_loop(S, 0, al_len(S))
    end.

%% Map a special byte to its Alien string literal escape sequence, dropping raw control bytes.
% -spec xac_lisp_esc_char(integer()) -> string().
xac_lisp_esc_char(Cc) ->
    case (Cc =:= 92) of
        true -> "\\\\";
        false -> case (Cc =:= 34) of
            true -> "\\\"";
            false -> case (Cc =:= 10) of
                true -> "\\n";
                false -> case (Cc =:= 13) of
                    true -> "\\r";
                    false -> case (Cc =:= 9) of
                        true -> "\\t";
                        false -> ""
                    end
                end
            end
        end
    end.

%% Tail-recursively accumulate escaped chunks for an Alien string literal.
% -spec xac_lisp_esc_loop(string(), integer(), integer(), integer(), xac_strlist()) -> string().
xac_lisp_esc_loop(S, I, N, Seg, Acc) ->
    case (I >= N) of
        true ->
            Acc2 = case (I > Seg) of
                true -> al_cons(al_sub(S, Seg, I), Acc);
                false -> Acc
            end,
            bytes_concat(lists:reverse(Acc2));
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 34) orelse (Cc =:= 92) orelse (Cc < 32) orelse (Cc =:= 127)) of
                true ->
                    Acc2_1 = case (I > Seg) of
                        true -> al_cons(al_sub(S, Seg, I), Acc);
                        false -> Acc
                    end,
                    Rep = xac_lisp_esc_char(Cc),
                    Acc3 = case (al_len(Rep) > 0) of
                        true -> al_cons(Rep, Acc2_1);
                        false -> Acc2_1
                    end,
                    xac_lisp_esc_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), Acc3);
                false -> xac_lisp_esc_loop(S, al_wrap((I + 1)), N, Seg, Acc)
            end
    end.

%% Escape quotes, backslashes, and control bytes for embedding a string inside generated Alien source.
% -spec xac_lisp_esc(any()) -> string().
xac_lisp_esc(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> "";
        false ->
            N = al_len(S),
            case (N =:= 0) of
                true -> "";
                false -> xac_lisp_esc_loop(S, 0, N, 0, nil)
            end
    end.

%% Format a string as a double-quoted Alien string literal.
% -spec xac_lisp_str(any()) -> string().
xac_lisp_str(S) ->
    ("\"" ++ xac_lisp_esc(S) ++ "\"").

%% Tail-recursively escape embedded single quotes for POSIX single-quoted shell strings.
% -spec xac_sh_quote_loop(string(), integer(), integer(), integer(), xac_strlist()) -> string().
xac_sh_quote_loop(S, I, N, Seg, Acc) ->
    case (I >= N) of
        true -> Acc2 = case (I > Seg) of
            true -> al_cons(al_sub(S, Seg, I), Acc);
            false -> Acc
        end,
        bytes_concat(lists:reverse(Acc2));
        false -> case (al_at(S, I) =:= 39) of
            true -> Acc2_1 = case (I > Seg) of
                true -> al_cons(al_sub(S, Seg, I), Acc);
                false -> Acc
            end,
            xac_sh_quote_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons("'\\''", Acc2_1));
            false -> xac_sh_quote_loop(S, al_wrap((I + 1)), N, Seg, Acc)
        end
    end.

%% Safely wrap a string in POSIX single quotes for shell commands and git textconv config.
% -spec xac_sh_quote(any()) -> string().
xac_sh_quote(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> "''";
        false -> ("'" ++ xac_sh_quote_loop(S, 0, al_len(S), 0, nil) ++ "'")
    end.

%% Test list membership by structural equality.
% -spec xac_list_contains_p(list(A), A) -> boolean().
xac_list_contains_p(Xs, Target) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= Target) of
            true -> true;
            false -> xac_list_contains_p(al_cdr(Xs), Target)
        end
    end.

%% Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
% -spec xac_ws_byte_p(integer()) -> boolean().
xac_ws_byte_p(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Advance past leading ASCII whitespace to find the first non-blank index.
% -spec xac_trim_left(string(), integer(), integer()) -> integer().
xac_trim_left(S, I, N) ->
    case (I >= N) of
        true -> I;
        false -> case al_truthy(xac_ws_byte_p(al_at(S, I))) of
            true -> xac_trim_left(S, al_wrap((I + 1)), N);
            false -> I
        end
    end.

%% Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
% -spec xac_trim_right(string(), integer(), integer()) -> integer().
xac_trim_right(S, Lo, Hi) ->
    case (Hi =< Lo) of
        true -> Lo;
        false -> case al_truthy(xac_ws_byte_p(al_at(S, al_wrap((Hi - 1))))) of
            true -> xac_trim_right(S, Lo, al_wrap((Hi - 1)));
            false -> Hi
        end
    end.

%% Strip leading and trailing ASCII whitespace, returning empty string for nil.
% -spec xac_trim(any()) -> string().
xac_trim(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> "";
        false ->
            N = al_len(S),
            Lo = xac_trim_left(S, 0, N),
            Hi = xac_trim_right(S, Lo, N),
            al_sub(S, Lo, Hi)
    end.

%% Check whether a string begins with the given prefix.
% -spec xac_starts_with_p(any(), any()) -> boolean().
xac_starts_with_p(S, Pfx) ->
    case ((S =:= nil orelse S =:= []) orelse (Pfx =:= nil orelse Pfx =:= [])) of
        true -> nil;
        false ->
            Sn = al_len(S),
            Pn = al_len(Pfx),
            ((Sn >= Pn) andalso (al_sub(S, 0, Pn) =:= Pfx))
    end.

%% Compare needle bytes against haystack starting at pos.
% -spec xac_match_at_loop(string(), integer(), string(), integer(), integer()) -> boolean().
xac_match_at_loop(Hay, Pos, Needle, J, Nlen) ->
    case (J >= Nlen) of
        true -> true;
        false -> case (al_at(Hay, al_wrap((Pos + J))) =:= al_at(Needle, J)) of
            true -> xac_match_at_loop(Hay, Pos, Needle, al_wrap((J + 1)), Nlen);
            false -> nil
        end
    end.

%% Linearly scan haystack positions for the first occurrence of needle.
% -spec xac_str_find_loop(string(), integer(), integer(), string(), integer()) -> integer().
xac_str_find_loop(Hay, Pos, Maxpos, Needle, Nlen) ->
    case (Pos > Maxpos) of
        true -> -1;
        false -> case al_truthy(xac_match_at_loop(Hay, Pos, Needle, 0, Nlen)) of
            true -> Pos;
            false -> xac_str_find_loop(Hay, al_wrap((Pos + 1)), Maxpos, Needle, Nlen)
        end
    end.

%% Find the first index of needle in hay at or after start, returning -1 if absent.
% -spec xac_str_find_from(any(), any(), integer()) -> integer().
xac_str_find_from(Hay, Needle, Start) ->
    case ((Hay =:= nil orelse Hay =:= []) orelse (Needle =:= nil orelse Needle =:= [])) of
        true -> -1;
        false ->
            Hlen = al_len(Hay),
            Nlen = al_len(Needle),
            case (Nlen =:= 0) of
                true -> Start;
                false -> case ((Start < 0) orelse (al_wrap((Start + Nlen)) > Hlen)) of
                    true -> -1;
                    false -> xac_str_find_loop(Hay, Start, al_wrap((Hlen - Nlen)), Needle, Nlen)
                end
            end
    end.

%% Return true if needle occurs anywhere in hay.
% -spec xac_str_contains_p(any(), any()) -> boolean().
xac_str_contains_p(Hay, Needle) ->
    (xac_str_find_from(Hay, Needle, 0) >= 0).

%% Scan forward to the next LF or CR line break, or end of string.
% -spec xac_find_nl(string(), integer(), integer()) -> integer().
xac_find_nl(S, I, N) ->
    case (I >= N) of
        true -> N;
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 10) orelse (Cc =:= 13)) of
                true -> I;
                false -> xac_find_nl(S, al_wrap((I + 1)), N)
            end
    end.

%% Advance past leading whitespace and blank lines before extracting an error summary.
% -spec xac_skip_ws_nl(string(), integer(), integer()) -> integer().
xac_skip_ws_nl(S, I, N) ->
    case (I >= N) of
        true -> I;
        false -> case al_truthy(xac_ws_byte_p(al_at(S, I))) of
            true -> xac_skip_ws_nl(S, al_wrap((I + 1)), N);
            false -> I
        end
    end.

%% Extract the headline diagnostic line before any Backtrace section, stripping a leading LispError prefix.
% -spec xac_first_err_line(any()) -> string().
xac_first_err_line(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> "";
        false ->
            N = al_len(S),
            St = xac_skip_ws_nl(S, 0, N),
            S1 = al_sub(S, St, N),
            Bt = xac_str_find_from(S1, "\nBacktrace:", 0),
            S2 = case (Bt >= 0) of
                true -> al_sub(S1, 0, Bt);
                false -> S1
            end,
            Nl = xac_find_nl(S2, 0, al_len(S2)),
            Line = al_sub(S2, 0, Nl),
            Ln = al_len(Line),
            case ((Ln >= 11) andalso (al_sub(Line, 0, 11) =:= "LispError: ")) of
                true -> al_sub(Line, 11, Ln);
                false -> Line
            end
    end.

%% Map a compiler or runtime error message to a structured JSON diagnostic error kind.
% -spec xac_classify_err(string()) -> string().
xac_classify_err(Msg) ->
    case al_truthy(xac_str_contains_p(Msg, "Security error")) of
        true -> "security_error";
        false -> case al_truthy(xac_str_contains_p(Msg, "Module error")) of
            true -> "module_error";
            false -> case (al_truthy(xac_str_contains_p(Msg, "Type error")) orelse
                al_truthy(xac_str_contains_p(Msg, "Strict type error")) orelse
                al_truthy(xac_str_contains_p(Msg, "type error"))) of
                true -> "type_error";
                false -> case al_truthy(xac_str_contains_p(Msg, "Capability error")) of
                    true -> "capability_error";
                    false -> case (al_truthy(xac_str_contains_p(Msg, "Pure error")) orelse
                        al_truthy(xac_str_contains_p(Msg, "Pure mode forbids"))) of
                        true -> "pure_error";
                        false -> case al_truthy(xac_str_contains_p(Msg, "Contract violation")) of
                            true -> "contract_violation";
                            false -> case (al_truthy(xac_str_contains_p(Msg, "Non-exhaustive match")) orelse
                                al_truthy(xac_str_contains_p(Msg, "Match error"))) of
                                true -> "match_error";
                                false -> case (al_truthy(xac_str_contains_p(Msg, "parse error")) orelse
                                    al_truthy(xac_str_contains_p(Msg, "Parse error"))) of
                                    true -> "parse_error";
                                    false -> case (al_truthy(xac_str_contains_p(Msg, "Unbound variable")) orelse
                                        al_truthy(xac_str_contains_p(Msg, "Unbound function")) orelse
                                        al_truthy(xac_str_contains_p(Msg, "Undefined function"))) of
                                        true -> "name_error";
                                        false -> "runtime_error"
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Scan forward to the delimiter ending a function name inside an error diagnostic.
% -spec xac_fn_end_loop(string(), integer(), integer()) -> integer().
xac_fn_end_loop(S, I, N) ->
    case (I >= N) of
        true -> I;
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 58) orelse
                (Cc =:= 32) orelse
                (Cc =:= 9) orelse
                (Cc =:= 10) orelse
                (Cc =:= 13) orelse
                (Cc =:= 41) orelse
                (Cc =:= 44)) of
                true -> I;
                false -> xac_fn_end_loop(S, al_wrap((I + 1)), N)
            end
    end.

%% Parse the failing function name following 'in ' in a compiler or runtime error headline.
% -spec xac_extract_err_fn(any()) -> string().
xac_extract_err_fn(Msg) ->
    case (Msg =:= nil orelse Msg =:= []) of
        true -> "";
        false ->
            P0 = xac_str_find_from(Msg, " in ", 0),
            Start = case (P0 >= 0) of
                true -> al_wrap((P0 + 4));
                false -> case al_truthy(xac_starts_with_p(Msg, "in ")) of
                    true -> 3;
                    false -> -1
                end
            end,
            case (Start < 0) of
                true -> "";
                false ->
                    End = xac_fn_end_loop(Msg, Start, al_len(Msg)),
                    case (End > Start) of
                        true -> al_sub(Msg, Start, End);
                        false -> ""
                    end
            end
    end.

%% Print a single-line JSON error envelope with stage, kind, function name, exit code, and elapsed ms.
% !caps: !io
% -spec xac_emit_json_err_fn(string(), string(), string(), integer(), integer()) -> integer().
xac_emit_json_err_fn(Stage, Msg, DefaultFn, Rc, T0) ->
    Core = xac_first_err_line(Msg),
    Kind = case (Stage =:= "cli") of
        true -> "cli_error";
        false -> xac_classify_err(Core)
    end,
    Efn = xac_extract_err_fn(Core),
    Fn = case (al_len(Efn) > 0) of
        true -> Efn;
        false -> DefaultFn
    end,
    Ms = xac_format_ms((sys_time_ns() - T0)),
    print(
        bytes_concat(
            [
                "{\"ok\":false,\"stage\":",
                xac_json_str(Stage),
                ",\"kind\":",
                xac_json_str(Kind),
                ",\"fn\":",
                xac_json_str(Fn),
                ",\"error\":",
                xac_json_str(Core),
                ",\"rc\":",
                al_str(Rc),
                ",\"ms\":",
                Ms,
                "}"
            ]
        )
    ),
    Rc.

%% Emit a JSON error envelope without a default function name.
% !caps: !io
% -spec xac_emit_json_err(string(), string(), integer(), integer()) -> integer().
xac_emit_json_err(Stage, Msg, Rc, T0) ->
    xac_emit_json_err_fn(Stage, Msg, "", Rc, T0).

%% Report a CLI error as structured JSON when --json is set, or as a stderr message otherwise.
% !caps: (!io !fs)
% -spec xac_err_opts(xac_opts(), string(), string(), integer(), integer()) -> integer().
xac_err_opts(Opts, Stage, Msg, Rc, T0) ->
    case al_truthy(maps:get("json", Opts, nil)) of
        true -> xac_emit_json_err(Stage, Msg, Rc, T0);
        false ->
            xac_write_stderr(("xa_cli: error: " ++ Msg ++ "\n")),
            Rc
    end.

%% Choose the best available failure message, preferring non-empty stderr, then stdout, then a fallback.
% -spec xac_pick_err_msg(string(), string(), string()) -> string().
xac_pick_err_msg(Out, Err, Fallback) ->
    Te = xac_trim(Err),
    case (al_len(Te) > 0) of
        true -> Err;
        false ->
            To = xac_trim(Out),
            case (al_len(To) > 0) of
                true -> Out;
                false -> Fallback
            end
    end.

%% Scan newline-separated output for the first line matching a Lean diagnostic needle (`: error:`, `: warning:`, `sorryAx`).
% -spec xac_find_line_with(string(), integer(), integer(), string()) -> any().
xac_find_line_with(S, Pos, N, Needle) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Nl = xac_find_nl(S, Pos, N),
            Line = xac_trim(al_sub(S, Pos, Nl)),
            Nxt = case (Nl < N) of
                true -> al_wrap((Nl + 1));
                false -> N
            end,
            case ((al_len(Line) > 0) andalso al_truthy(xac_str_contains_p(Line, Needle))) of
                true -> Line;
                false -> xac_find_line_with(S, Nxt, N, Needle)
            end
    end.

%% Pick the actual Lean 4 error/warning diagnostic line ahead of informational `#print axioms` stdout lines.
% -spec xac_pick_lean_err_msg(string(), string(), string()) -> string().
xac_pick_lean_err_msg(Out, Err, Fallback) ->
    Full = (Err ++ "\n" ++ Out),
    case xac_find_line_with(Full, 0, al_len(Full), ": error:") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xac_find_line_with(Full, 0, al_len(Full), "error:") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xac_find_line_with(Full, 0, al_len(Full), "sorryAx") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xac_find_line_with(Full, 0, al_len(Full), ": warning:") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xac_pick_err_msg(Out, Err, Fallback)
                            end
                    end
            end
    end.

%% Format a nanosecond duration as milliseconds rounded to one decimal place.
% -spec xac_format_ms(integer()) -> string().
xac_format_ms(DtNs) ->
    SafeDt = case (DtNs < 0) of
        true -> 0;
        false -> DtNs
    end,
    Tenths = al_div((SafeDt + 50000), 100000),
    Whole = al_div(Tenths, 10),
    Frac = al_mod(Tenths, 10),
    (al_str(Whole) ++ "." ++ al_str(Frac)).

%% Tail-recursively parse unsigned base-10 ASCII digits, returning nil on non-digits.
% -spec xac_parse_uint_loop(string(), integer(), integer(), any()) -> any().
xac_parse_uint_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xac_parse_uint_loop(S, al_wrap((I + 1)), N, ((Acc * 10) + al_wrap((C - 48))));
                false -> nil
            end
    end.

%% Parse a non-empty unsigned decimal integer string for numeric CLI flags and PIDs.
% -spec xac_parse_uint(any()) -> any().
xac_parse_uint(S) ->
    case ((S =:= nil orelse S =:= []) orelse (not is_list(S))) of
        true -> nil;
        false ->
            N = al_len(S),
            case (N =:= 0) of
                true -> nil;
                false -> xac_parse_uint_loop(S, 0, N, 0)
            end
    end.

%% Scan backward to find the last '/' separator in a path, or -1 if none.
% -spec xac_last_slash(string(), integer()) -> integer().
xac_last_slash(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 47) of
            true -> I;
            false -> xac_last_slash(S, al_wrap((I - 1)))
        end
    end.

%% Return the parent directory portion of a POSIX path.
% -spec xac_dirname(string()) -> string().
xac_dirname(Path) ->
    N = al_len(Path),
    Idx = xac_last_slash(Path, al_wrap((N - 1))),
    case (Idx < 0) of
        true -> ".";
        false -> case (Idx =:= 0) of
            true -> "/";
            false -> al_sub(Path, 0, Idx)
        end
    end.

%% Join a directory and filename with a single slash separator.
% -spec xac_path_join(string(), string()) -> string().
xac_path_join(Dir, Name) ->
    N = al_len(Dir),
    case (N =:= 0) of
        true -> Name;
        false -> case (al_at(Dir, -1) =:= 47) of
            true -> (Dir ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Test whether a CLI token starts with '-', indicating an option flag.
% -spec xac_starts_with_dash(string()) -> boolean().
xac_starts_with_dash(S) ->
    ((al_len(S) > 0) andalso (al_at(S, 0) =:= 45)).

%% Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so CLI file checks emit diagnostics.
% !caps: (!fs-ro !try)
% -spec xac_try_stat(string()) -> any().
xac_try_stat(Path) ->
    R = al_try(fun() -> sys_stat(Path) end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Probe sys-lstat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so symlink/path checks fail closed.
% !caps: (!fs-ro !try)
% -spec xac_try_lstat(string()) -> any().
xac_try_lstat(Path) ->
    R = al_try(fun() -> sys_lstat(Path) end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Check via sys-stat that a path exists and is a regular file (S_IFREG).
% !caps: (!fs-ro !try)
% -spec xac_regular_file_p(string()) -> boolean().
xac_regular_file_p(Path) ->
    St = xac_try_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_truthy(al_nth(3, St))) andalso
        ((al_nth(2, St) band 61440) =:= 32768)).

%% Check via sys-stat that a non-directory path has at least one execute permission bit.
% !caps: (!fs-ro !try)
% -spec xac_executable_p(string()) -> boolean().
xac_executable_p(Path) ->
    St = xac_try_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_truthy(al_nth(3, St))) andalso
        (not ((al_nth(2, St) band 73) =:= 0))).

%% Return a file's byte length from sys-stat, or 0 if stat fails.
% !caps: (!fs-ro !try)
% -spec xac_file_size(string()) -> integer().
xac_file_size(Path) ->
    al_list_head_or(xac_try_stat(Path), 0).

%% Check whether a path is non-empty and starts with '/'.
% -spec xac_abs_path_p(any()) -> boolean().
xac_abs_path_p(P) ->
    ((not (P =:= nil orelse P =:= [])) andalso (al_len(P) > 0) andalso (al_at(P, 0) =:= 47)).

%% Check via a precomputed sys-stat tuple whether a path is a regular file (S_IFREG).
% local
% -spec xac_stat_regular_p(any()) -> boolean().
xac_stat_regular_p(St) ->
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_truthy(al_nth(3, St))) andalso
        ((al_nth(2, St) band 61440) =:= 32768)).

%% Check via a precomputed sys-stat tuple whether a path is an executable regular file (S_IFREG + x-bit).
% local
% -spec xac_stat_regular_exec_p(any()) -> boolean().
xac_stat_regular_exec_p(St) ->
    case (not (St =:= nil orelse St =:= [])) of
        true ->
            case (not al_truthy(al_nth(3, St))) of
                true ->
                    begin
                        Mode = al_nth(2, St),
                        (((Mode band 61440) =:= 32768) andalso (not ((Mode band 73) =:= 0)))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check via a single sys-stat that a path exists, is a regular file (S_IFREG), and has an execute bit.
% !caps: (!fs-ro !try)
% -spec xac_regular_exec_p(string()) -> boolean().
xac_regular_exec_p(Path) ->
    xac_stat_regular_exec_p(xac_try_stat(Path)).

%% Return (path . stat-tuple) for the first absolute, regular, executable path from a candidate list, or nil.
% local
% !caps: (!fs-ro !try)
% -spec xac_probe_exec_st(xac_strlist()) -> any().
xac_probe_exec_st(Paths) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> nil;
        false ->
            P = al_car(Paths),
            case al_truthy(xac_abs_path_p(P)) of
                true ->
                    St = xac_try_stat(P),
                    case al_truthy(xac_stat_regular_exec_p(St)) of
                        true -> al_cons(P, St);
                        false -> xac_probe_exec_st(al_cdr(Paths))
                    end;
                false -> xac_probe_exec_st(al_cdr(Paths))
            end
    end.

%% Return the first absolute, regular, executable path from a candidate list.
% !caps: (!fs-ro !try)
% -spec xac_probe_exec(xac_strlist()) -> any().
xac_probe_exec(Paths) ->
    Hit = xac_probe_exec_st(Paths),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> al_car(Hit)
    end.

%% Security: only absolute $PATH entries without "."/".." segments are searched (never `command -v`, which in bash's
%% POSIX mode turns an empty or "." entry into "$PWD/./tool"), so a CWD-relative or repo-planted tool is never run.
% !caps: (!fs-ro !exec !try)
% -spec xac_which(string()) -> any().
xac_which(Name) ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "set -f; unset -f printf test 2>/dev/null; case \"$1\" in ''|*/*) exit 1;; esac; IFS=:; for _d in $PATH; do case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ]; then printf %s \"$_p\"; exit 0; fi; done; exit 1",
            "_",
            Name
        ],
        ""
    ),
    Rc = al_nth(0, Ex),
    Out = xac_trim(al_nth(1, Ex)),
    case ((Rc =:= 0) andalso al_truthy(xac_abs_path_p(Out)) andalso al_truthy(xac_executable_p(Out))) of
        true -> Out;
        false -> nil
    end.

%% POSIX shell trust predicates for tool discovery (the lib/exp/sh.aln policy): same-named shell functions are unset
%% and external tools run with PATH pinned; upg_ok/chk/anc_ok vet ownership and writability of every ancestor up to /,
%% chk_hit vets a hit and its readlink -f target, and path_hit prints the first vetted absolute-$PATH match.
% -spec xac_sh_trust_fns() -> string().
xac_sh_trust_fns() ->
    "set -f; unset -f ls id getent readlink printf test 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_ww() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; esac; return 0; }; under_home() { case \"$HOME\" in /*) ;; *) return 1;; esac; h=\"$HOME\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || true); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || true); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_ww \"$hd\" && no_ww \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_ww \"$rhd\" && no_ww \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _ifs=\"$IFS\"; IFS=:; set -f; for _d in $PATH; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )".

%% Strip trailing '/' characters from a non-root path so lstat inspects the link itself.
% -spec xac_strip_trailing_slashes_loop(string(), integer()) -> string().
xac_strip_trailing_slashes_loop(P, Hi) ->
    case ((Hi > 1) andalso (al_at(P, al_wrap((Hi - 1))) =:= 47)) of
        true -> xac_strip_trailing_slashes_loop(P, al_wrap((Hi - 1)));
        false -> al_sub(P, 0, Hi)
    end.

%% Return path with any redundant trailing slashes removed while preserving root "/".
% -spec xac_strip_trailing_slashes(string()) -> string().
xac_strip_trailing_slashes(P) ->
    N = al_len(P),
    case (N =< 1) of
        true -> P;
        false -> xac_strip_trailing_slashes_loop(P, N)
    end.

%% Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK = 0120000).
% !caps: (!fs-ro !try)
% -spec xac_lstat_symlink_p(string()) -> boolean().
xac_lstat_symlink_p(P) ->
    St = xac_try_lstat(P),
    ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 40960)).

%% Check via sys-lstat whether a path entry itself is a non-symlink regular file (S_IFREG = 0100000).
% !caps: (!fs-ro !try)
% -spec xac_lstat_regular_p(string()) -> boolean().
xac_lstat_regular_p(P) ->
    St = xac_try_lstat(P),
    ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 32768)).

%% Tail-recursively split a path string on '/' into non-empty path segments.
% -spec xac_split_path_segs_loop(string(), integer(), integer(), integer(), xac_strlist()) -> xac_strlist().
xac_split_path_segs_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse(case (I > Start) of
    true -> al_cons(al_sub(S, Start, I), Acc);
    false -> Acc
end);
        false -> case (al_at(S, I) =:= 47) of
            true -> Acc2 = case (I > Start) of
                true -> al_cons(al_sub(S, Start, I), Acc);
                false -> Acc
            end,
            xac_split_path_segs_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), Acc2);
            false -> xac_split_path_segs_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Split a POSIX path into its non-empty '/' delimited segments.
% -spec xac_split_path_segs(string()) -> xac_strlist().
xac_split_path_segs(S) ->
    xac_split_path_segs_loop(S, 0, al_len(S), 0, nil).

%% Pop the last component of a canonical absolute path, clamping at root "/".
% -spec xac_path_parent(string()) -> string().
xac_path_parent(Cur) ->
    N = al_len(Cur),
    case (N =< 1) of
        true -> "/";
        false ->
            Idx = xac_last_slash(Cur, al_wrap((N - 1))),
            case (Idx =< 0) of
                true -> "/";
                false -> al_sub(Cur, 0, Idx)
            end
    end.

%% Walk canonical path segments via sys-lstat and sys-readlink (capped at 40 hops), matching readlink -f or -m.
% !caps: (!fs-ro !try)
% -spec xac_realpath_loop(string(), xac_strlist(), integer(), boolean(), boolean()) -> any().
xac_realpath_loop(Cur, Segs, Hops, AllowMissing, Trail) ->
    case (Hops > 40) of
        true -> nil;
        false -> case (Segs =:= nil orelse Segs =:= []) of
            true -> case ((not al_truthy(AllowMissing)) andalso al_truthy(Trail) andalso (not (Cur =:= "/"))) of
                true ->
                    St = xac_try_lstat(Cur),
                    case ((not (St =:= nil orelse St =:= [])) andalso al_null(al_nth(3, St))) of
                        true -> nil;
                        false -> Cur
                    end;
                false -> Cur
            end;
            false -> Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xac_realpath_loop(Cur, Rem, Hops, AllowMissing, Trail);
                false -> case (Seg =:= "..") of
                    true -> xac_realpath_loop(xac_path_parent(Cur), Rem, Hops, AllowMissing, Trail);
                    false -> NextP = case (Cur =:= "/") of
                        true -> ("/" ++ Seg);
                        false -> (Cur ++ "/" ++ Seg)
                    end,
                    St_1 = xac_try_lstat(NextP),
                    case ((not (St_1 =:= nil orelse St_1 =:= [])) andalso ((al_nth(2, St_1) band 61440) =:= 40960)) of
                        true -> Target = sys_readlink(NextP),
                        case ((Target =:= nil orelse Target =:= []) orelse
                            (al_len(Target) =:= 0) orelse
                            al_truthy(xac_has_bad_ctrl_p(Target))) of
                            true -> nil;
                            false ->
                                Ttrail = ((al_len(Target) > 1) andalso (al_at(Target, -1) =:= 47)),
                                Tsegs = xac_split_path_segs(Target),
                                Ntrail = case (Rem =:= nil orelse Rem =:= []) of
                                    true -> case Trail of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Ttrail end;
                                    false -> Trail
                                end,
                                Base = case al_truthy(xac_abs_path_p(Target)) of
                                    true -> "/";
                                    false -> Cur
                                end,
                                xac_realpath_loop(Base, (Tsegs ++ Rem), al_wrap((Hops + 1)), AllowMissing, Ntrail)
                        end;
                        false -> case al_truthy(AllowMissing) of
                            true -> xac_realpath_loop(NextP, Rem, Hops, true, Trail);
                            false -> case (Rem =:= nil orelse Rem =:= []) of
                                true -> xac_realpath_loop(NextP, nil, Hops, nil, Trail);
                                false -> case ((not (St_1 =:= nil orelse St_1 =:= [])) andalso (not al_null(al_nth(3, St_1)))) of
                                    true -> xac_realpath_loop(NextP, Rem, Hops, nil, Trail);
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Canonicalize path using native syscalls without forking; allow-missing selects readlink -m vs -f rules.
% !caps: (!fs-ro !try)
% -spec xac_realpath_core(any(), boolean()) -> any().
xac_realpath_core(Path, AllowMissing) ->
    case ((Path =:= nil orelse Path =:= []) orelse
        (al_len(Path) =:= 0) orelse
        al_truthy(xac_has_bad_ctrl_p(Path))) of
        true -> nil;
        false ->
            Trail = ((al_len(Path) > 1) andalso (al_at(Path, -1) =:= 47)),
            AbsP = case al_truthy(xac_abs_path_p(Path)) of
                true -> Path;
                false ->
                    Cwd = xac_current_dir(),
                    case (Cwd =:= nil orelse Cwd =:= []) of
                        true -> nil;
                        false -> xac_path_join(Cwd, Path)
                    end
            end,
            case (AbsP =:= nil orelse AbsP =:= []) of
                true -> nil;
                false -> xac_realpath_loop("/", xac_split_path_segs(AbsP), 0, AllowMissing, Trail)
            end
    end.

%% Canonical absolute path of PATH (symlinks resolved, matching readlink -f) or nil.
% !caps: (!fs-ro !try)
% -spec xac_realpath(any()) -> any().
xac_realpath(Path) ->
    xac_realpath_core(Path, nil).

%% Canonical absolute path of PATH allowing missing components (matching readlink -m) or nil.
% !caps: (!fs-ro !try)
% -spec xac_realpath_missing(any()) -> any().
xac_realpath_missing(Path) ->
    xac_realpath_core(Path, true).

%% Directory of the running binary, read from /proc/self/exe without forking (Linux, never argv[0]/CWD); without
%% /proc (macOS) an absolute argv[0], or a relative one containing '/' (`build/alien`) canonicalized against the CWD.
% !caps: (!fs-ro !try)
% -spec xac_real_self_dir(string()) -> string().
xac_real_self_dir(Argv0) ->
    Out = sys_readlink("/proc/self/exe"),
    case ((not (Out =:= nil orelse Out =:= [])) andalso
        (al_len(Out) > 1) andalso
        al_truthy(xac_abs_path_p(Out))) of
        true -> xac_dirname(Out);
        false -> case al_truthy(xac_abs_path_p(Argv0)) of
            true -> xac_dirname(Argv0);
            false -> case ((al_len(Argv0) > 0) andalso (string_find(Argv0, "/", 0) >= 0)) of
                true -> Rp = xac_realpath(Argv0),
                case (is_list(Rp) andalso al_truthy(xac_abs_path_p(Rp))) of
                    true -> xac_dirname(Rp);
                    false -> ""
                end;
                false -> ""
            end
        end
    end.

%% Zero-fork macOS host probe for the BSD userland and Apple OS symlink rules: no /proc and the SystemVersion.plist
%% every macOS install ships is a regular file, so every Linux code path stays unchanged.
% !caps: (!fs-ro !try)
% -spec xac_host_is_macos_p() -> boolean().
xac_host_is_macos_p() ->
    case al_null(xac_try_lstat("/proc/self")) of
        true ->
            xac_regular_file_p("/System/Library/CoreServices/SystemVersion.plist");
        false -> nil
    end.

%% Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
%% on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
% !caps: (!fs-ro !try)
% -spec xac_apple_os_symlink_target(string()) -> any().
xac_apple_os_symlink_target(P) ->
    case (((P =:= "/tmp") orelse (P =:= "/var")) andalso al_truthy(xac_host_is_macos_p())) of
        true ->
            R = al_try(fun() -> sys_readlink(P) end),
            Tg = case (al_at(R, 0) =:= ok) of
                true -> al_at(R, 1);
                false -> nil
            end,
            Phys = ("/private" ++ P),
            case (is_list(Tg) andalso
                ((Tg =:= ("private" ++ P)) orelse (Tg =:= Phys)) andalso
                (not al_truthy(xac_lstat_symlink_p("/private"))) andalso
                (not al_truthy(xac_lstat_symlink_p(Phys))) andalso
                al_truthy(xac_dir_p(Phys))) of
                true -> Phys;
                false -> nil
            end;
        false -> nil
    end.

%% POSIX shell prelude for macOS-reachable scripts (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
%% runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %Y %Z %s %f %A), `cm_d` applies a directory mode
%% clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
%% mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
% -spec xac_sh_portable_fns() -> string().
xac_sh_portable_fns() ->
    "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; ".

%% Join a candidate binary name onto dir only when dir is an absolute path.
% -spec xac_abs_join(string(), string()) -> string().
xac_abs_join(Dir, Name) ->
    case al_truthy(xac_abs_path_p(Dir)) of
        true -> xac_path_join(Dir, Name);
        false -> ""
    end.

%% Tail-recursively join candidate tool binary names onto an absolute directory path.
% -spec xac_join_all_loop(string(), xac_strlist(), xac_strlist()) -> xac_strlist().
xac_join_all_loop(Dir, Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false -> xac_join_all_loop(Dir, al_cdr(Names), al_cons(xac_abs_join(Dir, al_car(Names)), Acc))
    end.

%% NOTE: the "self-dir" parameter threaded through the CLI is really argv[0]; the
%% real directory of the running binary is computed lazily via /proc/$PPID/exe.
%% Map candidate tool binary names onto an absolute directory path for sibling probing.
% -spec xac_join_all(string(), xac_strlist()) -> xac_strlist().
xac_join_all(Dir, Names) ->
    xac_join_all_loop(Dir, Names, nil).

%% The real executable (kernel view, symlinks resolved) is always consulted first;
%% argv0 is only a fallback when /proc is unavailable.  Never trust a dir next to a symlink.
%% Returns (path . stat-tuple-or-nil), or nil if no tool is found.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_find_tool_st(string(), xac_strlist()) -> any().
xac_find_tool_st(Argv0, Names) ->
    D = xac_real_self_dir(Argv0),
    Hit = xac_probe_exec_st(xac_join_all(D, Names)),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> Hit;
        false ->
            W = xac_which_first(Names),
            case (W =:= nil orelse W =:= []) of
                true -> nil;
                false -> [W]
            end
    end.

%% Resolve a sibling tool next to the running binary or via trusted PATH lookup.
% !caps: (!fs-ro !exec !try)
% -spec xac_find_tool(string(), xac_strlist()) -> any().
xac_find_tool(Argv0, Names) ->
    Hit = xac_find_tool_st(Argv0, Names),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> al_car(Hit)
    end.

%% Resolve the first candidate tool name available via trusted absolute PATH lookup.
% !caps: (!fs-ro !exec !try)
% -spec xac_which_first(xac_strlist()) -> any().
xac_which_first(Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Hit = xac_which(al_car(Names)),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false -> xac_which_first(al_cdr(Names))
            end
    end.

%% Read $TMPDIR without forking via /proc/self/environ, defaulting to /tmp when unset or empty.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_tmp_base() -> string().
xac_tmp_base() ->
    Td = xac_getenv("TMPDIR"),
    case (is_list(Td) andalso (al_len(Td) > 0)) of
        true -> Td;
        false -> "/tmp"
    end.

%% Create a mode-0700 private temporary directory under $TMPDIR or /tmp using a single mktemp exec when possible.
% !caps: (!fs-ro !exec !try)
% -spec xac_mktemp_dir(string()) -> xac_result(string()).
xac_mktemp_dir(Pfx) ->
    Template = xac_path_join(xac_tmp_base(), (Pfx ++ ".XXXXXX")),
    Ex = sys_exec(["mktemp", "-d", "--", Template], ""),
    Rc = al_nth(0, Ex),
    Out = xac_trim(al_nth(1, Ex)),
    case ((Rc =:= 0) andalso (al_len(Out) > 0)) of
        true ->
            St = xac_try_lstat(Out),
            case ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 4095) =:= 448)) of
                true -> al_cons(true, Out);
                false ->
                    Ch0 = sys_exec(["chmod", "--", "00700", Out], ""),
                    Ch = case (al_nth(0, Ch0) =:= 0) of
                        true -> Ch0;
                        false -> sys_exec(["chmod", "--", "0700", Out], "")
                    end,
                    case (al_nth(0, Ch) =:= 0) of
                        true -> al_cons(true, Out);
                        false ->
                            xac_rm_temp_dir(Out),
                            al_cons(nil, "failed to create private temporary directory")
                    end
            end;
        false -> al_cons(nil, "failed to create private temporary directory")
    end.

%% Recursively delete a temporary directory created by the CLI.
% !caps: !exec
% -spec xac_rm_temp_dir(any()) -> any().
xac_rm_temp_dir(Dir) ->
    case ((not (Dir =:= nil orelse Dir =:= [])) andalso (al_len(Dir) > 0)) of
        true ->
            _ = sys_exec(["/bin/rm", "-rf", "--", Dir], ""),
            nil;
        false -> nil
    end.

%% Return true when every byte of s is an ASCII hex digit or '-'.
% local
% -spec xac_uuid_chars_p(string(), integer(), integer()) -> boolean().
xac_uuid_chars_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            C = al_at(S, I),
            case (((C >= 48) andalso (C =< 57)) orelse
                ((C >= 97) andalso (C =< 102)) orelse
                ((C >= 65) andalso (C =< 70)) orelse
                (C =:= 45)) of
                true -> xac_uuid_chars_p(S, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Read a 36-byte kernel CSPRNG UUID from /proc/sys/kernel/random/uuid without forking, or nil if unavailable.
% local
% !caps: (!fs-ro !try)
% -spec xac_read_proc_uuid() -> any().
xac_read_proc_uuid() ->
    R = al_try(fun() -> read_file("/proc/sys/kernel/random/uuid") end),
    case (not (al_at(R, 0) =:= ok)) of
        true -> nil;
        false ->
            S = xac_trim(al_at(R, 1)),
            N = al_len(S),
            case ((N >= 36) andalso (N =< 64) andalso al_truthy(xac_uuid_chars_p(S, 0, N))) of
                true -> S;
                false -> nil
            end
    end.

%% Read the effective UID from procfs, or return nil if it cannot be established without a fork.
% local
% !caps: (!fs-ro !try)
% -spec xac_proc_euid() -> any().
xac_proc_euid() ->
    R = al_try(fun() -> read_file("/proc/self/status") end),
    case (not (al_at(R, 0) =:= ok)) of
        true -> nil;
        false ->
            Txt = al_at(R, 1),
            N = al_len(Txt),
            Pos = string_find(Txt, "\nUid:\t", 0),
            case (Pos < 0) of
                true -> nil;
                false ->
                    P0 = al_wrap((Pos + 6)),
                    T1 = bytes_find_byte(Txt, P0, 9),
                    case ((T1 < 0) orelse (al_wrap((T1 + 1)) >= N)) of
                        true -> nil;
                        false ->
                            P1 = al_wrap((T1 + 1)),
                            T2 = bytes_find_byte(Txt, P1, 9),
                            Euid = case (T2 > P1) of
                                true -> al_sub(Txt, P1, T2);
                                false -> ""
                            end,
                            case ((al_len(Euid) > 0) andalso al_truthy(xac_all_digits_p(Euid))) of
                                true -> Euid;
                                false -> nil
                            end
                    end
            end
    end.

%% Restrict the pre-created staging-file path to callers proven not to be root.
% local
% !caps: (!fs-ro !try)
% -spec xac_proc_euid_nonzero_p() -> boolean().
xac_proc_euid_nonzero_p() ->
    Euid = xac_proc_euid(),
    case al_truthy(Euid) of true -> (not (Euid =:= "0")); false -> nil end.

%% Check whether Linux kernel fs.protected_symlinks is enabled ("1") via /proc without forking.
% local
% !caps: (!fs-ro !try)
% -spec xac_protected_symlinks_p() -> boolean().
xac_protected_symlinks_p() ->
    R = al_try(fun() -> read_file("/proc/sys/fs/protected_symlinks") end),
    ((al_at(R, 0) =:= ok) andalso (xac_trim(al_at(R, 1)) =:= "1")).

%% Verify dir is safe for a pre-created mode-0600 CSPRNG staging file without a staging subdirectory:
%% standard root-owned sticky temp dirs (/tmp, /var/tmp, /dev/shm) verified via lstat (non-symlink + sticky bit)
%% under a non-root EUID with kernel protected_symlinks enabled, or a non-group/world-writable dir under a non-root EUID.
% local
% !caps: (!fs-ro !try)
% -spec xac_staging_dir_safe_for_file_p(string()) -> boolean().
xac_staging_dir_safe_for_file_p(Dir) ->
    case ((Dir =:= "/tmp") orelse (Dir =:= "/var/tmp") orelse (Dir =:= "/dev/shm")) of
        true -> St = xac_try_lstat(Dir),
        case (not (St =:= nil orelse St =:= [])) of
            true ->
                case (not al_null(al_nth(3, St))) of
                    true ->
                        begin
                            Mode = al_nth(2, St),
                            case ((Mode band 61440) =:= 16384) of
                                true ->
                                    case (not ((Mode band 512) =:= 0)) of
                                        true ->
                                            case al_truthy(xac_proc_euid_nonzero_p()) of
                                                true ->
                                                    xac_protected_symlinks_p();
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
        false -> St_1 = xac_try_stat(Dir),
        case (not (St_1 =:= nil orelse St_1 =:= [])) of
            true ->
                case (not al_null(al_nth(3, St_1))) of
                    true ->
                        begin
                            Mode_1 = al_nth(2, St_1),
                            case ((Mode_1 band 61440) =:= 16384) of
                                true ->
                                    case ((Mode_1 band 18) =:= 0) of true -> xac_proc_euid_nonzero_p(); false -> nil end;
                                false -> nil
                            end
                        end;
                    false -> nil
                end;
            false -> nil
        end
    end.

%% Write a private mode-0600 staging file with a kernel CSPRNG name, or return nil for directory staging.
% local
% !caps: (!fs !try)
% -spec xac_alloc_staging_file(string(), string()) -> any().
xac_alloc_staging_file(Dir, Body) ->
    case ((al_len(Dir) =:= 0) orelse (not al_truthy(xac_staging_dir_safe_for_file_p(Dir)))) of
        true -> nil;
        false ->
            Uuid = xac_read_proc_uuid(),
            case (Uuid =:= nil orelse Uuid =:= []) of
                true -> nil;
                false ->
                    Path = xac_path_join(Dir, (".alien-build." ++ Uuid)),
                    case (not al_null(xac_try_lstat(Path))) of
                        true -> nil;
                        false ->
                            W = al_try(fun() -> bytes_write_file(Body, Path, 384) end),
                            case (not (al_at(W, 0) =:= ok)) of
                                true ->
                                    StFail = xac_try_lstat(Path),
                                    case ((not (StFail =:= nil orelse StFail =:= [])) andalso
                                        al_null(al_nth(3, StFail)) andalso
                                        ((al_nth(2, StFail) band 61440) =:= 32768)) of
                                        true ->
                                            _ = al_try(fun() -> sys_unlink(Path) end),
                                            nil;
                                        false -> nil
                                    end;
                                false ->
                                    St = xac_try_lstat(Path),
                                    case ((not (St =:= nil orelse St =:= [])) andalso
                                        al_null(al_nth(3, St)) andalso
                                        ((al_nth(2, St) band 61440) =:= 32768) andalso
                                        (al_nth(0, St) =:= al_len(Body)) andalso
                                        ((al_nth(2, St) band 511) =:= 384)) of
                                        true -> al_cons(file, Path);
                                        false ->
                                            case ((not (St =:= nil orelse St =:= [])) andalso
                                                al_null(al_nth(3, St)) andalso
                                                ((al_nth(2, St) band 61440) =:= 32768)) of
                                                true ->
                                                    _ = al_try(fun() -> sys_unlink(Path) end),
                                                    nil;
                                                false -> nil
                                            end,
                                            nil
                                    end
                            end
                    end
            end
    end.

%% An explicit tool path without a slash is taken relative to the CWD ("./name"): the
%% runtime never execs a bare name from the CWD, so make the intent explicit.
% -spec xac_explicit_path(any()) -> any().
xac_explicit_path(P) ->
    case ((P =:= nil orelse P =:= []) orelse
        (al_len(P) =:= 0) orelse
        (xac_last_slash(P, al_wrap((al_len(P) - 1))) >= 0)) of
        true -> P;
        false -> ("./" ++ P)
    end.

%% Verify via kernel eaccess (test -x) that the current user can execute path, respecting noexec mounts and POSIX ACLs.
% !caps: (!fs-ro !exec !try)
% -spec xac_exec_ok_p(string()) -> boolean().
xac_exec_ok_p(Path) ->
    St = xac_try_stat(Path),
    case ((St =:= nil orelse St =:= []) orelse
        al_truthy(al_nth(3, St)) orelse
        (not ((al_nth(2, St) band 61440) =:= 32768)) orelse
        ((al_nth(2, St) band 73) =:= 0)) of
        true -> nil;
        false ->
            Rc = al_nth(0, sys_exec(["test", "-x", Path], "")),
            case (Rc =:= 127) of
                true -> (al_nth(0, sys_exec(["/bin/sh", "-c", "[ -x \"$1\" ]", "_", Path], "")) =:= 0);
                false -> (Rc =:= 0)
            end
    end.

%% Resolve a helper tool binary from an explicit CLI override, sibling executable dir, or trusted PATH.
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_tool(xac_opts(), string(), string(), xac_strlist(), string(), string()) -> xac_result(string()).
xac_resolve_tool(Opts, Key, SelfDir, Names, Label, Flag) ->
    Explicit = xac_explicit_path(maps:get(Key, Opts, nil)),
    case (not (Explicit =:= nil orelse Explicit =:= [])) of
        true ->
            case (al_len(Explicit) =:= 0) of
                true -> al_cons(nil, (Label ++ " binary path cannot be empty"));
                false -> case (not al_truthy(xac_regular_file_p(Explicit))) of
                    true -> al_cons(nil, (Label ++ " binary not found: " ++ Explicit));
                    false -> case (not (al_truthy(xac_executable_p(Explicit)) andalso al_truthy(xac_exec_ok_p(Explicit)))) of
                        true -> al_cons(nil, (Label ++ " binary is not executable: " ++ Explicit));
                        false -> al_cons(true, Explicit)
                    end
                end
            end;
        false ->
            Hit = xac_find_tool(SelfDir, Names),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> al_cons(true, Hit);
                false -> al_cons(nil, ("no native " ++ al_car(Names) ++ " found (pass " ++ Flag ++ " <path> or run 'make all')"))
            end
    end.

%% Resolve the native Alien compiler binary along with its cached stat tuple (when probed), avoiding redundant stats.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_compiler_st(xac_opts(), string()) -> xac_result(any()).
xac_resolve_compiler_st(Opts, SelfDir) ->
    Explicit = xac_explicit_path(maps:get("compiler", Opts, nil)),
    case (not (Explicit =:= nil orelse Explicit =:= [])) of
        true ->
            case (al_len(Explicit) =:= 0) of
                true -> al_cons(nil, "compiler binary path cannot be empty");
                false ->
                    St = xac_try_stat(Explicit),
                    case (not al_truthy(xac_stat_regular_p(St))) of
                        true -> al_cons(nil, ("compiler binary not found: " ++ Explicit));
                        false -> case (not (al_truthy(xac_stat_regular_exec_p(St)) andalso al_truthy(xac_exec_ok_p(Explicit)))) of
                            true -> al_cons(nil, ("compiler binary is not executable: " ++ Explicit));
                            false -> [true | al_cons(Explicit, St)]
                        end
                    end
            end;
        false ->
            Hit = xac_find_tool_st(SelfDir, ["alien-compiler", "xa_stage2"]),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> al_cons(true, Hit);
                false -> al_cons(nil, "no native compiler found (pass --compiler <path> or run 'make all')")
            end
    end.

%% Resolve the native Alien compiler binary (alien-compiler or xa_stage2) from --compiler, sibling dir, or PATH.
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_compiler(xac_opts(), string()) -> xac_result(string()).
xac_resolve_compiler(Opts, SelfDir) ->
    R = xac_resolve_compiler_st(Opts, SelfDir),
    case al_truthy(al_car(R)) of
        true -> al_cons(true, al_car(al_cdr(R)));
        false -> R
    end.

%% Resolve the native incremental XAO linker binary (alien-link or xa_xao_linker).
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_xao_linker(xac_opts(), string()) -> xac_result(string()).
xac_resolve_xao_linker(Opts, SelfDir) ->
    xac_resolve_tool(
        Opts,
        "xao-linker",
        SelfDir,
        ["alien-link", "xa_xao_linker"],
        "xao linker",
        "--xao-linker"
    ).

%% Resolve the native E-Graph optimizer binary (alien-opt).
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_opt_bin(xac_opts(), string()) -> xac_result(string()).
xac_resolve_opt_bin(Opts, SelfDir) ->
    xac_resolve_tool(Opts, "opt-bin", SelfDir, ["alien-opt"], "optimizer", "--opt-bin").

%% Resolve the native Lean 4 extractor binary (alien-lean).
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_lean_bin(xac_opts(), string()) -> xac_result(string()).
xac_resolve_lean_bin(Opts, SelfDir) ->
    xac_resolve_tool(Opts, "lean-bin", SelfDir, ["alien-lean"], "lean extractor", "--lean-bin").

%% Resolve the native zero-dependency certifying verifier binary (alien-verify).
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_verify_bin(xac_opts(), string()) -> xac_result(string()).
xac_resolve_verify_bin(Opts, SelfDir) ->
    xac_resolve_tool(Opts, "verify-bin", SelfDir, ["alien-verify"], "native verifier", "--verify-bin").

%% Resolve the native Alien source renderer binary (alien-render).
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_render_bin(xac_opts(), string()) -> xac_result(string()).
xac_resolve_render_bin(Opts, SelfDir) ->
    xac_resolve_tool(Opts, "render-bin", SelfDir, ["alien-render"], "render", "--render-bin").

%% Resolve the native Alien formatter binary (alien-fmt).
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_fmt_bin(xac_opts(), string()) -> xac_result(string()).
xac_resolve_fmt_bin(Opts, SelfDir) ->
    xac_resolve_tool(Opts, "fmt-bin", SelfDir, ["alien-fmt"], "formatter", "--fmt-bin").

%% Reverse-append a reversed prefix list onto a tail list in O(n) tail-recursive steps.
% -spec xac_rev_append(list(A), list(A)) -> list(A).
xac_rev_append(Rxs, Tail) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Tail;
        false -> xac_rev_append(al_cdr(Rxs), al_cons(al_car(Rxs), Tail))
    end.

%% Unlink a path only if it exists as a regular file.
% !caps: (!fs !try)
% -spec xac_safe_unlink(any()) -> any().
xac_safe_unlink(Path) ->
    case ((not (Path =:= nil orelse Path =:= [])) andalso al_truthy(xac_regular_file_p(Path))) of
        true -> sys_unlink(Path);
        false -> nil
    end.

%% Print complete CLI usage, mode flags, backend options, and execution flags.
% !caps: !io
% -spec xac_print_help() -> integer().
xac_print_help() ->
    print(" .-- --.   Alien -- Agent Language: Immutable, Effect-safe, Native"),
    print("(  \\ /  )  Pure-by-Default Native x86-64 / AArch64 / ELF64 Compiler CLI"),
    print(" \\     /"),
    print("  `- -'"),
    print(""),
    print("Usage: alien [options]"),
    print(""),
    print("Modes:"),
    print(("  --assemble [dir]          Assemble " ++ al_str(al_len(xac_compiler_modules())) ++ " compiler .aln modules -> <dir>/xa_compiler_all.aln")),
    print("  --file <path>             Input .aln source file to compile or extract"),
    print("  --aln-manifest <path>     Manifest file listing .aln sources to compile"),
    print("  --jit-aln <path>          Run in-process W^X JIT directly via native compiler"),
    print("  --no-macro-cache          Bypass the private macro expansion cache"),
    print("  --sandbox                 Run --jit-aln in Tier 1 hardened in-process sandbox"),
    print("  --safe-jit                Run --jit-aln in Tier 2 OS-isolated seccomp-bpf sandbox (--caps none)"),
    print("  --compile-daemon          Invoke native compiler --compile-daemon"),
    print("  --daemon-input <file>     Batch stdin file for --compile-daemon"),
    print("  --daemon-start            Start persistent background compile daemon in --daemon-dir"),
    print("  --daemon-stop             Stop persistent background compile daemon"),
    print("  --daemon-status           Report persistent compile daemon status"),
    print("  --daemon-dir <dir>        Daemon socket/PID directory (default: private per-user 0700 dir)"),
    print("  --eval-fast <code-str>    Evaluate Lisp snippet in warm daemon sandbox (with --run <fn>)"),
    print("  --reader-self-test        Check the source readers against the compiler reader (tests/reader_corpus.aln)"),
    print("  --verify                  Verify pure compilation + Lean 4 extraction + Lean 4 kernel"),
    print("  --verify-native           Verify pure compilation + zero-dep native certifying verifier (alien-verify)"),
    print("  --native                  Use native verifier backend with --verify (alias for --verify-native)"),
    print("  --lean                    Extract pure Alien --file to Lean 4 via alien-lean"),
    print("  --render <py|js|ts|rust|go|erl|cpp|compact>"),
    print("                            Render Alien --file to human-readable or compact Alien syntax via alien-render"),
    print("  --fmt                     Format/flatten Alien --file (let->let*, ->>, cond, and/or) via alien-fmt"),
    print("  --fmt-in-place, -i        Format --file in place (implies --fmt; requires regular file)"),
    print("  --fmt-check               Check if --file needs formatting (implies --fmt; exits non-zero on diff)"),
    print("  --expand-macros           Expand pure defmacro forms in --file via native sandbox (stdout or --out <path>)"),
    print("  --macroexpand             Alias for --expand-macros"),
    print("  --emit-air                Emit verified AIR-H IR for --file (stdout or --out <path>)"),
    print("  --emit-air-l              Emit verified AIR-L IR for --file (stdout or --out <path>)"),
    print("  --setup-git-diff <py|js|ts|rust|go|erl>"),
    print("                            Configure git diff.alien.textconv + .gitattributes for Alien files"),
    print(""),
    print("Target & Output:"),
    print("  --acr                     Opt-in ACR M:N preemptive green-actor runtime (zero stock overhead)"),
    print("  --runtime <stock|acr>     Actor runtime: stock (default) or acr (alias for --acr)"),
    print("  --acr-coop                Cooperative ACR mode without preemption checkpoints (with --acr)"),
    print("  --acr-rt-qos              Opt-in soft-real-time QoS build: stamps lib/acr_qos.aln enabled (with --acr)"),
    print("  --acr-workers <N>         ACR worker thread count 1..64 (sets ALIEN_ACR_WORKERS=<N>)"),
    print("  --no-actor-fastpath       Disable automatic stock delegation for actor-free programs under --acr"),
    print("  --target <triple>         Target OS/arch (default: x86-64-linux; aarch64-apple-darwin on a macOS arm64 host)"),
    print("  --a64-lse                 Enable ARMv8.1-A LSE atomics on Linux/Android AArch64 (auto-ON on Apple Silicon)"),
    print("                            Supported: x86-64-linux (x86_64-linux, x86-64), aarch64-linux (arm64-linux, aarch64),"),
    print("                            aarch64-apple-darwin (arm64-apple-darwin, arm64-macos),"),
    print("                            aarch64-apple-ios (arm64-ios), aarch64-apple-ios-sim (arm64-ios-sim),"),
    print("                            aarch64-linux-android (arm64-android, android-arm64),"),
    print("                            x86-64-linux-android (x86_64-linux-android, android-x64),"),
    print("                            x86-64-pc-windows-msvc (x86_64-pc-windows-msvc, x86-64-windows, win64),"),
    print("                            wasm32-unknown-unknown (wasm32, wasm32-web), wasm32-wasi (wasm32-wasip1)"),
    print("  --bin, --out-elf <path>   Output ELF64 path (x86-64-linux/aarch64-linux; a clang-linked Mach-O on a macOS host;"),
    print("                            default: temp file cleaned up after run)"),
    print("  --out-obj <path>          Emit a relocatable object: ELF64 .o (Linux/Android), Mach-O .o (Apple),"),
    print("                            COFF .obj (Windows) or a .wasm module (wasm32); zero external tools"),
    print("  --lib                     Library mode (valid with --out-obj/--link-*; required on iOS targets, implied there)"),
    print("  --lib-prefix <ident>      ASCII C identifier prefix for the 5 library lifecycle exports"),
    print("  --emit-header <path>      Emit deterministic C99/C++ header for exported C-ABI symbols"),
    print("  --emit-modulemap <path>   Emit a Clang/Swift module.modulemap for the --emit-header header"),
    print("  --android-api <N>         Android API level 21..99 for NDK linking (default: 26)"),
    print("  --minos <ver>             Apple LC_BUILD_VERSION minos (major.minor[.patch], Apple targets only)"),
    print("  --sdk-version <ver>       Apple LC_BUILD_VERSION sdk (major.minor[.patch], Apple targets only)"),
    print("  --link-exe <path>         Emit temp .o and link native executable via host cc"),
    print("  --link-shared <path>      Emit temp .o (--lib) and link shared library (.so/.dylib) via host cc"),
    print("                            Android: <arch>-linux-android<N>-clang (NDK); Windows: lld-link or link.exe"),
    print("                            with kernel32.lib ws2_32.lib bcrypt.lib; wasm32 has no link step (.wasm is final)"),
    print("  --link-staticlib <path>   Emit temp .o (--lib) and archive static library (.a/.lib) via host ar"),
    print("                            Apple: llvm-ar rcsD --format=darwin ($LLVM_AR or PATH; host ar only on macOS)"),
    print("  --link-lib <name>         Repeatable library name (-l<name>) for --link-exe/--link-shared"),
    print("  --link-dir <dir>          Repeatable library search dir (-L<dir>) for --link-exe/--link-shared"),
    print("  --check-contracts         Enable runtime requires/ensures contract checks"),
    print("  --no-typecheck            Skip offline static type checking for fast scripting/JIT iteration"),
    print("                            (preserves runtime type/memory safety guards and capability checks)"),
    print("  --strict-types            Require explicit type annotations on all top-level defs and reject implicit any"),
    print("  --caps <list>             Restrict static capabilities: none, all, or a comma list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi"),
    print("                            Valid names: io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi (unknown names are an error)"),
    print("  --                        End of options; arguments after -- are rejected (use --args for function arguments)"),
    print("  --fast                    Use warm background compile daemon when eligible (x86-64; falls back to cold)"),
    print("  --json                    Emit machine-readable single-line JSON output and diagnostics"),
    print("  --dry-run                 Preview --setup-git-diff changes without writing config or files"),
    print("  --opt                     Run proof-carrying E-Graph AST optimizer (alien-opt) before compile"),
    print("  --opt-laws <path>         Custom agent rewrite laws file for --opt"),
    print("  --opt-stats               Pass --stats to alien-opt and print OPT summary before compile"),
    print("  --opt-bin <path>          Path to native alien-opt binary"),
    print("  --out, --lean-out, --render-out <path>"),
    print("                            Output path for --lean, --render, --expand-macros, --emit-air* (default: stdout)"),
    print("  --module, --lean-module <Name>"),
    print("                            Lean 4 namespace name for --lean (default: AlienExtracted)"),
    print("  --stats                   Print stats summary in --lean or --render mode"),
    print("  --lean-bin <path>         Path to native alien-lean binary"),
    print("  --verify-bin <path>       Path to native alien-verify binary"),
    print("  --annotate                Include original Alien signature comments in --render output"),
    print("  --render-bin <path>       Path to native alien-render binary"),
    print("  --fmt-bin <path>          Path to native alien-fmt binary"),
    print("  --no-letstar              Disable nested let -> let* in --fmt mode"),
    print("  --no-thread               Disable linear let* -> ->> in --fmt mode"),
    print("  --no-cond                 Disable else-if -> cond in --fmt mode"),
    print("  --no-and                  Disable then-guard/and/or flattening in --fmt mode"),
    print("  --shake                   Dead-code elimination (tree-shaken ELF64; the default)"),
    print("  --no-shake                Disable dead-code elimination"),
    print("  -O1, --O1                 Default fast optimization tier (~45 ms cold compile)"),
    print("  -O2, --O2                 Release optimization tier (leaf loops, peel inline, escape, FBIP, O2 peephole)"),
    print("  --profile                 Compile instrumented ELF64 and pass --profile on run"),
    print("  --profile-json            Compile instrumented ELF64 and pass --profile-json on run"),
    print("  --trace <fn>              Trace function calls (or \"*\") during compiled execution"),
    print("  --max-bytes <N>           Sandbox heap limit in bytes (--eval-fast: 1048576, --sandbox/--safe-jit: 4194304)"),
    print("  --max-steps <N>           Sandbox step limit (default: 1000000)"),
    print("  --timeout-ms <N>          Wall-clock timeout in ms for --safe-jit (default: 5000)"),
    print("  --xao-cache <dir>         Incremental .xao object cache via native alien-link (xa_xao_linker)"),
    print("  --auto-xao                Auto incremental .xao cache in <entry_dir>/.alien_xao_cache"),
    print("  --lib-dir <dir>           Additional trusted search root for (import ...) modules"),
    print("  --xao-linker <path>       Path to native alien-link (xa_xao_linker) binary"),
    print("  --workers <N>             Parallel compile workers for --xao-cache"),
    print("  --compiler, --native-compiler <path>"),
    print("                            Native stage-2 compiler binary (auto-probes alien-compiler, xa_stage2)"),
    print(""),
    print("Execution (--run / --call / --jit-aln):"),
    print("  --run, --call <fn>        Exported function to invoke on compiled binary or JIT"),
    print("  --args <sexp>             S-expression argument list for --run/--call"),
    print("  --file-arg <path>         Pass file contents as string arg to --run/--call"),
    print("  --aln-file-arg <path>     Pass parsed Alien forms from file as arg to --run/--call"),
    print("  --raw                     Print raw string return value"),
    print("  --format-program          Format returned Lisp forms as program"),
    print("  --bench <N>               Run benchmark loop N iterations"),
    print("  --gc-stats                Print GC statistics"),
    print("  --gc-size <bytes>         Override the GC nursery size (1..4294967296 bytes; clamped to 64 KiB..1 GiB)"),
    print("  --help, -h                Show this help message"),
    0.

%% Construct the initial (empty) CLI options map.
% -spec xac_default_opts() -> xac_opts().
xac_default_opts() ->
    #{}.

%% Consume a required string flag argument and continue parsing CLI options.
% -spec xac_take_str(string(), xac_strlist(), xac_opts(), string()) -> xac_result(any()).
xac_take_str(Flag, Rest, Opts, Key) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing value for " ++ Flag));
        false -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, Key, al_car(Rest)))
    end.

%% Validates one proper argument list, preserving its spelling and treating whitespace or comments as no arguments.
% -spec xac_validate_args(any()) -> xac_result(any()).
xac_validate_args(Raw) ->
    case (Raw =:= nil orelse Raw =:= []) of
        true -> [true];
        false ->
            Parsed = xac_parse_lisp(Raw),
            Forms = al_cdr(Parsed),
            case al_null(al_car(Parsed)) of
                true -> al_cons(nil, ("invalid --args: " ++ Forms));
                false -> case (Forms =:= nil orelse Forms =:= []) of
                    true -> [true];
                    false -> case ((is_list(Forms) andalso Forms =/= []) andalso
                        al_null(al_cdr(Forms)) andalso
                        (xac_proper_list_len_loop(al_car(Forms), 0) >= 0)) of
                        true -> al_cons(true, Raw);
                        false -> al_cons(nil, "invalid --args: expected exactly one proper list")
                    end
                end
            end
    end.

%% Consume and validate a non-negative decimal integer flag argument and continue parsing.
% -spec xac_take_uint(string(), xac_strlist(), xac_opts(), string()) -> xac_result(any()).
xac_take_uint(Flag, Rest, Opts, Key) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing integer value for " ++ Flag));
        false ->
            Raw = al_car(Rest),
            Val = xac_parse_uint(Raw),
            case (Val =:= nil orelse Val =:= []) of
                true -> al_cons(nil, ("invalid non-negative integer for " ++ Flag ++ ": " ++ Raw));
                false -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, Key, Raw))
            end
    end.

%% Consume --gc-size: a positive byte count up to 4294967296, forwarded unchanged to every build and run mode, each
%% of which clamps it to the runtime's 64 KiB..1 GiB nursery range. 0 is rejected (it used to mean the default heap for
%% --file / --jit-aln runs but a 64 KiB nursery for --out-obj objects).
% -spec xac_take_gc_size(string(), xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_gc_size(Flag, Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing integer value for " ++ Flag));
        false ->
            Raw = al_car(Rest),
            Val = xac_parse_uint(Raw),
            case ((Val =:= nil orelse Val =:= []) orelse (Val < 1) orelse (Val > 4294967296)) of
                true -> al_cons(nil, ("invalid " ++ Flag ++ " (expected a byte count from 1 to 4294967296): " ++ Raw));
                false -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, "gc-size", Raw))
            end
    end.

%% Validate and store a --runtime value ("stock" or "acr") into opts.
% -spec xac_set_runtime(string(), xac_strlist(), xac_opts()) -> xac_result(any()).
xac_set_runtime(Val, Rest, Opts) ->
    case (Val =:= "acr") of
        true -> xac_parse_args_loop(Rest, al_put(al_put(Opts, "acr", true), "runtime-set", true));
        false -> case (Val =:= "stock") of
            true -> xac_parse_args_loop(Rest, al_put(al_put(Opts, "acr", nil), "runtime-set", true));
            false -> al_cons(nil, ("invalid --runtime value: " ++ Val ++ " (expected stock or acr)"))
        end
    end.

%% Consume and validate the --runtime <stock|acr> flag.
% -spec xac_take_runtime(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_runtime(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, "missing value for --runtime (expected stock or acr)");
        false -> xac_set_runtime(al_car(Rest), al_cdr(Rest), Opts)
    end.

%% Validate and store an --acr-workers integer in 1..64 into opts.
% -spec xac_set_acr_workers(string(), xac_strlist(), xac_opts()) -> xac_result(any()).
xac_set_acr_workers(Raw, Rest, Opts) ->
    Val = xac_parse_uint(Raw),
    case ((Val =:= nil orelse Val =:= []) orelse (Val < 1) orelse (Val > 64)) of
        true -> al_cons(nil, ("invalid --acr-workers value: " ++ Raw ++ " (expected integer 1..64)"));
        false -> xac_parse_args_loop(Rest, al_put(Opts, "acr-workers", al_str(Val)))
    end.

%% Consume and validate the --acr-workers <1..64> flag.
% -spec xac_take_acr_workers(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_acr_workers(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, "missing integer value for --acr-workers (expected 1..64)");
        false -> xac_set_acr_workers(al_car(Rest), al_cdr(Rest), Opts)
    end.

%% Return the canonical target triple selected in opts (defaulting to x86-64-linux).
% -spec xac_target_name(xac_opts()) -> string().
xac_target_name(Opts) ->
    al_map_get_or(Opts, "target", "x86-64-linux").

%% Check whether the parsed CLI options target aarch64-linux.
% -spec xac_a64_target_p(xac_opts()) -> boolean().
xac_a64_target_p(Opts) ->
    (maps:get("target", Opts, nil) =:= "aarch64-linux").

%% Check whether the parsed CLI options target aarch64-apple-darwin.
% -spec xac_darwin_target_p(xac_opts()) -> boolean().
xac_darwin_target_p(Opts) ->
    (maps:get("target", Opts, nil) =:= "aarch64-apple-darwin").

%% Check whether the parsed CLI options target iOS or iOS Simulator.
% -spec xac_ios_target_p(xac_opts()) -> boolean().
xac_ios_target_p(Opts) ->
    ((maps:get("target", Opts, nil) =:= "aarch64-apple-ios") orelse
        (maps:get("target", Opts, nil) =:= "aarch64-apple-ios-sim")).

%% Check whether the parsed CLI options target any Apple Silicon platform (Darwin, iOS, or iOS Simulator).
% -spec xac_apple_target_p(xac_opts()) -> boolean().
xac_apple_target_p(Opts) ->
    case xac_darwin_target_p(Opts) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xac_ios_target_p(Opts)
    end.

%% Check whether the parsed CLI options explicitly select a non-x86-64-linux target.
% -spec xac_non_x64_target_p(xac_opts()) -> boolean().
xac_non_x64_target_p(Opts) ->
    Tgt = maps:get("target", Opts, nil),
    ((not (Tgt =:= nil orelse Tgt =:= [])) andalso (not (Tgt =:= "x86-64-linux"))).

%% Check whether any object-emission or host-linking output flag is active (including the native macOS temporary
%% link `darwin-tmp-link`).
% -spec xac_obj_mode_p(xac_opts()) -> boolean().
xac_obj_mode_p(Opts) ->
    case (not al_null(maps:get("out-obj", Opts, nil))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case maps:get("darwin-tmp-link", Opts, nil) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    ((not al_null(maps:get("link-exe", Opts, nil))) orelse
                        (not al_null(maps:get("link-shared", Opts, nil))) orelse
                        (not al_null(maps:get("link-staticlib", Opts, nil))))
            end
    end.

%% Check whether library mode is active (explicit --lib, iOS target, or --link-shared/--link-staticlib).
% -spec xac_effective_lib_p(xac_opts()) -> boolean().
xac_effective_lib_p(Opts) ->
    case (not al_null(maps:get("lib", Opts, nil))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xac_ios_target_p(Opts) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    ((not al_null(maps:get("link-shared", Opts, nil))) orelse
                        (not al_null(maps:get("link-staticlib", Opts, nil))))
            end
    end.

%% Canonical --target triples paired with their accepted aliases (mirrors the compiler's xa-tgt-lookup table).
% -spec xac_target_table() -> any().
xac_target_table() ->
    [
        ["x86-64-linux", "x86_64-linux", "x86-64"],
        ["aarch64-linux", "arm64-linux", "aarch64"],
        ["aarch64-apple-darwin", "arm64-apple-darwin", "arm64-macos"],
        ["aarch64-apple-ios", "arm64-ios"],
        ["aarch64-apple-ios-sim", "arm64-ios-sim"],
        ["aarch64-linux-android", "arm64-android", "android-arm64"],
        ["x86-64-linux-android", "x86_64-linux-android", "android-x64"],
        ["x86-64-pc-windows-msvc", "x86_64-pc-windows-msvc", "x86-64-windows", "win64"],
        ["wasm32-unknown-unknown", "wasm32", "wasm32-web"],
        ["wasm32-wasi", "wasm32-wasip1"]
    ].

%% Scan the target table for a row whose canonical name or alias equals tgt, returning the canonical triple or nil.
% -spec xac_normalize_target_loop(any(), string()) -> any().
xac_normalize_target_loop(Rows, Tgt) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> nil;
        false -> case al_truthy(xac_list_contains_p(al_car(Rows), Tgt)) of
            true -> al_car(al_car(Rows));
            false -> xac_normalize_target_loop(al_cdr(Rows), Tgt)
        end
    end.

%% Normalize a --target triple or accepted alias to its canonical triple, or nil if unsupported.
% -spec xac_normalize_target(string()) -> any().
xac_normalize_target(Tgt) ->
    xac_normalize_target_loop(xac_target_table(), Tgt).

%% Human-readable list of the 10 canonical --target triples for diagnostics.
% -spec xac_target_expected_msg() -> string().
xac_target_expected_msg() ->
    "expected x86-64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, aarch64-linux-android, x86-64-linux-android, x86-64-pc-windows-msvc, wasm32-unknown-unknown, or wasm32-wasi".

%% Consume and normalize the --target flag against all supported canonical triples and aliases.
% -spec xac_take_target(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_target(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing value for --target (" ++ xac_target_expected_msg() ++ ")"));
        false ->
            Tgt = al_car(Rest),
            Canon = xac_normalize_target(Tgt),
            case (Canon =:= nil orelse Canon =:= []) of
                true -> al_cons(nil, ("invalid --target value: " ++ Tgt ++ " (" ++ xac_target_expected_msg() ++ ")"));
                false -> xac_parse_args_loop(al_cdr(Rest), al_put(al_put(Opts, "target", Canon), "target-set", true))
            end
    end.

%% Consume and validate --android-api <N> (Android API level 21..99; 64-bit NDK targets start at API 21).
% -spec xac_take_android_api(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_android_api(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, "missing value for --android-api (expected an integer API level 21..99)");
        false ->
            N = xac_parse_uint(al_car(Rest)),
            case ((not (N =:= nil orelse N =:= [])) andalso
                (N >= 21) andalso
                (N =< 99) andalso
                (al_len(al_car(Rest)) =< 2)) of
                true -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, "android-api", al_car(Rest)));
                false -> al_cons(nil, ("invalid --android-api value: " ++ al_car(Rest) ++ " (expected an integer API level 21..99)"))
            end
    end.

%% Return the selected Android API level string (default 26, Android 8.0).
% -spec xac_android_api(xac_opts()) -> string().
xac_android_api(Opts) ->
    al_map_get_or(Opts, "android-api", "26").

%% Check whether the parsed CLI options target Android (aarch64-linux-android or x86-64-linux-android).
% -spec xac_android_target_p(xac_opts()) -> boolean().
xac_android_target_p(Opts) ->
    ((maps:get("target", Opts, nil) =:= "aarch64-linux-android") orelse
        (maps:get("target", Opts, nil) =:= "x86-64-linux-android")).

%% Check whether the parsed CLI options target Windows x64 (x86-64-pc-windows-msvc).
% -spec xac_windows_target_p(xac_opts()) -> boolean().
xac_windows_target_p(Opts) ->
    (maps:get("target", Opts, nil) =:= "x86-64-pc-windows-msvc").

%% Check whether the parsed CLI options target WebAssembly (wasm32-unknown-unknown or wasm32-wasi).
% -spec xac_wasm_target_p(xac_opts()) -> boolean().
xac_wasm_target_p(Opts) ->
    ((maps:get("target", Opts, nil) =:= "wasm32-unknown-unknown") orelse
        (maps:get("target", Opts, nil) =:= "wasm32-wasi")).

%% Check whether the selected target can build a static --out-elf executable directly (Linux glibc-free ELF only).
% -spec xac_elf_exe_target_p(xac_opts()) -> boolean().
xac_elf_exe_target_p(Opts) ->
    Tgt = xac_target_name(Opts),
    ((Tgt =:= "x86-64-linux") orelse (Tgt =:= "aarch64-linux")).

%% Return the object-only artifact hint used when a target cannot emit --out-elf executables.
% -spec xac_obj_only_hint(xac_opts()) -> string().
xac_obj_only_hint(Opts) ->
    case al_truthy(xac_wasm_target_p(Opts)) of
        true -> "use --out-obj <path.wasm>";
        false -> case al_truthy(xac_windows_target_p(Opts)) of
            true -> "use --out-obj <path.obj>, --link-exe, --link-shared, or --link-staticlib";
            false -> case al_truthy(xac_android_target_p(Opts)) of
                true -> "use --out-obj <path.o>, --link-shared, --link-exe, or --link-staticlib";
                false -> "use --out-obj <path.o>"
            end
        end
    end.

%% Return true if byte cc is an ASCII letter or underscore ([A-Za-z_]).
% -spec xac_c_ident_head_p(integer()) -> boolean().
xac_c_ident_head_p(Cc) ->
    (((Cc >= 65) andalso (Cc =< 90)) orelse ((Cc >= 97) andalso (Cc =< 122)) orelse (Cc =:= 95)).

%% Return true if byte cc is an ASCII alphanumeric or underscore ([A-Za-z0-9_]).
% -spec xac_c_ident_body_p(integer()) -> boolean().
xac_c_ident_body_p(Cc) ->
    case xac_c_ident_head_p(Cc) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Cc >= 48) andalso (Cc =< 57))
    end.

%% Tail-recursively verify all remaining bytes in a C identifier satisfy [A-Za-z0-9_].
% -spec xac_c_ident_loop(string(), integer(), integer()) -> boolean().
xac_c_ident_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xac_c_ident_body_p(al_at(S, I))) of
            true -> xac_c_ident_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Return true iff s matches the strict ASCII C identifier grammar ^[A-Za-z_][A-Za-z0-9_]*$.
% -spec xac_c_ident_p(string()) -> boolean().
xac_c_ident_p(S) ->
    N = al_len(S),
    case (N > 0) of
        true ->
            case al_truthy(xac_c_ident_head_p(al_at(S, 0))) of
                true ->
                    xac_c_ident_loop(S, 1, N);
                false -> nil
            end;
        false -> nil
    end.

%% Consume and validate --lib-prefix <ident> against ^[A-Za-z_][A-Za-z0-9_]*$.
% -spec xac_take_lib_prefix(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_lib_prefix(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, "missing value for --lib-prefix");
        false ->
            Pfx = al_car(Rest),
            case al_truthy(xac_c_ident_p(Pfx)) of
                true -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, "lib-prefix", Pfx));
                false -> al_cons(nil, ("invalid --lib-prefix value: " ++ Pfx ++ " (must match ^[A-Za-z_][A-Za-z0-9_]*$)"))
            end
    end.

%% Split a dot-separated Apple version string into raw component strings without empty-segment loss.
% -spec xac_split_dots_loop(string(), integer(), integer(), integer(), xac_strlist()) -> xac_strlist().
xac_split_dots_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse(al_cons(al_sub(S, Start, N), Acc));
        false -> case (al_at(S, I) =:= 46) of
            true -> xac_split_dots_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(al_sub(S, Start, I), Acc));
            false -> xac_split_dots_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Parse a numeric Apple version component and check that it lies within [0, maxv].
% -spec xac_apple_ver_part_ok_p(string(), integer()) -> boolean().
xac_apple_ver_part_ok_p(Part, Maxv) ->
    V = xac_parse_uint(Part),
    ((not (V =:= nil orelse V =:= [])) andalso (V >= 0) andalso (V =< Maxv)).

%% Validate an Apple version string major.minor[.patch] against Mach-O LC_BUILD_VERSION ranges.
% -spec xac_valid_apple_ver_p(string()) -> boolean().
xac_valid_apple_ver_p(S) ->
    case ((al_len(S) =:= 0) orelse al_truthy(xac_has_bad_path_ctrl_p(S))) of
        true -> nil;
        false ->
            Parts = xac_split_dots_loop(S, 0, al_len(S), 0, nil),
            Cnt = al_len(Parts),
            case (Cnt =:= 2) of
                true -> case al_truthy(xac_apple_ver_part_ok_p(al_nth(0, Parts), 65535)) of
                    true ->
                        xac_apple_ver_part_ok_p(al_nth(1, Parts), 255);
                    false -> nil
                end;
                false -> case (Cnt =:= 3) of
                    true -> case al_truthy(xac_apple_ver_part_ok_p(al_nth(0, Parts), 65535)) of
                        true ->
                            case al_truthy(xac_apple_ver_part_ok_p(al_nth(1, Parts), 255)) of
                                true ->
                                    xac_apple_ver_part_ok_p(al_nth(2, Parts), 255);
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> nil
                end
            end
    end.

%% Consume and validate --minos or --sdk-version as major.minor[.patch].
% -spec xac_take_apple_ver(string(), xac_strlist(), xac_opts(), string()) -> xac_result(any()).
xac_take_apple_ver(Flag, Rest, Opts, Key) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing value for " ++ Flag ++ " (expected major.minor[.patch])"));
        false ->
            Ver = al_car(Rest),
            case al_truthy(xac_valid_apple_ver_p(Ver)) of
                true -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, Key, Ver));
                false -> al_cons(nil, ("invalid " ++ Flag ++ " value: " ++ Ver ++ " (expected numeric major.minor[.patch])"))
            end
    end.

%% Consume and validate repeatable --link-lib / --link-dir arguments, rejecting empty, control-char, or leading-dash values.
% -spec xac_take_link_arg(string(), xac_strlist(), xac_opts(), string()) -> xac_result(any()).
xac_take_link_arg(Flag, Rest, Opts, Key) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing value for " ++ Flag));
        false ->
            Val = al_car(Rest),
            case ((al_len(Val) =:= 0) orelse al_truthy(xac_has_bad_path_ctrl_p(Val))) of
                true -> al_cons(nil, ("invalid " ++ Flag ++ " value (empty or contains control characters)"));
                false -> case (al_at(Val, 0) =:= 45) of
                    true -> al_cons(nil, ("invalid " ++ Flag ++ " value: " ++ Val ++ " (leading '-' is forbidden)"));
                    false -> Prev = al_map_get_or(Opts, Key, nil),
                    xac_parse_args_loop(al_cdr(Rest), al_put(Opts, Key, al_cons(Val, Prev)))
                end
            end
    end.

%% Validate a --render target language alias (py, js, ts, rust, go, erl, cpp/c++/cxx, compact/alien).
% -spec xac_valid_render_lang_p(string()) -> boolean().
xac_valid_render_lang_p(Raw) ->
    Low = string:lowercase(Raw),
    ((Low =:= "py") orelse
        (Low =:= "python") orelse
        (Low =:= "js") orelse
        (Low =:= "javascript") orelse
        (Low =:= "ts") orelse
        (Low =:= "typescript") orelse
        (Low =:= "rust") orelse
        (Low =:= "rs") orelse
        (Low =:= "go") orelse
        (Low =:= "golang") orelse
        (Low =:= "erl") orelse
        (Low =:= "erlang") orelse
        (Low =:= "cpp") orelse
        (Low =:= "c++") orelse
        (Low =:= "cxx") orelse
        (Low =:= "compact") orelse
        (Low =:= "alien")).

%% Consume and validate the --render language option.
% -spec xac_take_render(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_render(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, "missing value for --render (expected py, js, ts, rust, go, erl, cpp, or compact)");
        false ->
            Lang = al_car(Rest),
            case al_truthy(xac_valid_render_lang_p(Lang)) of
                true -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, "render", Lang));
                false -> al_cons(nil, ("invalid --render value: " ++ Lang ++ " (expected py, js, ts, rust, go, erl, cpp, or compact)"))
            end
    end.

%% Normalize a --setup-git-diff language alias to its canonical short name (py, js, ts, rust, go, erl).
% -spec xac_normalize_git_diff_lang(string()) -> any().
xac_normalize_git_diff_lang(Raw) ->
    Low = string:lowercase(Raw),
    case ((Low =:= "py") orelse (Low =:= "python")) of
        true -> "py";
        false -> case ((Low =:= "js") orelse (Low =:= "javascript")) of
            true -> "js";
            false -> case ((Low =:= "ts") orelse (Low =:= "typescript")) of
                true -> "ts";
                false -> case ((Low =:= "rust") orelse (Low =:= "rs")) of
                    true -> "rust";
                    false -> case ((Low =:= "go") orelse (Low =:= "golang")) of
                        true -> "go";
                        false -> case ((Low =:= "erl") orelse (Low =:= "erlang")) of
                            true -> "erl";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Consume and validate the --setup-git-diff language option.
% -spec xac_take_git_diff(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_git_diff(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, "missing value for --setup-git-diff (expected py, js, ts, rust, go, or erl)");
        false ->
            Raw = al_car(Rest),
            Norm = xac_normalize_git_diff_lang(Raw),
            case (Norm =:= nil orelse Norm =:= []) of
                true -> al_cons(nil, ("invalid --setup-git-diff value: " ++ Raw ++ " (expected py, js, ts, rust, go, or erl)"));
                false -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, "setup-git-diff", Norm))
            end
    end.

%% Check whether a single capability token is one of the 10 supported static capability names.
% -spec xac_caps_flag_name_ok_p(string()) -> boolean().
xac_caps_flag_name_ok_p(S) ->
    ((S =:= "io") orelse
        (S =:= "fs-ro") orelse
        (S =:= "fs-rw") orelse
        (S =:= "fs") orelse
        (S =:= "net") orelse
        (S =:= "exec") orelse
        (S =:= "actors") orelse
        (S =:= "jit") orelse
        (S =:= "try") orelse
        (S =:= "ffi")).

%% Validate each comma-separated capability name in a --caps list.
% -spec xac_caps_parts_valid_loop(string(), integer(), integer(), integer()) -> boolean().
xac_caps_parts_valid_loop(S, N, Start, I) ->
    case (I >= N) of
        true -> xac_caps_flag_name_ok_p(al_sub(S, Start, N));
        false -> case (al_at(S, I) =:= 44) of
            true -> case al_truthy(xac_caps_flag_name_ok_p(al_sub(S, Start, I))) of
                true ->
                    xac_caps_parts_valid_loop(S, N, al_wrap((I + 1)), al_wrap((I + 1)));
                false -> nil
            end;
            false -> xac_caps_parts_valid_loop(S, N, Start, al_wrap((I + 1)))
        end
    end.

%% "none" / "all" / "*" / "" stand alone; otherwise every comma-separated name must be a known capability.
% -spec xac_caps_valid_p(string()) -> boolean().
xac_caps_valid_p(S) ->
    case (S =:= "") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (S =:= "none") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (S =:= "all") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (S =:= "*") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xac_caps_parts_valid_loop(S, al_len(S), 0, 0)
                            end
                    end
            end
    end.

%% Consume, lowercase, and validate the --caps static capability specification.
% -spec xac_take_caps(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_caps(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, "missing value for --caps");
        false ->
            V = string:lowercase(al_car(Rest)),
            case al_truthy(xac_caps_valid_p(V)) of
                true -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, "caps", V));
                false -> al_cons(nil, ("invalid --caps value: " ++ al_car(Rest) ++ " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi)"))
            end
    end.

%% Consume the --assemble flag and its optional directory argument (defaulting to '.').
% -spec xac_take_assemble(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_take_assemble(Rest, Opts) ->
    case ((not (Rest =:= nil orelse Rest =:= [])) andalso
        (not al_truthy(xac_starts_with_dash(al_car(Rest))))) of
        true -> xac_parse_args_loop(al_cdr(Rest), al_put(Opts, "assemble", al_car(Rest)));
        false -> xac_parse_args_loop(Rest, al_put(Opts, "assemble", "."))
    end.

%% Parse all CLI argv tokens into a HAMT options map, rejecting unknown flags and post-'--' args.
% -spec xac_parse_args_loop(xac_strlist(), xac_opts()) -> xac_result(any()).
xac_parse_args_loop(Args, Opts) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(true, Opts);
        false ->
            A = al_car(Args),
            Rest = al_cdr(Args),
            case ((A =:= "--help") orelse (A =:= "-h")) of
                true -> xac_parse_args_loop(Rest, al_put(Opts, "help", true));
                false -> case (A =:= "--assemble") of
                    true -> xac_take_assemble(Rest, Opts);
                    false -> case (A =:= "--file") of
                        true -> xac_take_str(A, Rest, Opts, "file");
                        false -> case (A =:= "--aln-manifest") of
                            true -> xac_take_str(A, Rest, Opts, "manifest");
                            false -> case (A =:= "--jit-aln") of
                                true -> xac_take_str(A, Rest, Opts, "jit-aln");
                                false -> case (A =:= "--no-macro-cache") of
                                    true -> xac_parse_args_loop(Rest, al_put(Opts, "no-macro-cache", true));
                                    false -> case (A =:= "--reader-self-test") of
                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "reader-self-test", true));
                                        false -> case (A =:= "--sandbox") of
                                            true -> xac_parse_args_loop(Rest, al_put(Opts, "sandbox", true));
                                            false -> case (A =:= "--safe-jit") of
                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "safe-jit", true));
                                                false -> case (A =:= "--timeout-ms") of
                                                    true -> xac_take_uint(A, Rest, Opts, "timeout-ms");
                                                    false -> case (A =:= "--compile-daemon") of
                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "compile-daemon", true));
                                                        false -> case (A =:= "--daemon-input") of
                                                            true -> xac_take_str(A, Rest, Opts, "daemon-input");
                                                            false -> case (A =:= "--daemon-start") of
                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "daemon-start", true));
                                                                false -> case (A =:= "--daemon-stop") of
                                                                    true -> xac_parse_args_loop(Rest, al_put(Opts, "daemon-stop", true));
                                                                    false -> case (A =:= "--daemon-status") of
                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "daemon-status", true));
                                                                        false -> case (A =:= "--daemon-dir") of
                                                                            true -> xac_take_str(A, Rest, Opts, "daemon-dir");
                                                                            false -> case (A =:= "--fast") of
                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "fast", true));
                                                                                false -> case (A =:= "--eval-fast") of
                                                                                    true -> xac_take_str(A, Rest, Opts, "eval-fast");
                                                                                    false -> case (A =:= "--max-bytes") of
                                                                                        true -> xac_take_uint(A, Rest, Opts, "max-bytes");
                                                                                        false -> case (A =:= "--max-steps") of
                                                                                            true -> xac_take_uint(A, Rest, Opts, "max-steps");
                                                                                            false -> case (A =:= "--verify") of
                                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "verify", true));
                                                                                                false -> case (A =:= "--verify-native") of
                                                                                                    true -> xac_parse_args_loop(Rest, al_put(Opts, "verify-native", true));
                                                                                                    false -> case ((A =:= "--expand-macros") orelse (A =:= "--macroexpand")) of
                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "expand-macros", true));
                                                                                                        false -> case (A =:= "--emit-air") of
                                                                                                            true -> xac_parse_args_loop(Rest, al_put(Opts, "emit-air", true));
                                                                                                            false -> case (A =:= "--emit-air-l") of
                                                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "emit-air-l", true));
                                                                                                                false -> case (A =:= "--native") of
                                                                                                                    true -> xac_parse_args_loop(Rest, al_put(Opts, "native", true));
                                                                                                                    false -> case (A =:= "--verify-bin") of
                                                                                                                        true -> xac_take_str(A, Rest, Opts, "verify-bin");
                                                                                                                        false -> case (A =:= "--trace") of
                                                                                                                            true -> xac_take_str(A, Rest, Opts, "trace");
                                                                                                                            false -> case (A =:= "--json") of
                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "json", true));
                                                                                                                                false -> case (A =:= "--setup-git-diff") of
                                                                                                                                    true -> xac_take_git_diff(Rest, Opts);
                                                                                                                                    false -> case (A =:= "--dry-run") of
                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "dry-run", true));
                                                                                                                                        false -> case (A =:= "--check-contracts") of
                                                                                                                                            true -> xac_parse_args_loop(Rest, al_put(Opts, "check-contracts", true));
                                                                                                                                            false -> case (A =:= "--no-typecheck") of
                                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "no-typecheck", true));
                                                                                                                                                false -> case (A =:= "--strict-types") of
                                                                                                                                                    true -> xac_parse_args_loop(Rest, al_put(Opts, "strict-types", true));
                                                                                                                                                    false -> case (A =:= "--caps") of
                                                                                                                                                        true -> xac_take_caps(Rest, Opts);
                                                                                                                                                        false -> case (A =:= "--acr") of
                                                                                                                                                            true -> xac_parse_args_loop(Rest, al_put(al_put(Opts, "acr", true), "runtime-set", true));
                                                                                                                                                            false -> case (A =:= "--runtime") of
                                                                                                                                                                true -> xac_take_runtime(Rest, Opts);
                                                                                                                                                                false -> case al_truthy(xac_starts_with_p(A, "--runtime=")) of
                                                                                                                                                                    true -> xac_set_runtime(al_sub(A, 10, al_len(A)), Rest, Opts);
                                                                                                                                                                    false -> case (A =:= "--acr-coop") of
                                                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "acr-coop", true));
                                                                                                                                                                        false -> case (A =:= "--acr-rt-qos") of
                                                                                                                                                                            true -> xac_parse_args_loop(Rest, al_put(Opts, "acr-rt-qos", true));
                                                                                                                                                                            false -> case (A =:= "--acr-workers") of
                                                                                                                                                                                true -> xac_take_acr_workers(Rest, Opts);
                                                                                                                                                                                false -> case al_truthy(xac_starts_with_p(A, "--acr-workers=")) of
                                                                                                                                                                                    true -> xac_set_acr_workers(al_sub(A, 14, al_len(A)), Rest, Opts);
                                                                                                                                                                                    false -> case (A =:= "--no-actor-fastpath") of
                                                                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "no-actor-fastpath", true));
                                                                                                                                                                                        false -> case (A =:= "--target") of
                                                                                                                                                                                            true -> xac_take_target(Rest, Opts);
                                                                                                                                                                                            false -> case (A =:= "--a64-lse") of
                                                                                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "a64-lse", true));
                                                                                                                                                                                                false -> case ((A =:= "--bin") orelse (A =:= "--out-elf")) of
                                                                                                                                                                                                    true -> xac_take_str(A, Rest, Opts, "bin");
                                                                                                                                                                                                    false -> case (A =:= "--out-obj") of
                                                                                                                                                                                                        true -> xac_take_str(A, Rest, Opts, "out-obj");
                                                                                                                                                                                                        false -> case (A =:= "--lib") of
                                                                                                                                                                                                            true -> xac_parse_args_loop(Rest, al_put(Opts, "lib", true));
                                                                                                                                                                                                            false -> case (A =:= "--lib-prefix") of
                                                                                                                                                                                                                true -> xac_take_lib_prefix(Rest, Opts);
                                                                                                                                                                                                                false -> case (A =:= "--emit-header") of
                                                                                                                                                                                                                    true -> xac_take_str(A, Rest, Opts, "emit-header");
                                                                                                                                                                                                                    false -> case (A =:= "--emit-modulemap") of
                                                                                                                                                                                                                        true -> xac_take_str(A, Rest, Opts, "emit-modulemap");
                                                                                                                                                                                                                        false -> case (A =:= "--android-api") of
                                                                                                                                                                                                                            true -> xac_take_android_api(Rest, Opts);
                                                                                                                                                                                                                            false -> case (A =:= "--minos") of
                                                                                                                                                                                                                                true -> xac_take_apple_ver(A, Rest, Opts, "minos");
                                                                                                                                                                                                                                false -> case (A =:= "--sdk-version") of
                                                                                                                                                                                                                                    true -> xac_take_apple_ver(A, Rest, Opts, "sdk-version");
                                                                                                                                                                                                                                    false -> case (A =:= "--link-exe") of
                                                                                                                                                                                                                                        true -> xac_take_str(A, Rest, Opts, "link-exe");
                                                                                                                                                                                                                                        false -> case (A =:= "--link-shared") of
                                                                                                                                                                                                                                            true -> xac_take_str(A, Rest, Opts, "link-shared");
                                                                                                                                                                                                                                            false -> case (A =:= "--link-staticlib") of
                                                                                                                                                                                                                                                true -> xac_take_str(A, Rest, Opts, "link-staticlib");
                                                                                                                                                                                                                                                false -> case (A =:= "--link-lib") of
                                                                                                                                                                                                                                                    true -> xac_take_link_arg(A, Rest, Opts, "link-libs-rev");
                                                                                                                                                                                                                                                    false -> case (A =:= "--link-dir") of
                                                                                                                                                                                                                                                        true -> xac_take_link_arg(A, Rest, Opts, "link-dirs-rev");
                                                                                                                                                                                                                                                        false -> case ((A =:= "--native-compiler") orelse (A =:= "--compiler")) of
                                                                                                                                                                                                                                                            true -> xac_take_str(A, Rest, Opts, "compiler");
                                                                                                                                                                                                                                                            false -> case (A =:= "--xao-cache") of
                                                                                                                                                                                                                                                                true -> xac_take_str(A, Rest, Opts, "xao-cache");
                                                                                                                                                                                                                                                                false -> case (A =:= "--auto-xao") of
                                                                                                                                                                                                                                                                    true -> xac_parse_args_loop(Rest, al_put(Opts, "auto-xao", true));
                                                                                                                                                                                                                                                                    false -> case (A =:= "--lib-dir") of
                                                                                                                                                                                                                                                                        true -> xac_take_str(A, Rest, Opts, "lib-dir");
                                                                                                                                                                                                                                                                        false -> case (A =:= "--xao-linker") of
                                                                                                                                                                                                                                                                            true -> xac_take_str(A, Rest, Opts, "xao-linker");
                                                                                                                                                                                                                                                                            false -> case (A =:= "--workers") of
                                                                                                                                                                                                                                                                                true -> xac_take_uint(A, Rest, Opts, "workers");
                                                                                                                                                                                                                                                                                false -> case ((A =:= "--run") orelse (A =:= "--call")) of
                                                                                                                                                                                                                                                                                    true -> xac_take_str(A, Rest, Opts, "run");
                                                                                                                                                                                                                                                                                    false -> case (A =:= "--args") of
                                                                                                                                                                                                                                                                                        true -> xac_take_str(A, Rest, Opts, "args");
                                                                                                                                                                                                                                                                                        false -> case (A =:= "--file-arg") of
                                                                                                                                                                                                                                                                                            true -> xac_take_str(A, Rest, Opts, "file-arg");
                                                                                                                                                                                                                                                                                            false -> case (A =:= "--aln-file-arg") of
                                                                                                                                                                                                                                                                                                true -> xac_take_str(A, Rest, Opts, "aln-file-arg");
                                                                                                                                                                                                                                                                                                false -> case (A =:= "--raw") of
                                                                                                                                                                                                                                                                                                    true -> xac_parse_args_loop(Rest, al_put(Opts, "raw", true));
                                                                                                                                                                                                                                                                                                    false -> case (A =:= "--format-program") of
                                                                                                                                                                                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "format-program", true));
                                                                                                                                                                                                                                                                                                        false -> case (A =:= "--bench") of
                                                                                                                                                                                                                                                                                                            true -> xac_take_uint(A, Rest, Opts, "bench");
                                                                                                                                                                                                                                                                                                            false -> case (A =:= "--gc-stats") of
                                                                                                                                                                                                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "gc-stats", true));
                                                                                                                                                                                                                                                                                                                false -> case (A =:= "--gc-size") of
                                                                                                                                                                                                                                                                                                                    true -> xac_take_gc_size(A, Rest, Opts);
                                                                                                                                                                                                                                                                                                                    false -> case (A =:= "--opt") of
                                                                                                                                                                                                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "opt", true));
                                                                                                                                                                                                                                                                                                                        false -> case (A =:= "--opt-laws") of
                                                                                                                                                                                                                                                                                                                            true -> xac_take_str(A, Rest, Opts, "opt-laws");
                                                                                                                                                                                                                                                                                                                            false -> case (A =:= "--opt-stats") of
                                                                                                                                                                                                                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "opt-stats", true));
                                                                                                                                                                                                                                                                                                                                false -> case (A =:= "--opt-bin") of
                                                                                                                                                                                                                                                                                                                                    true -> xac_take_str(A, Rest, Opts, "opt-bin");
                                                                                                                                                                                                                                                                                                                                    false -> case (A =:= "--lean") of
                                                                                                                                                                                                                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "lean", true));
                                                                                                                                                                                                                                                                                                                                        false -> case ((A =:= "--lean-out") orelse (A =:= "--out")) of
                                                                                                                                                                                                                                                                                                                                            true -> xac_take_str(A, Rest, al_put(Opts, "lean-out-flag", A), "lean-out");
                                                                                                                                                                                                                                                                                                                                            false -> case ((A =:= "--lean-module") orelse (A =:= "--module")) of
                                                                                                                                                                                                                                                                                                                                                true -> xac_take_str(A, Rest, Opts, "lean-module");
                                                                                                                                                                                                                                                                                                                                                false -> case (A =:= "--lean-bin") of
                                                                                                                                                                                                                                                                                                                                                    true -> xac_take_str(A, Rest, Opts, "lean-bin");
                                                                                                                                                                                                                                                                                                                                                    false -> case (A =:= "--render") of
                                                                                                                                                                                                                                                                                                                                                        true -> xac_take_render(Rest, Opts);
                                                                                                                                                                                                                                                                                                                                                        false -> case (A =:= "--render-bin") of
                                                                                                                                                                                                                                                                                                                                                            true -> xac_take_str(A, Rest, Opts, "render-bin");
                                                                                                                                                                                                                                                                                                                                                            false -> case (A =:= "--annotate") of
                                                                                                                                                                                                                                                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "annotate", true));
                                                                                                                                                                                                                                                                                                                                                                false -> case (A =:= "--render-out") of
                                                                                                                                                                                                                                                                                                                                                                    true -> xac_take_str(A, Rest, al_put(Opts, "lean-out-flag", A), "lean-out");
                                                                                                                                                                                                                                                                                                                                                                    false -> case (A =:= "--fmt") of
                                                                                                                                                                                                                                                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "fmt", true));
                                                                                                                                                                                                                                                                                                                                                                        false -> case ((A =:= "--fmt-in-place") orelse (A =:= "-i")) of
                                                                                                                                                                                                                                                                                                                                                                            true -> xac_parse_args_loop(Rest, al_put(al_put(Opts, "fmt", true), "fmt-in-place", true));
                                                                                                                                                                                                                                                                                                                                                                            false -> case (A =:= "--fmt-check") of
                                                                                                                                                                                                                                                                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(al_put(Opts, "fmt", true), "fmt-check", true));
                                                                                                                                                                                                                                                                                                                                                                                false -> case (A =:= "--fmt-bin") of
                                                                                                                                                                                                                                                                                                                                                                                    true -> xac_take_str(A, Rest, Opts, "fmt-bin");
                                                                                                                                                                                                                                                                                                                                                                                    false -> case (A =:= "--no-letstar") of
                                                                                                                                                                                                                                                                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "no-letstar", true));
                                                                                                                                                                                                                                                                                                                                                                                        false -> case (A =:= "--no-thread") of
                                                                                                                                                                                                                                                                                                                                                                                            true -> xac_parse_args_loop(Rest, al_put(Opts, "no-thread", true));
                                                                                                                                                                                                                                                                                                                                                                                            false -> case (A =:= "--no-cond") of
                                                                                                                                                                                                                                                                                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(Opts, "no-cond", true));
                                                                                                                                                                                                                                                                                                                                                                                                false -> case (A =:= "--no-and") of
                                                                                                                                                                                                                                                                                                                                                                                                    true -> xac_parse_args_loop(Rest, al_put(Opts, "no-and", true));
                                                                                                                                                                                                                                                                                                                                                                                                    false -> case (A =:= "--stats") of
                                                                                                                                                                                                                                                                                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(Opts, "stats", true));
                                                                                                                                                                                                                                                                                                                                                                                                        false -> case (A =:= "--shake") of
                                                                                                                                                                                                                                                                                                                                                                                                            true -> xac_parse_args_loop(Rest, al_put(al_put(Opts, "shake", true), "no-shake", nil));
                                                                                                                                                                                                                                                                                                                                                                                                            false -> case (A =:= "--no-shake") of
                                                                                                                                                                                                                                                                                                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(al_put(Opts, "shake", nil), "no-shake", true));
                                                                                                                                                                                                                                                                                                                                                                                                                false -> case ((A =:= "-O2") orelse (A =:= "--O2")) of
                                                                                                                                                                                                                                                                                                                                                                                                                    true -> xac_parse_args_loop(Rest, al_put(Opts, "o2", true));
                                                                                                                                                                                                                                                                                                                                                                                                                    false -> case ((A =:= "-O1") orelse (A =:= "--O1")) of
                                                                                                                                                                                                                                                                                                                                                                                                                        true -> xac_parse_args_loop(Rest, al_put(al_put(Opts, "o2", nil), "o1-set", true));
                                                                                                                                                                                                                                                                                                                                                                                                                        false -> case (A =:= "--profile") of
                                                                                                                                                                                                                                                                                                                                                                                                                            true -> xac_parse_args_loop(Rest, al_put(Opts, "profile", true));
                                                                                                                                                                                                                                                                                                                                                                                                                            false -> case (A =:= "--profile-json") of
                                                                                                                                                                                                                                                                                                                                                                                                                                true -> xac_parse_args_loop(Rest, al_put(al_put(Opts, "profile", true), "profile-json", true));
                                                                                                                                                                                                                                                                                                                                                                                                                                false -> case (A =:= "--") of
                                                                                                                                                                                                                                                                                                                                                                                                                                    true -> case (Rest =:= nil orelse Rest =:= []) of
                                                                                                                                                                                                                                                                                                                                                                                                                                        true -> al_cons(true, Opts);
                                                                                                                                                                                                                                                                                                                                                                                                                                        false -> al_cons(nil, ("arguments after -- are not supported (they would be silently ignored): " ++ al_car(Rest) ++ " (use --args for function arguments)"))
                                                                                                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                                                                                                    false -> al_cons(nil, ("unknown argument: " ++ A))
                                                                                                                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                end
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                                end
                                                                                                                                                                                                            end
                                                                                                                                                                                                        end
                                                                                                                                                                                                    end
                                                                                                                                                                                                end
                                                                                                                                                                                            end
                                                                                                                                                                                        end
                                                                                                                                                                                    end
                                                                                                                                                                                end
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Return true when a numeric option string parses to a strictly positive integer.
% -spec xac_pos_uint_str(any()) -> boolean().
xac_pos_uint_str(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false ->
            V = xac_parse_uint(S),
            ((not (V =:= nil orelse V =:= [])) andalso (V > 0))
    end.

%% Prepend a flag/value pair onto a reversed argv accumulator when val is non-nil.
% -spec xac_push_opt_kv(xac_strlist(), string(), any()) -> xac_strlist().
xac_push_opt_kv(Rev, Flag, Val) ->
    case (Val =:= nil orelse Val =:= []) of
        true -> Rev;
        false -> [Val | al_cons(Flag, Rev)]
    end.

%% Prepend a boolean flag onto a reversed argv accumulator when enabled.
% -spec xac_push_opt_flag(xac_strlist(), string(), any()) -> xac_strlist().
xac_push_opt_flag(Rev, Flag, On) ->
    case (On =:= nil orelse On =:= []) of
        true -> Rev;
        false -> al_cons(Flag, Rev)
    end.

%% Append execution-time flags (--args, --file-arg, --bench, GC, profiling) to a compiled binary command.
% -spec xac_append_run_flags(xac_strlist(), xac_opts()) -> xac_strlist().
xac_append_run_flags(BaseCmd, Opts) ->
    R0 = lists:reverse(BaseCmd),
    R1 = xac_push_opt_kv(R0, "--args", maps:get("args", Opts, nil)),
    R2 = xac_push_opt_kv(R1, "--file-arg", maps:get("file-arg", Opts, nil)),
    R3 = xac_push_opt_kv(R2, "--aln-file-arg", maps:get("aln-file-arg", Opts, nil)),
    R4 = xac_push_opt_flag(R3, "--raw", maps:get("raw", Opts, nil)),
    R5 = xac_push_opt_flag(R4, "--format-program", maps:get("format-program", Opts, nil)),
    BenchS = maps:get("bench", Opts, nil),
    R6 = case al_truthy(xac_pos_uint_str(BenchS)) of
        true -> xac_push_opt_kv(R5, "--bench", BenchS);
        false -> R5
    end,
    R7 = xac_push_opt_flag(R6, "--gc-stats", maps:get("gc-stats", Opts, nil)),
    GcszS = maps:get("gc-size", Opts, nil),
    R8 = case al_truthy(xac_pos_uint_str(GcszS)) of
        true -> xac_push_opt_kv(R7, "--gc-size", GcszS);
        false -> R7
    end,
    R9 = case al_truthy(maps:get("profile-json", Opts, nil)) of
        true -> xac_push_opt_flag(R8, "--profile-json", true);
        false -> case al_truthy(maps:get("profile", Opts, nil)) of
            true -> xac_push_opt_flag(R8, "--profile", true);
            false -> R8
        end
    end,
    lists:reverse(R9).

%% Return the compiler module names in Makefile COMPILER_MODULES order for --assemble.
% -spec xac_compiler_modules() -> xac_strlist().
xac_compiler_modules() ->
    [
        "xa_ir_asm.aln",
        "xa_ir_asm_enc.aln",
        "xa_obj_elf.aln",
        "xa_obj_macho.aln",
        "xa_obj_coff.aln",
        "xa_obj_wasm.aln",
        "xa_stdlib.aln",
        "xa_stdlib_embed.aln",
        "xa_air.aln",
        "xa_air_fmt.aln",
        "xa_air_verify.aln",
        "xa_air_selftest.aln",
        "xa_air_lower.aln",
        "xa_ffi_abi.aln",
        "xa_air_rt.aln",
        "xa_air_rt_expand.aln",
        "xa_air_rt_core.aln",
        "xa_air_rt_core_str.aln",
        "xa_air_rt_link.aln",
        "xa_air_rt_pal.aln",
        "xa_air_rt_pal_ffi.aln",
        "xa_air_rt_pal_lib.aln",
        "xa_air_rt_pal_win.aln",
        "xa_air_rt_w1_num.aln",
        "xa_air_rt_w1_num_big.aln",
        "xa_air_rt_w1_data.aln",
        "xa_air_rt_w1_data_hamt_a.aln",
        "xa_air_rt_w1_data_hamt_b.aln",
        "xa_air_rt_w1_data_str.aln",
        "xa_air_rt_w1_data_pvec.aln",
        "xa_air_rt_w1_data_bytes.aln",
        "xa_air_rt_w1_data_poly.aln",
        "xa_air_rt_w1_sys.aln",
        "xa_air_rt_w1_fd.aln",
        "xa_air_rt_w2_sb.aln",
        "xa_air_rt_w2_sb_iso.aln",
        "xa_air_rt_w2_par.aln",
        "xa_air_rt_w2_par_lock.aln",
        "xa_air_rt_w2_par_pool.aln",
        "xa_air_rt_w2_par_tcp.aln",
        "xa_air_rt_x64_tmpl.aln",
        "xa_air_rt_x64_tmpl_core.aln",
        "xa_air_rt_x64_tmpl_num.aln",
        "xa_air_rt_x64_tmpl_data.aln",
        "xa_air_rt_x64_tmpl_sys.aln",
        "xa_air_rt_x64_tmpl_sb.aln",
        "xa_air_rt_x64_tmpl_par.aln",
        "xa_air_rt_x64_tmpl_pal.aln",
        "xa_air_opt.aln",
        "xa_air_opt_airh.aln",
        "xa_air_opt_airl_a.aln",
        "xa_air_opt_airl_b.aln",
        "xa_air_opt_selftest.aln",
        "xa_air_ra.aln",
        "xa_air_ra_live.aln",
        "xa_air_ra_alloc.aln",
        "xa_air_ra_emit.aln",
        "xa_be_x64.aln",
        "xa_be_a64.aln",
        "xa_be_a64_asm_a.aln",
        "xa_be_a64_asm_b.aln",
        "xa_be_a64_elf.aln",
        "xa_be_a64_abi.aln",
        "xa_be_a64_isel_a.aln",
        "xa_be_a64_isel_b.aln",
        "xa_be_a64_term.aln",
        "xa_be_a64_api_a.aln",
        "xa_be_a64_api_b.aln",
        "xa_be_a64_prog_a.aln",
        "xa_be_a64_prog_b.aln",
        "xa_be_a64_selftest_a.aln",
        "xa_be_a64_selftest_b.aln",
        "xa_be_wasm.aln",
        "xa_be_wasm_isel.aln",
        "xa_comp_mac.aln",
        "xa_comp_traits.aln",
        "xa_comp_types.aln",
        "xa_comp_o2.aln",
        "xa_comp_o2_rewrite.aln",
        "xa_comp_o2_fbip.aln",
        "xa_comp_o2_noalloc.aln",
        "xa_comp_caps.aln",
        "xa_comp_mod.aln",
        "xa_comp_modscope.aln",
        "xa_acr_driver.aln",
        "xa_acr_x64_switch.aln",
        "xa_acr_a64_switch.aln",
        "xa_acr_links.aln",
        "xa_acr_runtime.aln",
        "xa_acr_runtime_core.aln",
        "xa_acr_runtime_sched.aln",
        "xa_acr_dirty_io.aln",
        "xa_acr_dirty_io_pool.aln",
        "xa_acr_reactor.aln",
        "xa_acr_par.aln",
        "xa_acr_pass.aln",
        "xa_acr_compile.aln",
        "xa_acr_compile_a64.aln"
    ].

%% Read all compiler module files in order, inserting newline separators and verifying each exists.
% !caps: (!fs-ro !try)
% -spec xac_read_modules_loop(string(), xac_strlist(), boolean(), xac_strlist()) -> xac_result(any()).
xac_read_modules_loop(Dir, Mods, First, AccRev) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> al_cons(true, lists:reverse(AccRev));
        false ->
            Mfile = al_car(Mods),
            Mpath = xac_path_join(Dir, Mfile),
            case (not al_truthy(xac_regular_file_p(Mpath))) of
                true -> al_cons(nil, ("missing compiler module: " ++ Mpath));
                false ->
                    Txt = read_file(Mpath),
                    Acc1 = case al_truthy(First) of
                        true -> AccRev;
                        false -> al_cons("\n", AccRev)
                    end,
                    Acc2 = al_cons(Txt, Acc1),
                    Rem = al_cdr(Mods),
                    case (Rem =:= nil orelse Rem =:= []) of
                        true ->
                            N = al_len(Txt),
                            Acc3 = case ((N > 0) andalso (al_at(Txt, -1) =:= 10)) of
                                true -> Acc2;
                                false -> al_cons("\n", Acc2)
                            end,
                            al_cons(true, lists:reverse(Acc3));
                        false -> xac_read_modules_loop(Dir, Rem, nil, Acc2)
                    end
            end
    end.

%% Concatenate modular compiler sources and atomically publish xa_compiler_all.aln via temp-file rename.
% !caps: (!io !fs !exec !try)
% -spec xac_do_assemble(string(), xac_opts(), boolean(), integer()) -> integer().
xac_do_assemble(Dir, Opts, EmitOk, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "assemble", e, 1, T0)),
        (parts(xac_read_modules_loop(Dir, xac_compiler_modules(), true, nil)))(),
        [begin
            Prog = bytes_concat(parts),
            OutPath = xac_path_join(Dir, "xa_compiler_all.aln"),
            Script = ("set -eu; PATH=/usr/bin:/bin; " ++ xac_sh_portable_fns() ++ "t=$(mktemp -- \"$1/.xa_compiler_all.XXXXXXXX\"); " ++ "trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; chmod -- 644 \"$t\"; " ++ "mv_t \"$t\" \"$2\""),
            Run = sys_exec(["/bin/sh", "-c", Script, "_", Dir, OutPath], Prog),
            case (not (al_car(Run) =:= 0)) of
                true -> xac_err_opts(Opts, "assemble", "failed to publish assembled compiler source", 1, T0);
                false ->
                    case al_truthy(EmitOk) of
                        true ->
                            T1 = sys_time_ns(),
                            Ms = xac_format_ms((T1 - T0)),
                            case al_truthy(maps:get("json", Opts, nil)) of
                                true ->
                                    print(
                                        bytes_concat(
                                            [
                                                "{\"ok\":true,\"stage\":\"assemble\",\"out\":",
                                                xac_json_str(OutPath),
                                                ",\"bytes\":",
                                                al_str(al_len(Prog)),
                                                ",\"ms\":",
                                                Ms,
                                                "}"
                                            ]
                                        )
                                    );
                                false -> print(("Assembled " ++ al_str(al_len(xac_compiler_modules())) ++ " modules -> " ++ OutPath ++ " (" ++ al_str(al_len(Prog)) ++ " B) in " ++ Ms ++ " ms"))
                            end;
                        false -> nil
                    end,
                    0
            end
        end]
    ).

%% Resolve and ownership/mode-verify (0700, non-symlink) the background compile daemon directory.
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_daemon_dir(xac_opts(), boolean()) -> xac_result(string()).
xac_resolve_daemon_dir(Opts, CreateP) ->
    D = maps:get("daemon-dir", Opts, nil),
    Xdg = case (D =:= nil orelse D =:= []) of
        true -> xac_getenv("XDG_RUNTIME_DIR");
        false -> nil
    end,
    XdgNe = ((not (Xdg =:= nil orelse Xdg =:= [])) andalso (al_len(Xdg) > 0)),
    case ((not (D =:= nil orelse D =:= [])) andalso
        ((al_len(D) =:= 0) orelse al_truthy(xac_has_bad_path_ctrl_p(D)))) of
        true -> al_cons(nil, "invalid --daemon-dir path");
        false -> case ((not (D =:= nil orelse D =:= [])) andalso (not al_null(xac_path_symlink_hit(D)))) of
            true -> al_cons(nil, ("Security error: refusing symlinked --daemon-dir path: " ++ xac_path_symlink_hit(D)));
            false -> case (al_truthy(XdgNe) andalso al_truthy(xac_has_bad_path_ctrl_p(Xdg))) of
                true -> al_cons(nil, "invalid XDG_RUNTIME_DIR path");
                false -> case (al_truthy(XdgNe) andalso (not al_null(xac_path_symlink_hit(Xdg)))) of
                    true -> al_cons(nil, ("Security error: refusing symlinked daemon runtime directory: " ++ xac_path_symlink_hit(Xdg)));
                    false -> ShPfx = (xac_sh_portable_fns() ++ "chk_pfx() { p=\"$1\"; " ++ "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " ++ "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " ++ "cur=\"/\"; p=\"${p#/}\"; " ++ "while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " ++ "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " ++ "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " ++ "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; " ++ "while [ \"${#d}\" -gt 1 ]; do case \"$d\" in */) d=\"${d%/}\";; *) break;; esac; done; " ++ "chk_pfx \"$d\" || exit 1; "),
                    ShDef = "PATH=/usr/bin:/bin; d=\"${XDG_RUNTIME_DIR:-/tmp}/alien_daemon_$(id -u)\"",
                    ShChk = case al_truthy(CreateP) of
                        true -> (ShPfx ++ "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; [ \"$ow\" = \"$me\" ] || exit 1; else (umask 077 && mkdir -p -- \"$d\") || exit 1; chk_pfx \"$d\" || exit 1; [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; fi; cm_d 0700 \"$d\" || exit 1; [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$(id -u):700\" ] || exit 1; printf %s \"$d\"");
                        false -> (ShPfx ++ "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; fi; printf %s \"$d\"")
                    end,
                    Ex = case (D =:= nil orelse D =:= []) of
                        true -> sys_exec(["/bin/sh", "-c", (ShDef ++ "; " ++ ShChk)], "");
                        false ->
                            sys_exec(
                                ["/bin/sh", "-c", ("PATH=/usr/bin:/bin; d=\"$1\"; [ -n \"$d\" ] || exit 1; " ++ ShChk), "_", D],
                                ""
                            )
                    end,
                    Rc = al_nth(0, Ex),
                    Out = al_nth(1, Ex),
                    case ((Rc =:= 0) andalso (al_len(Out) > 0)) of
                        true ->
                            Cwd = case al_truthy(xac_abs_path_p(Out)) of
                                true -> nil;
                                false -> xac_current_dir()
                            end,
                            case (al_truthy(xac_abs_path_p(Out)) orelse al_truthy(Cwd)) of
                                true -> al_cons(true, xac_caller_path(Cwd, Out));
                                false -> al_cons(nil, "could not resolve daemon directory")
                            end;
                        false -> al_cons(nil, "untrusted or inaccessible daemon directory")
                    end
                end
            end
        end
    end.

%% Classify the daemon AF_UNIX socket path as ok, missing, or untrusted based on owner and non-symlink checks.
% !caps: !exec
% -spec xac_check_daemon_sock(string(), string()) -> string().
xac_check_daemon_sock(Ddir, Sock) ->
    ShCmd = ("PATH=/usr/bin:/bin; " ++ xac_sh_portable_fns() ++ "if [ -e \"$2\" ] || [ -L \"$2\" ]; then [ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -S \"$2\" ] && [ ! -L \"$2\" ] || exit 2; me=$(id -u); owners=$(st '%u' -- \"$1\" \"$2\" 2>/dev/null) || exit 2; [ \"$owners\" = \"$me\n$me\" ] || exit 2; exit 0; fi; exit 1"),
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Ddir, Sock], ""),
    Rc = al_nth(0, Ex),
    case (Rc =:= 0) of
        true -> "ok";
        false -> case (Rc =:= 1) of
            true -> "missing";
            false -> "untrusted"
        end
    end.

%% Resolve the client endpoint without a shell, keeping the managed start/stop path separate.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_daemon_client_dir(xac_opts(), string()) -> xac_result(string()).
xac_daemon_client_dir(Opts, Uid) ->
    Explicit = maps:get("daemon-dir", Opts, nil),
    Xdg = case al_truthy(Explicit) of
        true -> nil;
        false -> xac_getenv("XDG_RUNTIME_DIR")
    end,
    Runtime = case (al_truthy(Xdg) andalso (al_len(Xdg) > 0)) of
        true -> Xdg;
        false -> nil
    end,
    Raw = case Explicit of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xac_path_join(
                case Runtime of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> "/tmp" end,
                ("alien_daemon_" ++ Uid)
            )
    end,
    case (al_truthy(Explicit) andalso
        ((al_len(Explicit) =:= 0) orelse al_truthy(xac_has_bad_path_ctrl_p(Explicit)))) of
        true -> al_cons(nil, "invalid --daemon-dir path");
        false -> case (al_truthy(Runtime) andalso al_truthy(xac_has_bad_path_ctrl_p(Runtime))) of
            true -> al_cons(nil, "invalid XDG_RUNTIME_DIR path");
            false -> XdgLink = case al_truthy(Runtime) of
                true -> xac_path_symlink_hit(Runtime);
                false -> nil
            end,
            Link = case al_truthy(XdgLink) of
                true -> nil;
                false -> xac_path_symlink_hit(Raw)
            end,
            Cwd = case al_truthy(xac_abs_path_p(Raw)) of
                true -> nil;
                false -> xac_current_dir()
            end,
            case al_truthy(XdgLink) of
                true -> al_cons(nil, ("Security error: refusing symlinked daemon runtime directory: " ++ XdgLink));
                false -> case al_truthy(Link) of
                    true -> al_cons(nil, case al_truthy(Explicit) of
    true -> ("Security error: refusing symlinked --daemon-dir path: " ++ Link);
    false -> "untrusted or inaccessible daemon directory"
end);
                    false -> case (al_truthy(Cwd) orelse al_truthy(xac_abs_path_p(Raw))) of
                        true -> al_cons(true, xac_caller_path(Cwd, xac_strip_trailing_slashes(Raw)));
                        false -> al_cons(nil, "could not resolve daemon directory")
                    end
                end
            end
        end
    end.

%% Fetch ownership, socket mode and the compiler identity in one no-follow stat batch.
%% sys-lstat lacks uid/dev/ino; canonicalize only the compiler, never the endpoint entries.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_daemon_client_endpoint(xac_opts(), any()) -> xac_result(any()).
xac_daemon_client_endpoint(Opts, Compiler) ->
    Uid = case xac_proc_euid() of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                R = sys_exec(["/usr/bin/id", "-u"], ""),
                case (al_car(R) =:= 0) of
                    true -> xac_trim(al_car(al_cdr(R)));
                    false -> nil
                end
            end
    end,
    Comp = case al_truthy(Compiler) of
        true -> xac_realpath(Compiler);
        false -> nil
    end,
    case ((Uid =:= nil orelse Uid =:= []) orelse
        (al_truthy(Compiler) andalso (Comp =:= nil orelse Comp =:= []))) of
        true -> al_cons(nil, "could not determine daemon client identity");
        false ->
            xac_let_ok(
                (dir(xac_daemon_client_dir(Opts, Uid)))(),
                [begin
                    Sock = xac_path_join(dir, "alien.sock"),
                    Paths = case al_truthy(Comp) of
                        true -> [dir, Sock, Comp];
                        false -> [dir, Sock]
                    end,
                    Res = sys_exec((["/usr/bin/stat", "-c", "%u:%f:%d:%i:%s:%Y", "--"] ++ Paths), ""),
                    Out = al_car(al_cdr(Res)),
                    Nl1 = bytes_find_byte(Out, 0, 10),
                    Nl2 = case (Nl1 < 0) of
                        true -> -1;
                        false -> bytes_find_byte(Out, al_wrap((Nl1 + 1)), 10)
                    end,
                    case ((Nl1 < 0) orelse (not al_truthy(string_eq_at(Out, 0, (Uid ++ ":41c0:"))))) of
                        true -> al_cons(nil, case al_null(xac_try_lstat(dir)) of
                    true -> "daemon not running";
                    false -> "untrusted or inaccessible daemon directory"
                end);
                        false -> case ((Nl2 < 0) orelse (not al_truthy(string_eq_at(Out, al_wrap((Nl1 + 1)), (Uid ++ ":c180:"))))) of
                            true -> al_cons(nil, case al_null(xac_try_lstat(Sock)) of
                    true -> "daemon not running";
                    false -> "untrusted daemon socket ownership or symlink"
                end);
                            false -> case (not (al_car(Res) =:= 0)) of
                                true -> al_cons(nil, "could not fingerprint compiler");
                                false -> case (Comp =:= nil orelse Comp =:= []) of
                                    true -> [true | [Sock]];
                                    false -> OwnerEnd = bytes_find_byte(Out, al_wrap((Nl2 + 1)), 58),
                                    ModeEnd = case (OwnerEnd < 0) of
                                        true -> -1;
                                        false -> bytes_find_byte(Out, al_wrap((OwnerEnd + 1)), 58)
                                    end,
                                    End = al_wrap((al_len(Out) - 1)),
                                    case ((OwnerEnd >= 0) andalso
                                        (ModeEnd >= 0) andalso
                                        (al_wrap((ModeEnd + 1)) < End) andalso
                                        (al_at(Out, End) =:= 10)) of
                                        true -> [true | al_cons(Sock, al_sub(Out, al_wrap((ModeEnd + 1)), End))];
                                        false -> al_cons(nil, "could not fingerprint compiler")
                                    end
                                end
                            end
                        end
                    end
                end]
            )
    end.

%% Read a numeric daemon PID only from a regular, non-symlink, user-owned pidfile.
% !caps: !exec
% -spec xac_read_trusted_pid(string()) -> string().
xac_read_trusted_pid(Pidfile) ->
    ShCmd = ("PATH=/usr/bin:/bin; " ++ xac_sh_portable_fns() ++ "[ -f \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u' \"$1\" 2>/dev/null)\" = \"$(id -u)\" ] && cat \"$1\""),
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Pidfile], ""),
    Rc = al_nth(0, Ex),
    Raw = xac_trim(al_nth(1, Ex)),
    Pv = xac_parse_uint(Raw),
    case ((Rc =:= 0) andalso (not (Pv =:= nil orelse Pv =:= []))) of
        true -> Raw;
        false -> "0"
    end.

%% Invoke the native compiler's one-shot --compile-daemon mode with optional --daemon-input batch stdin.
% !caps: (!io !fs !exec !try)
% -spec xac_do_daemon(xac_opts(), string(), integer()) -> integer().
xac_do_daemon(Opts, SelfDir, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "compile-daemon", e, 1, T0)),
        (compiler(xac_resolve_compiler(Opts, SelfDir)))(),
        [begin
            DinPath = maps:get("daemon-input", Opts, nil),
            case ((not (DinPath =:= nil orelse DinPath =:= [])) andalso
                (not al_truthy(xac_regular_file_p(DinPath)))) of
                true -> xac_err_opts(Opts, "compile-daemon", ("daemon input file not found: " ++ DinPath), 1, T0);
                false ->
                    InStr = case (DinPath =:= nil orelse DinPath =:= []) of
                        true -> "";
                        false -> read_file(DinPath)
                    end,
                    R0 = ["--compile-daemon", compiler],
                    R1 = xac_push_opt_flag(R0, "--gc-stats", maps:get("gc-stats", Opts, nil)),
                    GcszS = maps:get("gc-size", Opts, nil),
                    R2 = case al_truthy(xac_pos_uint_str(GcszS)) of
                        true -> xac_push_opt_kv(R1, "--gc-size", GcszS);
                        false -> R1
                    end,
                    R3 = xac_push_opt_flag(R2, "--no-typecheck", maps:get("no-typecheck", Opts, nil)),
                    R4 = xac_push_opt_flag(R3, "--strict-types", maps:get("strict-types", Opts, nil)),
                    Cmd = lists:reverse(R4),
                    Ex = sys_exec(Cmd, InStr),
                    Rc = al_nth(0, Ex),
                    Out = al_nth(1, Ex),
                    Err = al_nth(2, Ex),
                    Nrc = xac_norm_rc(Rc),
                    case al_truthy(maps:get("json", Opts, nil)) of
                        true ->
                            case (Rc =:= 0) of
                                true ->
                                    print(
                                        bytes_concat(
                                            [
                                                "{\"ok\":true,\"stage\":\"compile-daemon\",\"stdout\":",
                                                xac_json_str(Out),
                                                ",\"stderr\":",
                                                xac_json_str(Err),
                                                ",\"rc\":0,\"ms\":",
                                                xac_format_ms((sys_time_ns() - T0)),
                                                "}"
                                            ]
                                        )
                                    ),
                                    0;
                                false -> xac_emit_json_err("compile-daemon", xac_pick_err_msg(Out, Err, "compile-daemon failed"), Nrc, T0)
                            end;
                        false ->
                            xac_forward_io(Out, Err),
                            case ((DinPath =:= nil orelse DinPath =:= []) andalso (Rc =:= 0) andalso (al_len(Out) =:= 0)) of
                                true -> xac_write_stderr("Note: --compile-daemon invoked with empty stdin; pass --daemon-input <file> for batch requests.\n");
                                false -> nil
                            end,
                            Nrc
                    end
            end
        end]
    ).

%% Read the private pipe in chunks, avoiding one syscall per byte of RPC frame.
% local
% !caps: (!io !fs-ro !try)
% -spec xac_ux_rpc_read_request(boolean()) -> any().
xac_ux_rpc_read_request(PipeP) ->
    case al_truthy(PipeP) of
        true ->
            R = al_try(fun() -> read_file("/proc/self/fd/0") end),
            case (al_at(R, 0) =:= ok) of
                true ->
                    Frame = al_at(R, 1),
                    N = al_len(Frame),
                    case ((N > 0) andalso (N =< 65536) andalso (bytes_find_byte(Frame, 0, 10) =:= al_wrap((N - 1)))) of
                        true -> Frame;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> (read_line() ++ "\n")
    end.

%% The watchdog covers connect, send and receive together. A full accept queue
%% can block unix-connect even before the bounded read and write operations.
% !caps: (!io !fs-ro !net !try)
% -spec xac_ux_rpc_worker(string(), integer(), boolean()) -> integer().
xac_ux_rpc_worker(Sock, WaitMs, PipeP) ->
    Frame = xac_ux_rpc_read_request(PipeP),
    Fd = case al_truthy(Frame) of
        true -> unix_connect(Sock);
        false -> nil
    end,
    case (Fd =:= nil orelse Fd =:= []) of
        true -> 2;
        false ->
            Sent = unix_write_bounded(Fd, Frame, WaitMs),
            Reply = case al_truthy(Sent) of
                true -> unix_read_line_bounded(Fd, 262144, WaitMs);
                false -> nil
            end,
            unix_close(Fd),
            case (Reply =:= nil orelse Reply =:= []) of
                true -> 3;
                false ->
                    print(Reply),
                    0
            end
    end.

%% Keep the watchdog and the running executable, resolving its procfs path without a shell when possible.
% !caps: (!fs-ro !exec)
% -spec xac_ux_rpc(string(), string(), string(), string()) -> xac_result(string()).
xac_ux_rpc(Sock, ReqStr, Deadline, WaitMs) ->
    case (al_truthy(xac_has_bad_ctrl_p(ReqStr)) orelse
        al_truthy(xac_str_contains_p(ReqStr, "\n")) orelse
        al_truthy(xac_str_contains_p(ReqStr, "\r"))) of
        true -> al_cons(nil, "unsafe control character in daemon request");
        false -> case (al_len(ReqStr) > 65535) of
            true -> al_cons(nil, "daemon request too large");
            false -> Self = sys_readlink("/proc/self"),
            Ex = sys_exec(
                case (al_truthy(Self) andalso al_truthy(xac_pos_uint_str(Self))) of
                    true ->
                        [
                            "/usr/bin/timeout",
                            "--kill-after=0.1s",
                            Deadline,
                            ("/proc/" ++ Self ++ "/exe"),
                            "--internal-daemon-rpc",
                            Sock,
                            WaitMs,
                            "pipe"
                        ];
                    false ->
                        [
                            "/bin/sh",
                            "-c",
                            "exec /usr/bin/timeout --kill-after=0.1s \"$1\" \"/proc/$PPID/exe\" --internal-daemon-rpc \"$2\" \"$3\"",
                            "_",
                            Deadline,
                            Sock,
                            WaitMs
                        ]
                end,
                (ReqStr ++ "\n")
            ),
            Rc = al_car(Ex),
            case (Rc =:= 0) of
                true -> Out = al_car(al_cdr(Ex)),
                al_cons(true, al_sub(Out, 0, al_wrap((al_len(Out) - 1))));
                false -> case (Rc =:= 2) of
                    true -> al_cons(nil, "daemon not running");
                    false -> case ((Rc =:= 124) orelse (Rc =:= 137)) of
                        true -> al_cons(nil, "daemon RPC deadline exceeded");
                        false -> al_cons(nil, "daemon closed connection or timed out")
                    end
                end
            end
        end
    end.

%% Send a short-timeout (0.5s) daemon control RPC such as (ping), (identity), or (quit).
% !caps: (!fs-ro !exec)
% -spec xac_ux_rpc_control(string(), string()) -> xac_result(string()).
xac_ux_rpc_control(Sock, Req) ->
    xac_ux_rpc(Sock, Req, "0.5s", "500").

%% Fingerprint a compiler binary via stat device/inode/size/mtime to detect stale daemons.
% !caps: !exec
% -spec xac_compiler_fingerprint(string()) -> any().
xac_compiler_fingerprint(Compiler) ->
    Ex = sys_exec(["/usr/bin/stat", "-Lc", "%d:%i:%s:%Y", "--", Compiler], ""),
    Fingerprint = xac_trim(al_car(al_cdr(Ex))),
    case ((al_car(Ex) =:= 0) andalso (al_len(Fingerprint) > 0)) of
        true -> Fingerprint;
        false -> nil
    end.

%% Compare an identity RPC reply with the selected compiler fingerprint.
% -spec xac_daemon_identity_matches_p(xac_result(string()), string()) -> boolean().
xac_daemon_identity_matches_p(Reply, Fingerprint) ->
    case al_truthy(al_car(Reply)) of
        true ->
            (al_cdr(Reply) =:= ("PONG " ++ Fingerprint));
        false -> nil
    end.

%% Confirm the selected compiler fingerprint before sending a build request.
% !caps: (!fs-ro !exec)
% -spec xac_daemon_matches_p(string(), string()) -> boolean().
xac_daemon_matches_p(Sock, Fingerprint) ->
    xac_daemon_identity_matches_p(xac_ux_rpc_control(Sock, "(identity)"), Fingerprint).

%% Poll briefly until a newly spawned compile daemon binds, listens, and reports the expected compiler identity.
% !caps: (!fs-ro !exec)
% -spec xac_wait_daemon_loop(string(), string(), string(), integer()) -> boolean().
xac_wait_daemon_loop(Ddir, Sock, Fingerprint, Tries) ->
    St = xac_check_daemon_sock(Ddir, Sock),
    case (St =:= "ok") of
        true -> case xac_daemon_matches_p(Sock, Fingerprint) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                begin
                    sys_exec(["/bin/sleep", "0.02"], ""),
                    xac_daemon_matches_p(Sock, Fingerprint)
                end
        end;
        false -> case ((St =:= "untrusted") orelse (Tries =< 0)) of
            true -> nil;
            false -> sys_exec(["/bin/sleep", "0.02"], ""),
            xac_wait_daemon_loop(Ddir, Sock, Fingerprint, al_wrap((Tries - 1)))
        end
    end.

%% Print the --daemon-start success summary in either JSON or human-readable format.
% !caps: !io
% -spec xac_emit_daemon_start_ok(xac_opts(), string(), string(), string(), integer()) -> integer().
xac_emit_daemon_start_ok(Opts, PidVal, Sock, Ddir, T0) ->
    Ms = xac_format_ms((sys_time_ns() - T0)),
    case al_truthy(maps:get("json", Opts, nil)) of
        true ->
            print(
                bytes_concat(
                    [
                        "{\"ok\":true,\"stage\":\"daemon-start\",\"pid\":",
                        PidVal,
                        ",\"sock\":",
                        xac_json_str(Sock),
                        ",\"dir\":",
                        xac_json_str(Ddir),
                        ",\"ms\":",
                        Ms,
                        "}"
                    ]
                )
            );
        false -> print(("Daemon started (pid=" ++ PidVal ++ ", sock=" ++ Sock ++ ", dir=" ++ Ddir ++ ") in " ++ Ms ++ " ms"))
    end,
    0.

%% Acquire an atomic mkdir lock directory for daemon start/stop, reaping locks stale for >= 10 seconds.
% !caps: !exec
% -spec xac_acquire_start_lock(string(), integer()) -> boolean().
xac_acquire_start_lock(Lockdir, Tries) ->
    Ex = sys_exec(["/bin/mkdir", Lockdir], ""),
    Rc = al_nth(0, Ex),
    case (Rc =:= 0) of
        true -> true;
        false -> case (Tries =< 0) of
            true -> ShStale = ("PATH=/usr/bin:/bin; " ++ xac_sh_portable_fns() ++ "if [ -d \"$1\" ] && [ ! -L \"$1\" ]; then mt=$(st '%Y' \"$1\" 2>/dev/null || echo 0); now=$(date +%s 2>/dev/null || echo 0); if [ \"$((now - mt))\" -ge 10 ]; then rmdir \"$1\" 2>/dev/null || true; fi; fi; mkdir \"$1\" 2>/dev/null"),
            Ex2 = sys_exec(["/bin/sh", "-c", ShStale, "_", Lockdir], ""),
            (al_nth(0, Ex2) =:= 0);
            false -> _ = sys_exec(["/bin/sleep", "0.02"], ""),
            xac_acquire_start_lock(Lockdir, al_wrap((Tries - 1)))
        end
    end.

%% Release the daemon start/stop mkdir lock directory.
% !caps: !exec
% -spec xac_release_start_lock(string()) -> any().
xac_release_start_lock(Lockdir) ->
    _ = sys_exec(["/bin/rmdir", Lockdir], ""),
    nil.

%% Compiler entry `--daemon-start` launches: the warm AIR x86-64 compile daemon.
% -spec xac_daemon_entry() -> string().
xac_daemon_entry() ->
    "xa-unix-daemon-serve-air".

%% Start the compile daemon (`xac-daemon-entry`) detached in the background, record its PID, and await identity readiness.
% !caps: (!fs !exec)
% -spec xac_launch_daemon(string(), string(), string(), string(), string()) -> xac_result(any()).
xac_launch_daemon(Ddir, Sock, Pidfile, Compiler, Fingerprint) ->
    ShCmd = "\"$1\" --call \"$4\" --arg \"$2\" </dev/null >/dev/null 2>&1 & pid=$!; /bin/rm -f -- \"$3\" && printf '%s\\n' \"$pid\" > \"$3\"",
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Compiler, Sock, Pidfile, xac_daemon_entry()], ""),
    case (not (al_car(Ex) =:= 0)) of
        true -> al_cons(nil, xac_pick_err_msg(al_car(al_cdr(Ex)), al_nth(2, Ex), "failed to launch compile daemon"));
        false -> case al_truthy(xac_wait_daemon_loop(Ddir, Sock, Fingerprint, 40)) of
            true -> [true];
            false -> al_cons(nil, "compile daemon failed to report its compiler identity")
        end
    end.

%% The start lock serializes CLI writers. Recheck the socket inode before unlinking it.
% !caps: !exec
% -spec xac_daemon_socket_id(string()) -> any().
xac_daemon_socket_id(Sock) ->
    R = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("PATH=/usr/bin:/bin; " ++ xac_sh_portable_fns() ++ "st '%d:%i:%u:%f' -- \"$1\""),
            "_",
            Sock
        ],
        ""
    ),
    case (al_car(R) =:= 0) of
        true -> al_car(al_cdr(R));
        false -> nil
    end.

%% A failed unix-connect conflates several errors. Also require the trusted inode to have no
%% bound socket in the kernel table (including a daemon that has bound but not called listen).
% !caps: !exec
% -spec xac_reap_stale_daemon_sock(string(), string()) -> boolean().
xac_reap_stale_daemon_sock(Sock, SocketId) ->
    Cmd = ("set -eu; PATH=/usr/bin:/bin; " ++ xac_sh_portable_fns() ++ "[ -S \"$1\" ] && [ ! -L \"$1\" ] && [ -w \"$1\" ] || exit 1; " ++ "[ \"$(st '%u' -- \"$1\")\" = \"$(id -u)\" ] || exit 1; " ++ "paths=$(awk 'NR>1 && index($0,\"alien.sock\") && NF>=8 {for(i=0;i<7;i++) sub(/^[^[:space:]]+[[:space:]]+/,\"\"); print}' /proc/net/unix) || exit 1; " ++ "while IFS= read -r p; do case \"$p\" in " ++ "/*) if [ \"$p\" = \"$1\" ] || [ \"$p\" -ef \"$1\" ]; then exit 1; fi ;; " ++ "alien.sock|*/alien.sock) exit 1 ;; esac; done <<EOF\n$paths\nEOF\n" ++ "[ \"$(st '%d:%i:%u:%f' -- \"$1\")\" = \"$2\" ] && [ ! -L \"$1\" ] && [ -S \"$1\" ] && rm -- \"$1\""),
    Ex = sys_exec(["/bin/sh", "-c", Cmd, "_", Sock, xac_trim(SocketId)], ""),
    (al_car(Ex) =:= 0).

%% Under the start lock, reuse a matching daemon or replace only a confirmed stale socket.
% !caps: (!fs !exec)
% -spec xac_daemon_start_locked(string(), string(), string(), string(), string()) -> xac_result(any()).
xac_daemon_start_locked(Ddir, Sock, Pidfile, Compiler, Fingerprint) ->
    SockSt = xac_check_daemon_sock(Ddir, Sock),
    case (SockSt =:= "untrusted") of
        true -> al_cons(nil, "untrusted daemon socket ownership or symlink");
        false -> case (SockSt =:= "missing") of
            true -> xac_launch_daemon(Ddir, Sock, Pidfile, Compiler, Fingerprint);
            false -> SocketId = xac_daemon_socket_id(Sock),
            Reply = xac_ux_rpc_control(Sock, "(identity)"),
            case al_truthy(xac_daemon_identity_matches_p(Reply, Fingerprint)) of
                true -> [true];
                false -> case (al_null(al_car(Reply)) andalso
                    (al_cdr(Reply) =:= "daemon not running") andalso
                    al_truthy(SocketId) andalso
                    al_truthy(xac_reap_stale_daemon_sock(Sock, SocketId))) of
                    true -> xac_launch_daemon(Ddir, Sock, Pidfile, Compiler, Fingerprint);
                    false -> al_cons(nil, "daemon identity mismatch or daemon unresponsive (use --daemon-stop before retrying)")
                end
            end
        end
    end.

%% Handle --daemon-start: validate AF_UNIX sun_path length, acquire start lock, launch daemon, and report status.
% !caps: (!io !fs !exec !try)
% -spec xac_do_daemon_start(xac_opts(), string(), integer()) -> integer().
xac_do_daemon_start(Opts, SelfDir, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "daemon-start", e, 1, T0)),
        (compiler(xac_resolve_compiler(Opts, SelfDir)))(ddir(xac_resolve_daemon_dir(Opts, true))),
        [begin
            Fingerprint = xac_compiler_fingerprint(compiler),
            Sock = xac_path_join(ddir, "alien.sock"),
            Pidfile = xac_path_join(ddir, "daemon.pid"),
            Lockdir = xac_path_join(ddir, "start.lock"),
            case (al_len(Sock) > 107) of
                true -> xac_err_opts(
                    Opts,
                    "daemon-start",
                    ("daemon socket path is " ++ al_str(al_len(Sock)) ++ " bytes, over the 107-byte AF_UNIX sun_path limit: " ++ Sock ++ " -- pass a shorter --daemon-dir or a shorter XDG_RUNTIME_DIR"),
                    1,
                    T0
                );
                false -> case (Fingerprint =:= nil orelse Fingerprint =:= []) of
                    true -> xac_err_opts(Opts, "daemon-start", "could not fingerprint compiler", 1, T0);
                    false -> case (not al_truthy(xac_acquire_start_lock(Lockdir, 100))) of
                        true -> xac_err_opts(Opts, "daemon-start", "timeout waiting for daemon start lock", 1, T0);
                        false -> Res = xac_daemon_start_locked(ddir, Sock, Pidfile, compiler, Fingerprint),
                        xac_release_start_lock(Lockdir),
                        case al_truthy(al_car(Res)) of
                            true -> xac_emit_daemon_start_ok(Opts, xac_read_trusted_pid(Pidfile), Sock, ddir, T0);
                            false -> xac_err_opts(Opts, "daemon-start", al_cdr(Res), 1, T0)
                        end
                    end
                end
            end
        end]
    ).

%% Confirm /proc/<pid>/cmdline is the managed daemon on this socket before waiting for exit or sending SIGTERM.
% !caps: !exec
% -spec xac_stop_managed_daemon(string(), string()) -> boolean().
xac_stop_managed_daemon(PidStr, Sock) ->
    Pid = xac_parse_uint(PidStr),
    case al_truthy(Pid) of
        true ->
            case (Pid > 1) of
                true ->
                    begin
                        ShCmd = ("PATH=/usr/bin:/bin; " ++ "is_daemon() { ALIEN_DAEMON_SOCKET=\"$2\" awk 'BEGIN {RS=\"\\0\"} " ++ "NR==2 {a=$0} NR==3 {b=$0} NR==4 {c=$0} NR==5 {d=$0} " ++ "END {exit !(NR==5 && a==\"--call\" && b==\"xa-unix-daemon-serve-air\" && c==\"--arg\" && d==ENVIRON[\"ALIEN_DAEMON_SOCKET\"])}' \"/proc/$1/cmdline\" 2>/dev/null; }; " ++ "wait_daemon() { i=0; while is_daemon \"$1\" \"$2\"; do " ++ "[ \"$i\" -lt 15 ] || return 1; sleep 0.02; i=$((i+1)); done; }; " ++ "is_daemon \"$1\" \"$2\" || exit 1; " ++ "wait_daemon \"$1\" \"$2\" || { is_daemon \"$1\" \"$2\" && kill \"$1\" 2>/dev/null; wait_daemon \"$1\" \"$2\"; }"),
                        Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", PidStr, Sock], ""),
                        (al_car(Ex) =:= 0)
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Under the start lock, send (quit), stop any managed daemon process, and unlink pidfile and socket.
% !caps: (!fs !exec)
% -spec xac_daemon_stop_locked(string(), string(), string()) -> xac_result(any()).
xac_daemon_stop_locked(Ddir, Sock, Pidfile) ->
    SockSt = xac_check_daemon_sock(Ddir, Sock),
    case (SockSt =:= "untrusted") of
        true -> al_cons(nil, "untrusted daemon socket ownership or symlink");
        false -> Pid = xac_read_trusted_pid(Pidfile),
        Reply = case (SockSt =:= "ok") of
            true -> xac_ux_rpc_control(Sock, "(quit)");
            false -> nil
        end,
        ManagedStopped = xac_stop_managed_daemon(Pid, Sock),
        case (al_truthy(ManagedStopped) orelse
            (xac_check_daemon_sock(Ddir, Sock) =:= "missing") orelse
            (al_truthy(Reply) andalso
                al_null(al_car(Reply)) andalso
                (al_cdr(Reply) =:= "daemon not running"))) of
            true -> sys_unlink(Pidfile),
            sys_unlink(Sock),
            [true];
            false -> al_cons(nil, "daemon did not stop before the RPC deadline")
        end
    end.

%% Handle --daemon-stop: lock the daemon directory, shut down the managed daemon cleanly, and report result.
% !caps: (!io !fs !exec !try)
% -spec xac_do_daemon_stop(xac_opts(), integer()) -> integer().
xac_do_daemon_stop(Opts, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "daemon-stop", e, 1, T0)),
        (ddir(xac_resolve_daemon_dir(Opts, nil)))(),
        [begin
            Sock = xac_path_join(ddir, "alien.sock"),
            Pidfile = xac_path_join(ddir, "daemon.pid"),
            Lockdir = xac_path_join(ddir, "start.lock"),
            Locked = case al_truthy(xac_try_stat(ddir)) of
                true ->
                    xac_acquire_start_lock(Lockdir, 100);
                false -> nil
            end,
            Res = case al_truthy(Locked) of
                true -> xac_daemon_stop_locked(ddir, Sock, Pidfile);
                false -> case al_null(xac_try_stat(ddir)) of
                    true -> [true];
                    false -> al_cons(nil, "timeout waiting for daemon start lock")
                end
            end,
            Ms = xac_format_ms((sys_time_ns() - T0)),
            case al_truthy(Locked) of
                true -> xac_release_start_lock(Lockdir);
                false -> nil
            end,
            case al_null(al_car(Res)) of
                true -> xac_err_opts(Opts, "daemon-stop", al_cdr(Res), 1, T0);
                false ->
                    case al_truthy(maps:get("json", Opts, nil)) of
                        true -> print(bytes_concat(["{\"ok\":true,\"stage\":\"daemon-stop\",\"dir\":", xac_json_str(ddir), ",\"ms\":", Ms, "}"]));
                        false -> print(("Daemon stopped (dir=" ++ ddir ++ ") in " ++ Ms ++ " ms"))
                    end,
                    0
            end
        end]
    ).

%% Handle --daemon-status: verify socket ownership, probe (ping), and report running/stopped status.
% !caps: (!io !fs !net !exec !try)
% -spec xac_do_daemon_status(xac_opts(), integer()) -> integer().
xac_do_daemon_status(Opts, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "daemon-status", e, 1, T0)),
        (ddir(xac_resolve_daemon_dir(Opts, nil)))(),
        [begin
            Sock = xac_path_join(ddir, "alien.sock"),
            SockSt = xac_check_daemon_sock(ddir, Sock),
            case (SockSt =:= "untrusted") of
                true -> xac_err_opts(Opts, "daemon-status", "untrusted daemon socket ownership or symlink", 1, T0);
                false ->
                    R = case (SockSt =:= "ok") of
                        true -> xac_ux_rpc_control(Sock, "(ping)");
                        false -> al_cons(nil, "missing")
                    end,
                    Running = case al_truthy(al_car(R)) of true -> (al_cdr(R) =:= "PONG"); false -> nil end,
                    case al_truthy(maps:get("json", Opts, nil)) of
                        true ->
                            print(
                                bytes_concat(
                                    [
                                        "{\"ok\":true,\"stage\":\"daemon-status\",\"running\":",
                                        case al_truthy(Running) of
                                            true -> "true";
                                            false -> "false"
                                        end,
                                        ",\"sock\":",
                                        xac_json_str(Sock),
                                        ",\"dir\":",
                                        xac_json_str(ddir),
                                        "}"
                                    ]
                                )
                            );
                        false ->
                            case al_truthy(Running) of
                                true -> print(("Daemon running (sock=" ++ Sock ++ ", dir=" ++ ddir ++ ")"));
                                false -> print(("Daemon stopped (dir=" ++ ddir ++ ")"))
                            end
                    end,
                    0
            end
        end]
    ).

%% True when .gitattributes exists via lstat but is a symlink or not a regular file.
% !caps: (!fs-ro !try)
% -spec xac_gitattributes_unsafe_p() -> boolean().
xac_gitattributes_unsafe_p() ->
    St = xac_try_lstat(".gitattributes"),
    ((not (St =:= nil orelse St =:= [])) andalso (not ((al_nth(2, St) band 61440) =:= 32768))).

%% The new content is built in a fresh O_EXCL temp file (mktemp) in the same directory and
%% rename(2)d over .gitattributes, so a symlink/hardlink swapped in at .gitattributes is
%% replaced, never written through.  Preserves the original mode; refuses a read-only file.
%% Returns the sys-exec result (rc out err); rc 0 = success.
% !caps: !exec
% -spec xac_ensure_gitattributes(string()) -> list(any()).
xac_ensure_gitattributes(AttrLine) ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("PATH=/usr/bin:/bin; " ++ xac_sh_portable_fns() ++ "if [ -L .gitattributes ]; then exit 1; fi; if [ -e .gitattributes ] && grep -qxF -- \"$1\" .gitattributes 2>/dev/null; then exit 0; fi; if [ -e .gitattributes ] && [ ! -w .gitattributes ]; then echo \".gitattributes is not writable\" >&2; exit 1; fi; t=$(mktemp ./.gitattributes.XXXXXX) || exit 1; if [ -f .gitattributes ]; then cat .gitattributes > \"$t\" || { rm -f \"$t\"; exit 1; }; if [ -s \"$t\" ] && [ \"$(tail -c 1 \"$t\" | od -An -tx1 | tr -d ' ')\" != 0a ]; then printf '\\n' >> \"$t\"; fi; fi; printf '%s\\n' \"$1\" >> \"$t\" && { if [ -f .gitattributes ]; then cp_mode .gitattributes \"$t\"; else chmod -- 644 \"$t\"; fi; } && mv_t \"$t\" .gitattributes || { rm -f \"$t\"; exit 1; }"),
            "_",
            AttrLine
        ],
        ""
    ),
    Ex.

%% Check whether the current working directory is inside a Git work tree.
% !caps: !exec
% -spec xac_in_git_work_tree_p() -> boolean().
xac_in_git_work_tree_p() ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; [ \"$(git rev-parse --is-inside-work-tree 2>/dev/null)\" = true ]"
        ],
        ""
    ),
    (al_nth(0, Ex) =:= 0).

%% Handle --setup-git-diff: configure diff.alien.textconv with a canonical render path and safely update .gitattributes.
% !caps: (!io !fs !exec !try)
% -spec xac_do_setup_git_diff(xac_opts(), string(), integer()) -> integer().
xac_do_setup_git_diff(Opts, SelfDir, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "setup-git-diff", e, 1, T0)),
        (render_bin0(xac_resolve_render_bin(Opts, SelfDir)))(),
        [begin
            RenderBin = xac_realpath('render-bin0'),
            Lang = maps:get("setup-git-diff", Opts, nil),
            Textconv = (xac_sh_quote(RenderBin) ++ " --lang " ++ xac_sh_quote(Lang) ++ " --file"),
            AttrLine = "*.aln diff=alien",
            Dry = (not al_null(maps:get("dry-run", Opts, nil))),
            case ((RenderBin =:= nil orelse RenderBin =:= []) orelse (not al_truthy(xac_abs_path_p(RenderBin)))) of
                true -> xac_err_opts(
                    Opts,
                    "setup-git-diff",
                    ("refusing to store a non-absolute render path in git config: " ++ 'render-bin0'),
                    1,
                    T0
                );
                false -> case al_truthy(xac_gitattributes_unsafe_p()) of
                    true -> xac_err_opts(
                        Opts,
                        "setup-git-diff",
                        ".gitattributes is a symlink or not a regular file; refusing to modify it",
                        1,
                        T0
                    );
                    false -> case ((not al_truthy(Dry)) andalso (not al_truthy(xac_in_git_work_tree_p()))) of
                        true -> xac_err_opts(
                            Opts,
                            "setup-git-diff",
                            "not inside a git work tree (run --setup-git-diff from within a git repository); nothing was written",
                            1,
                            T0
                        );
                        false -> case al_truthy(Dry) of
                            true -> Ms = xac_format_ms((sys_time_ns() - T0)),
                            case al_truthy(maps:get("json", Opts, nil)) of
                                true ->
                                    print(
                                        bytes_concat(
                                            [
                                                "{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":true,\"lang\":",
                                                xac_json_str(Lang),
                                                ",\"config_key\":\"diff.alien.textconv\"",
                                                ",\"textconv\":",
                                                xac_json_str(Textconv),
                                                ",\"attr\":",
                                                xac_json_str(AttrLine),
                                                ",\"ms\":",
                                                Ms,
                                                "}"
                                            ]
                                        )
                                    );
                                false ->
                                    print(("Would run: git config diff.alien.textconv \"" ++ Textconv ++ "\"")),
                                    print(("Would ensure .gitattributes contains: " ++ AttrLine))
                            end,
                            0;
                            false -> Ga = xac_ensure_gitattributes(AttrLine),
                            case (not (al_nth(0, Ga) =:= 0)) of
                                true ->
                                    xac_err_opts(
                                        Opts,
                                        "setup-git-diff",
                                        xac_pick_err_msg(al_nth(1, Ga), al_nth(2, Ga), "failed to update .gitattributes"),
                                        1,
                                        T0
                                    );
                                false ->
                                    Ex = sys_exec(["git", "config", "diff.alien.textconv", Textconv], ""),
                                    Rc = al_nth(0, Ex),
                                    Out = al_nth(1, Ex),
                                    Err = al_nth(2, Ex),
                                    case (not (Rc =:= 0)) of
                                        true ->
                                            xac_err_opts(
                                                Opts,
                                                "setup-git-diff",
                                                xac_pick_err_msg(Out, Err, "git config diff.alien.textconv failed"),
                                                xac_norm_rc(Rc),
                                                T0
                                            );
                                        false ->
                                            Ms_1 = xac_format_ms((sys_time_ns() - T0)),
                                            case al_truthy(maps:get("json", Opts, nil)) of
                                                true ->
                                                    print(
                                                        bytes_concat(
                                                            [
                                                                "{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":false,\"lang\":",
                                                                xac_json_str(Lang),
                                                                ",\"config_key\":\"diff.alien.textconv\"",
                                                                ",\"textconv\":",
                                                                xac_json_str(Textconv),
                                                                ",\"attr\":",
                                                                xac_json_str(AttrLine),
                                                                ",\"ms\":",
                                                                Ms_1,
                                                                "}"
                                                            ]
                                                        )
                                                    );
                                                false ->
                                                    print(("Configured git diff.alien.textconv -> " ++ Textconv)),
                                                    print(("Ensured .gitattributes contains: " ++ AttrLine))
                                            end,
                                            0
                                    end
                            end
                        end
                    end
                end
            end
        end]
    ).

%% Reject --caps and --check-contracts when invoked in a mode that does not enforce them.
% -spec xac_unsupported_sec_flags_err(xac_opts(), string()) -> any().
xac_unsupported_sec_flags_err(Opts, Mode) ->
    case (not al_null(maps:get("caps", Opts, nil))) of
        true -> (Mode ++ " does not support --caps");
        false -> case al_truthy(maps:get("check-contracts", Opts, nil)) of
            true -> (Mode ++ " does not support --check-contracts");
            false -> nil
        end
    end.

%% Reject compiler flags (--caps, --check-contracts, --no-typecheck, -O2, --shake, --profile, --trace) unsupported by
%% XAO linker mode (AIR XAO7 objects for x86-64 or aarch64-linux).
% -spec xac_unsupported_xao_flags_err(xac_opts(), string()) -> any().
xac_unsupported_xao_flags_err(Opts, Mode) ->
    SecErr = xac_unsupported_sec_flags_err(Opts, Mode),
    case (not (SecErr =:= nil orelse SecErr =:= [])) of
        true -> SecErr;
        false -> case al_truthy(maps:get("no-typecheck", Opts, nil)) of
            true -> (Mode ++ " does not support --no-typecheck");
            false -> case al_truthy(maps:get("strict-types", Opts, nil)) of
                true -> (Mode ++ " does not support --strict-types");
                false -> case al_truthy(maps:get("o2", Opts, nil)) of
                    true -> (Mode ++ " does not support -O2");
                    false -> case al_truthy(maps:get("shake", Opts, nil)) of
                        true -> (Mode ++ " does not support --shake");
                        false -> case al_truthy(maps:get("profile", Opts, nil)) of
                            true -> (Mode ++ " does not support --profile / --profile-json");
                            false -> case (not al_null(maps:get("trace", Opts, nil))) of
                                true -> (Mode ++ " does not support --trace");
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Build the Alien expression that unpacks validated --args and appends optional --file-arg/--aln-file-arg values.
% -spec xac_sjit_args_expr(any(), boolean()) -> string().
xac_sjit_args_expr(FargSnap, HasLfarg) ->
    E0 = "(if (and (pairp raw-args) (null (cdr raw-args)) (let ((a0 (car raw-args))) (or (null a0) (and (pairp a0) (xac-proper-list-p a0))))) (car raw-args) (error \"invalid --args: expected single proper list\"))",
    E1 = case (FargSnap =:= nil orelse FargSnap =:= []) of
        true -> E0;
        false -> ("(append " ++ E0 ++ " (list (read-file " ++ xac_lisp_str(FargSnap) ++ ")))")
    end,
    E2 = case (HasLfarg =:= nil orelse HasLfarg =:= []) of
        true -> E1;
        false -> ("(append " ++ E1 ++ " (list lfval))")
    end,
    E2.

%% Generate the temporary Alien driver module invoking xa-jit-sandbox or xa-jit-sandbox-isolated (Tier-2 seccomp).
% -spec xac_sjit_driver_src(any(), boolean(), string(), string(), string(), string(), string(), boolean()) -> string().
xac_sjit_driver_src(FargSnap, HasLfarg, FnName, CapsStr, MaxBytes, MaxSteps, TimeoutMs, SafeJit) ->
    ArgsExpr = xac_sjit_args_expr(FargSnap, HasLfarg),
    Hdr = case (al_truthy(SafeJit) andalso al_truthy(HasLfarg)) of
        true -> "(xac-safe-jit-run b c r)";
        false -> case al_truthy(SafeJit) of
            true -> "(xac-safe-jit-run b r)";
            false -> case al_truthy(HasLfarg) of
                true -> "(xac-safe-jit-run a b c r)";
                false -> "(xac-safe-jit-run a b r)"
            end
        end
    end,
    ProgParam = case al_truthy(SafeJit) of
        true -> "(src-str str)";
        false -> "(forms (list a))"
    end,
    Params = case al_truthy(HasLfarg) of
        true -> ("(" ++ ProgParam ++ " (raw-args (list (list b))) (lfval (list c)))");
        false -> ("(" ++ ProgParam ++ " (raw-args (list (list b))))")
    end,
    CapsAnn = case (FargSnap =:= nil orelse FargSnap =:= []) of
        true -> "!jit";
        false -> "(!jit !fs-ro)"
    end,
    SbCall = case al_truthy(SafeJit) of
        true -> ("(xa-jit-sandbox-isolated src-str " ++ xac_lisp_str(FnName) ++ " args \"none\" " ++ MaxBytes ++ " " ++ MaxSteps ++ " " ++ TimeoutMs ++ ")");
        false -> ("(xa-jit-sandbox forms " ++ xac_lisp_str(FnName) ++ " args " ++ xac_lisp_str(CapsStr) ++ " " ++ MaxBytes ++ " " ++ MaxSteps ++ ")")
    end,
    bytes_concat(
        [
            "(def (xac-proper-list-p a) ((xs (list a))) -> bool\n",
            "  (if (null xs) t (let ((tl (cdr xs))) (if (null tl) t (if (pairp tl) (xac-proper-list-p tl) nil)))))\n",
            "(def ",
            Hdr,
            " ",
            Params,
            " -> r ",
            CapsAnn,
            "\n",
            "  (let* ((args ",
            ArgsExpr,
            ")\n",
            "         (res ",
            SbCall,
            "))\n",
            "    (if (and (vecp res) (fx>= (len res) 2) (eq (at res 0) 'ok))\n",
            "      (at res 1)\n",
            "      (let ((emsg (if (and (vecp res) (fx>= (len res) 2)) (at res 1) \"sandbox execution failed\")))\n",
            "        (error (if (stringp emsg) emsg (format-sexp emsg)))))))\n"
        ]
    ).

%% Report whether the host kernel runs natively on AArch64 (`uname -m` is aarch64 or arm64).
% !caps: !exec
% -spec xac_jit_host_a64_p() -> boolean().
xac_jit_host_a64_p() ->
    Ex = sys_exec(["uname", "-m"], ""),
    M = case (al_nth(0, Ex) =:= 0) of
        true -> xac_trim(al_nth(1, Ex));
        false -> ""
    end,
    ((M =:= "aarch64") orelse (M =:= "arm64")).

%% Report whether the host OS kernel is Darwin (`uname -s` is Darwin).
% !caps: !exec
% -spec xac_host_darwin_p() -> boolean().
xac_host_darwin_p() ->
    Ex = sys_exec(["uname", "-s"], ""),
    S = case (al_nth(0, Ex) =:= 0) of
        true -> xac_trim(al_nth(1, Ex));
        false -> ""
    end,
    (S =:= "Darwin").

%% Report whether this CLI runs on a macOS Apple Silicon host: a zero-fork stat of the macOS SystemVersion.plist
%% gates the `uname -sm` check, so a Linux host only pays one failed stat and never forks.
% !caps: (!fs-ro !exec !try)
% -spec xac_host_macos_arm64_p() -> boolean().
xac_host_macos_arm64_p() ->
    case al_truthy(xac_regular_file_p("/System/Library/CoreServices/SystemVersion.plist")) of
        true ->
            begin
                Ex = sys_exec(["uname", "-sm"], ""),
                ((al_nth(0, Ex) =:= 0) andalso (xac_trim(al_nth(1, Ex)) =:= "Darwin arm64"))
            end;
        false -> nil
    end.

%% True when opts describe a source build (a --file/--aln-manifest input with no non-compile mode such as --fmt,
%% --lean, --verify, --emit-air or --jit-aln), the only invocations whose default target follows the host.
% local
% -spec xac_source_build_p(xac_opts()) -> boolean().
xac_source_build_p(Opts) ->
    (((not al_null(maps:get("file", Opts, nil))) orelse
            (not al_null(maps:get("manifest", Opts, nil)))) andalso
        al_null(maps:get("help", Opts, nil)) andalso
        al_null(xac_active_non_compile_flag(Opts))).

%% Native macOS Apple Silicon host defaults: a source build without --target targets aarch64-apple-darwin, and an
%% aarch64-apple-darwin build links through host clang: --bin/--out-elf <path> becomes --link-exe <path>, and a build
%% without any output flag links a private temporary executable (`darwin-tmp-link`; run under --run or --acr, then
%% removed). Linux hosts and explicit non-Darwin targets keep their options unchanged.
% !caps: (!fs-ro !exec !try)
% -spec xac_host_darwin_opts(xac_opts()) -> xac_opts().
xac_host_darwin_opts(Opts) ->
    Tgt = maps:get("target", Opts, nil),
    case ((not al_truthy(xac_source_build_p(Opts))) orelse
        (not ((Tgt =:= nil orelse Tgt =:= []) orelse (Tgt =:= "aarch64-apple-darwin"))) orelse
        (not al_truthy(xac_host_macos_arm64_p()))) of
        true -> Opts;
        false ->
            O1 = case (Tgt =:= nil orelse Tgt =:= []) of
                true -> al_put(Opts, "target", "aarch64-apple-darwin");
                false -> Opts
            end,
            case al_truthy(maps:get("lib", O1, nil)) of
                true -> O1;
                false -> case ((not al_null(maps:get("bin", O1, nil))) andalso (xac_output_mode_count(O1) =:= 1)) of
                    true -> al_put(maps:remove("bin", O1), "link-exe", maps:get("bin", O1, nil));
                    false -> case (xac_output_mode_count(O1) =:= 0) of
                        true -> al_put(O1, "darwin-tmp-link", true);
                        false -> O1
                    end
                end
            end
    end.

%% Apply `xac-host-darwin-opts` to a successful option parse, passing parse errors through unchanged.
% !caps: (!fs-ro !exec !try)
% -spec xac_host_darwin_result(xac_result(any())) -> xac_result(any()).
xac_host_darwin_result(R) ->
    case al_truthy(al_car(R)) of
        true -> al_cons(true, xac_host_darwin_opts(al_cdr(R)));
        false -> R
    end.

%% Validate a PATH-discovered helper before exec: absolute, regular, executable and free of control characters, then
%% `chk_hit`: neither it nor its directory is world-writable, every ancestor of the path and of its readlink -f target
%% passes `anc_ok`, and entries under $HOME are owned by the current user.
% !caps: (!fs-ro !exec !try)
% -spec xac_jit_safe_exec_p(any()) -> boolean().
xac_jit_safe_exec_p(Path) ->
    case ((not is_list(Path)) orelse
        (not al_truthy(xac_abs_path_p(Path))) orelse
        (not al_truthy(xac_regular_file_p(Path))) orelse
        (not al_truthy(xac_executable_p(Path))) orelse
        al_truthy(xac_has_bad_path_ctrl_p(Path))) of
        true -> nil;
        false -> (al_nth(0, sys_exec(["/bin/sh", "-c", (xac_sh_trust_fns() ++ "; chk_hit \"$1\""), "_", Path], "")) =:= 0)
    end.

%% Locate one qemu binary: a system bin dir or verified ~/.local/bin first, else the first vetted absolute-$PATH hit
%% (`path_hit`) that also passes `xac-jit-safe-exec-p`; nil when absent or unsafe.
% !caps: (!fs-ro !exec !try)
% -spec xac_jit_find_qemu_one(string()) -> any().
xac_jit_find_qemu_one(Name) ->
    Q1 = xac_resolve_ext_bin(Name),
    case (al_truthy(xac_abs_path_p(Q1)) andalso
        al_truthy(xac_regular_file_p(Q1)) andalso
        al_truthy(xac_executable_p(Q1))) of
        true -> Q1;
        false ->
            Ex = sys_exec(["/bin/sh", "-c", (xac_sh_trust_fns() ++ "; path_hit \"$1\""), "_", Name], ""),
            Q2 = case (al_nth(0, Ex) =:= 0) of
                true -> al_nth(1, Ex);
                false -> nil
            end,
            case al_truthy(xac_jit_safe_exec_p(Q2)) of
                true -> Q2;
                false -> nil
            end
    end.

%% Locate qemu-aarch64 (or qemu-aarch64-static) used to run AArch64 compiler binaries on non-AArch64 hosts.
% !caps: (!fs-ro !exec !try)
% -spec xac_jit_find_qemu() -> any().
xac_jit_find_qemu() ->
    Q1 = xac_jit_find_qemu_one("qemu-aarch64"),
    case (not (Q1 =:= nil orelse Q1 =:= [])) of
        true -> Q1;
        false -> xac_jit_find_qemu_one("qemu-aarch64-static")
    end.

%% Read a little-endian u16 at `off` of a raw byte string.
% -spec xac_jit_u16_at(any(), integer()) -> integer().
xac_jit_u16_at(Raw, Off) ->
    (al_at(Raw, Off) bor al_wrap((al_at(Raw, al_wrap((Off + 1))) bsl 8))).

%% Read a little-endian u64 at `off`, returning -1 for values >= 2^60 (never valid ELF offsets or sizes here).
% -spec xac_jit_u64_at(any(), integer()) -> integer().
xac_jit_u64_at(Raw, Off) ->
    Lo = bytes_u32_at(Raw, Off),
    Hi = bytes_u32_at(Raw, al_wrap((Off + 4))),
    case (Hi < 268435456) of
        true -> al_wrap((Lo + al_wrap((Hi bsl 32))));
        false -> -1
    end.

%% Round a note field size up to the ELF 4-byte note alignment.
% -spec xac_jit_align4(integer()) -> integer().
xac_jit_align4(N) ->
    R = (N band 3),
    case (R =:= 0) of
        true -> N;
        false -> al_wrap((N + al_wrap((4 - R))))
    end.

%% Collect `(file-start . file-end)` ranges of non-empty PT_LOAD segments, or 'invalid when any PT_LOAD lies
%% outside the file or has memsz < filesz.
% -spec xac_jit_collect_loads(any(), integer(), integer(), integer(), integer(), any()) -> any().
xac_jit_collect_loads(Raw, Flen, Phoff, I, Phnum, Acc) ->
    case (I >= Phnum) of
        true -> Acc;
        false ->
            Ph = al_wrap((Phoff + al_wrap((I * 56)))),
            Pty = bytes_u32_at(Raw, Ph),
            case (Pty =:= 1) of
                true ->
                    Poff = xac_jit_u64_at(Raw, al_wrap((Ph + 8))),
                    Pfsz = xac_jit_u64_at(Raw, al_wrap((Ph + 32))),
                    Pmsz = xac_jit_u64_at(Raw, al_wrap((Ph + 40))),
                    case ((Poff < 0) orelse
                        (Pfsz < 0) orelse
                        (Pmsz < Pfsz) orelse
                        (Poff > Flen) orelse
                        (Pfsz > al_wrap((Flen - Poff)))) of
                        true -> invalid;
                        false ->
                            xac_jit_collect_loads(
                                Raw,
                                Flen,
                                Phoff,
                                al_wrap((I + 1)),
                                Phnum,
                                case (Pfsz > 0) of
                                    true -> al_cons(al_cons(Poff, al_wrap((Poff + Pfsz))), Acc);
                                    false -> Acc
                                end
                            )
                    end;
                false -> xac_jit_collect_loads(Raw, Flen, Phoff, al_wrap((I + 1)), Phnum, Acc)
            end
    end.

%% True iff the file range [lo, hi) lies entirely inside one collected PT_LOAD range.
% -spec xac_jit_in_loads_p(integer(), integer(), any()) -> boolean().
xac_jit_in_loads_p(Lo, Hi, Loads) ->
    case (Loads =:= nil orelse Loads =:= []) of
        true -> nil;
        false -> case ((Lo >= al_car(al_car(Loads))) andalso (Hi =< al_cdr(al_car(Loads)))) of
            true -> true;
            false -> xac_jit_in_loads_p(Lo, Hi, al_cdr(Loads))
        end
    end.

%% Walk the ELF notes in [pos, end) for the `ALIEN_AIR_1` JIT capability note (type 0x41495201) whose descriptor
%% matches the ELF machine: 'm4b-x64-jit (EM_X86_64) or 'a64-air-jit (EM_AARCH64); nil if none is present.
% -spec xac_jit_scan_note_entries(any(), integer(), integer(), integer()) -> any().
xac_jit_scan_note_entries(Raw, Pos, End, Emach) ->
    case (al_wrap((Pos + 12)) > End) of
        true -> nil;
        false ->
            Nsz = bytes_u32_at(Raw, Pos),
            Dsz = bytes_u32_at(Raw, al_wrap((Pos + 4))),
            Nty = bytes_u32_at(Raw, al_wrap((Pos + 8))),
            case ((Nsz > 1024) orelse (Dsz > 4096)) of
                true -> nil;
                false ->
                    Npad = xac_jit_align4(Nsz),
                    Dpad = xac_jit_align4(Dsz),
                    Nxt = al_wrap((al_wrap((Pos + 12)) + al_wrap((Npad + Dpad)))),
                    case ((Nxt =< Pos) orelse (Nxt > End)) of
                        true -> nil;
                        false -> case ((Nty =:= 1095324161) andalso
                            (Nsz =:= 12) andalso
                            (Dsz =:= 16) andalso
                            (al_sub(Raw, al_wrap((Pos + 12)), al_wrap((Pos + 24))) =:= ("ALIEN_" ++ "AIR_1" ++ bytes_byte(0)))) of
                            true -> Desc = al_sub(Raw, al_wrap((Pos + 24)), al_wrap((Pos + 40))),
                            case ((Emach =:= 62) andalso (Desc =:= ("M4B_X64_" ++ "JIT_V01" ++ bytes_byte(0)))) of
                                true -> 'm4b-x64-jit';
                                false -> case ((Emach =:= 183) andalso (Desc =:= ("A64_AIR_" ++ "JIT_V01" ++ bytes_byte(0)))) of
                                    true -> 'a64-air-jit';
                                    false -> xac_jit_scan_note_entries(Raw, Nxt, End, Emach)
                                end
                            end;
                            false -> xac_jit_scan_note_entries(Raw, Nxt, End, Emach)
                        end
                    end
            end
    end.

%% Scan every PT_NOTE program header lying inside a PT_LOAD segment for the AIR JIT capability note.
% -spec xac_jit_scan_note_phdrs(any(), integer(), integer(), integer(), integer(), any(), integer()) -> any().
xac_jit_scan_note_phdrs(Raw, Flen, Phoff, I, Phnum, Loads, Emach) ->
    case (I >= Phnum) of
        true -> nil;
        false ->
            Ph = al_wrap((Phoff + al_wrap((I * 56)))),
            Pty = bytes_u32_at(Raw, Ph),
            case (Pty =:= 4) of
                true ->
                    Poff = xac_jit_u64_at(Raw, al_wrap((Ph + 8))),
                    Pfsz = xac_jit_u64_at(Raw, al_wrap((Ph + 32))),
                    Pmsz = xac_jit_u64_at(Raw, al_wrap((Ph + 40))),
                    Hit = case ((Poff >= 64) andalso
                        (Pfsz >= 12) andalso
                        (Pfsz =< 65536) andalso
                        (Pmsz >= Pfsz) andalso
                        (Poff =< Flen) andalso
                        (Pfsz =< al_wrap((Flen - Poff))) andalso
                        al_truthy(xac_jit_in_loads_p(Poff, al_wrap((Poff + Pfsz)), Loads))) of
                        true -> xac_jit_scan_note_entries(Raw, Poff, al_wrap((Poff + Pfsz)), Emach);
                        false -> nil
                    end,
                    case (not (Hit =:= nil orelse Hit =:= [])) of
                        true -> Hit;
                        false -> xac_jit_scan_note_phdrs(Raw, Flen, Phoff, al_wrap((I + 1)), Phnum, Loads, Emach)
                    end;
                false -> xac_jit_scan_note_phdrs(Raw, Flen, Phoff, al_wrap((I + 1)), Phnum, Loads, Emach)
            end
    end.

%% Structurally inspect a static ELF64 LE executable (ET_EXEC, EV_CURRENT, 64-byte header) and return (e_machine .
%% note-kind) where note-kind is the AIR JIT capability found via PT_NOTE (or nil); (0 . nil) for unreadable, non-ELF
%% or malformed files. Marker bytes appended to a file or stored in user data never count: only a bounded PT_NOTE
%% inside a PT_LOAD does.
% !caps: (!fs-ro !try)
% -spec xac_jit_inspect_bin(string()) -> {integer(), any()}.
xac_jit_inspect_bin(Path) ->
    case ((not al_truthy(xac_regular_file_p(Path))) orelse (xac_file_size(Path) > 268435456)) of
        true -> [0];
        false ->
            Tr = al_try(fun() -> mmap_file(Path) end),
            case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso
                (al_len(Tr) >= 2) andalso
                (al_at(Tr, 0) =:= ok)) of
                true ->
                    Raw = al_at(Tr, 1),
                    Flen = case is_list(Raw) of
                        true -> al_len(Raw);
                        false -> 0
                    end,
                    case ((Flen >= 64) andalso
                        (al_at(Raw, 0) =:= 127) andalso
                        (al_at(Raw, 1) =:= 69) andalso
                        (al_at(Raw, 2) =:= 76) andalso
                        (al_at(Raw, 3) =:= 70) andalso
                        (al_at(Raw, 4) =:= 2) andalso
                        (al_at(Raw, 5) =:= 1) andalso
                        (al_at(Raw, 6) =:= 1)) of
                        true ->
                            Etype = xac_jit_u16_at(Raw, 16),
                            Emach = xac_jit_u16_at(Raw, 18),
                            Phoff = xac_jit_u64_at(Raw, 32),
                            Phent = xac_jit_u16_at(Raw, 54),
                            Phnum = xac_jit_u16_at(Raw, 56),
                            case ((Etype =:= 2) andalso
                                (bytes_u32_at(Raw, 20) =:= 1) andalso
                                (xac_jit_u16_at(Raw, 52) =:= 64) andalso
                                (Phent =:= 56) andalso
                                (Phnum >= 1) andalso
                                (Phnum =< 128) andalso
                                (Phoff >= 64) andalso
                                (Phoff =< Flen) andalso
                                (al_wrap((Phnum * 56)) =< al_wrap((Flen - Phoff)))) of
                                true ->
                                    Loads = xac_jit_collect_loads(Raw, Flen, Phoff, 0, Phnum, nil),
                                    case ((Loads =:= invalid) orelse (Loads =:= nil orelse Loads =:= [])) of
                                        true -> [0];
                                        false -> al_cons(Emach, xac_jit_scan_note_phdrs(Raw, Flen, Phoff, 0, Phnum, Loads, Emach))
                                    end;
                                false -> [0]
                            end;
                        false -> [0]
                    end;
                false -> [0]
            end
    end.

%% Resolve the JIT compiler: an explicit --compiler wins; otherwise prefer an `alt-name` build (e.g.
%% alien-compiler-a64) next to the CLI's real executable, or on an absolute $PATH entry when it passes
%% `xac-jit-safe-exec-p`, before the default alien-compiler.
% !caps: (!fs-ro !exec !try)
% -spec xac_jit_resolve_comp_for(xac_opts(), string(), any()) -> xac_result(string()).
xac_jit_resolve_comp_for(Opts, SelfDir, AltName) ->
    case (al_null(maps:get("compiler", Opts, nil)) andalso is_list(AltName)) of
        true ->
            Sib = xac_probe_exec(xac_join_all(xac_real_self_dir(SelfDir), [AltName])),
            Hit = case (Sib =:= nil orelse Sib =:= []) of
                true ->
                    Ph = xac_which(AltName),
                    case al_truthy(xac_jit_safe_exec_p(Ph)) of
                        true -> Ph;
                        false -> nil
                    end;
                false -> Sib
            end,
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xac_resolve_compiler(Opts, SelfDir);
                false -> al_cons(true, Hit)
            end;
        false -> xac_resolve_compiler(Opts, SelfDir)
    end.

%% Absolute, symlink-resolved form of a compiler path for running it under qemu-aarch64, whose option parser would
%% otherwise take a relative path such as `-x/comp` for a flag; the path itself when it cannot be resolved.
% !caps: (!fs-ro !try)
% -spec xac_jit_abs_comp(string()) -> string().
xac_jit_abs_comp(Comp) ->
    Rp = xac_realpath(Comp),
    case (is_list(Rp) andalso al_truthy(xac_abs_path_p(Rp))) of
        true -> Rp;
        false -> Comp
    end.

%% Resolve how to run a --jit-aln compiler as (exec-prefix . compiler): AArch64 targets need an AArch64 AIR binary
%% carrying the A64 JIT note (through qemu-aarch64 off-host); x86-64 needs a compiler carrying the M4B x86-64 JIT note.
% !caps: (!fs-ro !exec !try)
% -spec xac_jit_resolve_runner(xac_opts(), string()) -> xac_result(any()).
xac_jit_resolve_runner(Opts, SelfDir) ->
    case al_truthy(xac_a64_target_p(Opts)) of
        true -> HostA64 = xac_jit_host_a64_p(),
        Qbin = case al_truthy(HostA64) of
            true -> nil;
            false -> xac_jit_find_qemu()
        end,
        case ((not al_truthy(HostA64)) andalso (Qbin =:= nil orelse Qbin =:= [])) of
            true -> al_cons(nil, "--jit-aln --target aarch64-linux requires qemu-aarch64 on this host (not found)");
            false ->
                Cr = xac_jit_resolve_comp_for(Opts, SelfDir, "alien-compiler-a64"),
                case al_null(al_car(Cr)) of
                    true -> Cr;
                    false ->
                        Comp = al_cdr(Cr),
                        Info = xac_jit_inspect_bin(Comp),
                        case (al_cdr(Info) =:= 'a64-air-jit') of
                            true -> case (Qbin =:= nil orelse Qbin =:= []) of
                                true -> [true | al_cons(nil, Comp)];
                                false -> [true | al_cons([Qbin], xac_jit_abs_comp(Comp))]
                            end;
                            false -> case (al_car(Info) =:= 183) of
                                true -> al_cons(nil, ("--jit-aln --target aarch64-linux requires a JIT-capable AArch64 AIR compiler binary (missing A64 AIR JIT ELF note in: " ++ Comp ++ ")"));
                                false -> al_cons(nil, ("--jit-aln --target aarch64-linux requires an AArch64 AIR compiler binary (pass --compiler <aarch64-compiler>; got non-AArch64 binary: " ++ Comp ++ ")"))
                            end
                        end
                end
        end;
        false -> Cr_1 = xac_resolve_compiler(Opts, SelfDir),
        case al_null(al_car(Cr_1)) of
            true -> Cr_1;
            false ->
                Comp_1 = al_cdr(Cr_1),
                case (al_cdr(xac_jit_inspect_bin(Comp_1)) =:= 'm4b-x64-jit') of
                    true -> [true | al_cons(nil, Comp_1)];
                    false -> al_cons(nil, ("--jit-aln requires a JIT-capable x86-64 compiler binary (missing M4B x86-64 JIT ELF note in: " ++ Comp_1 ++ ")"))
                end
        end
    end.

%% Snapshot inputs into a private temp dir, execute the generated Tier-1/Tier-2 JIT sandbox driver (behind `exec-pfx`,
%% e.g. qemu-aarch64, when non-nil), and format output.
% !caps: (!io !fs !exec !try)
% -spec xac_sjit_run_driver(xac_opts(), xac_strlist(), string(), string(), list(any()), string(), string(), string(), string(), string(), boolean(), integer()) -> integer().
xac_sjit_run_driver(Opts, ExecPfx, Compiler, JitPath, IoPack, FnName, CapsStr, MaxBytes, MaxSteps, TimeoutMs, SafeJit, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "jit", e, 1, T0)),
        (tmp_dir(xac_mktemp_dir("xa_cli_sjit")))(),
        [begin
            InputPath = xac_path_join('tmp-dir', "input.aln"),
            DriverPath = xac_path_join('tmp-dir', "driver.aln"),
            Src = al_nth(0, IoPack),
            ArgsSrc = al_nth(1, IoPack),
            ArgsBody = case al_truthy(ArgsSrc) of
                true ->
                    Sb = xac_skip_shebang(ArgsSrc, al_len(ArgsSrc)),
                    case (Sb > 0) of
                        true -> al_sub(ArgsSrc, Sb, al_len(ArgsSrc));
                        false -> ArgsSrc
                    end;
                false -> nil
            end,
            FargData = al_nth(2, IoPack),
            LfargData = al_nth(3, IoPack),
            WrappedArgs = case al_truthy(ArgsBody) of
                true -> ("((" ++ ArgsBody ++ "\n))");
                false -> "((nil))"
            end,
            HasFarg = (not (FargData =:= nil orelse FargData =:= [])),
            HasLfarg = (not (LfargData =:= nil orelse LfargData =:= [])),
            FargSnap = case al_truthy(HasFarg) of
                true -> xac_path_join('tmp-dir', "file_arg.dat");
                false -> nil
            end,
            LfargSnap = case al_truthy(HasLfarg) of
                true -> xac_path_join('tmp-dir', "aln_file_arg.aln");
                false -> nil
            end,
            _W1 = write_file(InputPath, Src),
            _W1b = case al_truthy(HasFarg) of
                true -> write_file(FargSnap, FargData);
                false -> nil
            end,
            _W1c = case al_truthy(HasLfarg) of
                true -> write_file(LfargSnap, LfargData);
                false -> nil
            end,
            Drv = xac_sjit_driver_src(FargSnap, HasLfarg, FnName, CapsStr, MaxBytes, MaxSteps, TimeoutMs, SafeJit),
            _W3 = write_file(DriverPath, Drv),
            InFlag = case al_truthy(SafeJit) of
                true -> "--file-arg";
                false -> "--aln-file-arg"
            end,
            R0 = lists:reverse((ExecPfx ++ [
            Compiler,
            "--jit-aln",
            DriverPath,
            "--call",
            "xac-safe-jit-run",
            InFlag,
            InputPath,
            "--args",
            WrappedArgs
        ])),
            R0b = case al_truthy(HasLfarg) of
                true -> xac_push_opt_kv(R0, "--aln-file-arg", LfargSnap);
                false -> R0
            end,
            R1 = xac_push_opt_flag(R0b, "--raw", maps:get("raw", Opts, nil)),
            R2 = xac_push_opt_flag(R1, "--format-program", maps:get("format-program", Opts, nil)),
            R3 = xac_push_opt_flag(R2, "--gc-stats", maps:get("gc-stats", Opts, nil)),
            GcszS = maps:get("gc-size", Opts, nil),
            R4 = case al_truthy(xac_pos_uint_str(GcszS)) of
                true -> xac_push_opt_kv(R3, "--gc-size", GcszS);
                false -> R3
            end,
            R5 = xac_push_opt_flag(R4, "--no-typecheck", maps:get("no-typecheck", Opts, nil)),
            R6 = xac_push_opt_flag(R5, "--strict-types", maps:get("strict-types", Opts, nil)),
            Cmd = lists:reverse(R6),
            Ex = sys_exec(Cmd, ""),
            _Rm = xac_rm_temp_dir('tmp-dir'),
            Rc = al_nth(0, Ex),
            Out = al_nth(1, Ex),
            Err = al_nth(2, Ex),
            Nrc = xac_norm_rc(Rc),
            ModeS = case al_truthy(SafeJit) of
                true -> "safe-jit";
                false -> "sandbox"
            end,
            case al_truthy(maps:get("json", Opts, nil)) of
                true ->
                    case (Rc =:= 0) of
                        true ->
                            print(
                                bytes_concat(
                                    [
                                        "{\"ok\":true,\"stage\":\"jit\",\"mode\":",
                                        xac_json_str(ModeS),
                                        ",\"file\":",
                                        xac_json_str(JitPath),
                                        ",\"fn\":",
                                        xac_json_str(FnName),
                                        ",\"stdout\":",
                                        xac_json_str(Out),
                                        ",\"stderr\":",
                                        xac_json_str(Err),
                                        ",\"rc\":0,\"ms\":",
                                        xac_format_ms((sys_time_ns() - T0)),
                                        "}"
                                    ]
                                )
                            ),
                            0;
                        false ->
                            xac_emit_json_err_fn(
                                "jit",
                                xac_pick_err_msg(Out, Err, "JIT sandbox execution failed"),
                                FnName,
                                Nrc,
                                T0
                            )
                    end;
                false ->
                    xac_forward_io(Out, Err),
                    Nrc
            end
        end]
    ).

%% Handle --jit-aln with --sandbox or --safe-jit: enforce size/limit/caps guards, read inputs, and launch the sandbox driver.
% !caps: (!io !fs !exec !try)
% -spec xac_do_jit_sandboxed(xac_opts(), string(), boolean(), integer()) -> integer().
xac_do_jit_sandboxed(Opts, SelfDir, SafeJit, T0) ->
    CapsStr = al_map_get_or(Opts, "caps", "none"),
    MaxBytes = al_map_get_or(Opts, "max-bytes", "4194304"),
    MaxSteps = al_map_get_or(Opts, "max-steps", "1000000"),
    TimeoutMs = al_map_get_or(Opts, "timeout-ms", "5000"),
    FnName = al_map_get_or(Opts, "run", "main"),
    JitPath = maps:get("jit-aln", Opts, nil),
    ArgsRaw = maps:get("args", Opts, nil),
    Farg = maps:get("file-arg", Opts, nil),
    Lfarg = maps:get("aln-file-arg", Opts, nil),
    case al_truthy(maps:get("check-contracts", Opts, nil)) of
        true -> xac_err_opts(
            Opts,
            "jit",
            "--jit-aln --sandbox/--safe-jit does not support --check-contracts",
            1,
            T0
        );
        false -> case (al_truthy(SafeJit) andalso (not (CapsStr =:= "none"))) of
            true -> xac_err_opts(Opts, "jit", "--safe-jit requires --caps none (fail closed)", 1, T0);
            false -> case (not (al_truthy(xac_eval_limit_ok_p(MaxBytes)) andalso
                al_truthy(xac_eval_limit_ok_p(MaxSteps)) andalso
                al_truthy(xac_eval_limit_ok_p(TimeoutMs)))) of
                true -> xac_err_opts(
                    Opts,
                    "jit",
                    "--max-bytes, --max-steps, and --timeout-ms must be positive decimal integers (at most 18 digits)",
                    1,
                    T0
                );
                false -> case ((al_len(FnName) =:= 0) orelse
                    al_truthy(xac_has_bad_ctrl_p(FnName)) orelse
                    al_truthy(xac_has_bad_ctrl_p(CapsStr)) orelse
                    al_truthy(xac_has_bad_ctrl_p(JitPath)) orelse
                    al_truthy(xac_has_bad_ctrl_p(ArgsRaw)) orelse
                    al_truthy(xac_has_bad_ctrl_p(Farg)) orelse
                    al_truthy(xac_has_bad_ctrl_p(Lfarg))) of
                    true -> xac_err_opts(
                        Opts,
                        "jit",
                        "unsafe control character or empty function name in safe-jit input",
                        1,
                        T0
                    );
                    false -> case ((not (ArgsRaw =:= nil orelse ArgsRaw =:= [])) andalso (al_len(ArgsRaw) > 1048576)) of
                        true -> xac_err_opts(Opts, "jit", "--args exceeds 1048576 byte limit", 1, T0);
                        false -> case (not al_truthy(xac_regular_file_p(JitPath))) of
                            true -> xac_err_opts(Opts, "jit", ("JIT input file not found: " ++ JitPath), 1, T0);
                            false -> case (xac_file_size(JitPath) > 1048576) of
                                true -> xac_err_opts(Opts, "jit", ("JIT input file exceeds 1048576 byte limit: " ++ JitPath), 1, T0);
                                false -> case ((not (Farg =:= nil orelse Farg =:= [])) andalso
                                    ((not al_truthy(xac_regular_file_p(Farg))) orelse (xac_file_size(Farg) > 1048576))) of
                                    true -> xac_err_opts(Opts, "jit", ("--file-arg missing or exceeds 1048576 byte limit: " ++ Farg), 1, T0);
                                    false -> case ((not (Lfarg =:= nil orelse Lfarg =:= [])) andalso
                                        ((not al_truthy(xac_regular_file_p(Lfarg))) orelse (xac_file_size(Lfarg) > 1048576))) of
                                        true -> xac_err_opts(
                                            Opts,
                                            "jit",
                                            ("--aln-file-arg missing or exceeds 1048576 byte limit: " ++ Lfarg),
                                            1,
                                            T0
                                        );
                                        false -> xac_let_ok_with(
                                            e(xac_err_opts(Opts, "jit", e, 1, T0)),
                                            (args_src(xac_validate_args(ArgsRaw)))(runner(xac_jit_resolve_runner(Opts, SelfDir))),
                                            [begin
                                                Src = read_file(JitPath),
                                                FargData = case (Farg =:= nil orelse Farg =:= []) of
                                                    true -> nil;
                                                    false -> read_file(Farg)
                                                end,
                                                LfargData = case (Lfarg =:= nil orelse Lfarg =:= []) of
                                                    true -> nil;
                                                    false -> read_file(Lfarg)
                                                end,
                                                case (al_len(Src) > 1048576) of
                                                    true -> xac_err_opts(Opts, "jit", ("JIT input file exceeds 1048576 byte limit: " ++ JitPath), 1, T0);
                                                    false -> case ((not (FargData =:= nil orelse FargData =:= [])) andalso (al_len(FargData) > 1048576)) of
                                                        true -> xac_err_opts(Opts, "jit", ("--file-arg exceeds 1048576 byte limit: " ++ Farg), 1, T0);
                                                        false -> case ((not (LfargData =:= nil orelse LfargData =:= [])) andalso (al_len(LfargData) > 1048576)) of
                                                            true -> xac_err_opts(Opts, "jit", ("--aln-file-arg exceeds 1048576 byte limit: " ++ Lfarg), 1, T0);
                                                            false -> xac_sjit_run_driver(
                                                                Opts,
                                                                al_car(runner),
                                                                al_cdr(runner),
                                                                JitPath,
                                                                [Src, 'args-src', FargData, LfargData],
                                                                FnName,
                                                                CapsStr,
                                                                MaxBytes,
                                                                MaxSteps,
                                                                TimeoutMs,
                                                                SafeJit,
                                                                T0
                                                            )
                                                        end
                                                    end
                                                end
                                            end]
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

%% Handle --jit-aln: validate the target (x86-64, or aarch64-linux through qemu off-host), then route
%% --sandbox/--safe-jit to the sandboxed driver or bundle imports and invoke direct in-process JIT.
% !caps: (!io !fs !exec !try)
% -spec xac_do_jit(xac_opts(), string(), integer()) -> integer().
xac_do_jit(Opts, SelfDir, T0) ->
    SafeJit = (not al_null(maps:get("safe-jit", Opts, nil))),
    Sandbox = (not al_null(maps:get("sandbox", Opts, nil))),
    A64 = xac_a64_target_p(Opts),
    case (not al_null(maps:get("bench", Opts, nil))) of
        true -> xac_err_opts(Opts, "jit", "--jit-aln does not support --bench", 1, T0);
        false -> case al_truthy(maps:get("profile", Opts, nil)) of
            true -> xac_err_opts(Opts, "jit", "--jit-aln does not support --profile / --profile-json", 1, T0);
            false -> case (not al_null(maps:get("trace", Opts, nil))) of
                true -> xac_err_opts(Opts, "jit", "--jit-aln does not support --trace", 1, T0);
                false -> case al_truthy(maps:get("format-program", Opts, nil)) of
                    true -> xac_err_opts(Opts, "jit", "--jit-aln does not support --format-program", 1, T0);
                    false -> case (al_truthy(A64) andalso al_truthy(SafeJit) andalso (not al_truthy(xac_jit_host_a64_p()))) of
                        true -> xac_err_opts(
                            Opts,
                            "jit",
                            "--jit-aln --target aarch64-linux --safe-jit requires a native aarch64 host (seccomp-bpf is unsupported under qemu-aarch64; use --sandbox for Tier-1 in-process sandboxing)",
                            1,
                            T0
                        );
                        false -> case (al_truthy(SafeJit) orelse al_truthy(Sandbox)) of
                            true -> xac_do_jit_sandboxed(Opts, SelfDir, SafeJit, T0);
                            false -> SecErr = xac_unsupported_sec_flags_err(Opts, "--jit-aln"),
                            case (not (SecErr =:= nil orelse SecErr =:= [])) of
                                true -> xac_err_opts(Opts, "jit", SecErr, 1, T0);
                                false ->
                                    JitPath = maps:get("jit-aln", Opts, nil),
                                    case (not al_truthy(xac_regular_file_p(JitPath))) of
                                        true -> xac_err_opts(Opts, "jit", ("JIT input file not found: " ++ JitPath), 1, T0);
                                        false ->
                                            xac_let_ok_with(
                                                e(xac_err_opts(Opts, "jit", e, 1, T0)),
                                                (runner(xac_jit_resolve_runner(Opts, SelfDir)))(),
                                                [xac_let_tagged(
                                                    e(xac_err_opts(Opts, "jit", e, 1, T0)),
                                                    bundled,
                                                    'bundled-path',
                                                    bpair,
                                                    xac_prepare_bundled_file_ex(Opts, JitPath, nil, SelfDir, runner),
                                                    [begin
                                                        Mac = xac_macro_compile_input(Opts, runner, 'bundled-path', bpair),
                                                        Mpair = case (al_car(Mac) =:= expanded) of
                                                            true -> al_cdr(Mac);
                                                            false -> nil
                                                        end,
                                                        WorkPath = case al_truthy(Mpair) of
                                                            true -> al_cdr(Mpair);
                                                            false -> 'bundled-path'
                                                        end,
                                                        Compiler = al_cdr(runner),
                                                        RunFn = maps:get("run", Opts, nil),
                                                        Base0 = (al_car(runner) ++ case al_truthy(maps:get("no-typecheck", Opts, nil)) of
                                                        true -> [Compiler, "--no-typecheck", "--jit-aln", WorkPath];
                                                        false -> case al_truthy(maps:get("strict-types", Opts, nil)) of
                                                            true -> [Compiler, "--strict-types", "--jit-aln", WorkPath];
                                                            false -> [Compiler, "--jit-aln", WorkPath]
                                                        end
                                                    end),
                                                        Base1 = case (RunFn =:= nil orelse RunFn =:= []) of
                                                            true -> Base0;
                                                            false -> (Base0 ++ ["--call", RunFn])
                                                        end,
                                                        Cmd = xac_append_run_flags(Base1, Opts),
                                                        Ex = sys_exec(Cmd, ""),
                                                        Rc = al_nth(0, Ex),
                                                        Out = al_nth(1, Ex),
                                                        Err = al_nth(2, Ex),
                                                        Nrc = xac_norm_rc(Rc),
                                                        xac_cleanup_mac(Mpair),
                                                        xac_cleanup_bundle(bpair),
                                                        case al_truthy(maps:get("json", Opts, nil)) of
                                                            true ->
                                                                case (Rc =:= 0) of
                                                                    true ->
                                                                        print(
                                                                            bytes_concat(
                                                                                [
                                                                                    "{\"ok\":true,\"stage\":\"jit\",\"file\":",
                                                                                    xac_json_str(JitPath),
                                                                                    ",\"stdout\":",
                                                                                    xac_json_str(Out),
                                                                                    ",\"stderr\":",
                                                                                    xac_json_str(Err),
                                                                                    ",\"rc\":0,\"ms\":",
                                                                                    xac_format_ms((sys_time_ns() - T0)),
                                                                                    "}"
                                                                                ]
                                                                            )
                                                                        ),
                                                                        0;
                                                                    false -> xac_emit_json_err("jit", xac_pick_err_msg(Out, Err, "JIT execution failed"), Nrc, T0)
                                                                end;
                                                            false ->
                                                                xac_forward_io(Out, Err),
                                                                Nrc
                                                        end
                                                    end]
                                                )]
                                            )
                                    end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Build the compiler CLI input flags for either --aln-manifest or --aln-file-arg.
% -spec xac_input_flags(xac_opts()) -> xac_strlist().
xac_input_flags(Opts) ->
    Man = maps:get("manifest", Opts, nil),
    case (not (Man =:= nil orelse Man =:= [])) of
        true -> ["--aln-manifest", Man];
        false -> ["--aln-file-arg", maps:get("file", Opts, nil)]
    end.

%% Print the human-readable build summary line using a precomputed byte size when >= 0 to avoid re-statting output.
% local
% !caps: (!io !fs-ro !try)
% -spec xac_build_summary_sized(xac_opts(), string(), string(), integer(), integer()) -> any().
xac_build_summary_sized(Opts, BinPath, Backend, T0, KnownSz) ->
    T1 = sys_time_ns(),
    Sz = case (KnownSz >= 0) of
        true -> KnownSz;
        false -> xac_file_size(BinPath)
    end,
    Ms = xac_format_ms((T1 - T0)),
    Desc = case al_truthy(xac_non_x64_target_p(Opts)) of
        true -> ("target=" ++ maps:get("target", Opts, nil));
        false -> ("backend=" ++ Backend)
    end,
    print(("Built " ++ BinPath ++ " (" ++ al_str(Sz) ++ " B, " ++ Desc ++ ") in " ++ Ms ++ " ms")).

%% Print the human-readable build summary line with output size, backend/target, and elapsed ms.
% !caps: (!io !fs-ro !try)
% -spec xac_build_summary(xac_opts(), string(), string(), integer()) -> any().
xac_build_summary(Opts, BinPath, Backend, T0) ->
    xac_build_summary_sized(Opts, BinPath, Backend, T0, -1).

%% Emit compile-stage success output as single-line JSON or stderr diagnostics plus build summary, reusing known-sz when >= 0.
% local
% !caps: (!io !fs !try)
% -spec xac_emit_build_ok_sized(xac_opts(), string(), string(), string(), integer(), integer()) -> any().
xac_emit_build_ok_sized(Opts, BinPath, Backend, Err, T0, KnownSz) ->
    case al_truthy(maps:get("json", Opts, nil)) of
        true ->
            T1 = sys_time_ns(),
            Sz = case (KnownSz >= 0) of
                true -> KnownSz;
                false -> xac_file_size(BinPath)
            end,
            Ms = xac_format_ms((T1 - T0)),
            TgtJson = case al_truthy(xac_non_x64_target_p(Opts)) of
                true -> (",\"target\":" ++ xac_json_str(maps:get("target", Opts, nil)));
                false -> ""
            end,
            print(
                bytes_concat(
                    [
                        "{\"ok\":true,\"stage\":\"compile\",\"bin\":",
                        xac_json_str(BinPath),
                        ",\"bytes\":",
                        al_str(Sz),
                        ",\"backend\":",
                        xac_json_str(Backend),
                        TgtJson,
                        ",\"ms\":",
                        Ms,
                        "}"
                    ]
                )
            );
        false ->
            xac_write_stderr(Err),
            xac_build_summary_sized(Opts, BinPath, Backend, T0, KnownSz)
    end.

%% Emit compile-stage success output as single-line JSON or stderr diagnostics plus a build summary.
% !caps: (!io !fs !try)
% -spec xac_emit_build_ok(xac_opts(), string(), string(), string(), integer()) -> any().
xac_emit_build_ok(Opts, BinPath, Backend, Err, T0) ->
    xac_emit_build_ok_sized(Opts, BinPath, Backend, Err, T0, -1).

%% Build next to the destination so publication is a same-filesystem rename.
% !caps: (!fs-ro !exec !try)
% -spec xac_build_staging_dir(any()) -> xac_result(string()).
xac_build_staging_dir(Destination) ->
    case (Destination =:= nil orelse Destination =:= []) of
        true -> xac_mktemp_dir("xa_cli_bin");
        false ->
            Template = xac_path_join(xac_dirname(Destination), ".alien-build.XXXXXX"),
            Ex = sys_exec(["mktemp", "-d", "--", Template], ""),
            Out = al_car(al_cdr(Ex)),
            case ((al_car(Ex) =:= 0) andalso (al_len(Out) > 1)) of
                true -> al_cons(true, al_sub(Out, 0, al_wrap((al_len(Out) - 1))));
                false -> al_cons(nil, "failed to create private staging directory next to output")
            end
    end.

%% Atomically rename a staged binary into the requested --bin destination and emit build success output with known byte size.
% local
% !caps: (!io !fs !try)
% -spec xac_finish_build_sized(xac_opts(), string(), string(), string(), integer(), boolean(), integer()) -> integer().
xac_finish_build_sized(Opts, Staged, Backend, Err, T0, EmitOk, KnownSz) ->
    Destination = maps:get("bin", Opts, nil),
    case (al_truthy(Destination) andalso (not al_truthy(sys_rename(Staged, Destination)))) of
        true -> xac_err_opts(Opts, "compile", ("could not publish output: " ++ Destination), 1, T0);
        false ->
            case al_truthy(EmitOk) of
                true ->
                    xac_emit_build_ok_sized(
                        Opts,
                        case Destination of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Staged end,
                        Backend,
                        Err,
                        T0,
                        KnownSz
                    );
                false -> nil
            end,
            0
    end.

%% Atomically rename a staged binary into the requested --bin destination and emit build success output.
% !caps: (!io !fs !try)
% -spec xac_finish_build(xac_opts(), string(), string(), string(), integer(), boolean()) -> integer().
xac_finish_build(Opts, Staged, Backend, Err, T0, EmitOk) ->
    xac_finish_build_sized(Opts, Staged, Backend, Err, T0, EmitOk, -1).

%% Report a compile-stage failure via structured JSON or forwarded child stdout/stderr.
% !caps: (!io !fs)
% -spec xac_emit_build_fail(xac_opts(), string(), string(), integer(), string(), integer()) -> integer().
xac_emit_build_fail(Opts, Out, Err, Rc, Fallback, T0) ->
    Nrc = xac_norm_rc(Rc),
    case al_truthy(maps:get("json", Opts, nil)) of
        true -> xac_emit_json_err("compile", xac_pick_err_msg(Out, Err, Fallback), Nrc, T0);
        false ->
            xac_forward_io(Out, Err),
            Nrc
    end.

%% Compile and link via the incremental XAO linker (alien-link), generating a temp manifest for single/bundled files.
% !caps: (!io !fs !exec !try)
% -spec xac_build_xao(xac_opts(), string(), string(), string(), integer(), boolean()) -> integer().
xac_build_xao(Opts, Compiler, SelfDir, BinPath, T0, EmitOk) ->
    SecErr = xac_unsupported_xao_flags_err(Opts, "--xao-cache"),
    XaoDir = maps:get("xao-cache", Opts, nil),
    BadXao = case (not (XaoDir =:= nil orelse XaoDir =:= [])) of
        true ->
            case (al_len(XaoDir) =:= 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xac_has_bad_path_ctrl_p(XaoDir)
            end;
        false -> nil
    end,
    XaoHit = case ((not (SecErr =:= nil orelse SecErr =:= [])) orelse
        (XaoDir =:= nil orelse XaoDir =:= []) orelse
        al_truthy(BadXao)) of
        true -> nil;
        false -> xac_path_symlink_hit(XaoDir)
    end,
    case (not (SecErr =:= nil orelse SecErr =:= [])) of
        true -> xac_err_opts(Opts, "compile", SecErr, 1, T0);
        false -> case al_truthy(BadXao) of
            true -> xac_err_opts(Opts, "compile", "invalid --xao-cache path", 1, T0);
            false -> case (not (XaoHit =:= nil orelse XaoHit =:= [])) of
                true -> xac_err_opts(
                    Opts,
                    "compile",
                    ("Security error: refusing symlinked --xao-cache path: " ++ XaoHit),
                    1,
                    T0
                );
                false -> xac_let_ok_with(
                    e(xac_err_opts(Opts, "compile", e, 1, T0)),
                    (linker(xac_resolve_xao_linker(Opts, SelfDir)))(),
                    [case al_truthy(xac_output_alias_p(BinPath, linker)) of
                        true -> xac_err_opts(Opts, "compile", "output aliases the XAO linker", 1, T0);
                        false ->
                            ManOpt = maps:get("manifest", Opts, nil),
                            xac_let_ok_with(
                                e(xac_err_opts(Opts, "compile", e, 1, T0)),
                                (tmp_dir(
                                    case (ManOpt =:= nil orelse ManOpt =:= []) of
                                        true -> xac_mktemp_dir("xa_cli_man");
                                        false -> [true]
                                    end
                                ))(),
                                [begin
                                    TmpMan = case (ManOpt =:= nil orelse ManOpt =:= []) of
                                        true -> xac_path_join('tmp-dir', "tmp.manifest");
                                        false -> nil
                                    end,
                                    ManPath = case (ManOpt =:= nil orelse ManOpt =:= []) of
                                        true -> TmpMan;
                                        false -> ManOpt
                                    end,
                                    case (not (TmpMan =:= nil orelse TmpMan =:= [])) of
                                        true ->
                                            Xfiles = maps:get("xao-files", Opts, nil),
                                            Mtxt = case (Xfiles =:= nil orelse Xfiles =:= []) of
                                                true -> (maps:get("file", Opts, nil) ++ "\n");
                                                false -> (string_join(Xfiles, "\n") ++ "\n")
                                            end,
                                            write_file(TmpMan, Mtxt);
                                        false -> nil
                                    end,
                                    WorkersS = maps:get("workers", Opts, nil),
                                    R0 = lists:reverse([linker, "--manifest", ManPath, "--out-elf", BinPath, "--compiler", Compiler, "--cache-dir", XaoDir]),
                                    R1 = case al_truthy(xac_pos_uint_str(WorkersS)) of
                                        true -> xac_push_opt_kv(R0, "--workers", WorkersS);
                                        false -> R0
                                    end,
                                    R2 = case al_truthy(xac_a64_target_p(Opts)) of
                                        true -> xac_push_opt_kv(R1, "--target", "aarch64-linux");
                                        false -> R1
                                    end,
                                    Cmd = lists:reverse(R2),
                                    Ex = sys_exec(Cmd, ""),
                                    Rc = al_nth(0, Ex),
                                    Out = al_nth(1, Ex),
                                    Err = al_nth(2, Ex),
                                    xac_rm_temp_dir('tmp-dir'),
                                    case ((not (Rc =:= 0)) andalso
                                        al_truthy(maps:get("xao-nan-fallback", Opts, nil)) andalso
                                        (ManOpt =:= nil orelse ManOpt =:= []) andalso
                                        (string_find((Out ++ Err), "Cannot serialize f64 NaN as Alien source", 0) >= 0)) of
                                        true -> -2;
                                        false -> case (not (Rc =:= 0)) of
                                            true -> xac_emit_build_fail(Opts, Out, Err, Rc, "xao linker failed", T0);
                                            false -> case (not al_truthy(xac_regular_file_p(BinPath))) of
                                                true -> case al_truthy(maps:get("json", Opts, nil)) of
                                                    true ->
                                                        xac_emit_json_err(
                                                            "compile",
                                                            xac_pick_err_msg(Out, Err, ("xao linker produced no output: " ++ BinPath)),
                                                            1,
                                                            T0
                                                        );
                                                    false ->
                                                        xac_forward_io(Out, Err),
                                                        xac_err(("xao linker produced no output: " ++ BinPath))
                                                end;
                                                false -> case al_truthy(EmitOk) of
                                                    true -> xac_emit_build_ok(Opts, BinPath, "xao", Err, T0);
                                                    false -> nil
                                                end,
                                                0
                                            end
                                        end
                                    end
                                end]
                            )
                    end]
                )
            end
        end
    end.

%% Build the argument S-expression for the x86-64 and AArch64 `*-full-prof` entrypoints: caps, shake unless
%% `--no-shake` (matching their packed defaults), profile, packed, O2, contract checks, trace target.
% -spec xac_air_full_prof_args(xac_opts()) -> string().
xac_air_full_prof_args(Opts) ->
    TraceRaw = maps:get("trace", Opts, nil),
    TraceEnc = case (TraceRaw =:= nil orelse TraceRaw =:= []) of
        true -> "nil";
        false -> xac_lisp_str(TraceRaw)
    end,
    ("(" ++ xac_lisp_str(al_map_get_or(Opts, "caps", "all")) ++ " " ++ case al_truthy(maps:get("no-shake", Opts, nil)) of
    true -> "nil ";
    false -> "t "
end ++ case al_truthy(maps:get("profile", Opts, nil)) of
    true -> "t ";
    false -> "nil "
end ++ "t " ++ case al_truthy(maps:get("o2", Opts, nil)) of
    true -> "t ";
    false -> "nil "
end ++ case al_truthy(maps:get("check-contracts", Opts, nil)) of
    true -> "t ";
    false -> "nil "
end ++ TraceEnc ++ ")").

%% Dispatch ELF compilation to the AIR x86-64 or AArch64 compiler entrypoint: the packed entry for default flags, else
%% the `*-full-prof` entry with the flag argument list.
% !caps: !exec
% -spec xac_run_elf_compile(xac_opts(), string(), string()) -> list(any()).
xac_run_elf_compile(Opts, Compiler, BinPath) ->
    case (al_truthy(xac_has_bad_ctrl_p(maps:get("caps", Opts, nil))) orelse
        al_truthy(xac_has_bad_ctrl_p(maps:get("trace", Opts, nil)))) of
        true -> [1, "", "unsafe control character in compiler option"];
        false ->
            IsA64 = xac_a64_target_p(Opts),
            UseFull = case maps:get("profile", Opts, nil) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not al_null(maps:get("caps", Opts, nil))) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (not al_null(maps:get("check-contracts", Opts, nil))) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (not al_null(maps:get("trace", Opts, nil))) of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            maps:get("no-shake", Opts, nil)
                                    end
                            end
                    end
            end,
            InFlags = xac_input_flags(Opts),
            GcszS = maps:get("gc-size", Opts, nil),
            Tail0 = case al_truthy(xac_pos_uint_str(GcszS)) of
                true -> ["--out-elf", BinPath, "--gc-size", GcszS];
                false -> ["--out-elf", BinPath]
            end,
            Tail1 = case al_truthy(maps:get("no-typecheck", Opts, nil)) of
                true -> (Tail0 ++ ["--no-typecheck"]);
                false -> case al_truthy(maps:get("strict-types", Opts, nil)) of
                    true -> (Tail0 ++ ["--strict-types"]);
                    false -> Tail0
                end
            end,
            Tail = case (al_truthy(IsA64) andalso al_truthy(maps:get("a64-lse", Opts, nil))) of
                true -> (Tail1 ++ ["--", "--a64-lse"]);
                false -> Tail1
            end,
            Cmd = case (al_truthy(maps:get("acr", Opts, nil)) andalso al_null(maps:get("acr-fastpath", Opts, nil))) of
                true -> Coop = maps:get("acr-coop", Opts, nil),
                O2 = maps:get("o2", Opts, nil),
                Base = case (al_truthy(IsA64) andalso al_truthy(Coop)) of
                    true -> "xa-acr-compile-a64-elf-coop-packed";
                    false -> case (al_truthy(IsA64) andalso al_truthy(O2)) of
                        true -> "xa-acr-compile-a64-elf-o2-packed";
                        false -> case al_truthy(IsA64) of
                            true -> "xa-acr-compile-a64-elf-packed";
                            false -> case al_truthy(Coop) of
                                true -> "xa-acr-compile-elf-coop-packed";
                                false -> case al_truthy(O2) of
                                    true -> "xa-acr-compile-elf-o2-packed";
                                    false -> "xa-acr-compile-elf-packed"
                                end
                            end
                        end
                    end
                end,
                Entry = case al_truthy(maps:get("acr-rt-qos", Opts, nil)) of
                    true -> xac_acr_rt_qos_entry(Base);
                    false -> Base
                end,
                append([Compiler, "--call", Entry], InFlags, Tail);
                false -> case al_truthy(UseFull) of
                    true -> append(
                        [
                            Compiler,
                            "--call",
                            case al_truthy(IsA64) of
                                true -> "xa-compile-air-a64-to-elf-full-prof";
                                false -> "xa-compile-air-m4b-elf-full-prof"
                            end
                        ],
                        InFlags,
                        ["--args", xac_air_full_prof_args(Opts)],
                        Tail
                    );
                    false -> case al_truthy(maps:get("o2", Opts, nil)) of
                        true -> append(
                            [
                                Compiler,
                                "--call",
                                case al_truthy(IsA64) of
                                    true -> "xa-compile-air-a64-to-elf-o2";
                                    false -> "xa-compile-air-m4b-elf-o2"
                                end
                            ],
                            InFlags,
                            Tail
                        );
                        false -> append(
                            [
                                Compiler,
                                "--call",
                                case al_truthy(IsA64) of
                                    true -> "xa-compile-air-a64-to-elf-packed";
                                    false -> "xa-compile-air-m4b-elf-packed"
                                end
                            ],
                            InFlags,
                            Tail
                        )
                    end
                end
            end,
            sys_exec(Cmd, "")
    end.

%% Invoke ELF compilation, verify the non-empty staged regular output file via lstat, and publish it with known byte size.
% !caps: (!io !fs !exec !try)
% -spec xac_build_elf_as(xac_opts(), string(), string(), string(), integer(), boolean()) -> integer().
xac_build_elf_as(Opts, Compiler, BinPath, Bname, T0, EmitOk) ->
    Ex = xac_run_elf_compile(Opts, Compiler, BinPath),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    Err = al_nth(2, Ex),
    case (not (Rc =:= 0)) of
        true -> xac_emit_build_fail(Opts, Out, Err, Rc, "compiler failed", T0);
        false ->
            St = xac_try_lstat(BinPath),
            case ((St =:= nil orelse St =:= []) orelse
                al_truthy(al_nth(3, St)) orelse
                (not ((al_nth(2, St) band 61440) =:= 32768)) orelse
                (al_nth(0, St) =< 0)) of
                true ->
                    case al_truthy(maps:get("json", Opts, nil)) of
                        true -> xac_emit_json_err("compile", xac_pick_err_msg(Out, Err, "compiler produced no output"), 1, T0);
                        false ->
                            xac_forward_io(Out, Err),
                            xac_err("compiler produced no output")
                    end;
                false -> xac_finish_build_sized(Opts, BinPath, Bname, Err, T0, EmitOk, al_nth(0, St))
            end
    end.

%% Compile an Alien source or manifest to an x86-64 ELF64 binary under the `x86-64` backend label.
% !caps: (!io !fs !exec !try)
% -spec xac_build_elf(xac_opts(), string(), string(), integer(), boolean()) -> integer().
xac_build_elf(Opts, Compiler, BinPath, T0, EmitOk) ->
    xac_build_elf_as(Opts, Compiler, BinPath, "x86-64", T0, EmitOk).

%% Check whether the requested build options are eligible for the warm AF_UNIX background compile daemon
%% (x86-64-linux ELF, without --out-obj/--link-*, XAO, `--gc-size` or profiling).
% -spec xac_fast_eligible_p(xac_opts()) -> boolean().
xac_fast_eligible_p(Opts) ->
    ((not al_null(maps:get("fast", Opts, nil))) andalso
        (not al_truthy(xac_non_x64_target_p(Opts))) andalso
        (not al_truthy(xac_obj_mode_p(Opts))) andalso
        al_null(maps:get("emit-air", Opts, nil)) andalso
        al_null(maps:get("emit-air-l", Opts, nil)) andalso
        al_null(maps:get("xao-cache", Opts, nil)) andalso
        al_null(maps:get("gc-size", Opts, nil)) andalso
        al_null(maps:get("profile", Opts, nil))).

%% Resolve the caller's physical working directory via getcwd(2) under xa-try, returning nil on failure.
% !caps: (!fs-ro !try)
% -spec xac_current_dir() -> any().
xac_current_dir() ->
    R = al_try(fun() -> sys_getcwd() end),
    case ((al_at(R, 0) =:= ok) andalso al_truthy(xac_abs_path_p(al_at(R, 1)))) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Absolutize a relative path against the caller's working directory for daemon IPC requests.
% -spec xac_caller_path(any(), string()) -> string().
xac_caller_path(Cwd, Path) ->
    case al_truthy(xac_abs_path_p(Path)) of
        true -> Path;
        false -> xac_path_join(Cwd, Path)
    end.

%% Attempt a warm AF_UNIX compile-v2 RPC against a fingerprint-verified daemon, returning nil to fall back to cold compile.
%% Requests carry the explicit `--no-typecheck` slot (14 elements) and shake unless `--no-shake`, mirroring the cold
%% `xa-compile-air-m4b-*` entries.
% !caps: (!fs !exec !try)
% -spec xac_try_build_fast(xac_opts(), string(), string()) -> boolean().
xac_try_build_fast(Opts, Compiler, BinPath) ->
    Man = maps:get("manifest", Opts, nil),
    Src = case Man of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            maps:get("file", Opts, nil)
    end,
    Cwd = xac_current_dir(),
    Caps = al_map_get_or(Opts, "caps", "all"),
    Trace = maps:get("trace", Opts, nil),
    case ((Cwd =:= nil orelse Cwd =:= []) orelse
        al_truthy(xac_has_bad_ctrl_p(Src)) orelse
        al_truthy(xac_has_bad_ctrl_p(Cwd)) orelse
        al_truthy(xac_has_bad_ctrl_p(BinPath)) orelse
        al_truthy(xac_has_bad_ctrl_p(Caps)) orelse
        al_truthy(xac_has_bad_ctrl_p(Trace))) of
        true -> nil;
        false ->
            Endpoint = xac_daemon_client_endpoint(Opts, Compiler),
            case al_null(al_car(Endpoint)) of
                true -> nil;
                false ->
                    Sock = al_car(al_cdr(Endpoint)),
                    Fingerprint = al_cdr(al_cdr(Endpoint)),
                    case (not al_truthy(xac_daemon_matches_p(Sock, Fingerprint))) of
                        true -> nil;
                        false ->
                            NoTcPart = case al_truthy(maps:get("no-typecheck", Opts, nil)) of
                                true -> " t";
                                false -> case al_truthy(maps:get("strict-types", Opts, nil)) of
                                    true -> " strict";
                                    false -> " nil"
                                end
                            end,
                            Shk = al_null(maps:get("no-shake", Opts, nil)),
                            Req = bytes_concat(
                                [
                                    "(compile-v2 ",
                                    xac_lisp_str(xac_caller_path(Cwd, Src)),
                                    " ",
                                    xac_lisp_str(xac_caller_path(Cwd, BinPath)),
                                    " ",
                                    xac_lisp_str(Caps),
                                    " ",
                                    case al_truthy(Shk) of
                                        true -> "t";
                                        false -> "nil"
                                    end,
                                    " t ",
                                    case al_truthy(maps:get("o2", Opts, nil)) of
                                        true -> "t";
                                        false -> "nil"
                                    end,
                                    " ",
                                    case al_truthy(maps:get("check-contracts", Opts, nil)) of
                                        true -> "t";
                                        false -> "nil"
                                    end,
                                    " ",
                                    case al_truthy(Trace) of
                                        true -> xac_lisp_str(Trace);
                                        false -> "nil"
                                    end,
                                    " ",
                                    case al_truthy(Man) of
                                        true -> "t";
                                        false -> "nil"
                                    end,
                                    " nil ",
                                    xac_lisp_str(Fingerprint),
                                    " ",
                                    xac_lisp_str(Cwd),
                                    NoTcPart,
                                    ")"
                                ]
                            ),
                            Res = xac_ux_rpc(Sock, Req, "30s", "30000"),
                            case al_truthy(al_car(Res)) of
                                true ->
                                    case al_truthy(xac_starts_with_p(al_cdr(Res), "OK ")) of
                                        true ->
                                            xac_regular_file_p(BinPath);
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end
            end
    end.

%% Locate an external host tool (qemu) in standard system bin dirs or an owner-, mode- and ancestor-verified
%% ~/.local/bin (`xac-sh-trust-fns`); the bare name when neither has it.
% !caps: !exec
% -spec xac_resolve_ext_bin(string()) -> string().
xac_resolve_ext_bin(Name) ->
    ShCmd = (xac_sh_trust_fns() ++ "; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; for d in /usr/bin /bin /usr/local/bin; do p=\"$d/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; exit 0; fi; done; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\" && chk_hit \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac"),
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Name], ""),
    P = case (al_car(Ex) =:= 0) of
        true -> al_car(al_cdr(Ex));
        false -> ""
    end,
    case (al_len(P) > 0) of
        true -> P;
        false -> Name
    end.

%% Execute the built binary's --run/--call entrypoint (or direct standalone execution for --acr without --bin),
%% applying optional ALIEN_ACR_WORKERS and qemu-aarch64 emulation, and cleaning up temporary executables afterward.
% !caps: (!io !fs !exec !try)
% -spec xac_run_built(xac_opts(), string(), boolean(), string(), integer()) -> integer().
xac_run_built(Opts, BinPath, TmpBin, UsedBackend, T0) ->
    RunFn = maps:get("run", Opts, nil),
    AcrAutoRun = case al_truthy(maps:get("acr", Opts, nil)) of
        true ->
            case al_truthy(TmpBin) of true -> (RunFn =:= nil orelse RunFn =:= []); false -> nil end;
        false -> nil
    end,
    case ((RunFn =:= nil orelse RunFn =:= []) andalso (not al_truthy(AcrAutoRun))) of
        true ->
            case al_truthy(TmpBin) of
                true -> xac_safe_unlink(BinPath);
                false -> nil
            end,
            0;
        false ->
            NeedQemu = case al_truthy(maps:get("acr", Opts, nil)) of
                true ->
                    case al_truthy(xac_a64_target_p(Opts)) of
                        true ->
                            (not al_truthy(xac_jit_host_a64_p()));
                        false -> nil
                    end;
                false -> nil
            end,
            Qbin = case al_truthy(NeedQemu) of
                true -> xac_jit_find_qemu();
                false -> nil
            end,
            case (al_truthy(NeedQemu) andalso (Qbin =:= nil orelse Qbin =:= [])) of
                true ->
                    case al_truthy(TmpBin) of
                        true -> xac_safe_unlink(BinPath);
                        false -> nil
                    end,
                    xac_err_opts(
                        Opts,
                        "run",
                        "--acr --target aarch64-linux execution requires qemu-aarch64 (not found)",
                        1,
                        T0
                    );
                false ->
                    ExePath = case al_truthy(NeedQemu) of
                        true -> xac_jit_abs_comp(BinPath);
                        false -> xac_explicit_path(BinPath)
                    end,
                    BaseCmd = case (RunFn =:= nil orelse RunFn =:= []) of
                        true -> [ExePath];
                        false -> [ExePath, "--call", RunFn]
                    end,
                    Cmd0 = xac_append_run_flags(BaseCmd, Opts),
                    Cmd1 = case al_truthy(NeedQemu) of
                        true -> al_cons(Qbin, Cmd0);
                        false -> Cmd0
                    end,
                    AcrW = maps:get("acr-workers", Opts, nil),
                    Cmd = case (not (AcrW =:= nil orelse AcrW =:= [])) of
                        true -> ["/bin/sh" | ["-c" | ["ALIEN_ACR_WORKERS=\"$1\"; shift; export ALIEN_ACR_WORKERS; exec \"$@\"" | ["alien-acr" | al_cons(AcrW, Cmd1)]]]];
                        false -> Cmd1
                    end,
                    Ex = sys_exec(Cmd, ""),
                    Rc = al_nth(0, Ex),
                    Out = al_nth(1, Ex),
                    Err = al_nth(2, Ex),
                    Nrc = xac_norm_rc(Rc),
                    case al_truthy(maps:get("json", Opts, nil)) of
                        true ->
                            case (Rc =:= 0) of
                                true ->
                                    print(
                                        bytes_concat(
                                            [
                                                "{\"ok\":true,\"stage\":\"run\",\"bin\":",
                                                xac_json_str(
                                                    case al_truthy(TmpBin) of
                                                        true -> "";
                                                        false -> BinPath
                                                    end
                                                ),
                                                ",\"backend\":",
                                                xac_json_str(UsedBackend),
                                                ",\"stdout\":",
                                                xac_json_str(Out),
                                                ",\"stderr\":",
                                                xac_json_str(Err),
                                                ",\"rc\":0,\"ms\":",
                                                xac_format_ms((sys_time_ns() - T0)),
                                                "}"
                                            ]
                                        )
                                    );
                                false -> xac_emit_json_err("run", xac_pick_err_msg(Out, Err, "program exited with non-zero status"), Nrc, T0)
                            end;
                        false -> xac_forward_io(Out, Err)
                    end,
                    case al_truthy(TmpBin) of
                        true -> xac_safe_unlink(BinPath);
                        false -> nil
                    end,
                    Nrc
            end
    end.

%% Check whether --acr builds an object: Apple Mach-O, Android ELF64, or an x86-64-linux / aarch64-linux library ELF64.
% -spec xac_acr_obj_target_p(xac_opts()) -> boolean().
xac_acr_obj_target_p(Opts) ->
    case xac_apple_target_p(Opts) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xac_android_target_p(Opts) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case al_truthy(xac_effective_lib_p(Opts)) of
                        true ->
                            case (xac_target_name(Opts) =:= "x86-64-linux") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    xac_a64_target_p(Opts)
                            end;
                        false -> nil
                    end
            end
    end.

%% Object format named in --acr object diagnostics ("a Mach-O" on Apple, "an ELF64" on Android).
% -spec xac_acr_obj_kind(xac_opts()) -> string().
xac_acr_obj_kind(Opts) ->
    case al_truthy(xac_apple_target_p(Opts)) of
        true -> "a Mach-O";
        false -> "an ELF64"
    end.

%% Compiler argv for an Apple or Android --acr object: the AArch64 ACR object compiler (Mach-O with the kqueue reactor on
%% Apple, ELF64 with the Linux epoll reactor and Bionic pthreads on aarch64-linux-android) or the tc-r15 x86-64 ACR
%% object compiler (x86-64-linux-android). iOS targets always build a library, like the stock object path.
% -spec xac_apple_acr_obj_argv(xac_opts(), string(), string()) -> xac_strlist().
xac_apple_acr_obj_argv(Opts, Compiler, ObjPath) ->
    Entry = case ((xac_target_name(Opts) =:= "x86-64-linux-android") orelse
        (xac_target_name(Opts) =:= "x86-64-linux")) of
        true -> "xa-acr-compile-x64-obj-cli";
        false -> "xa-acr-compile-a64-obj-cli"
    end,
    R0 = lists:reverse([Compiler, "--call", Entry, "--", "--target", xac_target_name(Opts), "--out-obj", ObjPath]),
    R1 = xac_push_opt_flag(R0, "--lib", xac_effective_lib_p(Opts)),
    R2 = xac_push_opt_kv(R1, "--lib-prefix", maps:get("lib-prefix", Opts, nil)),
    R2a = xac_push_opt_kv(R2, "--gc-size", maps:get("gc-size", Opts, nil)),
    R2b = xac_push_opt_kv(R2a, "--emit-header", maps:get("emit-header", Opts, nil)),
    R2c = xac_push_opt_kv(R2b, "--emit-modulemap", maps:get("emit-modulemap", Opts, nil)),
    R3 = al_cons(case al_truthy(maps:get("o2", Opts, nil)) of
    true -> "-O2";
    false -> "-O1"
end, R2c),
    R4 = xac_push_opt_kv(R3, "--file", maps:get("file", Opts, nil)),
    lists:reverse(R4).

%% Build deterministic compiler argv for --out-obj compilation (and --link-* temp object emission).
% -spec xac_obj_compile_argv(xac_opts(), string(), string()) -> xac_strlist().
xac_obj_compile_argv(Opts, Compiler, ObjPath) ->
    case (al_truthy(maps:get("acr", Opts, nil)) andalso al_truthy(xac_acr_obj_target_p(Opts))) of
        true -> xac_apple_acr_obj_argv(Opts, Compiler, ObjPath);
        false -> xac_stock_obj_compile_argv(Opts, Compiler, ObjPath)
    end.

%% Build the stock-runtime compiler argv for --out-obj compilation.
% -spec xac_stock_obj_compile_argv(xac_opts(), string(), string()) -> xac_strlist().
xac_stock_obj_compile_argv(Opts, Compiler, ObjPath) ->
    R0 = lists:reverse([
    Compiler,
    "--call",
    "xa-compile-air-obj-cli",
    "--",
    "--target",
    xac_target_name(Opts),
    "--out-obj",
    ObjPath
]),
    R1 = xac_push_opt_flag(R0, "--lib", xac_effective_lib_p(Opts)),
    R2 = xac_push_opt_kv(R1, "--lib-prefix", maps:get("lib-prefix", Opts, nil)),
    R3a = xac_push_opt_kv(R2, "--emit-header", maps:get("emit-header", Opts, nil)),
    R3 = xac_push_opt_kv(R3a, "--emit-modulemap", maps:get("emit-modulemap", Opts, nil)),
    R4 = xac_push_opt_kv(R3, "--minos", maps:get("minos", Opts, nil)),
    R5 = xac_push_opt_kv(R4, "--sdk-version", maps:get("sdk-version", Opts, nil)),
    R5a = xac_push_opt_kv(R5, "--gc-size", maps:get("gc-size", Opts, nil)),
    R6 = al_cons(case al_truthy(maps:get("o2", Opts, nil)) of
    true -> "-O2";
    false -> "-O1"
end, R5a),
    R7 = xac_push_opt_kv(R6, "--caps", maps:get("caps", Opts, nil)),
    R8 = case al_truthy(maps:get("no-typecheck", Opts, nil)) of
        true -> al_cons("--no-typecheck", R7);
        false -> case al_truthy(maps:get("strict-types", Opts, nil)) of
            true -> al_cons("--strict-types", R7);
            false -> R7
        end
    end,
    R9 = al_cons(case al_truthy(maps:get("no-shake", Opts, nil)) of
    true -> "--no-shake";
    false -> "--shake"
end, R8),
    R10 = xac_push_opt_flag(R9, "--check-contracts", maps:get("check-contracts", Opts, nil)),
    R10a = xac_push_opt_flag(R10, "--a64-lse", (not al_null(maps:get("a64-lse", Opts, nil)))),
    Man = maps:get("manifest", Opts, nil),
    R11 = case (not (Man =:= nil orelse Man =:= [])) of
        true -> xac_push_opt_kv(R10a, "--aln-manifest", Man);
        false -> xac_push_opt_kv(R10a, "--file", maps:get("file", Opts, nil))
    end,
    lists:reverse(R11).

%% Prefix each item in a reversed list with pfx in original CLI order (e.g. "-L" or "-l").
% -spec xac_prefix_link_args_loop(xac_strlist(), string(), xac_strlist()) -> xac_strlist().
xac_prefix_link_args_loop(Items, Pfx, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false -> xac_prefix_link_args_loop(al_cdr(Items), Pfx, al_cons((Pfx ++ al_car(Items)), Acc))
    end.

%% Locate a host linking tool (cc or ar) in vetted system/user directories, returning its path or nil.
% !caps: (!fs-ro !exec !try)
% -spec xac_find_host_bin(string()) -> any().
xac_find_host_bin(Name) ->
    xac_jit_find_qemu_one(Name).

%% Return the Android NDK clang driver name for the selected target and --android-api (e.g. aarch64-linux-android26-clang).
% -spec xac_android_clang_name(xac_opts()) -> string().
xac_android_clang_name(Opts) ->
    Arch = case (maps:get("target", Opts, nil) =:= "x86-64-linux-android") of
        true -> "x86_64";
        false -> "aarch64"
    end,
    (Arch ++ "-linux-android" ++ xac_android_api(Opts) ++ "-clang").

%% Probe one NDK root env var for toolchains/llvm/prebuilt/linux-x86_64/bin/<name>, returning a vetted path or nil.
% !caps: (!fs-ro !exec !try)
% -spec xac_ndk_env_probe(string(), string()) -> any().
xac_ndk_env_probe(Var, Name) ->
    Root = xac_getenv(Var),
    case ((Root =:= nil orelse Root =:= []) orelse
        (al_len(Root) =:= 0) orelse
        (not al_truthy(xac_abs_path_p(Root)))) of
        true -> nil;
        false ->
            P = xac_path_join(Root, ("toolchains/llvm/prebuilt/linux-x86_64/bin/" ++ Name)),
            case (al_truthy(xac_regular_file_p(P)) andalso al_truthy(xac_executable_p(P))) of
                true -> P;
                false -> nil
            end
    end.

%% Locate the Android NDK clang driver via ANDROID_NDK_HOME/ANDROID_NDK_ROOT/ANDROID_NDK or vetted PATH dirs.
% !caps: (!fs-ro !exec !try)
% -spec xac_find_android_clang(xac_opts()) -> any().
xac_find_android_clang(Opts) ->
    Name = xac_android_clang_name(Opts),
    P1 = xac_ndk_env_probe("ANDROID_NDK_HOME", Name),
    P2 = case (P1 =:= nil orelse P1 =:= []) of
        true -> xac_ndk_env_probe("ANDROID_NDK_ROOT", Name);
        false -> P1
    end,
    P3 = case (P2 =:= nil orelse P2 =:= []) of
        true -> xac_ndk_env_probe("ANDROID_NDK", Name);
        false -> P2
    end,
    case (P3 =:= nil orelse P3 =:= []) of
        true -> xac_find_host_bin(Name);
        false -> P3
    end.

%% Locate a Windows COFF linker (lld-link preferred, then link.exe), returning its path or nil.
% !caps: (!fs-ro !exec !try)
% -spec xac_find_win_linker() -> any().
xac_find_win_linker() ->
    L1 = xac_find_host_bin("lld-link"),
    case (L1 =:= nil orelse L1 =:= []) of
        true -> xac_find_host_bin("link.exe");
        false -> L1
    end.

%% Return t when an archiver path names llvm-ar (so Apple archives get `--format=darwin` and a symbol table).
% -spec xac_llvm_ar_path_p(string()) -> boolean().
xac_llvm_ar_path_p(P) ->
    (string_find(P, "llvm-ar", 0) >= 0).

%% Locate an archiver that writes a Darwin-format symbol table for Apple --link-staticlib: $LLVM_AR (absolute llvm-ar),
%% llvm-ar in vetted dirs, else the host BSD ar only on a macOS host; nil when none qualifies (GNU ar cannot index Mach-O).
% !caps: (!fs-ro !exec !try)
% -spec xac_find_apple_ar() -> any().
xac_find_apple_ar() ->
    Ev = xac_getenv("LLVM_AR"),
    P1 = case (is_list(Ev) andalso
        al_truthy(xac_abs_path_p(Ev)) andalso
        al_truthy(xac_llvm_ar_path_p(Ev)) andalso
        al_truthy(xac_regular_file_p(Ev)) andalso
        al_truthy(xac_executable_p(Ev))) of
        true -> Ev;
        false -> nil
    end,
    P2 = case (P1 =:= nil orelse P1 =:= []) of
        true -> xac_find_host_bin("llvm-ar");
        false -> P1
    end,
    case ((P2 =:= nil orelse P2 =:= []) andalso al_truthy(xac_host_darwin_p())) of
        true -> xac_find_host_bin("ar");
        false -> P2
    end.

%% Return the active link mode label (link-staticlib, link-shared, link-exe) or nil.
% -spec xac_link_mode(xac_opts()) -> any().
xac_link_mode(Opts) ->
    case (not al_null(maps:get("link-staticlib", Opts, nil))) of
        true -> "link-staticlib";
        false -> case (not al_null(maps:get("link-shared", Opts, nil))) of
            true -> "link-shared";
            false -> case (not al_null(maps:get("link-exe", Opts, nil))) of
                true -> "link-exe";
                false -> nil
            end
        end
    end.

%% Shell-quote each argv entry in order for a copy-pasteable diagnostic command line.
% -spec xac_argv_quote_loop(xac_strlist(), xac_strlist()) -> xac_strlist().
xac_argv_quote_loop(Argv, Acc) ->
    case (Argv =:= nil orelse Argv =:= []) of
        true -> lists:reverse(Acc);
        false -> xac_argv_quote_loop(al_cdr(Argv), al_cons(xac_sh_quote(al_car(Argv)), Acc))
    end.

%% Render an argv list as a single shell-quoted command line for diagnostics.
% -spec xac_argv_to_cmdline(xac_strlist()) -> string().
xac_argv_to_cmdline(Argv) ->
    string_join(xac_argv_quote_loop(Argv, nil), " ").

%% Check that the host or cross linker/archiver required by --link-exe/--link-shared/--link-staticlib exists.
%% Android needs the NDK clang driver and Windows needs lld-link/link.exe; missing tools fail with the exact command.
% !caps: (!fs-ro !exec !try)
% -spec xac_preflight_link_tool(xac_opts()) -> xac_result(any()).
xac_preflight_link_tool(Opts) ->
    Mode = xac_link_mode(Opts),
    Tgt = xac_target_name(Opts),
    Dest = case maps:get("link-exe", Opts, nil) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case maps:get("link-shared", Opts, nil) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    maps:get("link-staticlib", Opts, nil)
            end
    end,
    case (Mode =:= nil orelse Mode =:= []) of
        true -> [true];
        false -> case ((Mode =:= "link-staticlib") andalso al_truthy(xac_apple_target_p(Opts))) of
            true -> Ar = xac_find_apple_ar(),
            case (Ar =:= nil orelse Ar =:= []) of
                true -> al_cons(nil, ("--link-staticlib for " ++ Tgt ++ " requires llvm-ar (Darwin-format archive symbol table; GNU ar cannot index Mach-O):" ++ " set LLVM_AR=/abs/path/llvm-ar or install llvm-ar on PATH; exact command: " ++ xac_argv_to_cmdline(xac_build_host_link_argv(Opts, "llvm-ar", "<staged>/out.o", Dest))));
                false -> al_cons(true, Ar)
            end;
            false -> case (Mode =:= "link-staticlib") of
                true -> Ar_1 = xac_find_host_bin("ar"),
                case (Ar_1 =:= nil orelse Ar_1 =:= []) of
                    true -> al_cons(nil, "--link-staticlib requires host archiver 'ar' (not found on PATH)");
                    false -> al_cons(true, Ar_1)
                end;
                false -> case al_truthy(xac_android_target_p(Opts)) of
                    true -> Name = xac_android_clang_name(Opts),
                    Cl = xac_find_android_clang(Opts),
                    case (Cl =:= nil orelse Cl =:= []) of
                        true -> al_cons(nil, ("--" ++ Mode ++ " for " ++ Tgt ++ " requires Android NDK clang '" ++ Name ++ "' (not found on PATH or under $ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin);" ++ " exact command: " ++ xac_argv_to_cmdline(xac_build_host_link_argv(Opts, Name, "<staged>/out.o", Dest))));
                        false -> al_cons(true, Cl)
                    end;
                    false -> case al_truthy(xac_windows_target_p(Opts)) of
                        true -> Ln = xac_find_win_linker(),
                        case (Ln =:= nil orelse Ln =:= []) of
                            true -> al_cons(nil, ("--" ++ Mode ++ " for " ++ Tgt ++ " requires lld-link or link.exe (not found on PATH);" ++ " exact command: " ++ xac_argv_to_cmdline(xac_build_host_link_argv(Opts, "lld-link", "<staged>/out.obj", Dest))));
                            false -> al_cons(true, Ln)
                        end;
                        false -> Cc = case al_truthy(xac_apple_target_p(Opts)) of
                            true -> xac_find_apple_cc();
                            false -> xac_find_host_bin("cc")
                        end,
                        case (Cc =:= nil orelse Cc =:= []) of
                            true -> al_cons(nil, ("--" ++ Mode ++ " requires host C compiler 'cc' (not found on PATH)"));
                            false -> al_cons(true, Cc)
                        end
                    end
                end
            end
        end
    end.

%% Host C driver for Apple links: $CC when it names a vetted absolute executable or a bare tool name found by
%% `xac-find-host-bin` (as `cc` is), else `cc` (Apple clang on macOS; SDKROOT reaches it through the environment).
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_find_apple_cc() -> any().
xac_find_apple_cc() ->
    Ev = xac_getenv("CC"),
    Hit = case ((Ev =:= nil orelse Ev =:= []) orelse
        (al_len(Ev) =:= 0) orelse
        al_truthy(xac_has_bad_path_ctrl_p(Ev))) of
        true -> nil;
        false -> case al_truthy(xac_abs_path_p(Ev)) of
            true -> case al_truthy(xac_jit_safe_exec_p(Ev)) of
                true -> Ev;
                false -> nil
            end;
            false -> case (string_find(Ev, "/", 0) >= 0) of
                true -> nil;
                false -> xac_find_host_bin(Ev)
            end
        end
    end,
    case (Hit =:= nil orelse Hit =:= []) of
        true -> xac_find_host_bin("cc");
        false -> Hit
    end.

%% Prefix each item in a reversed list with pfx and append sfx in original CLI order (Windows /libpath: and .lib).
% -spec xac_wrap_link_args_loop(xac_strlist(), string(), string(), xac_strlist()) -> xac_strlist().
xac_wrap_link_args_loop(Items, Pfx, Sfx, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false -> xac_wrap_link_args_loop(al_cdr(Items), Pfx, Sfx, al_cons((Pfx ++ al_car(Items) ++ Sfx), Acc))
    end.

%% Build Windows lld-link/link.exe argv for a DLL (/dll /noentry) or console EXE against the staged COFF object.
% -spec xac_build_win_link_argv(xac_opts(), string(), string(), string()) -> xac_strlist().
xac_build_win_link_argv(Opts, Tool, ObjPath, OutPath) ->
    DirArgs = xac_wrap_link_args_loop(al_map_get_or(Opts, "link-dirs-rev", nil), "/libpath:", "", nil),
    LibArgs = xac_wrap_link_args_loop(al_map_get_or(Opts, "link-libs-rev", nil), "", ".lib", nil),
    SysLibs = ["kernel32.lib", "ws2_32.lib", "bcrypt.lib"],
    Head = case (not al_null(maps:get("link-shared", Opts, nil))) of
        true -> [Tool, "/nologo", "/dll", "/noentry", ("/out:" ++ OutPath), ObjPath];
        false -> [Tool, "/nologo", "/subsystem:console", ("/out:" ++ OutPath), ObjPath]
    end,
    append(
        Head,
        DirArgs,
        LibArgs,
        SysLibs,
        case (not al_null(maps:get("link-shared", Opts, nil))) of
            true -> nil;
            false -> ["libcmt.lib"]
        end
    ).

%% Build linker argv for --link-exe, --link-shared, or --link-staticlib against a staged object file
%% (host cc on Linux/Apple, NDK clang on Android, lld-link/link.exe on Windows, ar for static archives).
% -spec xac_build_host_link_argv(xac_opts(), string(), string(), string()) -> xac_strlist().
xac_build_host_link_argv(Opts, Tool, ObjPath, OutPath) ->
    DirArgs = xac_prefix_link_args_loop(al_map_get_or(Opts, "link-dirs-rev", nil), "-L", nil),
    LibArgs = xac_prefix_link_args_loop(al_map_get_or(Opts, "link-libs-rev", nil), "-l", nil),
    Apple = xac_apple_target_p(Opts),
    Android = xac_android_target_p(Opts),
    case ((not al_null(maps:get("link-staticlib", Opts, nil))) andalso
        al_truthy(Apple) andalso
        al_truthy(xac_llvm_ar_path_p(Tool))) of
        true -> [Tool, "rcsD", "--format=darwin", OutPath, ObjPath];
        false -> case (not al_null(maps:get("link-staticlib", Opts, nil))) of
            true -> [Tool, "rcs", OutPath, ObjPath];
            false -> case al_truthy(xac_windows_target_p(Opts)) of
                true -> xac_build_win_link_argv(Opts, Tool, ObjPath, OutPath);
                false -> case (not al_null(maps:get("link-shared", Opts, nil))) of
                    true -> Head = case al_truthy(Apple) of
                        true -> append([Tool, "-dynamiclib"], xac_darwin_link_arch_args(Opts), [ObjPath]);
                        false -> case al_truthy(Android) of
                            true -> [Tool, "-shared", ObjPath];
                            false -> [Tool, "-shared", ObjPath, "-pthread"]
                        end
                    end,
                    append(
                        Head,
                        DirArgs,
                        LibArgs,
                        case al_truthy(Android) of
                            true -> ["-llog", "-o", OutPath];
                            false -> ["-o", OutPath]
                        end
                    );
                    false -> Head_1 = case al_truthy(Apple) of
                        true -> append([Tool], xac_darwin_link_arch_args(Opts), [ObjPath]);
                        false -> case al_truthy(Android) of
                            true -> [Tool, ObjPath];
                            false -> [Tool, ObjPath, "-pthread"]
                        end
                    end,
                    append(
                        Head_1,
                        DirArgs,
                        LibArgs,
                        ["-o", OutPath],
                        case al_truthy(xac_darwin_target_p(Opts)) of
                            true -> ["-lpthread", "-lm"];
                            false -> nil
                        end
                    )
                end
            end
        end
    end.

%% clang driver flags pinning a macOS link to arm64 and to the object's LC_BUILD_VERSION minos (--minos, else 14.0), so
%% ld64 never warns that the object targets a newer macOS than the link; iOS links keep the toolchain defaults.
% local
% -spec xac_darwin_link_arch_args(xac_opts()) -> xac_strlist().
xac_darwin_link_arch_args(Opts) ->
    case al_truthy(xac_darwin_target_p(Opts)) of
        true -> ["-arch", "arm64", ("-mmacosx-version-min=" ++ al_map_get_or(Opts, "minos", "14.0"))];
        false -> nil
    end.

%% Return the staged object filename matching the target's object format (out.o, out.obj, or out.wasm).
% -spec xac_staged_obj_name(xac_opts()) -> string().
xac_staged_obj_name(Opts) ->
    case al_truthy(xac_windows_target_p(Opts)) of
        true -> "out.obj";
        false -> case al_truthy(xac_wasm_target_p(Opts)) of
            true -> "out.wasm";
            false -> "out.o"
        end
    end.

%% Print the exact Android NDK / Windows cross-link command line to stderr before running it (skipped under --json).
% !caps: (!io !fs)
% -spec xac_echo_cross_link_cmd(xac_opts(), xac_strlist()) -> any().
xac_echo_cross_link_cmd(Opts, Argv) ->
    case (al_null(maps:get("json", Opts, nil)) andalso
        al_null(maps:get("link-staticlib", Opts, nil)) andalso
        (al_truthy(xac_android_target_p(Opts)) orelse al_truthy(xac_windows_target_p(Opts)))) of
        true -> xac_write_stderr(("xa_cli: link: " ++ xac_argv_to_cmdline(Argv) ++ "\n"));
        false -> nil
    end.

%% Compile to a staged .o file and either publish --out-obj or invoke host cc/ar for --link-exe/--link-shared/--link-staticlib.
%% A native macOS `darwin-tmp-link` build links into a private temporary directory that is removed afterwards.
% !caps: (!io !fs !exec !try)
% -spec xac_do_compile_obj(xac_opts(), string(), integer()) -> integer().
xac_do_compile_obj(Opts, Compiler, T0) ->
    case al_truthy(maps:get("darwin-tmp-link", Opts, nil)) of
        true ->
            xac_let_ok_with(
                e(xac_err_opts(Opts, "compile", e, 1, T0)),
                (dir(xac_mktemp_dir("xa_cli_bin")))(),
                [begin
                    Rc = xac_do_compile_obj_at(al_put(Opts, "link-exe", xac_path_join(dir, "a.out")), Compiler, T0),
                    xac_rm_temp_dir(dir),
                    Rc
                end]
            );
        false -> xac_do_compile_obj_at(Opts, Compiler, T0)
    end.

%% `xac-do-compile-obj` for a resolved destination: a temporary macOS link runs only under --run or --acr (like the
%% Linux temporary ELF), prints no build line, and its executable is unlinked after the run.
% local
% !caps: (!io !fs !exec !try)
% -spec xac_do_compile_obj_at(xac_opts(), string(), integer()) -> integer().
xac_do_compile_obj_at(Opts, Compiler, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "compile", e, 1, T0)),
        (link_tool(xac_preflight_link_tool(Opts)))(),
        [begin
            OutObj = maps:get("out-obj", Opts, nil),
            LinkExe = maps:get("link-exe", Opts, nil),
            LinkShared = maps:get("link-shared", Opts, nil),
            LinkStatic = maps:get("link-staticlib", Opts, nil),
            Dest = case OutObj of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case LinkExe of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case LinkShared of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> LinkStatic end
                    end
            end,
            TmpLink = (not al_null(maps:get("darwin-tmp-link", Opts, nil))),
            WillRun = case (not (LinkExe =:= nil orelse LinkExe =:= [])) of
                true ->
                    case (not al_null(maps:get("run", Opts, nil))) of
                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                        _ ->
                            case al_truthy(TmpLink) of true -> (not al_null(maps:get("acr", Opts, nil))); false -> nil end
                    end;
                false -> nil
            end,
            EmitOk = case al_truthy(maps:get("json", Opts, nil)) of
                true -> (not al_truthy(WillRun));
                false -> case al_truthy(TmpLink) of
                    true -> nil;
                    false -> true
                end
            end,
            xac_let_ok_with(
                e(xac_err_opts(Opts, "compile", e, 1, T0)),
                (tmp_dir(xac_build_staging_dir(Dest)))(),
                [begin
                    StagedObj = xac_path_join('tmp-dir', xac_staged_obj_name(Opts)),
                    Cmd = xac_obj_compile_argv(Opts, Compiler, StagedObj),
                    Ex = sys_exec(Cmd, ""),
                    Rc = al_nth(0, Ex),
                    Out = al_nth(1, Ex),
                    Err = al_nth(2, Ex),
                    case (not (Rc =:= 0)) of
                        true -> xac_rm_temp_dir('tmp-dir'),
                        xac_emit_build_fail(Opts, Out, Err, Rc, "compiler failed", T0);
                        false -> case (not al_truthy(xac_regular_file_p(StagedObj))) of
                            true -> xac_rm_temp_dir('tmp-dir'),
                            case al_truthy(maps:get("json", Opts, nil)) of
                                true ->
                                    xac_emit_json_err(
                                        "compile",
                                        xac_pick_err_msg(Out, Err, "compiler produced no object output"),
                                        1,
                                        T0
                                    );
                                false ->
                                    xac_forward_io(Out, Err),
                                    xac_err("compiler produced no object output")
                            end;
                            false -> case (not (OutObj =:= nil orelse OutObj =:= [])) of
                                true -> PubOk = sys_rename(StagedObj, OutObj),
                                xac_rm_temp_dir('tmp-dir'),
                                case (not al_truthy(PubOk)) of
                                    true -> xac_err_opts(Opts, "compile", ("could not publish output: " ++ OutObj), 1, T0);
                                    false ->
                                        case al_truthy(EmitOk) of
                                            true -> xac_emit_build_ok(Opts, OutObj, "obj", Err, T0);
                                            false -> nil
                                        end,
                                        0
                                end;
                                false -> StagedLink = xac_path_join('tmp-dir', "out_linked"),
                                Lcmd = xac_build_host_link_argv(Opts, 'link-tool', StagedObj, StagedLink),
                                _Echo = xac_echo_cross_link_cmd(Opts, Lcmd),
                                Lex = sys_exec(Lcmd, ""),
                                Lrc = al_nth(0, Lex),
                                Lout = al_nth(1, Lex),
                                Lerr = al_nth(2, Lex),
                                Bname = case (not (LinkStatic =:= nil orelse LinkStatic =:= [])) of
                                    true -> "link-staticlib";
                                    false -> case (not (LinkShared =:= nil orelse LinkShared =:= [])) of
                                        true -> "link-shared";
                                        false -> "link-exe"
                                    end
                                end,
                                xac_safe_unlink(StagedObj),
                                case (not (Lrc =:= 0)) of
                                    true -> xac_rm_temp_dir('tmp-dir'),
                                    xac_emit_build_fail(Opts, Lout, Lerr, Lrc, (Bname ++ " failed"), T0);
                                    false -> case (not al_truthy(xac_regular_file_p(StagedLink))) of
                                        true -> xac_rm_temp_dir('tmp-dir'),
                                        case al_truthy(maps:get("json", Opts, nil)) of
                                            true -> xac_emit_json_err("compile", xac_pick_err_msg(Lout, Lerr, (Bname ++ " produced no output")), 1, T0);
                                            false ->
                                                xac_forward_io(Lout, Lerr),
                                                xac_err((Bname ++ " produced no output"))
                                        end;
                                        false -> case (not al_truthy(sys_rename(StagedLink, Dest))) of
                                            true -> xac_rm_temp_dir('tmp-dir'),
                                            xac_err_opts(Opts, "compile", ("could not publish output: " ++ Dest), 1, T0);
                                            false -> xac_rm_temp_dir('tmp-dir'),
                                            case al_truthy(EmitOk) of
                                                true -> xac_emit_build_ok(Opts, Dest, Bname, Lerr, T0);
                                                false -> nil
                                            end,
                                            case al_truthy(WillRun) of
                                                true -> xac_run_built(Opts, Dest, TmpLink, Bname, T0);
                                                false -> 0
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end]
            )
        end]
    ).

%% Allocate staging for a build: returns (cons t (vec tmp-dir staged-file)) or (cons nil err).
% local
% !caps: (!fs !exec !try)
% -spec xac_alloc_build_stage(xac_opts(), any(), any()) -> xac_result(any()).
xac_alloc_build_stage(Opts, Destination, XaoDestination) ->
    case al_truthy(XaoDestination) of
        true -> al_cons(true, al_vec([nil, nil]));
        false -> case ((not (Destination =:= nil orelse Destination =:= [])) andalso
            al_null(maps:get("xao-cache", Opts, nil)) andalso
            (not al_truthy(xac_fast_eligible_p(Opts)))) of
            true -> StageDir = xac_dirname(Destination),
            Sf = xac_alloc_staging_file(StageDir, ""),
            case ((is_list(Sf) andalso Sf =/= []) andalso (al_car(Sf) =:= file)) of
                true -> al_cons(true, al_vec([nil, al_cdr(Sf)]));
                false ->
                    Dr = xac_build_staging_dir(Destination),
                    case al_truthy(al_car(Dr)) of
                        true -> al_cons(true, al_vec([al_cdr(Dr), nil]));
                        false -> Dr
                    end
            end;
            false -> Dr_1 = xac_build_staging_dir(Destination),
            case al_truthy(al_car(Dr_1)) of
                true -> al_cons(true, al_vec([al_cdr(Dr_1), nil]));
                false -> Dr_1
            end
        end
    end.

%% Stage and execute the selected build (object/link, ACR, XAO, AArch64, fast daemon, or cold x86-64) and optionally run it.
% !caps: (!io !fs !net !exec !try)
% -spec xac_do_compile_with(xac_opts(), string(), string(), integer()) -> integer().
xac_do_compile_with(Opts, Compiler, SelfDir, T0) ->
    case al_truthy(xac_obj_mode_p(Opts)) of
        true -> xac_do_compile_obj(Opts, Compiler, T0);
        false ->
            Destination = maps:get("bin", Opts, nil),
            XaoDestination = case al_truthy(maps:get("xao-cache", Opts, nil)) of true -> Destination; false -> nil end,
            xac_let_ok_with(
                e(xac_err_opts(Opts, "compile", e, 1, T0)),
                (stage(xac_alloc_build_stage(Opts, Destination, XaoDestination)))(),
                [begin
                    TmpDir = al_at(stage, 0),
                    StagedFile = al_at(stage, 1),
                    Staged = case XaoDestination of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case StagedFile of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xac_path_join(TmpDir, "out_bin")
                            end
                    end,
                    FastStaged = case al_truthy(TmpDir) of
                        true -> xac_path_join(TmpDir, "out_fast");
                        false -> nil
                    end,
                    WillRun = case (not al_null(maps:get("run", Opts, nil))) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case al_truthy(maps:get("acr", Opts, nil)) of
                                true ->
                                    (Destination =:= nil orelse Destination =:= []);
                                false -> nil
                            end
                    end,
                    EmitOk = case al_truthy(maps:get("json", Opts, nil)) of
                        true -> (not al_truthy(WillRun));
                        false -> case (al_truthy(maps:get("acr", Opts, nil)) andalso (Destination =:= nil orelse Destination =:= [])) of
                            true -> nil;
                            false -> true
                        end
                    end,
                    Res = case (al_truthy(maps:get("acr", Opts, nil)) andalso al_null(maps:get("acr-fastpath", Opts, nil))) of
                        true -> Bname = case al_truthy(xac_a64_target_p(Opts)) of
                            true -> "acr-a64";
                            false -> "acr"
                        end,
                        al_cons(xac_build_elf_as(Opts, Compiler, Staged, Bname, T0, EmitOk), Bname);
                        false -> case al_truthy(maps:get("xao-cache", Opts, nil)) of
                            true -> al_cons(xac_build_xao(Opts, Compiler, SelfDir, Staged, T0, EmitOk), "xao");
                            false -> case al_truthy(xac_a64_target_p(Opts)) of
                                true -> al_cons(xac_build_elf_as(Opts, Compiler, Staged, "aarch64", T0, EmitOk), "aarch64");
                                false -> case (al_truthy(xac_fast_eligible_p(Opts)) andalso
                                    al_truthy(xac_try_build_fast(Opts, Compiler, FastStaged))) of
                                    true -> al_cons(xac_finish_build(Opts, FastStaged, "daemon", "", T0, EmitOk), "daemon");
                                    false -> al_cons(xac_build_elf(Opts, Compiler, Staged, T0, EmitOk), "x86-64")
                                end
                            end
                        end
                    end,
                    Brc = al_car(Res),
                    UsedBackend = al_cdr(Res),
                    case (Brc =:= -2) of
                        true ->
                            Xfiles = maps:get("xao-files", Opts, nil),
                            FbFile = case (is_list(Xfiles) andalso Xfiles =/= []) of
                                true -> al_car(Xfiles);
                                false -> maps:get("file", Opts, nil)
                            end,
                            FbOpts = al_put(maps:remove("xao-nan-fallback", maps:remove("xao-files", maps:remove("auto-xao", maps:remove("xao-cache", Opts)))), "file", FbFile),
                            case (not (TmpDir =:= nil orelse TmpDir =:= [])) of
                                true -> xac_rm_temp_dir(TmpDir);
                                false ->
                                    case (not (StagedFile =:= nil orelse StagedFile =:= [])) of
                                        true ->
                                            _ = al_try(fun() -> sys_unlink(StagedFile) end),
                                            nil;
                                        false -> nil
                                    end
                            end,
                            xac_do_compile_with(FbOpts, Compiler, SelfDir, T0);
                        false ->
                            RunPath = case Destination of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (UsedBackend =:= "daemon") of
                                        true -> FastStaged;
                                        false -> Staged
                                    end
                            end,
                            Rc = case (Brc =:= 0) of
                                true -> xac_run_built(Opts, RunPath, (Destination =:= nil orelse Destination =:= []), UsedBackend, T0);
                                false -> Brc
                            end,
                            case (not (TmpDir =:= nil orelse TmpDir =:= [])) of
                                true -> xac_rm_temp_dir(TmpDir);
                                false ->
                                    case ((not (StagedFile =:= nil orelse StagedFile =:= [])) andalso (not (Brc =:= 0))) of
                                        true ->
                                            _ = al_try(fun() -> sys_unlink(StagedFile) end),
                                            nil;
                                        false -> nil
                                    end
                            end,
                            Rc
                    end
                end]
            )
    end.

%% Remove the temporary optimized source file and temp directory produced by alien-opt.
% !caps: (!fs !exec !try)
% -spec xac_cleanup_opt_pair(any()) -> any().
xac_cleanup_opt_pair(OptPair) ->
    case (not (OptPair =:= nil orelse OptPair =:= [])) of
        true ->
            xac_safe_unlink(al_cdr(OptPair)),
            xac_rm_temp_dir(al_car(OptPair));
        false -> nil
    end.

%% Run the proof-carrying E-Graph optimizer (alien-opt) into a private temp file before compilation or extraction.
% !caps: (!io !fs !exec !try)
% -spec xac_run_egraph_opt(xac_opts(), string(), string()) -> xac_result(any()).
xac_run_egraph_opt(Opts, SelfDir, SrcPath) ->
    xac_let_ok(
        (opt_bin(xac_resolve_opt_bin(Opts, SelfDir)))(tmp_dir(xac_mktemp_dir("xa_cli_opt"))),
        [begin
            TmpOpt = xac_path_join('tmp-dir', "opt.aln"),
            LawsP = maps:get("opt-laws", Opts, nil),
            WantStats = maps:get("opt-stats", Opts, nil),
            R0 = lists:reverse(['opt-bin', "--file", SrcPath, "--out", TmpOpt]),
            R1 = case (WantStats =:= nil orelse WantStats =:= []) of
                true -> R0;
                false -> xac_push_opt_flag(R0, "--stats", true)
            end,
            R2 = case (LawsP =:= nil orelse LawsP =:= []) of
                true -> R1;
                false -> xac_push_opt_kv(R1, "--laws", LawsP)
            end,
            Cmd = lists:reverse(R2),
            Ex = sys_exec(Cmd, ""),
            Rc = al_nth(0, Ex),
            Out = al_nth(1, Ex),
            Err = al_nth(2, Ex),
            case (not (Rc =:= 0)) of
                true ->
                    xac_rm_temp_dir('tmp-dir'),
                    case al_null(maps:get("json", Opts, nil)) of
                        true -> xac_forward_io(Out, Err);
                        false -> nil
                    end,
                    al_cons(nil, case al_truthy(maps:get("json", Opts, nil)) of
            true -> xac_pick_err_msg(Out, Err, "alien-opt failed");
            false -> "alien-opt failed"
        end);
                false ->
                    case al_null(maps:get("json", Opts, nil)) of
                        true ->
                            case al_truthy(WantStats) of
                                true -> xac_write_stdout(Out);
                                false -> nil
                            end,
                            xac_write_stderr(Err);
                        false -> nil
                    end,
                    [true | al_cons('tmp-dir', TmpOpt)]
            end
        end]
    ).

%% Invoke alien-lean on a prepared source file with optional --out, --module, and --stats flags.
% !caps: (!io !fs !exec !try)
% -spec xac_run_lean_on(xac_opts(), string(), string(), string(), integer()) -> integer().
xac_run_lean_on(Opts, SelfDir, SrcPath, OrigPath, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "lean", e, 1, T0)),
        (lean_bin(xac_resolve_lean_bin(Opts, SelfDir)))(),
        [begin
            OutP = maps:get("lean-out", Opts, nil),
            ModP = maps:get("lean-module", Opts, nil),
            StatsP = maps:get("stats", Opts, nil),
            R0 = lists:reverse(['lean-bin', "--file", SrcPath]),
            R1 = case (OutP =:= nil orelse OutP =:= []) of
                true -> R0;
                false -> xac_push_opt_kv(R0, "--out", OutP)
            end,
            R2 = case (ModP =:= nil orelse ModP =:= []) of
                true -> R1;
                false -> xac_push_opt_kv(R1, "--module", ModP)
            end,
            R3 = case (StatsP =:= nil orelse StatsP =:= []) of
                true -> R2;
                false -> xac_push_opt_flag(R2, "--stats", true)
            end,
            Cmd = lists:reverse(R3),
            Ex = sys_exec(Cmd, ""),
            Rc = al_nth(0, Ex),
            Out = al_nth(1, Ex),
            Err = al_nth(2, Ex),
            Nrc = xac_norm_rc(Rc),
            case al_truthy(maps:get("json", Opts, nil)) of
                true ->
                    case (Rc =:= 0) of
                        true ->
                            print(
                                bytes_concat(
                                    [
                                        "{\"ok\":true,\"stage\":\"lean\",\"file\":",
                                        xac_json_str(OrigPath),
                                        ",\"stdout\":",
                                        xac_json_str(Out),
                                        ",\"stderr\":",
                                        xac_json_str(Err),
                                        ",\"rc\":0,\"ms\":",
                                        xac_format_ms((sys_time_ns() - T0)),
                                        "}"
                                    ]
                                )
                            ),
                            0;
                        false -> xac_emit_json_err("lean", xac_pick_err_msg(Out, Err, "alien-lean failed"), Nrc, T0)
                    end;
                false ->
                    xac_forward_io(Out, Err),
                    Nrc
            end
        end]
    ).

%% Handle --lean mode: bundle imports, expand macros, optionally run alien-opt, and extract to Lean 4.
% !caps: (!io !fs !exec !try)
% -spec xac_do_lean(xac_opts(), string(), integer()) -> integer().
xac_do_lean(Opts, SelfDir, T0) ->
    FileP = maps:get("file", Opts, nil),
    case al_truthy(maps:get("no-typecheck", Opts, nil)) of
        true -> xac_err_opts(
            Opts,
            "lean",
            "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)",
            1,
            T0
        );
        false -> case al_truthy(xac_non_x64_target_p(Opts)) of
            true -> xac_err_opts(
                Opts,
                "lean",
                ("--lean does not support --target " ++ maps:get("target", Opts, nil)),
                1,
                T0
            );
            false -> case (FileP =:= nil orelse FileP =:= []) of
                true -> xac_err_opts(Opts, "lean", "--lean requires --file <path>", 1, T0);
                false -> case (not al_truthy(xac_regular_file_p(FileP))) of
                    true -> xac_err_opts(Opts, "lean", ("input file not found: " ++ FileP), 1, T0);
                    false -> xac_let_tagged(
                        e(xac_err_opts(Opts, "lean", e, 1, T0)),
                        bundled,
                        'work-path0',
                        bpair,
                        xac_prepare_bundled_file(Opts, FileP, SelfDir),
                        [xac_let_tagged(
                            e(
                                begin
                                    xac_cleanup_bundle(bpair),
                                    xac_err_opts(Opts, "lean", e, 1, T0)
                                end
                            ),
                            expanded,
                            'work-path',
                            mpair,
                            xac_maybe_expand_macros(Opts, SelfDir, 'work-path0', bpair),
                            [case al_truthy(maps:get("opt", Opts, nil)) of
                                true ->
                                    xac_let_ok_with(
                                        e(
                                            begin
                                                xac_cleanup_mac(mpair),
                                                xac_cleanup_bundle(bpair),
                                                xac_err_opts(Opts, "opt", e, 1, T0)
                                            end
                                        ),
                                        (opt_pair(xac_run_egraph_opt(Opts, SelfDir, 'work-path')))(),
                                        [begin
                                            Rc = xac_run_lean_on(Opts, SelfDir, al_cdr('opt-pair'), FileP, T0),
                                            xac_cleanup_opt_pair('opt-pair'),
                                            xac_cleanup_mac(mpair),
                                            xac_cleanup_bundle(bpair),
                                            Rc
                                        end]
                                    );
                                false ->
                                    Rc_1 = xac_run_lean_on(Opts, SelfDir, 'work-path', FileP, T0),
                                    xac_cleanup_mac(mpair),
                                    xac_cleanup_bundle(bpair),
                                    Rc_1
                            end]
                        )]
                    )
                end
            end
        end
    end.

%% Invoke alien-render on a prepared source file to translate Alien into py, js, ts, rust, go, erl, cpp, or compact syntax.
% !caps: (!io !fs !exec !try)
% -spec xac_run_render_on(xac_opts(), string(), string(), string(), integer()) -> integer().
xac_run_render_on(Opts, SelfDir, SrcPath, OrigPath, T0) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "render", e, 1, T0)),
        (render_bin(xac_resolve_render_bin(Opts, SelfDir)))(),
        [begin
            LangP = maps:get("render", Opts, nil),
            OutP = maps:get("lean-out", Opts, nil),
            AnnP = maps:get("annotate", Opts, nil),
            StatsP = maps:get("stats", Opts, nil),
            R0 = lists:reverse(['render-bin', "--file", SrcPath, "--lang", LangP]),
            R1 = case (OutP =:= nil orelse OutP =:= []) of
                true -> R0;
                false -> xac_push_opt_kv(R0, "--out", OutP)
            end,
            R2 = case (AnnP =:= nil orelse AnnP =:= []) of
                true -> R1;
                false -> xac_push_opt_flag(R1, "--annotate", true)
            end,
            R3 = case (StatsP =:= nil orelse StatsP =:= []) of
                true -> R2;
                false -> xac_push_opt_flag(R2, "--stats", true)
            end,
            Cmd = lists:reverse(R3),
            Ex = sys_exec(Cmd, ""),
            Rc = al_nth(0, Ex),
            Out = al_nth(1, Ex),
            Err = al_nth(2, Ex),
            Nrc = xac_norm_rc(Rc),
            case al_truthy(maps:get("json", Opts, nil)) of
                true ->
                    case (Rc =:= 0) of
                        true ->
                            print(
                                bytes_concat(
                                    [
                                        "{\"ok\":true,\"stage\":\"render\",\"file\":",
                                        xac_json_str(OrigPath),
                                        ",\"lang\":",
                                        xac_json_str(LangP),
                                        ",\"stdout\":",
                                        xac_json_str(Out),
                                        ",\"stderr\":",
                                        xac_json_str(Err),
                                        ",\"rc\":0,\"ms\":",
                                        xac_format_ms((sys_time_ns() - T0)),
                                        "}"
                                    ]
                                )
                            ),
                            0;
                        false -> xac_emit_json_err("render", xac_pick_err_msg(Out, Err, "alien-render failed"), Nrc, T0)
                    end;
                false ->
                    xac_forward_io(Out, Err),
                    Nrc
            end
        end]
    ).

%% Handle --render mode: bundle imports, expand macros, optionally run alien-opt, and render to the target syntax.
% !caps: (!io !fs !exec !try)
% -spec xac_do_render(xac_opts(), string(), integer()) -> integer().
xac_do_render(Opts, SelfDir, T0) ->
    FileP = maps:get("file", Opts, nil),
    case al_truthy(xac_non_x64_target_p(Opts)) of
        true -> xac_err_opts(
            Opts,
            "render",
            ("--render does not support --target " ++ maps:get("target", Opts, nil)),
            1,
            T0
        );
        false -> case (FileP =:= nil orelse FileP =:= []) of
            true -> xac_err_opts(Opts, "render", "--render requires --file <path>", 1, T0);
            false -> case (not al_truthy(xac_regular_file_p(FileP))) of
                true -> xac_err_opts(Opts, "render", ("input file not found: " ++ FileP), 1, T0);
                false -> xac_let_tagged(
                    e(xac_err_opts(Opts, "render", e, 1, T0)),
                    bundled,
                    'work-path0',
                    bpair,
                    xac_prepare_bundled_file(Opts, FileP, SelfDir),
                    [xac_let_tagged(
                        e(
                            begin
                                xac_cleanup_bundle(bpair),
                                xac_err_opts(Opts, "render", e, 1, T0)
                            end
                        ),
                        expanded,
                        'work-path',
                        mpair,
                        xac_maybe_expand_macros(Opts, SelfDir, 'work-path0', bpair),
                        [case al_truthy(maps:get("opt", Opts, nil)) of
                            true ->
                                xac_let_ok_with(
                                    e(
                                        begin
                                            xac_cleanup_mac(mpair),
                                            xac_cleanup_bundle(bpair),
                                            xac_err_opts(Opts, "opt", e, 1, T0)
                                        end
                                    ),
                                    (opt_pair(xac_run_egraph_opt(Opts, SelfDir, 'work-path')))(),
                                    [begin
                                        Rc = xac_run_render_on(Opts, SelfDir, al_cdr('opt-pair'), FileP, T0),
                                        xac_cleanup_opt_pair('opt-pair'),
                                        xac_cleanup_mac(mpair),
                                        xac_cleanup_bundle(bpair),
                                        Rc
                                    end]
                                );
                            false ->
                                Rc_1 = xac_run_render_on(Opts, SelfDir, 'work-path', FileP, T0),
                                xac_cleanup_mac(mpair),
                                xac_cleanup_bundle(bpair),
                                Rc_1
                        end]
                    )]
                )
            end
        end
    end.

%% Return true if a path is a symlink or not a regular file via sys-lstat (guards --fmt-in-place without forking).
% !caps: (!fs-ro !try)
% -spec xac_path_not_regular_p(any()) -> boolean().
xac_path_not_regular_p(Path) ->
    case (Path =:= nil orelse Path =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_len(Path) =:= 0) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xac_has_bad_ctrl_p(Path) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            (not al_truthy(xac_lstat_regular_p(Path)))
                    end
            end
    end.

%% Tail-recursively replace every occurrence of needle in text with repl.
% -spec xac_replace_all_loop(string(), string(), string(), integer(), xac_strlist()) -> string().
xac_replace_all_loop(Text, Needle, Repl, Pos, Acc) ->
    Hit = string_find(Text, Needle, Pos),
    case (Hit < 0) of
        true -> bytes_concat(lists:reverse(al_cons(al_sub(Text, Pos, al_len(Text)), Acc)));
        false ->
            xac_replace_all_loop(
                Text,
                Needle,
                Repl,
                al_wrap((Hit + al_len(Needle))),
                [Repl | al_cons(al_sub(Text, Pos, Hit), Acc)]
            )
    end.

%% Rewrite temporary snapshot paths back to the user's original filename in formatter diagnostics.
% -spec xac_replace_all(string(), string(), string()) -> string().
xac_replace_all(Text, Needle, Repl) ->
    case ((al_len(Needle) =:= 0) orelse (Needle =:= Repl)) of
        true -> Text;
        false -> xac_replace_all_loop(Text, Needle, Repl, 0, nil)
    end.

%% Handle --fmt / --fmt-in-place / --fmt-check: validate safety constraints and invoke alien-fmt with requested pass toggles.
% !caps: (!io !fs !exec !try)
% -spec xac_do_fmt(xac_opts(), string(), integer()) -> integer().
xac_do_fmt(Opts, SelfDir, T0) ->
    FileP = maps:get("file", Opts, nil),
    OrigP = xac_orig_label(Opts, "file"),
    InPlace = maps:get("fmt-in-place", Opts, nil),
    CheckOnly = maps:get("fmt-check", Opts, nil),
    case (FileP =:= nil orelse FileP =:= []) of
        true -> xac_err_opts(Opts, "fmt", "--fmt requires --file <path>", 1, T0);
        false -> case (al_truthy(InPlace) andalso al_truthy(CheckOnly)) of
            true -> xac_err_opts(Opts, "fmt", "--fmt-in-place and --fmt-check are mutually exclusive", 1, T0);
            false -> case (al_truthy(InPlace) andalso (not al_null(maps:get("orig-file", Opts, nil)))) of
                true -> xac_err_opts(
                    Opts,
                    "fmt",
                    "--fmt-in-place requires a regular file path (not a pipe/fd stream)",
                    1,
                    T0
                );
                false -> case (al_truthy(InPlace) andalso al_truthy(xac_path_not_regular_p(FileP))) of
                    true -> xac_err_opts(
                        Opts,
                        "fmt",
                        ("--fmt-in-place refuses to overwrite symlink or non-regular file: " ++ OrigP),
                        1,
                        T0
                    );
                    false -> case (not al_truthy(xac_regular_file_p(FileP))) of
                        true -> xac_err_opts(Opts, "fmt", ("input file not found: " ++ OrigP), 1, T0);
                        false -> Fres = xac_resolve_fmt_bin(Opts, SelfDir),
                        case al_null(al_car(Fres)) of
                            true -> xac_err_opts(Opts, "fmt", al_cdr(Fres), 1, T0);
                            false ->
                                FmtBin = al_cdr(Fres),
                                R0 = [FmtBin],
                                R1 = case al_truthy(InPlace) of
                                    true -> al_cons("-i", R0);
                                    false -> R0
                                end,
                                R2 = case al_truthy(CheckOnly) of
                                    true -> al_cons("--check", R1);
                                    false -> R1
                                end,
                                R3 = case al_truthy(maps:get("no-letstar", Opts, nil)) of
                                    true -> al_cons("--no-letstar", R2);
                                    false -> R2
                                end,
                                R4 = case al_truthy(maps:get("no-thread", Opts, nil)) of
                                    true -> al_cons("--no-thread", R3);
                                    false -> R3
                                end,
                                R5 = case al_truthy(maps:get("no-cond", Opts, nil)) of
                                    true -> al_cons("--no-cond", R4);
                                    false -> R4
                                end,
                                R6 = case al_truthy(maps:get("no-and", Opts, nil)) of
                                    true -> al_cons("--no-and", R5);
                                    false -> R5
                                end,
                                Cmd = lists:reverse([FileP | al_cons("--", R6)]),
                                Ex = sys_exec(Cmd, ""),
                                Rc = al_nth(0, Ex),
                                Out = xac_replace_all(al_nth(1, Ex), FileP, OrigP),
                                Err = xac_replace_all(al_nth(2, Ex), FileP, OrigP),
                                Nrc = xac_norm_rc(Rc),
                                case al_truthy(maps:get("json", Opts, nil)) of
                                    true ->
                                        case (Rc =:= 0) of
                                            true ->
                                                print(
                                                    bytes_concat(
                                                        [
                                                            "{\"ok\":true,\"stage\":\"fmt\",\"file\":",
                                                            xac_json_str(OrigP),
                                                            ",\"in_place\":",
                                                            case al_truthy(InPlace) of
                                                                true -> "true";
                                                                false -> "false"
                                                            end,
                                                            ",\"check\":",
                                                            case al_truthy(CheckOnly) of
                                                                true -> "true";
                                                                false -> "false"
                                                            end,
                                                            ",\"stdout\":",
                                                            xac_json_str(Out),
                                                            ",\"stderr\":",
                                                            xac_json_str(Err),
                                                            ",\"rc\":0,\"ms\":",
                                                            xac_format_ms((sys_time_ns() - T0)),
                                                            "}"
                                                        ]
                                                    )
                                                ),
                                                0;
                                            false -> xac_emit_json_err("fmt", xac_pick_err_msg(Out, Err, "alien-fmt failed"), Nrc, T0)
                                        end;
                                    false ->
                                        xac_forward_io(Out, Err),
                                        Nrc
                                end
                        end
                    end
                end
            end
        end
    end.

%% Validate ownership/permissions along --xao-cache ancestors and atomically cache a SHA-256-keyed multi-file bundle; pgdecide/pgsafe stay byte-identical to the linker's self-contained xal-pgsafe-defs-script (Phase 22 runs them without the st prelude; no /usr/bin/getent, e.g. macOS, rejects).
% !caps: (!fs-ro !exec !try)
% -spec xac_ensure_bundle_cached(any(), string()) -> xac_result(string()).
xac_ensure_bundle_cached(XaoDir, BundleSrc) ->
    case ((XaoDir =:= nil orelse XaoDir =:= []) orelse
        (al_len(XaoDir) =:= 0) orelse
        al_truthy(xac_has_bad_path_ctrl_p(XaoDir))) of
        true -> al_cons(nil, "invalid --xao-cache path");
        false -> Shit = xac_path_symlink_hit(XaoDir),
        case (not (Shit =:= nil orelse Shit =:= [])) of
            true -> al_cons(nil, ("Security error: refusing symlinked --xao-cache path: " ++ Shit));
            false ->
                Script = ("set -eu; PATH=/usr/bin:/bin; umask 077; " ++ xac_sh_portable_fns() ++ "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " ++ "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " ++ "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " ++ "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " ++ "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " ++ "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; " ++ "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$2; case $directory in /*) ;; *) exit 1;; esac; chk_pfx \"$directory\"; me=$(id -u); " ++ "pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; " ++ "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; " ++ "parent=$directory; while :; do " ++ "if [ -e \"$parent\" ]; then " ++ "owner=$(st %u -- \"$parent\"); [ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; " ++ "mode=$(st %a -- \"$parent\"); " ++ "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$parent\" \"$mode\"; fi; " ++ "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; " ++ "mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; _ua=$(st %u:%a -- \"$directory\"); { [ \"$_ua\" = \"$me:700\" ] || [ \"$_ua\" = \"$me:2700\" ]; }; " ++ "t=$(mktemp -- \"$directory/.bundle.XXXXXXXX\"); trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; " ++ "digest=$(sha256_ < \"$t\"); f=$directory/_bundle_${digest%% *}.aln; " ++ "if [ ! -L \"$f\" ] && [ -f \"$f\" ] && [ \"$(st %u:%a:%h -- \"$f\")\" = \"$me:600:1\" ] && cmp -s -- \"$t\" \"$f\"; then :; " ++ "else mv_t \"$t\" \"$f\"; fi; printf %s \"$f\""),
                Phys = xac_realpath_missing(XaoDir),
                Ex = case is_list(Phys) of
                    true -> sys_exec(["/bin/sh", "-c", Script, "_", XaoDir, Phys], BundleSrc);
                    false -> [1, "", ""]
                end,
                case (al_car(Ex) =:= 0) of
                    true -> al_cons(true, al_car(al_cdr(Ex)));
                    false -> al_cons(nil, ("Cannot prepare source bundle in private XAO cache: " ++ XaoDir))
                end
        end
    end.

%% Return true iff source text src contains none of the conservative actor/import/socket needles.
% -spec xac_acr_no_needles_p(string(), xac_strlist()) -> boolean().
xac_acr_no_needles_p(Src, Needles) ->
    case (Needles =:= nil orelse Needles =:= []) of
        true -> true;
        false -> case (string_find(Src, al_car(Needles), 0) >= 0) of
            true -> nil;
            false -> xac_acr_no_needles_p(Src, al_cdr(Needles))
        end
    end.

%% Conservatively check whether single-file source path is strictly actor-free for stock delegation under --acr.
%% The reader folds ASCII case in every symbol (`SPAWN`, `|Import|` and `DefMacro` name the lowercase forms), so the
%% lowercase needles are matched against an ASCII-lowercased copy of the source.
% !caps: (!fs-ro !try)
% -spec xac_acr_source_actor_free_p(string()) -> boolean().
xac_acr_source_actor_free_p(Path) ->
    R = al_try(fun() -> read_file(Path) end),
    case (not (al_at(R, 0) =:= ok)) of
        true -> nil;
        false ->
            xac_acr_no_needles_p(
                string:lowercase(al_at(R, 1)),
                [
                    "import",
                    "load",
                    "include",
                    "require",
                    "defmacro",
                    "spawn",
                    "self",
                    "send",
                    "recv",
                    "receive",
                    "monitor",
                    "!actors",
                    "supervisor",
                    "link",
                    "unlink",
                    "trap-exit",
                    "exit-actor",
                    "epoll",
                    "__acr",
                    "acr-",
                    "acr_",
                    "unix-",
                    "node-",
                    "future",
                    "pmap",
                    "pfold",
                    "par-run",
                    "par-let",
                    "proc-",
                    "sys-exec",
                    "read-line",
                    "mmap-file",
                    "xa-jit"
                ]
            )
    end.

%% Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes.
% local
% !caps: (!io !fs !net !exec !try)
% -spec xac_do_compile_file_ex(xac_opts(), string(), string(), string(), integer(), boolean()) -> integer().
xac_do_compile_file_ex(Opts, FileP, Compiler, SelfDir, T0, LibOk) ->
    AcrFp = case al_truthy(maps:get("acr", Opts, nil)) of
        true ->
            case al_null(maps:get("acr-coop", Opts, nil)) of
                true ->
                    case al_null(maps:get("acr-rt-qos", Opts, nil)) of
                        true ->
                            case al_null(maps:get("acr-workers", Opts, nil)) of
                                true ->
                                    case al_null(maps:get("no-actor-fastpath", Opts, nil)) of
                                        true ->
                                            case (not al_truthy(xac_a64_target_p(Opts))) of
                                                true ->
                                                    case (not al_truthy(xac_apple_target_p(Opts))) of
                                                        true ->
                                                            xac_acr_source_actor_free_p(FileP);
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
    Opts0 = case al_truthy(AcrFp) of
        true -> al_put(Opts, "acr-fastpath", true);
        false -> Opts
    end,
    EffOpts = case (al_truthy(maps:get("auto-xao", Opts0, nil)) andalso al_null(maps:get("xao-cache", Opts0, nil))) of
        true -> al_put(Opts0, "xao-cache", xac_path_join(xac_dirname(FileP), ".alien_xao_cache"));
        false -> Opts0
    end,
    XaoDir = maps:get("xao-cache", EffOpts, nil),
    UseXao = ((not (XaoDir =:= nil orelse XaoDir =:= [])) andalso al_null(maps:get("opt", EffOpts, nil))),
    case al_truthy(UseXao) of
        true ->
            SecErr = xac_unsupported_xao_flags_err(
                EffOpts,
                case al_truthy(maps:get("auto-xao", EffOpts, nil)) of
                    true -> "--auto-xao";
                    false -> "--xao-cache"
                end
            ),
            case (not (SecErr =:= nil orelse SecErr =:= [])) of
                true -> xac_err_opts(EffOpts, "compile", SecErr, 1, T0);
                false ->
                    Dres = xac_resolve_entry_deps_ex(EffOpts, FileP, LibOk),
                    case (al_car(Dres) =:= err) of
                        true -> xac_err_opts(EffOpts, "compile", al_cdr(Dres), 1, T0);
                        false -> case (al_car(Dres) =:= direct) of
                            true -> xac_do_compile_with(
                                al_put(al_put(EffOpts, "xao-files", [FileP]), "xao-nan-fallback", true),
                                Compiler,
                                SelfDir,
                                T0
                            );
                            false -> Bsrc = xac_concat_pair_contents_loop(al_cdr(Dres), nil),
                            xac_let_ok_with(
                                e(xac_err_opts(EffOpts, "compile", e, 1, T0)),
                                (cached(xac_ensure_bundle_cached(XaoDir, Bsrc)))(),
                                [xac_do_compile_with(
                                    al_put(al_put(al_put(EffOpts, "orig-file", xac_orig_label(EffOpts, "file")), "xao-files", [cached]), "xao-nan-fallback", true),
                                    Compiler,
                                    SelfDir,
                                    T0
                                )]
                            )
                        end
                    end
            end;
        false ->
            xac_let_tagged(
                e(xac_err_opts(EffOpts, "compile", e, 1, T0)),
                bundled,
                'work-path',
                bpair,
                xac_prepare_bundled_file_ex(EffOpts, FileP, LibOk, SelfDir, al_cons(nil, Compiler)),
                [begin
                    OptsW = al_put(al_put(EffOpts, "orig-file", xac_orig_label(EffOpts, "file")), "file", 'work-path'),
                    case al_truthy(maps:get("opt", OptsW, nil)) of
                        true ->
                            xac_let_tagged(
                                e(
                                    begin
                                        xac_cleanup_bundle(bpair),
                                        xac_err_opts(OptsW, "opt", e, 1, T0)
                                    end
                                ),
                                expanded,
                                'mac-path',
                                mpair,
                                xac_macro_source_input(OptsW, al_cons(nil, Compiler), 'work-path', bpair, true),
                                [xac_let_ok_with(
                                    e(
                                        begin
                                            xac_cleanup_mac(mpair),
                                            xac_cleanup_bundle(bpair),
                                            xac_err_opts(OptsW, "opt", e, 1, T0)
                                        end
                                    ),
                                    (opt_pair(xac_run_egraph_opt(OptsW, SelfDir, 'mac-path')))(),
                                    [begin
                                        Rc = xac_do_compile_with(al_put(OptsW, "file", al_cdr('opt-pair')), Compiler, SelfDir, T0),
                                        xac_cleanup_opt_pair('opt-pair'),
                                        xac_cleanup_mac(mpair),
                                        xac_cleanup_bundle(bpair),
                                        Rc
                                    end]
                                )]
                            );
                        false ->
                            Mac = xac_macro_compile_input(OptsW, al_cons(nil, Compiler), 'work-path', bpair),
                            Mpair = case (al_car(Mac) =:= expanded) of
                                true -> al_cdr(Mac);
                                false -> nil
                            end,
                            RunOpts = case al_truthy(Mpair) of
                                true -> al_put(OptsW, "file", al_cdr(Mpair));
                                false -> OptsW
                            end,
                            Rc_1 = xac_do_compile_with(RunOpts, Compiler, SelfDir, T0),
                            xac_cleanup_mac(Mpair),
                            xac_cleanup_bundle(bpair),
                            Rc_1
                    end
                end]
            )
    end.

%% Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes.
% !caps: (!io !fs !net !exec !try)
% -spec xac_do_compile_file(xac_opts(), string(), string(), string(), integer()) -> integer().
xac_do_compile_file(Opts, FileP, Compiler, SelfDir, T0) ->
    xac_do_compile_file_ex(Opts, FileP, Compiler, SelfDir, T0, nil).

%% Compare precomputed stat tuples for output and input, falling back to realpath / test -ef only when size/mtime/mode match.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_output_alias_sts_p(any(), any(), any(), any()) -> boolean().
xac_output_alias_sts_p(Output, OutSt, Input, InSt) ->
    case ((Output =:= nil orelse Output =:= []) orelse
        (OutSt =:= nil orelse OutSt =:= []) orelse
        (Input =:= nil orelse Input =:= []) orelse
        (InSt =:= nil orelse InSt =:= [])) of
        true -> nil;
        false -> case ((not (al_nth(0, OutSt) =:= al_nth(0, InSt))) orelse
            (not (al_nth(1, OutSt) =:= al_nth(1, InSt))) orelse
            (not (al_nth(2, OutSt) =:= al_nth(2, InSt)))) of
            true -> nil;
            false -> Ro = xac_realpath(Output),
            Ri = xac_realpath(Input),
            case (al_truthy(Ro) andalso al_truthy(Ri) andalso (Ro =:= Ri)) of
                true -> true;
                false -> (al_car(sys_exec(["/bin/sh", "-c", "[ \"$1\" -ef \"$2\" ]", "_", Output, Input], "")) =:= 0)
            end
        end
    end.

%% Check whether output (with precomputed sys-stat tuple out-st) aliases input, falling back to shell test -ef only for distinct canonical paths sharing size/mtime/mode (hard links).
% !caps: (!fs-ro !exec !try)
% -spec xac_output_alias_st_p(any(), any(), any()) -> boolean().
xac_output_alias_st_p(Output, OutSt, Input) ->
    case ((Output =:= nil orelse Output =:= []) orelse
        (OutSt =:= nil orelse OutSt =:= []) orelse
        (Input =:= nil orelse Input =:= [])) of
        true -> nil;
        false -> xac_output_alias_sts_p(Output, OutSt, Input, xac_try_stat(Input))
    end.

%% Check whether two existing paths refer to the same file without forking in the common non-hardlink case.
% !caps: (!fs-ro !exec !try)
% -spec xac_output_alias_p(any(), any()) -> boolean().
xac_output_alias_p(Output, Input) ->
    case ((Output =:= nil orelse Output =:= []) orelse (Input =:= nil orelse Input =:= [])) of
        true -> nil;
        false -> xac_output_alias_st_p(Output, xac_try_stat(Output), Input)
    end.

%% Scan every non-comment manifest entry to ensure a build output path does not alias any manifest input file.
% !caps: (!exec !fs-ro !try)
% -spec xac_manifest_output_alias_loop(string(), integer(), string(), any(), any()) -> boolean().
xac_manifest_output_alias_loop(Text, Pos, Output, OutSt, ManDir) ->
    case (Pos >= al_len(Text)) of
        true -> nil;
        false ->
            Nl = string_find(Text, "\n", Pos),
            End = case (Nl < 0) of
                true -> al_len(Text);
                false -> Nl
            end,
            Entry = xac_trim(al_sub(Text, Pos, End)),
            case ((al_len(Entry) > 0) andalso
                (not (al_at(Entry, 0) =:= 35)) andalso
                al_truthy(xac_output_alias_st_p(
                    Output,
                    OutSt,
                    case (al_truthy(ManDir) andalso
                        (not al_truthy(xac_abs_path_p(Entry))) andalso
                        (not al_truthy(xac_regular_file_p(Entry)))) of
                        true -> xac_path_join(ManDir, Entry);
                        false -> Entry
                    end
                ))) of
                true -> true;
                false -> xac_manifest_output_alias_loop(Text, al_wrap((End + 1)), Output, OutSt, ManDir)
            end
    end.

%% Check whether a proposed build output aliases the compiler, source, manifest, or manifest members, reusing cached stat tuples.
% local
% !caps: (!exec !fs-ro !try)
% -spec xac_build_output_alias_with_st_p(xac_opts(), any(), string(), any(), any()) -> boolean().
xac_build_output_alias_with_st_p(Opts, Output, Compiler, CompSt, FileSt) ->
    case (Output =:= nil orelse Output =:= []) of
        true -> nil;
        false ->
            OutSt = xac_try_stat(Output),
            case (OutSt =:= nil orelse OutSt =:= []) of
                true -> nil;
                false ->
                    Manifest = maps:get("manifest", Opts, nil),
                    FileP = maps:get("file", Opts, nil),
                    case case (CompSt =:= nil orelse CompSt =:= []) of
                        true -> xac_output_alias_st_p(Output, OutSt, Compiler);
                        false -> xac_output_alias_sts_p(Output, OutSt, Compiler, CompSt)
                    end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case case (FileP =:= nil orelse FileP =:= []) of
                                true -> nil;
                                false -> case (FileSt =:= nil orelse FileSt =:= []) of
                                    true -> xac_output_alias_st_p(Output, OutSt, FileP);
                                    false -> xac_output_alias_sts_p(Output, OutSt, FileP, FileSt)
                                end
                            end of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case xac_output_alias_st_p(Output, OutSt, Manifest) of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case al_truthy(Manifest) of
                                                true ->
                                                    xac_manifest_output_alias_loop(
                                                        read_file(Manifest),
                                                        0,
                                                        Output,
                                                        OutSt,
                                                        case al_truthy(maps:get("xao-cache", Opts, nil)) of
                                                            true -> xac_dirname(Manifest);
                                                            false -> nil
                                                        end
                                                    );
                                                false -> nil
                                            end
                                    end
                            end
                    end
            end
    end.

%% Check whether a proposed build output aliases the compiler binary, source file, manifest, or any manifest member.
% !caps: (!exec !fs-ro !try)
% -spec xac_build_output_alias_p(xac_opts(), any(), string()) -> boolean().
xac_build_output_alias_p(Opts, Output, Compiler) ->
    xac_build_output_alias_with_st_p(Opts, Output, Compiler, nil, nil).

%% Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
%% `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
%% their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
%% `strict` (whole-program build, one flat scope) also rejects private `def-` collisions; XAO builds give every file its
%% own scope for private helpers (a private helper may shadow a public name of another file inside its own unit), so only
%% two PUBLIC definitions of one name in different files are an error there.
%% Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil for other forms.
% -spec xac_dup_def_name(any()) -> any().
xac_dup_def_name(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        al_pairp(al_cdr(F)) andalso
        is_atom(al_car(F)) andalso
        ((al_str(al_car(F)) =:= "def") orelse
            (al_str(al_car(F)) =:= "defun") orelse
            (al_str(al_car(F)) =:= "def-") orelse
            (al_str(al_car(F)) =:= "defun-local"))) of
        true ->
            Hdr = al_nth(1, F),
            Nm = case is_atom(Hdr) of
                true -> Hdr;
                false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
                    true -> al_car(Hdr);
                    false -> nil
                end
            end,
            case al_truthy(Nm) of
                true -> al_cons(al_str(Nm), ((al_str(al_car(F)) =:= "def") orelse (al_str(al_car(F)) =:= "defun")));
                false -> nil
            end;
        false -> nil
    end.

%% Scan one file's top-level forms for cross-file duplicate definitions under strict or public-only rules.
% -spec xac_dup_scan_forms(list(any()), string(), xac_dupseenmap(), boolean()) -> any().
xac_dup_scan_forms(Forms, Path, Seen, Strict) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Seen;
        false ->
            D = xac_dup_def_name(al_car(Forms)),
            Nm = case al_truthy(D) of
                true -> al_car(D);
                false -> nil
            end,
            Prev = case al_truthy(Nm) of
                true -> maps:get(Nm, Seen, nil);
                false -> nil
            end,
            PubPath = case al_truthy(Prev) of
                true -> al_cdr(Prev);
                false -> nil
            end,
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xac_dup_scan_forms(al_cdr(Forms), Path, Seen, Strict);
                false -> case (al_truthy(Strict) andalso al_truthy(Prev) andalso (not (al_car(Prev) =:= Path))) of
                    true -> ("Duplicate definition of " ++ Nm ++ " (in " ++ al_car(Prev) ++ " and " ++ Path ++ ")");
                    false -> case (al_truthy(al_cdr(D)) andalso al_truthy(PubPath) andalso (not (PubPath =:= Path))) of
                        true -> ("Duplicate definition of " ++ Nm ++ " (in " ++ PubPath ++ " and " ++ Path ++ ")");
                        false -> xac_dup_scan_forms(
                            al_cdr(Forms),
                            Path,
                            al_put(Seen, Nm, al_cons(case al_truthy(Prev) of
                                true -> al_car(Prev);
                                false -> Path
                            end, case al_truthy(al_cdr(D)) of
                                true ->
                                    case al_truthy(PubPath) of
                                        true -> PubPath;
                                        false -> Path
                                    end;
                                false -> PubPath
                            end)),
                            Strict
                        )
                    end
                end
            end
    end.

%% Parse and check a list of manifest files for duplicate top-level definitions across files.
% !caps: !fs-ro
% -spec xac_dup_scan_files(xac_strlist(), xac_dupseenmap(), boolean()) -> any().
xac_dup_scan_files(Paths, Seen, Strict) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> nil;
        false ->
            Pr = xac_parse_lisp(read_file(al_car(Paths))),
            R = case al_truthy(al_car(Pr)) of
                true -> xac_dup_scan_forms(al_cdr(Pr), al_car(Paths), Seen, Strict);
                false -> Seen
            end,
            case is_list(R) of
                true -> R;
                false -> xac_dup_scan_files(al_cdr(Paths), R, Strict)
            end
    end.

%% Resolve non-comment regular file paths listed in a manifest for cross-file duplicate checking.
% !caps: (!fs-ro !try)
% -spec xac_manifest_dup_paths(string(), integer(), string(), xac_strlist()) -> xac_strlist().
xac_manifest_dup_paths(Text, Pos, ManDir, Acc) ->
    case (Pos >= al_len(Text)) of
        true -> lists:reverse(Acc);
        false ->
            Nl = string_find(Text, "\n", Pos),
            End = case (Nl < 0) of
                true -> al_len(Text);
                false -> Nl
            end,
            Entry = xac_trim(al_sub(Text, Pos, End)),
            P = case ((not al_truthy(xac_abs_path_p(Entry))) andalso (not al_truthy(xac_regular_file_p(Entry)))) of
                true -> xac_path_join(ManDir, Entry);
                false -> Entry
            end,
            xac_manifest_dup_paths(
                Text,
                al_wrap((End + 1)),
                ManDir,
                case ((al_len(Entry) > 0) andalso
                    (not (al_at(Entry, 0) =:= 35)) andalso
                    al_truthy(xac_regular_file_p(P))) of
                    true -> al_cons(P, Acc);
                    false -> Acc
                end
            )
    end.

%% Run cross-file duplicate definition validation over all files referenced by a manifest.
% !caps: (!fs-ro !try)
% -spec xac_manifest_dup_err(string(), boolean()) -> any().
xac_manifest_dup_err(Manifest, Strict) ->
    xac_dup_scan_files(
        xac_manifest_dup_paths(read_file(Manifest), 0, xac_dirname(Manifest), nil),
        #{},
        Strict
    ).

%% Name defined by a top-level `def`/`defun`/`def-`/`defun-local` form (plain or generic `(name tp ...)` header), or nil.
% -spec xac_top_def_name(any()) -> any().
xac_top_def_name(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        al_pairp(al_cdr(F)) andalso
        al_truthy(xac_str_list_contains_p(["def", "defun", "def-", "defun-local"], al_str(al_car(F))))) of
        true ->
            Nm = al_nth(1, F),
            case is_atom(Nm) of
                true -> al_str(Nm);
                false -> case ((is_list(Nm) andalso Nm =/= []) andalso is_atom(al_car(Nm)) andalso al_pairp(al_cdr(Nm))) of
                    true -> al_str(al_car(Nm));
                    false -> nil
                end
            end;
        false -> nil
    end.

%% True when a top-level `(export ...)` form's symbol list names `nm`.
% -spec xac_export_names_p(any(), string()) -> boolean().
xac_export_names_p(Syms, Nm) ->
    case (not (is_list(Syms) andalso Syms =/= [])) of
        true -> nil;
        false -> case (is_atom(al_car(Syms)) andalso (al_str(al_car(Syms)) =:= Nm)) of
            true -> true;
            false -> xac_export_names_p(al_cdr(Syms), Nm)
        end
    end.

%% Scan top-level forms into `#(cli-main-public fn-defined exports-seen cli-main-listed)` for `xac-run-shadowed-p`.
% -spec xac_run_shadow_scan(any(), string(), list(any())) -> list(any()).
xac_run_shadow_scan(Forms, Fn, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Hd = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true -> al_str(al_car(F));
                false -> ""
            end,
            Nm = xac_top_def_name(F),
            xac_run_shadow_scan(
                al_cdr(Forms),
                Fn,
                case (Hd =:= "export") of
                    true -> al_vec([
                        al_at(Acc, 0),
                        al_at(Acc, 1),
                        true,
                        case al_at(Acc, 3) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                xac_export_names_p(al_cdr(F), "xa-cli-main")
                        end
                    ]);
                    false -> case (Nm =:= nil orelse Nm =:= []) of
                        true -> Acc;
                        false -> al_vec([
                            case al_at(Acc, 0) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    ((Nm =:= "xa-cli-main") andalso ((Hd =:= "def") orelse (Hd =:= "defun")))
                            end,
                            case al_at(Acc, 1) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    (Nm =:= Fn)
                            end,
                            al_at(Acc, 2),
                            al_at(Acc, 3)
                        ])
                    end
                end
            )
    end.

%% A compiled program whose exported `xa-cli-main` owns argv ignores `--call`, so `--run <fn>` naming another
%% top-level function of the entry file would silently run `xa-cli-main` instead (`--jit-aln` calls `fn`).
% !caps: (!fs-ro !try)
% -spec xac_run_shadowed_p(string(), any()) -> boolean().
xac_run_shadowed_p(Path, Fn) ->
    case ((not is_list(Fn)) orelse (string:lowercase(Fn) =:= "xa-cli-main")) of
        true -> nil;
        false ->
            R = al_try(fun() -> read_file(Path) end),
            Txt = case (al_at(R, 0) =:= ok) of
                true -> al_at(R, 1);
                false -> ""
            end,
            case (string_find(string:lowercase(Txt), "xa-cli-main", 0) < 0) of
                true -> nil;
                false ->
                    Pr = al_try_parse_lisp(Txt),
                    case (not (al_at(Pr, 0) =:= ok)) of
                        true -> nil;
                        false ->
                            Acc = xac_run_shadow_scan(al_at(Pr, 1), string:lowercase(Fn), al_vec([nil, nil, nil, nil])),
                            case al_truthy(al_at(Acc, 0)) of
                                true ->
                                    case al_truthy(al_at(Acc, 1)) of
                                        true ->
                                            case (not al_truthy(al_at(Acc, 2))) of
                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                _ ->
                                                    al_at(Acc, 3)
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end
            end
    end.

%% Guard a writable output path against empty strings, control chars, symlinks, input aliasing, and directories.
% !caps: (!fs-ro !exec !try)
% -spec xac_validate_out_path(xac_opts(), string(), any(), string()) -> any().
xac_validate_out_path(Opts, Flag, OutP, Compiler) ->
    case (OutP =:= nil orelse OutP =:= []) of
        true -> nil;
        false -> case ((al_len(OutP) =:= 0) orelse al_truthy(xac_has_bad_path_ctrl_p(OutP))) of
            true -> ("invalid " ++ Flag ++ " path: " ++ OutP);
            false -> Shit = xac_path_symlink_hit(OutP),
            case (not (Shit =:= nil orelse Shit =:= [])) of
                true -> ("Security error: refusing symlinked " ++ Flag ++ " path: " ++ Shit);
                false -> case al_truthy(xac_build_output_alias_p(Opts, OutP, Compiler)) of
                    true -> (Flag ++ " aliases a compiler input");
                    false -> case al_truthy(begin
                        St = xac_try_stat(OutP),
                        case al_truthy(St) of true -> al_nth(3, St); false -> nil end
                    end) of
                        true -> (Flag ++ " path is a directory: " ++ OutP);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Validate all active object/link/header output paths and check for output-to-header aliasing.
% !caps: (!fs-ro !exec !try)
% -spec xac_validate_obj_outputs(xac_opts(), string()) -> any().
xac_validate_obj_outputs(Opts, Compiler) ->
    OutObj = maps:get("out-obj", Opts, nil),
    LinkExe = maps:get("link-exe", Opts, nil),
    LinkShared = maps:get("link-shared", Opts, nil),
    LinkStatic = maps:get("link-staticlib", Opts, nil),
    Hdr = maps:get("emit-header", Opts, nil),
    Primary = case OutObj of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case LinkExe of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case LinkShared of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> LinkStatic end
            end
    end,
    E1 = xac_validate_out_path(Opts, "--out-obj", OutObj, Compiler),
    E2 = case al_truthy(E1) of
        true -> E1;
        false -> xac_validate_out_path(Opts, "--link-exe", LinkExe, Compiler)
    end,
    E3 = case al_truthy(E2) of
        true -> E2;
        false -> xac_validate_out_path(Opts, "--link-shared", LinkShared, Compiler)
    end,
    E4 = case al_truthy(E3) of
        true -> E3;
        false -> xac_validate_out_path(Opts, "--link-staticlib", LinkStatic, Compiler)
    end,
    Mm = maps:get("emit-modulemap", Opts, nil),
    E5 = case al_truthy(E4) of
        true -> E4;
        false -> xac_validate_out_path(Opts, "--emit-header", Hdr, Compiler)
    end,
    E6 = case al_truthy(E5) of
        true -> E5;
        false -> xac_validate_out_path(Opts, "--emit-modulemap", Mm, Compiler)
    end,
    case (not (E6 =:= nil orelse E6 =:= [])) of
        true -> E6;
        false -> case ((not (Hdr =:= nil orelse Hdr =:= [])) andalso
            (not (Primary =:= nil orelse Primary =:= [])) andalso
            ((Hdr =:= Primary) orelse al_truthy(xac_output_alias_p(Hdr, Primary)))) of
            true -> "--emit-header path aliases the primary build output";
            false -> case ((not (Mm =:= nil orelse Mm =:= [])) andalso
                (not (Primary =:= nil orelse Primary =:= [])) andalso
                ((Mm =:= Primary) orelse al_truthy(xac_output_alias_p(Mm, Primary)))) of
                true -> "--emit-modulemap path aliases the primary build output";
                false -> case ((not (Mm =:= nil orelse Mm =:= [])) andalso
                    (not (Hdr =:= nil orelse Hdr =:= [])) andalso
                    ((Mm =:= Hdr) orelse al_truthy(xac_output_alias_p(Mm, Hdr)))) of
                    true -> "--emit-modulemap path aliases the --emit-header path";
                    false -> nil
                end
            end
        end
    end.

%% Top-level compile mode dispatcher with optional precomputed sys-stat tuple for --file.
% local
% !caps: (!io !fs !net !exec !try)
% -spec xac_do_compile_st(xac_opts(), string(), integer(), any()) -> integer().
xac_do_compile_st(Opts, SelfDir, T0, CachedFileSt) ->
    FileP = maps:get("file", Opts, nil),
    ManP = maps:get("manifest", Opts, nil),
    FileSt = case (FileP =:= nil orelse FileP =:= []) of
        true -> nil;
        false ->
            case CachedFileSt of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xac_try_stat(FileP)
            end
    end,
    case (al_truthy(maps:get("sandbox", Opts, nil)) orelse al_truthy(maps:get("safe-jit", Opts, nil))) of
        true -> xac_err_opts(Opts, "cli", "--sandbox and --safe-jit require --jit-aln <path>", 1, T0);
        false -> case ((FileP =:= nil orelse FileP =:= []) andalso (ManP =:= nil orelse ManP =:= [])) of
            true -> xac_err_opts(
                Opts,
                "cli",
                "provide --file <path>, --aln-manifest <path>, --jit-aln <path>, --compile-daemon, or --assemble <dir>",
                1,
                T0
            );
            false -> case ((not (FileP =:= nil orelse FileP =:= [])) andalso (not al_truthy(xac_stat_regular_p(FileSt)))) of
                true -> xac_err_opts(Opts, "cli", ("input file not found: " ++ FileP), 1, T0);
                false -> case ((not (ManP =:= nil orelse ManP =:= [])) andalso (not al_truthy(xac_regular_file_p(ManP)))) of
                    true -> xac_err_opts(Opts, "cli", ("manifest file not found: " ++ ManP), 1, T0);
                    false -> case ((not (FileP =:= nil orelse FileP =:= [])) andalso
                        al_truthy(xac_run_shadowed_p(FileP, maps:get("run", Opts, nil)))) of
                        true -> xac_err_opts(
                            Opts,
                            "run",
                            ("--run " ++ maps:get("run", Opts, nil) ++ " would run xa-cli-main instead: the program exports xa-cli-main, which owns argv" ++ " and ignores --call (pass --run xa-cli-main to run the script entry, or use --jit-aln to call " ++ maps:get("run", Opts, nil) ++ ")"),
                            1,
                            T0
                        );
                        false -> DupErr = case (ManP =:= nil orelse ManP =:= []) of
                            true -> nil;
                            false -> xac_manifest_dup_err(ManP, al_null(maps:get("xao-cache", Opts, nil)))
                        end,
                        case is_list(DupErr) of
                            true -> xac_err_opts(Opts, "compile", DupErr, 1, T0);
                            false ->
                                LibErr = xac_validate_lib_dir(Opts),
                                case (not (LibErr =:= nil orelse LibErr =:= [])) of
                                    true -> xac_err_opts(Opts, "cli", LibErr, 1, T0);
                                    false ->
                                        xac_let_ok_with(
                                            e(xac_err_opts(Opts, "compile", e, 1, T0)),
                                            (comp_pair(xac_resolve_compiler_st(Opts, SelfDir)))(),
                                            [begin
                                                Compiler = al_car('comp-pair'),
                                                CompSt = al_cdr('comp-pair'),
                                                Binary = maps:get("bin", Opts, nil),
                                                ObjErr = xac_validate_obj_outputs(Opts, al_car('comp-pair')),
                                                case (not (ObjErr =:= nil orelse ObjErr =:= [])) of
                                                    true -> xac_err_opts(Opts, "compile", ObjErr, 1, T0);
                                                    false -> case al_truthy(xac_build_output_alias_with_st_p(Opts, Binary, Compiler, CompSt, FileSt)) of
                                                        true -> xac_err_opts(Opts, "compile", "output aliases a compiler input", 1, T0);
                                                        false -> case al_truthy(FileP) of
                                                            true -> xac_do_compile_file_ex(Opts, FileP, Compiler, SelfDir, T0, true);
                                                            false -> xac_do_compile_with(Opts, Compiler, SelfDir, T0)
                                                        end
                                                    end
                                                end
                                            end]
                                        )
                                end
                        end
                    end
                end
            end
        end
    end.

%% Top-level compile mode dispatcher: validate inputs, duplicate definitions, --lib-dir, --run shadowing and output aliasing before building.
% !caps: (!io !fs !net !exec !try)
% -spec xac_do_compile(xac_opts(), string(), integer()) -> integer().
xac_do_compile(Opts, SelfDir, T0) ->
    xac_do_compile_st(Opts, SelfDir, T0, nil).

%% The limits are spliced unquoted into the daemon request: digits only, positive, no bignums.
% -spec xac_eval_limit_ok_p(any()) -> boolean().
xac_eval_limit_ok_p(S) ->
    case al_truthy(xac_pos_uint_str(S)) of true -> (al_len(S) =< 18); false -> nil end.

%% Resolve and authenticate the local endpoint, then require the daemon to run the selected compiler build before
%% sending the eval request: a daemon left over from a replaced compiler would otherwise evaluate with the stale build
%% (`--fast` builds cold in that case).
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_eval_rpc(xac_opts(), string(), string()) -> xac_result(string()).
xac_eval_rpc(Opts, Compiler, Req) ->
    xac_let_ok(
        (endpoint(xac_daemon_client_endpoint(Opts, Compiler)))(),
        [begin
            Sock = al_car(endpoint),
            Idr = xac_ux_rpc(Sock, "(identity)", "7s", "7000"),
            case al_null(al_car(Idr)) of
                true -> Idr;
                false -> case al_truthy(xac_daemon_identity_matches_p(Idr, al_cdr(endpoint))) of
                    true -> xac_ux_rpc(Sock, Req, "7s", "7000");
                    false -> al_cons(nil, "the daemon runs a different compiler build (restart it: --daemon-stop, then --daemon-start)")
                end
            end
        end]
    ).

%% Handle --eval-fast: validate limits/syntax, check daemon socket trust and compiler identity, and run a sandboxed
%% eval RPC over AF_UNIX.
% !caps: (!io !fs !net !exec !try)
% -spec xac_do_eval_fast(xac_opts(), string(), integer()) -> integer().
xac_do_eval_fast(Opts, SelfDir, T0) ->
    FnName = maps:get("run", Opts, nil),
    case (FnName =:= nil orelse FnName =:= []) of
        true -> xac_err_opts(Opts, "eval-fast", "--eval-fast requires --run <fn>", 1, T0);
        false ->
            CodeStr = maps:get("eval-fast", Opts, nil),
            ArgsStr = al_map_get_or(Opts, "args", "()"),
            CapsStr = al_map_get_or(Opts, "caps", "none"),
            MaxBytes = al_map_get_or(Opts, "max-bytes", "1048576"),
            MaxSteps = al_map_get_or(Opts, "max-steps", "1000000"),
            case (al_len(CodeStr) > 1048576) of
                true -> xac_err_opts(Opts, "eval-fast", "eval-fast expression exceeds 1048576 byte limit", 1, T0);
                false -> case (al_len(ArgsStr) > 1048576) of
                    true -> xac_err_opts(Opts, "eval-fast", "eval-fast --args exceeds 1048576 byte limit", 1, T0);
                    false -> case (not (al_truthy(xac_eval_limit_ok_p(MaxBytes)) andalso al_truthy(xac_eval_limit_ok_p(MaxSteps)))) of
                        true -> xac_err_opts(
                            Opts,
                            "eval-fast",
                            "--max-bytes and --max-steps must be positive decimal integers (at most 18 digits)",
                            1,
                            T0
                        );
                        false -> case (al_truthy(xac_has_bad_ctrl_p(CodeStr)) orelse
                            al_truthy(xac_has_bad_ctrl_p(FnName)) orelse
                            al_truthy(xac_has_bad_ctrl_p(ArgsStr)) orelse
                            al_truthy(xac_has_bad_ctrl_p(CapsStr))) of
                            true -> xac_err_opts(Opts, "eval-fast", "unsafe control character in eval-fast input", 1, T0);
                            false -> xac_let_ok_with(
                                e(xac_err_opts(Opts, "eval-fast", ("parse error: " ++ e), 1, T0)),
                                (a__pchk(xac_parse_lisp(CodeStr)))(),
                                [begin
                                    NoTcPart = case al_truthy(maps:get("no-typecheck", Opts, nil)) of
                                        true -> " t";
                                        false -> case al_truthy(maps:get("strict-types", Opts, nil)) of
                                            true -> " strict";
                                            false -> ""
                                        end
                                    end,
                                    Req = bytes_concat(
                                        [
                                            "(eval ",
                                            xac_lisp_str(CodeStr),
                                            " ",
                                            xac_lisp_str(FnName),
                                            " ",
                                            xac_lisp_str(ArgsStr),
                                            " ",
                                            xac_lisp_str(CapsStr),
                                            " ",
                                            MaxBytes,
                                            " ",
                                            MaxSteps,
                                            NoTcPart,
                                            ")"
                                        ]
                                    ),
                                    xac_let_ok_with(
                                        e(
                                            xac_err_opts(
                                                Opts,
                                                "eval-fast",
                                                case (e =:= "daemon not running") of
                                                    true -> "eval-fast requires a running daemon (run --daemon-start first)";
                                                    false -> e
                                                end,
                                                1,
                                                T0
                                            )
                                        ),
                                        (compiler(xac_resolve_compiler(Opts, SelfDir)))(rep(xac_eval_rpc(Opts, compiler, Req))),
                                        [case al_truthy(xac_starts_with_p(rep, "OK ")) of
                                            true -> ValS = al_sub(rep, 3, al_len(rep)),
                                            Ms = xac_format_ms((sys_time_ns() - T0)),
                                            case al_truthy(maps:get("json", Opts, nil)) of
                                                true ->
                                                    print(
                                                        bytes_concat(
                                                            [
                                                                "{\"ok\":true,\"stage\":\"eval-fast\",\"fn\":",
                                                                xac_json_str(FnName),
                                                                ",\"result\":",
                                                                xac_json_str(ValS),
                                                                ",\"ms\":",
                                                                Ms,
                                                                "}"
                                                            ]
                                                        )
                                                    );
                                                false -> print(ValS)
                                            end,
                                            0;
                                            false -> case al_truthy(xac_starts_with_p(rep, "ERR ")) of
                                                true -> Emsg = al_sub(rep, 4, al_len(rep)),
                                                case al_truthy(maps:get("json", Opts, nil)) of
                                                    true -> xac_emit_json_err_fn("eval-fast", Emsg, FnName, 1, T0);
                                                    false ->
                                                        xac_write_stderr(("xa_cli: error: " ++ Emsg ++ "\n")),
                                                        1
                                                end;
                                                false -> xac_err_opts(Opts, "eval-fast", ("unexpected daemon reply: " ++ rep), 1, T0)
                                            end
                                        end]
                                    )
                                end]
                            )
                        end
                    end
                end
            end
    end.

%% Locate a trusted Lean 4 executable in PATH or owner-verified ~/.local/~/.elan directories.
% !caps: (!fs-ro !exec !try)
% -spec xac_probe_lean_exe() -> any().
xac_probe_lean_exe() ->
    ShCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi",
    Ex = sys_exec(["/bin/sh", "-c", ShCmd], ""),
    Out = xac_trim(al_nth(1, Ex)),
    case ((al_len(Out) > 0) andalso al_truthy(xac_executable_p(Out))) of
        true -> Out;
        false -> nil
    end.

%% Tail-recursively count occurrences of a single byte value in text using bytes-find-byte.
% -spec xac_count_byte_loop(string(), integer(), integer(), integer()) -> integer().
xac_count_byte_loop(Text, B, Pos, Acc) ->
    Hit = bytes_find_byte(Text, Pos, B),
    case (Hit < 0) of
        true -> Acc;
        false -> xac_count_byte_loop(Text, B, al_wrap((Hit + 1)), al_wrap((Acc + 1)))
    end.

%% Tail-recursively count non-overlapping occurrences of a multi-byte substring.
% -spec xac_count_substr_loop(string(), string(), integer(), integer(), integer()) -> integer().
xac_count_substr_loop(Text, Needle, Pos, Nlen, Acc) ->
    Hit = string_find(Text, Needle, Pos),
    case (Hit < 0) of
        true -> Acc;
        false -> xac_count_substr_loop(Text, Needle, (Hit + Nlen), Nlen, (Acc + 1))
    end.

%% Count occurrences of needle in text, dispatching single-byte needles to the fast byte scanner.
% -spec xac_count_substr(any(), any()) -> integer().
xac_count_substr(Text, Needle) ->
    case ((Text =:= nil orelse Text =:= []) orelse
        (Needle =:= nil orelse Needle =:= []) orelse
        (al_len(Needle) =:= 0)) of
        true -> 0;
        false -> case (al_len(Needle) =:= 1) of
            true -> xac_count_byte_loop(Text, al_at(Needle, 0), 0, 0);
            false -> xac_count_substr_loop(Text, Needle, 0, al_len(Needle), 0)
        end
    end.

%% Count lines in a text buffer for verification summary metrics.
% -spec xac_count_lines(any()) -> integer().
xac_count_lines(Text) ->
    case ((Text =:= nil orelse Text =:= []) orelse (al_len(Text) =:= 0)) of
        true -> 0;
        false ->
            Nls = xac_count_substr(Text, "\n"),
            case (al_at(Text, -1) =:= 10) of
                true -> Nls;
                false -> (Nls + 1)
            end
    end.

%% Check whether a byte can start a Lean 4 identifier (ASCII letter or underscore).
% -spec xac_lean_ident_start_p(integer()) -> boolean().
xac_lean_ident_start_p(C) ->
    (((C >= 97) andalso (C =< 122)) orelse ((C >= 65) andalso (C =< 90)) orelse (C =:= 95)).

%% Check whether a byte can continue a Lean 4 identifier (alphanumeric, underscore, or prime).
% -spec xac_lean_ident_char_p(integer()) -> boolean().
xac_lean_ident_char_p(C) ->
    (((C >= 97) andalso (C =< 122)) orelse
        ((C >= 65) andalso (C =< 90)) orelse
        ((C >= 48) andalso (C =< 57)) orelse
        (C =:= 95) orelse
        (C =:= 39)).

%% Advance past a Lean 4 character literal (including escapes and UTF-8 code points) when scanning Lean source.
% -spec xac_lean_skip_char(string(), integer(), integer()) -> integer().
xac_lean_skip_char(S, I, N) ->
    case (I >= N) of
        true -> I;
        false ->
            C = al_at(S, I),
            case ((C =:= 39) orelse (C =:= 10) orelse (C =:= 13)) of
                true -> I;
                false -> case (C =:= 92) of
                    true -> case (al_wrap((I + 1)) >= N) of
                        true -> I;
                        false ->
                            E1 = al_at(S, al_wrap((I + 1))),
                            ClosePos = case (E1 =:= 120) of
                                true -> al_wrap((I + 4));
                                false -> case (E1 =:= 117) of
                                    true -> al_wrap((I + 6));
                                    false -> case (E1 =:= 85) of
                                        true -> al_wrap((I + 10));
                                        false -> al_wrap((I + 2))
                                    end
                                end
                            end,
                            case ((ClosePos < N) andalso (al_at(S, ClosePos) =:= 39)) of
                                true -> al_wrap((ClosePos + 1));
                                false -> I
                            end
                    end;
                    false -> W = case (C < 128) of
                        true -> 1;
                        false -> case ((C >= 192) andalso (C < 224)) of
                            true -> 2;
                            false -> case ((C >= 224) andalso (C < 240)) of
                                true -> 3;
                                false -> case (C >= 240) of
                                    true -> 4;
                                    false -> 1
                                end
                            end
                        end
                    end,
                    ClosePos_1 = al_wrap((I + W)),
                    case ((ClosePos_1 < N) andalso (al_at(S, ClosePos_1) =:= 39)) of
                        true -> al_wrap((ClosePos_1 + 1));
                        false -> I
                    end
                end
            end
    end.

%% Identify Lean 4 soundness-bypassing tokens (sorry, admit, sorryAx, axiom, opaque, unsafe, extern, partial, native_decide).
%% Extraction leaves unmodelled results to an explicit AValModel, so no `opaque` constant is ever legitimate output.
% -spec xac_lean_forbidden_tok_p(string()) -> boolean().
xac_lean_forbidden_tok_p(Tok) ->
    ((Tok =:= "sorry") orelse
        (Tok =:= "admit") orelse
        (Tok =:= "sorryAx") orelse
        (Tok =:= "axiom") orelse
        (Tok =:= "opaque") orelse
        (Tok =:= "unsafe") orelse
        (Tok =:= "implemented_by") orelse
        (Tok =:= "extern") orelse
        (Tok =:= "partial") orelse
        (Tok =:= "native_decide")).

%% Scan Lean 4 output lines for any case-insensitive 'warning:' diagnostic.
% -spec xac_has_lean_warning_loop(string(), integer(), integer()) -> boolean().
xac_has_lean_warning_loop(Text, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Nl = xac_find_nl(Text, I, N),
            Line = string:lowercase(al_sub(Text, I, Nl)),
            Nxt = case (Nl < N) of
                true -> al_wrap((Nl + 1));
                false -> N
            end,
            case al_truthy(xac_str_contains_p(Line, "warning:")) of
                true -> true;
                false -> xac_has_lean_warning_loop(Text, Nxt, N)
            end
    end.

%% Return true if Lean 4 kernel output contains any warning line.
% -spec xac_has_lean_warning_p(any()) -> boolean().
xac_has_lean_warning_p(Text) ->
    case (Text =:= nil orelse Text =:= []) of
        true -> nil;
        false -> xac_has_lean_warning_loop(Text, 0, al_len(Text))
    end.

%% Skip from '--' through the end of the current line in Lean 4 source.
% -spec xac_lean_skip_line_comment(string(), integer(), integer()) -> integer().
xac_lean_skip_line_comment(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case (al_at(S, I) =:= 10) of
            true -> al_wrap((I + 1));
            false -> xac_lean_skip_line_comment(S, al_wrap((I + 1)), N)
        end
    end.

%% Skip nested Lean 4 '/- ... -/' block comments while tracking nesting depth.
% -spec xac_lean_skip_block_comment(string(), integer(), integer(), integer()) -> integer().
xac_lean_skip_block_comment(S, I, N, Depth) ->
    case ((I >= N) orelse (Depth =< 0)) of
        true -> I;
        false ->
            C = al_at(S, I),
            case ((C =:= 47) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 45)) of
                true -> xac_lean_skip_block_comment(S, al_wrap((I + 2)), N, al_wrap((Depth + 1)));
                false -> case ((C =:= 45) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 47)) of
                    true -> xac_lean_skip_block_comment(S, al_wrap((I + 2)), N, al_wrap((Depth - 1)));
                    false -> xac_lean_skip_block_comment(S, al_wrap((I + 1)), N, Depth)
                end
            end
    end.

%% Skip a double-quoted Lean 4 string literal, respecting backslash escapes.
% -spec xac_lean_skip_str(string(), integer(), integer()) -> integer().
xac_lean_skip_str(S, I, N) ->
    case (I >= N) of
        true -> N;
        false ->
            C = al_at(S, I),
            case (C =:= 34) of
                true -> al_wrap((I + 1));
                false -> case (C =:= 92) of
                    true -> xac_lean_skip_str(S, al_wrap((I + 2)), N);
                    false -> xac_lean_skip_str(S, al_wrap((I + 1)), N)
                end
            end
    end.

%% Scan inside an interpolated Lean 4 s!"..." string until closing quote or an embedded '{' expression.
% -spec xac_lean_skip_interp_str(string(), integer(), integer()) -> {boolean(), integer()}.
xac_lean_skip_interp_str(S, I, N) ->
    case (I >= N) of
        true -> al_cons(nil, N);
        false ->
            C = al_at(S, I),
            case (C =:= 34) of
                true -> al_cons(nil, al_wrap((I + 1)));
                false -> case (C =:= 92) of
                    true -> xac_lean_skip_interp_str(S, al_wrap((I + 2)), N);
                    false -> case (C =:= 123) of
                        true -> al_cons(true, al_wrap((I + 1)));
                        false -> xac_lean_skip_interp_str(S, al_wrap((I + 1)), N)
                    end
                end
            end
    end.

%% Count leading '#' delimiters of a Lean 4 raw string literal r#"..."#.
% -spec xac_lean_count_hashes(string(), integer(), integer(), integer()) -> {integer(), integer()}.
xac_lean_count_hashes(S, I, N, Cnt) ->
    case ((I < N) andalso (al_at(S, I) =:= 35)) of
        true -> xac_lean_count_hashes(S, al_wrap((I + 1)), N, al_wrap((Cnt + 1)));
        false -> al_cons(Cnt, I)
    end.

%% Check whether the exact closing count of '#' characters immediately follows a raw string quote.
% -spec xac_lean_match_hashes_p(string(), integer(), integer(), integer()) -> boolean().
xac_lean_match_hashes_p(S, I, N, Rem) ->
    case (Rem =< 0) of
        true -> true;
        false -> case (I >= N) of
            true -> nil;
            false -> case (al_at(S, I) =:= 35) of
                true -> xac_lean_match_hashes_p(S, al_wrap((I + 1)), N, al_wrap((Rem - 1)));
                false -> nil
            end
        end
    end.

%% Advance past a Lean 4 raw string literal matching its opening '#' count.
% -spec xac_lean_skip_raw_str(string(), integer(), integer(), integer()) -> integer().
xac_lean_skip_raw_str(S, I, N, Hashes) ->
    case (I >= N) of
        true -> N;
        false -> case ((al_at(S, I) =:= 34) andalso
            al_truthy(xac_lean_match_hashes_p(S, al_wrap((I + 1)), N, Hashes))) of
            true -> al_wrap((al_wrap((I + 1)) + Hashes));
            false -> xac_lean_skip_raw_str(S, al_wrap((I + 1)), N, Hashes)
        end
    end.

%% Scan to the end of a Lean 4 identifier token starting at index i.
% -spec xac_lean_scan_ident_end(string(), integer(), integer()) -> integer().
xac_lean_scan_ident_end(S, I, N) ->
    case ((I < N) andalso al_truthy(xac_lean_ident_char_p(al_at(S, I)))) of
        true -> xac_lean_scan_ident_end(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Source reader: the compiler's own pure try-parse-lisp (authoritative; same grammar every mode compiles with), adapted
%% to the (ok-flag . forms-or-message) convention used here.
%% the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
% -spec xac_lc_first(any()) -> any().
xac_lc_first(Msg) ->
    case (is_list(Msg) andalso (al_len(Msg) > 0)) of
        true -> (string:lowercase(al_sub(Msg, 0, 1)) ++ al_sub(Msg, 1, al_len(Msg)));
        false -> Msg
    end.

%% Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg) without requiring !try.
% -spec xac_parse_lisp(string()) -> xac_result(any()).
xac_parse_lisp(Src) ->
    R = al_try_parse_lisp(Src),
    case (al_at(R, 0) =:= ok) of
        true -> al_cons(true, al_at(R, 1));
        false -> al_cons(nil, xac_lc_first(al_at(R, 1)))
    end.

%% Check whether a byte is Alien Lisp whitespace (space, tab, LF, CR).
% -spec xac_is_ws(integer()) -> boolean().
xac_is_ws(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Check whether a byte terminates an Alien Lisp symbol token (whitespace, parens, comment, quote, comma, backquote).
% -spec xac_is_delim(integer()) -> boolean().
xac_is_delim(Cc) ->
    case xac_is_ws(Cc) of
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

%% Skip an Alien ';' line comment up to the next LF byte or end of buffer.
% -spec xac_skip_comment(string(), integer(), integer()) -> integer().
xac_skip_comment(S, Idx, N) ->
    Nl = bytes_find_byte(S, Idx, 10),
    case (Nl < 0) of
        true -> N;
        false -> Nl
    end.

%% Skip an Alien double-quoted string literal, honoring backslash escapes.
% -spec xac_skip_str_bytes(string(), integer(), integer()) -> integer().
xac_skip_str_bytes(S, Idx, N) ->
    case (Idx >= N) of
        true -> N;
        false ->
            Cc = al_at(S, Idx),
            case (Cc =:= 34) of
                true -> al_wrap((Idx + 1));
                false -> case ((Cc =:= 92) andalso (al_wrap((Idx + 1)) < N)) of
                    true -> xac_skip_str_bytes(S, al_wrap((Idx + 2)), N);
                    false -> xac_skip_str_bytes(S, al_wrap((Idx + 1)), N)
                end
            end
    end.

%% Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
% -spec xac_ascii_tolower(integer()) -> integer().
xac_ascii_tolower(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        true -> al_wrap((C + 32));
        false -> C
    end.

%% Test whether index i begins a case-insensitive delimiter-terminated 'defmacro' token.
% -spec xac_match_defmacro_at_p(string(), integer(), integer()) -> boolean().
xac_match_defmacro_at_p(S, I, N) ->
    case (al_wrap((I + 8)) =< N) of
        true ->
            case (xac_ascii_tolower(al_at(S, I)) =:= 100) of
                true ->
                    case (xac_ascii_tolower(al_at(S, al_wrap((I + 1)))) =:= 101) of
                        true ->
                            case (xac_ascii_tolower(al_at(S, al_wrap((I + 2)))) =:= 102) of
                                true ->
                                    case (xac_ascii_tolower(al_at(S, al_wrap((I + 3)))) =:= 109) of
                                        true ->
                                            case (xac_ascii_tolower(al_at(S, al_wrap((I + 4)))) =:= 97) of
                                                true ->
                                                    case (xac_ascii_tolower(al_at(S, al_wrap((I + 5)))) =:= 99) of
                                                        true ->
                                                            case (xac_ascii_tolower(al_at(S, al_wrap((I + 6)))) =:= 114) of
                                                                true ->
                                                                    case (xac_ascii_tolower(al_at(S, al_wrap((I + 7)))) =:= 111) of
                                                                        true ->
                                                                            case (al_wrap((I + 8)) =:= N) of
                                                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                _ ->
                                                                                    xac_is_delim(al_at(S, al_wrap((I + 8))))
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

%% Decode a backslash escape character inside a '|...|' escaped Alien symbol.
% -spec xac_bar_unesc_char(integer()) -> integer().
xac_bar_unesc_char(C) ->
    case (C =:= 110) of
        true -> 10;
        false -> case (C =:= 116) of
            true -> 9;
            false -> case (C =:= 114) of
                true -> 13;
                false -> case (C =:= 34) of
                    true -> 34;
                    false -> case (C =:= 92) of
                        true -> 92;
                        false -> C
                    end
                end
            end
        end
    end.

%% Return the expected lowercase ASCII byte at position pos of the keyword 'defmacro'.
% -spec xac_defmacro_byte(integer()) -> integer().
xac_defmacro_byte(Pos) ->
    case (Pos =:= 0) of
        true -> 100;
        false -> case (Pos =:= 1) of
            true -> 101;
            false -> case (Pos =:= 2) of
                true -> 102;
                false -> case (Pos =:= 3) of
                    true -> 109;
                    false -> case (Pos =:= 4) of
                        true -> 97;
                        false -> case (Pos =:= 5) of
                            true -> 99;
                            false -> case (Pos =:= 6) of
                                true -> 114;
                                false -> case (Pos =:= 7) of
                                    true -> 111;
                                    false -> -1
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Scan a '|...|' escaped symbol to check whether its unescaped spelling is 'defmacro'.
% -spec xac_scan_bar_defmacro(string(), integer(), integer(), integer(), boolean()) -> {boolean(), integer()}.
xac_scan_bar_defmacro(S, Idx, N, Pos, Ok) ->
    case (Idx >= N) of
        true -> al_cons(nil, N);
        false ->
            Cc = al_at(S, Idx),
            case (Cc =:= 124) of
                true -> al_cons(case al_truthy(Ok) of true -> (Pos =:= 8); false -> nil end, al_wrap((Idx + 1)));
                false -> case (Cc =:= 92) of
                    true -> case (al_wrap((Idx + 1)) >= N) of
                        true -> al_cons(nil, N);
                        false ->
                            Uc = xac_bar_unesc_char(al_at(S, al_wrap((Idx + 1)))),
                            Nok = case al_truthy(Ok) of
                                true ->
                                    ((Pos < 8) andalso (xac_ascii_tolower(Uc) =:= xac_defmacro_byte(Pos)));
                                false -> nil
                            end,
                            xac_scan_bar_defmacro(S, al_wrap((Idx + 2)), N, al_wrap((Pos + 1)), Nok)
                    end;
                    false -> Nok_1 = case al_truthy(Ok) of
                        true ->
                            ((Pos < 8) andalso (xac_ascii_tolower(Cc) =:= xac_defmacro_byte(Pos)));
                        false -> nil
                    end,
                    xac_scan_bar_defmacro(S, al_wrap((Idx + 1)), N, al_wrap((Pos + 1)), Nok_1)
                end
            end
    end.

%% Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro token.
% -spec xac_may_have_defmacro_loop(string(), integer(), integer(), boolean()) -> boolean().
xac_may_have_defmacro_loop(S, I, N, PrevDelim) ->
    case (I >= N) of
        true -> nil;
        false ->
            Cc = al_at(S, I),
            case (Cc =:= 59) of
                true -> xac_may_have_defmacro_loop(S, xac_skip_comment(S, al_wrap((I + 1)), N), N, true);
                false -> case (Cc =:= 34) of
                    true -> xac_may_have_defmacro_loop(S, xac_skip_str_bytes(S, al_wrap((I + 1)), N), N, true);
                    false -> case (al_truthy(PrevDelim) andalso (Cc =:= 124)) of
                        true -> Res = xac_scan_bar_defmacro(S, al_wrap((I + 1)), N, 0, true),
                        case al_truthy(al_car(Res)) of
                            true -> true;
                            false -> xac_may_have_defmacro_loop(S, al_cdr(Res), N, true)
                        end;
                        false -> case al_truthy(xac_is_delim(Cc)) of
                            true -> xac_may_have_defmacro_loop(S, al_wrap((I + 1)), N, true);
                            false -> case (al_truthy(PrevDelim) andalso al_truthy(xac_match_defmacro_at_p(S, I, N))) of
                                true -> true;
                                false -> xac_may_have_defmacro_loop(S, al_wrap((I + 1)), N, nil)
                            end
                        end
                    end
                end
            end
    end.

%% Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
% -spec xac_skip_shebang(string(), integer()) -> integer().
xac_skip_shebang(S, N) ->
    case ((N >= 2) andalso (al_at(S, 0) =:= 35) andalso (al_at(S, 1) =:= 33)) of
        true ->
            Nl = bytes_find_byte(S, 2, 10),
            case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end;
        false -> 0
    end.

%% Conservative fast check determining whether a source file may contain a defmacro form needing expansion.
% -spec xac_may_have_defmacro_p(any()) -> boolean().
xac_may_have_defmacro_p(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false ->
            N = al_len(S),
            xac_may_have_defmacro_loop(S, xac_skip_shebang(S, N), N, true)
    end.

%% Check the CLI and environment bypasses before looking at the cache filesystem.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_macro_cache_enabled_p(xac_opts()) -> boolean().
xac_macro_cache_enabled_p(Opts) ->
    ((not al_truthy(maps:get("no-macro-cache", Opts, nil))) andalso
        (not (xac_getenv("ALIEN_NO_MACRO_CACHE") =:= "1")) andalso
        (not (xac_getenv("ALIEN_NO_DERIVED_CACHE") =:= "1")) andalso
        (not (xac_getenv("ALIEN_SCRIPT_NO_CACHE") =:= "1"))).

%% Treat an empty override as unset so cache directory precedence is unambiguous.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_macro_cache_env(string()) -> any().
xac_macro_cache_env(Name) ->
    Value = xac_getenv(Name),
    case (al_truthy(Value) andalso (al_len(Value) > 0)) of
        true -> Value;
        false -> nil
    end.

%% Select an absolute cache path and whether its managed immediate parent may be created.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_macro_cache_root() -> any().
xac_macro_cache_root() ->
    Direct = xac_macro_cache_env("ALIEN_MACRO_CACHE"),
    case al_truthy(Direct) of
        true ->
            case al_truthy(xac_abs_path_p(Direct)) of
                true -> [Direct];
                false -> nil
            end;
        false ->
            Derived = xac_macro_cache_env("ALIEN_DERIVED_CACHE"),
            case al_truthy(Derived) of
                true ->
                    case al_truthy(xac_abs_path_p(Derived)) of
                        true -> al_cons(xac_path_join(Derived, "macros"), true);
                        false -> nil
                    end;
                false ->
                    Xdg = xac_macro_cache_env("XDG_CACHE_HOME"),
                    case al_truthy(xac_abs_path_p(Xdg)) of
                        true -> [xac_path_join(Xdg, "alien-macros")];
                        false ->
                            Home = xac_macro_cache_env("HOME"),
                            case al_truthy(xac_abs_path_p(Home)) of
                                true -> al_cons(xac_path_join(Home, ".cache/alien-macros"), true);
                                false -> nil
                            end
                    end
            end
    end.

%% Linux only exposes mode through sys-lstat. Without DAC bypass, successful search of
%% a mode-0700 directory proves ownership (POSIX ACL masks also exclude group/named users).
% local
% !caps: (!fs-ro !try)
% -spec xac_macro_cache_dac_p() -> boolean().
xac_macro_cache_dac_p() ->
    R = al_try(fun() -> read_file("/proc/self/status") end),
    case (al_at(R, 0) =:= ok) of
        true ->
            S = al_at(R, 1),
            I = string_find(S, "\nCapEff:\t", 0),
            End = case (I < 0) of
                true -> -1;
                false -> bytes_find_byte(S, al_wrap((I + 9)), 10)
            end,
            case (End =:= al_wrap((I + 25))) of
                true ->
                    case (I >= 0) of
                        true ->
                            begin
                                C = al_at(S, al_wrap((End - 1))),
                                ((C =:= 48) orelse (C =:= 49) orelse (C =:= 56) orelse (C =:= 57))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Verify every directory component, returning the first missing path if safe to create.
%% A standard sticky temp directory must be followed by a private, searchable directory.
% local
% !caps: (!fs-ro !try)
% -spec xac_macro_dir_state(string(), xac_strlist(), boolean()) -> any().
xac_macro_dir_state(Parent, Segs, Sticky) ->
    Dir = xac_path_join(Parent, al_car(Segs)),
    St = xac_try_lstat(Dir),
    case (St =:= nil orelse St =:= []) of
        true -> Dir;
        false ->
            Mode = al_nth(2, St),
            case (not al_truthy(al_nth(3, St))) of
                true -> unsafe;
                false -> case ((al_truthy(Sticky) orelse al_null(al_cdr(Segs))) andalso
                    (not (((Mode band 4095) =:= 448) andalso al_truthy(xac_try_lstat((Dir ++ "/.")))))) of
                    true -> unsafe;
                    false -> case al_null(al_cdr(Segs)) of
                        true -> ready;
                        false -> case ((Mode band 18) =:= 0) of
                            true -> xac_macro_dir_state(Dir, al_cdr(Segs), nil);
                            false -> case (((Dir =:= "/tmp") orelse (Dir =:= "/var/tmp") orelse (Dir =:= "/dev/shm")) andalso
                                (not ((Mode band 512) =:= 0)) andalso
                                al_truthy(xac_protected_symlinks_p())) of
                                true -> xac_macro_dir_state(Dir, al_cdr(Segs), true);
                                false -> unsafe
                            end
                        end
                    end
                end
            end
    end.

%% Create one component at a time; never chmod or mark an existing user directory.
% local
% !caps: !exec
% -spec xac_macro_create_dir(string(), boolean()) -> any().
xac_macro_create_dir(Dir, Leaf) ->
    sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin:/usr/local/bin; unset -f mkdir chmod printf 2>/dev/null; umask 077; if mkdir -- \"$1\"; then chmod -- 00700 \"$1\" 2>/dev/null || chmod -- 0700 \"$1\" || exit; if [ \"$2\" = yes ]; then printf '%s\\n' 'Alien macro cache' > \"$1/.alien-cache-marker\"; fi; fi",
            "_",
            Dir,
            case al_truthy(Leaf) of
                true -> "yes";
                false -> "no"
            end
        ],
        ""
    ).

%% Only create the leaf and, for a managed path, its immediate parent. Recheck after each creation.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_macro_ensure_dir(string(), xac_strlist(), boolean()) -> any().
xac_macro_ensure_dir(Dir, Segs, MakeParent) ->
    State = xac_macro_dir_state("/", Segs, nil),
    case (State =:= ready) of
        true -> Dir;
        false -> case (State =:= Dir) of
            true -> al_try(fun() -> xac_macro_create_dir(Dir, true) end),
            case (xac_macro_dir_state("/", Segs, nil) =:= ready) of
                true -> Dir;
                false -> nil
            end;
            false -> case (al_truthy(MakeParent) andalso (State =:= xac_path_parent(Dir))) of
                true -> al_try(fun() -> xac_macro_create_dir(State, nil) end),
                xac_macro_ensure_dir(Dir, Segs, nil);
                false -> nil
            end
        end
    end.

%% Return a private, searchable cache directory or nil. Unsafe and unsupported hosts miss silently.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_macro_cache_dir(xac_opts()) -> any().
xac_macro_cache_dir(Opts) ->
    case (not al_truthy(xac_macro_cache_enabled_p(Opts))) of
        true -> nil;
        false ->
            Root = xac_macro_cache_root(),
            Abs = case al_truthy(Root) of
                true -> al_car(Root);
                false -> nil
            end,
            Segs = case al_truthy(Abs) of
                true -> xac_split_path_segs(Abs);
                false -> nil
            end,
            case (al_truthy(Segs) andalso
                (not al_truthy(xac_has_bad_path_ctrl_p(Abs))) andalso
                (not al_truthy(xac_has_dot_seg_p(Segs))) andalso
                al_truthy(xac_macro_cache_dac_p())) of
                true -> xac_macro_ensure_dir(("/" ++ string_join(Segs, "/")), Segs, al_cdr(Root));
                false -> nil
            end
    end.

%% Encode a raw SHA-256 digest as 64 lowercase hexadecimal bytes for filenames and sidecars.
% local
% -spec xac_macro_hex_loop(string(), integer(), xac_strlist()) -> string().
xac_macro_hex_loop(Raw, I, Acc) ->
    case (I =:= 32) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            B = al_at(Raw, I),
            xac_macro_hex_loop(
                Raw,
                al_wrap((I + 1)),
                [xac_hex_nibble((B band 15)) | al_cons(xac_hex_nibble((B bsr 4)), Acc)]
            )
    end.

%% Format the SHA-256 of source bytes without delegating to a subprocess.
% local
% -spec xac_macro_digest(string()) -> string().
xac_macro_digest(Src) ->
    xac_macro_hex_loop(sha256(Src), 0, nil).

%% Test whether `s` is exactly 64 lowercase hexadecimal digits (`0-9a-f`).
% local
% -spec xac_macro_hex64_loop(string(), integer()) -> boolean().
xac_macro_hex64_loop(S, I) ->
    case (I =:= 64) of
        true -> true;
        false ->
            C = al_at(S, I),
            case (((C >= 48) andalso (C =< 57)) orelse ((C >= 97) andalso (C =< 102))) of
                true -> xac_macro_hex64_loop(S, al_wrap((I + 1)));
                false -> nil
            end
    end.

%% Stat metadata for large (>256 KiB) compiler binaries capturing device, inode, size, mtime/ctime (ns on Linux), and mode.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_macro_compiler_stat_fp(string()) -> any().
xac_macro_compiler_stat_fp(Path) ->
    Ex = case al_truthy(xac_host_is_macos_p()) of
        true -> sys_exec(["/usr/bin/stat", "-L", "-f", "%d:%i:%z:%m:%c:%Xp", "--", Path], "");
        false -> sys_exec(["/usr/bin/stat", "-Lc", "%d:%i:%s:%y:%z:%f", "--", Path], "")
    end,
    Fp = xac_trim(al_nth(1, Ex)),
    case ((al_car(Ex) =:= 0) andalso (al_len(Fp) > 0)) of
        true -> Fp;
        false -> nil
    end.

%% Read a verified private 64-hex cached compiler SHA-256 sidecar, or nil on miss/corruption.
% local
% !caps: (!fs-ro !try)
% -spec xac_macro_read_comp_sha(string()) -> any().
xac_macro_read_comp_sha(Cf) ->
    St = xac_try_lstat(Cf),
    case (al_truthy(St) andalso (al_nth(2, St) =:= 33152) andalso (al_car(St) =:= 64)) of
        true ->
            R = al_try(fun() -> read_file(Cf) end),
            case ((al_at(R, 0) =:= ok) andalso
                is_list(al_at(R, 1)) andalso
                (al_len(al_at(R, 1)) =:= 64) andalso
                al_truthy(xac_macro_hex64_loop(al_at(R, 1), 0))) of
                true -> al_at(R, 1);
                false -> nil
            end;
        false -> nil
    end.

%% Collect `comp_<64hex>.sha256` sidecar filenames in the macro cache dir for bounded pruning.
% local
% -spec xac_macro_comp_files(xac_strlist(), xac_strlist()) -> xac_strlist().
xac_macro_comp_files(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Name = al_car(Names),
            Ok = case (al_len(Name) =:= 76) of
                true ->
                    case al_truthy(xac_starts_with_p(Name, "comp_")) of
                        true ->
                            case al_truthy(xac_str_ends_with_p(Name, ".sha256")) of
                                true ->
                                    xac_macro_hex64_loop(al_sub(Name, 5, 69), 0);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xac_macro_comp_files(
                al_cdr(Names),
                case al_truthy(Ok) of
                    true -> al_cons(Name, Acc);
                    false -> Acc
                end
            )
    end.

%% Unlink excess `comp_*.sha256` sidecars beyond the small per-directory cap, never removing `keep`.
% local
% !caps: !fs
% -spec xac_macro_prune_comp_loop(string(), xac_strlist(), string(), integer()) -> any().
xac_macro_prune_comp_loop(Dir, Files, Keep, Excess) ->
    case ((Files =:= nil orelse Files =:= []) orelse (Excess =< 0)) of
        true -> nil;
        false ->
            P = xac_path_join(Dir, al_car(Files)),
            Rm = case (P =:= Keep) of
                true -> 0;
                false -> case al_truthy(sys_unlink(P)) of
                    true -> 1;
                    false -> 0
                end
            end,
            xac_macro_prune_comp_loop(Dir, al_cdr(Files), Keep, al_wrap((Excess - Rm)))
    end.

%% Atomically publish a cached compiler SHA-256 sidecar (mode 0600) and cap total `comp_*.sha256` files at 16.
% local
% !caps: (!fs !try)
% -spec xac_macro_publish_comp_sha(string(), string(), string()) -> any().
xac_macro_publish_comp_sha(Dir, Cf, Digest) ->
    Id = xac_read_proc_uuid(),
    case al_truthy(Id) of
        true ->
            Tmp = xac_path_join(Dir, (".tmp." ++ Id ++ ".sha256")),
            _ = al_try(fun() -> case (al_truthy(bytes_write_file(Digest, Tmp, 384)) andalso al_truthy(sys_rename(Tmp, Cf))) of
        true ->
            Cfs = xac_macro_comp_files(sys_readdir(Dir), nil),
            N = al_len(Cfs),
            case (N > 16) of
                true -> xac_macro_prune_comp_loop(Dir, Cfs, Cf, al_wrap((N - 16)));
                false -> nil
            end;
        false -> nil
    end end),
            sys_unlink(Tmp),
            nil;
        false -> nil
    end.

%% Hash small compilers/wrappers (<=256 KiB) directly in-process with zero forks; cache full SHA-256 of larger
%% binaries (<=64 MiB) in a private `comp_*.sha256` sidecar keyed by `(path, dev:ino:size:mtime_ns:ctime_ns:mode)`.
% local
% !caps: (!fs !exec !try)
% -spec xac_macro_compiler_digest(string(), string(), integer()) -> any().
xac_macro_compiler_digest(Dir, Path, Size) ->
    R = al_try(fun() -> case (Size =< 262144) of
        true ->
            Body = read_file(Path),
            case (al_len(Body) =:= Size) of
                true -> xac_macro_digest(Body);
                false -> nil
            end;
        false ->
            Sfp = xac_macro_compiler_stat_fp(Path),
            case (Sfp =:= nil orelse Sfp =:= []) of
                true -> nil;
                false -> case (Size > 67108864) of
                    true -> ("stat:" ++ Sfp);
                    false -> Cf = xac_path_join(
                        Dir,
                        ("comp_" ++ xac_macro_digest(("comp-sha-v1\n" ++ Path ++ "\n" ++ Sfp)) ++ ".sha256")
                    ),
                    Hit = xac_macro_read_comp_sha(Cf),
                    case is_list(Hit) of
                        true -> Hit;
                        false ->
                            Body_1 = read_file(Path),
                            case ((al_len(Body_1) =:= Size) andalso (Sfp =:= xac_macro_compiler_stat_fp(Path))) of
                                true ->
                                    H = xac_macro_digest(Body_1),
                                    xac_macro_publish_comp_sha(Dir, Cf, H),
                                    H;
                                false -> nil
                            end
                    end
                end
            end
    end end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Bind both tiers to the resolved compiler's stat tuple and full content fingerprint. Failed probes bypass caching.
% local
% !caps: (!fs !exec !try)
% -spec xac_macro_context(xac_opts(), string()) -> any().
xac_macro_context(Opts, Compiler) ->
    Dir = xac_macro_cache_dir(Opts),
    Path = case al_truthy(Dir) of
        true -> xac_realpath(Compiler);
        false -> nil
    end,
    St = case al_truthy(Path) of
        true -> xac_try_stat(Path);
        false -> nil
    end,
    Digest = case al_truthy(xac_stat_regular_p(St)) of
        true -> xac_macro_compiler_digest(Dir, Path, al_car(St));
        false -> nil
    end,
    case (al_truthy(Digest) andalso (St =:= xac_try_stat(Path))) of
        true -> al_cons(Dir, format_sexp([Path, St, Digest]));
        false -> nil
    end.

%% Invalidate pre-fix cache entries while keeping whole-program and private-module namespaces distinct.
% local
% -spec xac_macro_key(any(), string(), string()) -> string().
xac_macro_key(Ctx, Kind, Src) ->
    xac_macro_digest(
        (case (Kind =:= "prog") of
            true -> "alien-macro-cache-v4\n";
            false -> "alien-macro-cache-v5\n"
        end ++ Kind ++ "\n" ++ al_cdr(Ctx) ++ "\n" ++ Src)
    ).

%% Give an entry's payload and sidecar the same basename.
% local
% -spec xac_macro_entry(any(), string(), string()) -> string().
xac_macro_entry(Ctx, Kind, Key) ->
    xac_path_join(al_car(Ctx), (Kind ++ "_" ++ Key)).

%% Verify a private regular payload and its exact digest; return bytes, never an unchecked path.
% local
% !caps: (!fs-ro !try)
% -spec xac_macro_read(string()) -> any().
xac_macro_read(Entry) ->
    Src = (Entry ++ ".aln"),
    Sum = (Entry ++ ".sha256"),
    Ss = xac_try_lstat(Sum),
    Ps = case (al_truthy(Ss) andalso (al_nth(2, Ss) =:= 33152) andalso (al_car(Ss) =:= 64)) of
        true -> xac_try_lstat(Src);
        false -> nil
    end,
    case (al_truthy(Ps) andalso (al_nth(2, Ps) =:= 33152) andalso (al_car(Ps) =< 33554432)) of
        true ->
            R = al_try(fun() -> Body = read_file(Src),
    case (read_file(Sum) =:= xac_macro_digest(Body)) of
        true -> Body;
        false -> nil
    end end),
            case (al_at(R, 0) =:= ok) of
                true -> al_at(R, 1);
                false -> nil
            end;
        false -> nil
    end.

%% Identify only entries in this cache's namespace for best-effort bounded pruning.
% local
% -spec xac_macro_prune_stems(xac_strlist(), xac_strlist()) -> xac_strlist().
xac_macro_prune_stems(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Name = al_car(Names),
            N = al_len(Name),
            Suffix = case al_truthy(xac_str_ends_with_p(Name, ".aln")) of
                true -> 4;
                false -> case al_truthy(xac_str_ends_with_p(Name, ".sha256")) of
                    true -> 7;
                    false -> 0
                end
            end,
            Stem = al_sub(Name, 0, al_wrap((N - Suffix))),
            Valid = case (Suffix > 0) of
                true ->
                    case (((al_len(Stem) =:= 68) andalso al_truthy(xac_starts_with_p(Stem, "mod_"))) orelse
                        ((al_len(Stem) =:= 69) andalso
                            (al_truthy(xac_starts_with_p(Stem, "skip_")) orelse al_truthy(xac_starts_with_p(Stem, "prog_"))))) of
                        true ->
                            xac_uuid_chars_p(Stem, al_wrap((al_len(Stem) - 64)), al_len(Stem));
                        false -> nil
                    end;
                false -> nil
            end,
            xac_macro_prune_stems(
                al_cdr(Names),
                case al_truthy(Valid) of
                    true -> al_cons(Stem, Acc);
                    false -> Acc
                end
            )
    end.

%% Remove cache pairs when the number of artifact files exceeds twice the entry budget.
% local
% !caps: !fs
% -spec xac_macro_prune_loop(string(), xac_strlist(), string(), integer()) -> any().
xac_macro_prune_loop(Dir, Stems, Keep, Excess) ->
    case ((Stems =:= nil orelse Stems =:= []) orelse (Excess =< 0)) of
        true -> nil;
        false ->
            Entry = xac_path_join(Dir, al_car(Stems)),
            Removed = case (Entry =:= Keep) of
                true -> 0;
                false ->
                    al_wrap((case al_truthy(sys_unlink((Entry ++ ".aln"))) of
    true -> 1;
    false -> 0
end + case al_truthy(sys_unlink((Entry ++ ".sha256"))) of
    true -> 1;
    false -> 0
end))
            end,
            xac_macro_prune_loop(Dir, al_cdr(Stems), Keep, al_wrap((Excess - Removed)))
    end.

%% Reap only regular staging files in our namespace that predate this publication by at least a day.
% local
% !caps: (!fs !try)
% -spec xac_macro_prune_temps(string(), xac_strlist(), integer()) -> any().
xac_macro_prune_temps(Dir, Names, Cutoff) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Name = al_car(Names),
            N = al_len(Name),
            End = case al_truthy(xac_str_ends_with_p(Name, ".aln")) of
                true -> al_wrap((N - 4));
                false -> case al_truthy(xac_str_ends_with_p(Name, ".sha256")) of
                    true -> al_wrap((N - 7));
                    false -> 0
                end
            end,
            case ((End >= 41) andalso
                (End =< 69) andalso
                al_truthy(xac_starts_with_p(Name, ".tmp.")) andalso
                al_truthy(xac_uuid_chars_p(Name, 5, End))) of
                true ->
                    Path = xac_path_join(Dir, Name),
                    St = xac_try_lstat(Path),
                    case (al_truthy(xac_stat_regular_p(St)) andalso (al_nth(1, St) < Cutoff)) of
                        true -> sys_unlink(Path);
                        false -> nil
                    end;
                false -> nil
            end,
            xac_macro_prune_temps(Dir, al_cdr(Names), Cutoff)
    end.

%% Publish checked pairs atomically. A corrupt pair is replaced, not unlinked by racing readers.
% local
% !caps: (!fs !try)
% -spec xac_macro_publish(any(), string(), string()) -> any().
xac_macro_publish(Ctx, Entry, Body) ->
    Id = case (al_len(Body) =< 33554432) of
        true -> xac_read_proc_uuid();
        false -> nil
    end,
    case al_truthy(Id) of
        true ->
            Dir = al_car(Ctx),
            Tmp = xac_path_join(Dir, (".tmp." ++ Id)),
            S = (Tmp ++ ".sha256"),
            P = (Tmp ++ ".aln"),
            _ = al_try(fun() -> case (al_truthy(bytes_write_file(xac_macro_digest(Body), S, 384)) andalso
        al_truthy(bytes_write_file(Body, P, 384)) andalso
        al_truthy(sys_rename(S, (Entry ++ ".sha256"))) andalso
        al_truthy(sys_rename(P, (Entry ++ ".aln")))) of
        true ->
            Names = sys_readdir(Dir),
            Published = xac_try_lstat((Entry ++ ".aln")),
            Stems = xac_macro_prune_stems(Names, nil),
            N = al_len(Stems),
            case al_truthy(Published) of
                true -> xac_macro_prune_temps(Dir, Names, (al_nth(1, Published) - 86400));
                false -> nil
            end,
            case (N > 1024) of
                true -> xac_macro_prune_loop(Dir, Stems, Entry, al_wrap((N - 1024)));
                false -> nil
            end;
        false -> nil
    end end),
            sys_unlink(S),
            sys_unlink(P),
            nil;
        false -> nil
    end.

%% Delete only private staging files or directories. Cache entries are never passed to cleanup.
% local
% !caps: (!fs !exec !try)
% -spec xac_cleanup_source_stage(any()) -> any().
xac_cleanup_source_stage(Pair) ->
    case al_truthy(Pair) of
        true ->
            Tok = al_car(Pair),
            case (Tok =:= file) of
                true ->
                    _ = al_try(fun() -> sys_unlink(al_cdr(Pair)) end),
                    nil;
                false -> xac_rm_temp_dir(Tok)
            end;
        false -> nil
    end.

%% Snapshot source in private staging so a later cache replacement or prune cannot change compiler input.
% local
% !caps: (!fs !exec !try)
% -spec xac_stage_source(string()) -> xac_result(any()).
xac_stage_source(Src) ->
    Sf = xac_alloc_staging_file(xac_tmp_base(), Src),
    case al_truthy(Sf) of
        true -> al_cons(true, Sf);
        false ->
            xac_let_ok_with(
                e(al_cons(nil, e)),
                (dir(xac_mktemp_dir("xa_cli_src")))(),
                [begin
                    Path = xac_path_join(dir, "source.aln"),
                    R = al_try(fun() -> bytes_write_file(Src, Path, 384) end),
                    case (al_at(R, 0) =:= ok) of
                        true -> [true | al_cons(dir, Path)];
                        false ->
                            xac_rm_temp_dir(dir),
                            al_cons(nil, "cannot write temporary source")
                    end
                end]
            )
    end.

%% Run the native pure macro expander, preserving the subprocess's status and diagnostics.
% local
% !caps: !exec
% -spec xac_macro_run(any(), string(), string()) -> any().
xac_macro_run(Runner, Entry, Path) ->
    sys_exec((al_car(Runner) ++ [al_cdr(Runner), "--call", Entry, "--aln-file-arg", Path, "--raw"]), "").

%% Expand the exact bytes used as the cache key, not an input path that may have changed.
% local
% !caps: (!fs !exec !try)
% -spec xac_macro_run_snapshot(any(), string(), string()) -> any().
xac_macro_run_snapshot(Runner, Entry, Src) ->
    St = xac_stage_source(Src),
    case al_truthy(al_car(St)) of
        true ->
            Pair = al_cdr(St),
            R = al_try(fun() -> xac_macro_run(Runner, Entry, al_cdr(Pair)) end),
            xac_cleanup_source_stage(Pair),
            case (al_at(R, 0) =:= ok) of
                true -> al_at(R, 1);
                false -> [1, "", format_sexp(al_at(R, 1))]
            end;
        false -> [1, "", al_cdr(St)]
    end.

%% Return the cached whole-program expansion or expand/publish an exact snapshot on a miss. An expansion the
%% compiler marked non-cacheable (a module program whose flattened text drops module privacy) is never published,
%% so a later build compiles the original source instead of reusing privacy-losing text.
% local
% !caps: (!fs !exec !try)
% -spec xac_macro_program(any(), any(), string(), string()) -> any().
xac_macro_program(Runner, Ctx, Path, Src) ->
    case (Ctx =:= nil orelse Ctx =:= []) of
        true -> xac_macro_run(Runner, "xa-expand-program-source", Path);
        false ->
            Entry = xac_macro_entry(Ctx, "prog", xac_macro_key(Ctx, "prog", Src)),
            Hit = xac_macro_read(Entry),
            case is_list(Hit) of
                true -> [0, Hit, ""];
                false ->
                    R = xac_macro_run_snapshot(Runner, "xa-expand-program-source", Src),
                    case ((al_nth(0, R) =:= 0) andalso (not al_truthy(xac_macro_nocache_p(al_nth(1, R))))) of
                        true -> xac_macro_publish(Ctx, Entry, al_nth(1, R));
                        false -> nil
                    end,
                    R
            end
    end.

%% Whether an expansion carries the compiler's non-cacheable marker line.
% local
% -spec xac_macro_nocache_p(string()) -> boolean().
xac_macro_nocache_p(Txt) ->
    string_eq_at(Txt, 0, ";; xa-mod-flat:").

%% Release the staging snapshot of an expansion. It never points at a cache entry.
% !caps: (!fs !exec !try)
% -spec xac_cleanup_mac(any()) -> any().
xac_cleanup_mac(Mpair) ->
    xac_cleanup_source_stage(Mpair).

%% Check whether any top-level form in `forms` is a surviving `(defmacro ...)`.
% local
% -spec xac_forms_have_defmacro_p(any()) -> boolean().
xac_forms_have_defmacro_p(Forms) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "defmacro")) of
                true -> true;
                false -> xac_forms_have_defmacro_p(al_cdr(Forms))
            end
    end.

%% Detect surviving top-level `defmacro` forms in an expanded payload so compile/JIT never runs a spurious second pass.
% local
% -spec xac_expanded_has_defmacro_p(string()) -> boolean().
xac_expanded_has_defmacro_p(Txt) ->
    case al_truthy(xac_may_have_defmacro_p(Txt)) of
        true ->
            begin
                R = xac_parse_lisp(Txt),
                case al_truthy(al_car(R)) of
                    true -> xac_forms_have_defmacro_p(al_cdr(R));
                    false -> true
                end
            end;
        false -> nil
    end.

%% For compile/JIT, only split out expansion when caching is available. Tooling must expand even without it.
% local
% !caps: (!fs !exec !try)
% -spec xac_expand_macro_input(xac_opts(), any(), string(), string(), any(), boolean()) -> xac_tagged(any()).
xac_expand_macro_input(Opts, Runner, SrcPath, Src, Bundle, Required) ->
    Ctx = case al_truthy(Bundle) of
        true -> al_at(al_car(Bundle), 1);
        false -> xac_macro_context(Opts, al_cdr(Runner))
    end,
    case (al_truthy(Ctx) orelse al_truthy(Required)) of
        true ->
            R = xac_macro_program(Runner, Ctx, SrcPath, Src),
            case (al_nth(0, R) =:= 0) of
                true -> case ((not al_truthy(Required)) andalso
                    (al_truthy(xac_expanded_has_defmacro_p(al_nth(1, R))) orelse
                        al_truthy(xac_macro_nocache_p(al_nth(1, R))))) of
                    true -> al_cons(direct, SrcPath);
                    false ->
                        xac_let_ok_with(
                            e(
                                case al_truthy(Required) of
                                    true -> al_cons(err, e);
                                    false -> al_cons(direct, SrcPath)
                                end
                            ),
                            (stage(xac_stage_source(al_nth(1, R))))(),
                            [al_cons(expanded, stage)]
                        )
                end;
                false -> case al_truthy(Required) of
                    true -> al_cons(err, xac_pick_err_msg(al_nth(1, R), al_nth(2, R), "macro expansion failed"));
                    false -> al_cons(direct, SrcPath)
                end
            end;
        false -> al_cons(direct, SrcPath)
    end.

%% Reuse the validated compiler when the bundler already resolved it for Tier 1.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_bundle_compiler(xac_opts(), string(), any()) -> xac_result(string()).
xac_bundle_compiler(Opts, SelfDir, Bundle) ->
    Runner = case al_truthy(Bundle) of
        true -> al_at(al_car(Bundle), 2);
        false -> nil
    end,
    case al_truthy(Runner) of
        true -> al_cons(true, al_cdr(Runner));
        false -> xac_resolve_compiler(Opts, SelfDir)
    end.

%% Expand likely macro sources for tooling; return tagged read failures for the caller's bundle cleanup.
% !caps: (!fs !exec !try)
% -spec xac_maybe_expand_macros(xac_opts(), string(), string(), any()) -> xac_tagged(any()).
xac_maybe_expand_macros(Opts, SelfDir, SrcPath, Bundle) ->
    R = al_try(fun() -> read_file(SrcPath) end),
    case (not (al_at(R, 0) =:= ok)) of
        true -> al_cons(err, format_sexp(al_at(R, 1)));
        false -> case (not al_truthy(xac_may_have_defmacro_p(al_at(R, 1)))) of
            true -> al_cons(direct, SrcPath);
            false -> xac_let_ok_with(
                e(al_cons(err, e)),
                (compiler(xac_bundle_compiler(Opts, SelfDir, Bundle)))(),
                [xac_expand_macro_input(Opts, al_cons(nil, compiler), SrcPath, al_at(R, 1), Bundle, true)]
            )
        end
    end.

%% Skip expansion when the source has no macro token. Report required reads as tagged errors so callers can clean up.
% local
% !caps: (!fs !exec !try)
% -spec xac_macro_source_input(xac_opts(), any(), string(), any(), boolean()) -> xac_tagged(any()).
xac_macro_source_input(Opts, Runner, SrcPath, Bundle, Required) ->
    R = al_try(fun() -> read_file(SrcPath) end),
    case (not (al_at(R, 0) =:= ok)) of
        true -> case al_truthy(Required) of
            true -> al_cons(err, format_sexp(al_at(R, 1)));
            false -> al_cons(direct, SrcPath)
        end;
        false -> case al_truthy(xac_may_have_defmacro_p(al_at(R, 1))) of
            true -> xac_expand_macro_input(Opts, Runner, SrcPath, al_at(R, 1), Bundle, Required);
            false -> al_cons(direct, SrcPath)
        end
    end.

%% Opportunistically expand for compile/JIT, falling back to the original compiler path after a failed cache probe.
% local
% !caps: (!fs !exec !try)
% -spec xac_macro_compile_input(xac_opts(), any(), string(), any()) -> xac_tagged(any()).
xac_macro_compile_input(Opts, Runner, SrcPath, Bundle) ->
    case al_truthy(xac_macro_cache_enabled_p(Opts)) of
        true ->
            R = al_try(fun() -> xac_macro_source_input(Opts, Runner, SrcPath, Bundle, nil) end),
            case (al_at(R, 0) =:= ok) of
                true -> al_at(R, 1);
                false -> al_cons(direct, SrcPath)
            end;
        false -> al_cons(direct, SrcPath)
    end.

%% Find the first active CLI option key in ks rejected by a mode's allowed-key predicate.
% -spec xac_find_bad_opt_key(xac_strlist(), xac_opts(), fun((string()) -> boolean())) -> any().
xac_find_bad_opt_key(Ks, Opts, AllowedP) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false ->
            K = al_car(Ks),
            case ((not al_null(maps:get(K, Opts, nil))) andalso (not al_truthy(AllowedP(K)))) of
                true -> K;
                false -> xac_find_bad_opt_key(al_cdr(Ks), Opts, AllowedP)
            end
    end.

%% Whitelist option keys permitted alongside --expand-macros.
% -spec xac_expand_macros_allowed_key_p(string()) -> boolean().
xac_expand_macros_allowed_key_p(K) ->
    ((K =:= "lean-out-flag") orelse
        (K =:= "expand-macros") orelse
        (K =:= "file") orelse
        (K =:= "orig-file") orelse
        (K =:= "lean-out") orelse
        (K =:= "compiler") orelse
        (K =:= "lib-dir") orelse
        (K =:= "no-macro-cache") orelse
        (K =:= "json") orelse
        (K =:= "assemble")).

%% Find the first active CLI option key incompatible with --expand-macros.
% -spec xac_expand_macros_bad_key(xac_strlist(), xac_opts()) -> any().
xac_expand_macros_bad_key(Ks, Opts) ->
    xac_find_bad_opt_key(Ks, Opts, fun xac_expand_macros_allowed_key_p/1).

%% Validate that --expand-macros is not combined with conflicting flags.
% -spec xac_expand_macros_conflict_err(xac_opts()) -> any().
xac_expand_macros_conflict_err(Opts) ->
    Badk = xac_expand_macros_bad_key(maps:keys(Opts), Opts),
    case (Badk =:= nil orelse Badk =:= []) of
        true -> nil;
        false -> ("--expand-macros cannot be combined with " ++ xac_flag_for_key(Opts, Badk))
    end.

%% Guard --out for --expand-macros/--emit-air against control chars, symlinks, input aliasing, and directories.
% !caps: (!fs-ro !exec !try)
% -spec xac_validate_expand_out(xac_opts(), any(), string()) -> any().
xac_validate_expand_out(Opts, OutP, Compiler) ->
    case (OutP =:= nil orelse OutP =:= []) of
        true -> nil;
        false -> case ((al_len(OutP) =:= 0) orelse al_truthy(xac_has_bad_path_ctrl_p(OutP))) of
            true -> ("invalid --out path: " ++ OutP);
            false -> Shit = xac_path_symlink_hit(OutP),
            case (not (Shit =:= nil orelse Shit =:= [])) of
                true -> ("Security error: refusing symlinked --out path: " ++ Shit);
                false -> case al_truthy(xac_build_output_alias_p(Opts, OutP, Compiler)) of
                    true -> "output aliases a compiler input";
                    false -> case al_truthy(begin
                        St = xac_try_stat(OutP),
                        case al_truthy(St) of true -> al_nth(3, St); false -> nil end
                    end) of
                        true -> ("--out path is a directory: " ++ OutP);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Handle --expand-macros: bundle imports, run xa-expand-program-source in the compiler, and emit to stdout or --out.
% !caps: (!io !fs !exec !try)
% -spec xac_do_expand_macros(xac_opts(), string(), integer()) -> integer().
xac_do_expand_macros(Opts, SelfDir, T0) ->
    FileP = maps:get("file", Opts, nil),
    ConfErr = xac_expand_macros_conflict_err(Opts),
    case (not (ConfErr =:= nil orelse ConfErr =:= [])) of
        true -> xac_err_opts(Opts, "expand-macros", ConfErr, 1, T0);
        false -> case (FileP =:= nil orelse FileP =:= []) of
            true -> xac_err_opts(Opts, "expand-macros", "--expand-macros requires --file <path>", 1, T0);
            false -> case (not al_truthy(xac_regular_file_p(FileP))) of
                true -> xac_err_opts(Opts, "expand-macros", ("input file not found: " ++ FileP), 1, T0);
                false -> xac_let_tagged(
                    e(xac_err_opts(Opts, "expand-macros", e, 1, T0)),
                    bundled,
                    'work-path',
                    bpair,
                    xac_prepare_bundled_file(Opts, FileP, SelfDir),
                    [xac_let_ok_with(
                        e(
                            begin
                                xac_cleanup_bundle(bpair),
                                xac_err_opts(Opts, "expand-macros", e, 1, T0)
                            end
                        ),
                        (compiler(xac_bundle_compiler(Opts, SelfDir, bpair)))(),
                        [begin
                            OutP = maps:get("lean-out", Opts, nil),
                            Oerr = xac_validate_expand_out(Opts, OutP, compiler),
                            case (not (Oerr =:= nil orelse Oerr =:= [])) of
                                true ->
                                    xac_cleanup_bundle(bpair),
                                    xac_err_opts(Opts, "expand-macros", Oerr, 1, T0);
                                false ->
                                    Probe = al_try(fun() -> Src = read_file('work-path'),
                            Ctx = case al_truthy(bpair) of
                                true -> al_at(al_car(bpair), 1);
                                false ->
                                    case al_truthy(xac_may_have_defmacro_p(Src)) of
                                        true -> xac_macro_context(Opts, compiler);
                                        false -> nil
                                    end
                            end,
                            xac_macro_program(al_cons(nil, compiler), Ctx, 'work-path', Src) end),
                                    Ex = case (al_at(Probe, 0) =:= ok) of
                                        true -> al_at(Probe, 1);
                                        false -> [1, "", format_sexp(al_at(Probe, 1))]
                                    end,
                                    Rc = al_nth(0, Ex),
                                    Out = al_nth(1, Ex),
                                    Err = al_nth(2, Ex),
                                    Nrc = xac_norm_rc(Rc),
                                    xac_cleanup_bundle(bpair),
                                    case (not (Rc =:= 0)) of
                                        true ->
                                            case al_truthy(maps:get("json", Opts, nil)) of
                                                true -> xac_emit_json_err("expand-macros", xac_pick_err_msg(Out, Err, "macro expansion failed"), Nrc, T0);
                                                false ->
                                                    xac_forward_io(Out, Err),
                                                    Nrc
                                            end;
                                        false ->
                                            OutTxt = case ((al_len(Out) > 0) andalso (not (al_at(Out, -1) =:= 10))) of
                                                true -> (Out ++ "\n");
                                                false -> Out
                                            end,
                                            Wres = case (OutP =:= nil orelse OutP =:= []) of
                                                true -> al_vec([ok, nil]);
                                                false -> al_try(fun() -> write_file(OutP, OutTxt) end)
                                            end,
                                            case (not (al_at(Wres, 0) =:= ok)) of
                                                true ->
                                                    xac_err_opts(
                                                        Opts,
                                                        "expand-macros",
                                                        ("cannot write --out file " ++ OutP ++ ": " ++ case is_list(al_at(Wres, 1)) of
                                                            true -> al_at(Wres, 1);
                                                            false -> format_sexp(al_at(Wres, 1))
                                                        end),
                                                        1,
                                                        T0
                                                    );
                                                false ->
                                                    case al_truthy(maps:get("json", Opts, nil)) of
                                                        true ->
                                                            print(
                                                                bytes_concat(
                                                                    [
                                                                        "{\"ok\":true,\"stage\":\"expand-macros\",\"file\":",
                                                                        xac_json_str(xac_orig_label(Opts, "file")),
                                                                        case (OutP =:= nil orelse OutP =:= []) of
                                                                            true -> (",\"stdout\":" ++ xac_json_str(Out));
                                                                            false -> (",\"out\":" ++ xac_json_str(OutP))
                                                                        end,
                                                                        ",\"rc\":0,\"ms\":",
                                                                        xac_format_ms((sys_time_ns() - T0)),
                                                                        "}"
                                                                    ]
                                                                )
                                                            ),
                                                            0;
                                                        false ->
                                                            case (OutP =:= nil orelse OutP =:= []) of
                                                                true -> xac_forward_io(Out, Err);
                                                                false -> nil
                                                            end,
                                                            0
                                                    end
                                            end
                                    end
                            end
                        end]
                    )]
                )
            end
        end
    end.

%% Whitelist option keys permitted alongside --emit-air / --emit-air-l.
% -spec xac_emit_air_allowed_key_p(string()) -> boolean().
xac_emit_air_allowed_key_p(K) ->
    ((K =:= "lean-out-flag") orelse
        (K =:= "lean-out") orelse
        (K =:= "emit-air") orelse
        (K =:= "emit-air-l") orelse
        (K =:= "no-macro-cache") orelse
        (K =:= "file") orelse
        (K =:= "orig-file") orelse
        (K =:= "compiler") orelse
        (K =:= "lib-dir") orelse
        (K =:= "caps") orelse
        (K =:= "shake") orelse
        (K =:= "no-shake") orelse
        (K =:= "o2") orelse
        (K =:= "o1-set") orelse
        (K =:= "strict-types") orelse
        (K =:= "json") orelse
        (K =:= "assemble")).

%% Find the first active CLI option key incompatible with --emit-air / --emit-air-l.
% -spec xac_emit_air_bad_key(xac_strlist(), xac_opts()) -> any().
xac_emit_air_bad_key(Ks, Opts) ->
    xac_find_bad_opt_key(Ks, Opts, fun xac_emit_air_allowed_key_p/1).

%% Reject mutually exclusive or unsupported flag combinations with --emit-air / --emit-air-l.
% -spec xac_emit_air_conflict_err(xac_opts()) -> any().
xac_emit_air_conflict_err(Opts) ->
    case (al_truthy(maps:get("emit-air", Opts, nil)) andalso
        al_truthy(maps:get("emit-air-l", Opts, nil))) of
        true -> "--emit-air and --emit-air-l are mutually exclusive";
        false -> case (not al_null(maps:get("manifest", Opts, nil))) of
            true -> "--emit-air/--emit-air-l does not support --aln-manifest (use --file <path>)";
            false -> case al_truthy(xac_has_bad_ctrl_p(maps:get("caps", Opts, nil))) of
                true -> "unsafe control character in --caps";
                false -> Badk = xac_emit_air_bad_key(maps:keys(Opts), Opts),
                case (Badk =:= nil orelse Badk =:= []) of
                    true -> nil;
                    false ->
                        (case al_truthy(maps:get("emit-air-l", Opts, nil)) of
    true -> "--emit-air-l";
    false -> "--emit-air"
end ++ " cannot be combined with " ++ xac_flag_for_key(Opts, Badk))
                end
            end
        end
    end.

%% Serialize caps, shake, and O2 options into the S-expression arg list for AIR text emission.
% -spec xac_emit_air_args_str(xac_opts()) -> string().
xac_emit_air_args_str(Opts) ->
    CapsStr = al_map_get_or(Opts, "caps", "all"),
    ("(" ++ xac_lisp_str(CapsStr) ++ " " ++ case al_truthy(maps:get("shake", Opts, nil)) of
    true -> "t ";
    false -> "nil "
end ++ case al_truthy(maps:get("o2", Opts, nil)) of
    true -> "t)";
    false -> "nil)"
end).

%% Handle --emit-air and --emit-air-l: bundle imports, invoke the compiler's AIR text emitter, and write stdout or --out.
% !caps: (!io !fs !exec !try)
% -spec xac_do_emit_air(xac_opts(), string(), integer()) -> integer().
xac_do_emit_air(Opts, SelfDir, T0) ->
    IsL = maps:get("emit-air-l", Opts, nil),
    Stage = case al_truthy(IsL) of
        true -> "emit-air-l";
        false -> "emit-air"
    end,
    FileP = maps:get("file", Opts, nil),
    ConfErr = xac_emit_air_conflict_err(Opts),
    case (not (ConfErr =:= nil orelse ConfErr =:= [])) of
        true -> xac_err_opts(Opts, Stage, ConfErr, 1, T0);
        false -> case (FileP =:= nil orelse FileP =:= []) of
            true -> xac_err_opts(Opts, Stage, ("--" ++ Stage ++ " requires --file <path>"), 1, T0);
            false -> case (not al_truthy(xac_regular_file_p(FileP))) of
                true -> xac_err_opts(Opts, Stage, ("input file not found: " ++ FileP), 1, T0);
                false -> xac_let_tagged(
                    e(xac_err_opts(Opts, Stage, e, 1, T0)),
                    bundled,
                    'work-path',
                    bpair,
                    xac_prepare_bundled_file(Opts, FileP, SelfDir),
                    [xac_let_ok_with(
                        e(
                            begin
                                xac_cleanup_bundle(bpair),
                                xac_err_opts(Opts, Stage, e, 1, T0)
                            end
                        ),
                        (compiler(xac_bundle_compiler(Opts, SelfDir, bpair)))(),
                        [begin
                            OutP = maps:get("lean-out", Opts, nil),
                            Oerr = xac_validate_expand_out(Opts, OutP, compiler),
                            case (not (Oerr =:= nil orelse Oerr =:= [])) of
                                true ->
                                    xac_cleanup_bundle(bpair),
                                    xac_err_opts(Opts, Stage, Oerr, 1, T0);
                                false ->
                                    Entry = case al_truthy(IsL) of
                                        true -> "xa-emit-air-l-text";
                                        false -> "xa-emit-air-text"
                                    end,
                                    Cmd0 = [
                                        compiler,
                                        "--call",
                                        Entry,
                                        "--aln-file-arg",
                                        'work-path',
                                        "--args",
                                        xac_emit_air_args_str(Opts),
                                        "--raw"
                                    ],
                                    Cmd = case al_truthy(maps:get("strict-types", Opts, nil)) of
                                        true -> (Cmd0 ++ ["--strict-types"]);
                                        false -> Cmd0
                                    end,
                                    Ex = sys_exec(Cmd, ""),
                                    Rc = al_nth(0, Ex),
                                    Out = al_nth(1, Ex),
                                    Err = al_nth(2, Ex),
                                    Nrc = xac_norm_rc(Rc),
                                    xac_cleanup_bundle(bpair),
                                    case (not (Rc =:= 0)) of
                                        true ->
                                            case al_truthy(maps:get("json", Opts, nil)) of
                                                true -> xac_emit_json_err(Stage, xac_pick_err_msg(Out, Err, "AIR emission failed"), Nrc, T0);
                                                false ->
                                                    xac_forward_io(Out, Err),
                                                    Nrc
                                            end;
                                        false ->
                                            OutTxt = case ((al_len(Out) > 0) andalso (not (al_at(Out, -1) =:= 10))) of
                                                true -> (Out ++ "\n");
                                                false -> Out
                                            end,
                                            Wres = case (OutP =:= nil orelse OutP =:= []) of
                                                true -> al_vec([ok, nil]);
                                                false -> al_try(fun() -> write_file(OutP, OutTxt) end)
                                            end,
                                            case (not (al_at(Wres, 0) =:= ok)) of
                                                true ->
                                                    xac_err_opts(
                                                        Opts,
                                                        Stage,
                                                        ("cannot write --out file " ++ OutP ++ ": " ++ case is_list(al_at(Wres, 1)) of
                                                            true -> al_at(Wres, 1);
                                                            false -> format_sexp(al_at(Wres, 1))
                                                        end),
                                                        1,
                                                        T0
                                                    );
                                                false ->
                                                    case al_truthy(maps:get("json", Opts, nil)) of
                                                        true ->
                                                            print(
                                                                bytes_concat(
                                                                    [
                                                                        "{\"ok\":true,\"stage\":",
                                                                        xac_json_str(Stage),
                                                                        ",\"file\":",
                                                                        xac_json_str(xac_orig_label(Opts, "file")),
                                                                        case (OutP =:= nil orelse OutP =:= []) of
                                                                            true -> (",\"stdout\":" ++ xac_json_str(OutTxt));
                                                                            false -> (",\"out\":" ++ xac_json_str(OutP))
                                                                        end,
                                                                        ",\"rc\":0,\"ms\":",
                                                                        xac_format_ms((sys_time_ns() - T0)),
                                                                        "}"
                                                                    ]
                                                                )
                                                            ),
                                                            0;
                                                        false ->
                                                            case (OutP =:= nil orelse OutP =:= []) of
                                                                true -> xac_forward_io(OutTxt, Err);
                                                                false -> nil
                                                            end,
                                                            0
                                                    end
                                            end
                                    end
                            end
                        end]
                    )]
                )
            end
        end
    end.

%% Return the smaller non-negative position of a and b, or -1 when both are negative.
% local
% -spec xac_min_pos(integer(), integer()) -> integer().
xac_min_pos(A, B) ->
    case ((A >= 0) andalso (B >= 0)) of
        true -> case (A < B) of
            true -> A;
            false -> B
        end;
        false -> case (A >= 0) of
            true -> A;
            false -> B
        end
    end.

%% Find earliest index >= start where s[st..st+5] matches ASCII case-insensitive "import",
%% scanning on the rarer 'p'/'P' byte at offset +2 to minimize candidate probes.
% local
% -spec xac_find_import_ci_from(string(), integer(), integer(), integer(), integer()) -> integer().
xac_find_import_ci_from(S, I, Last, PLo, PHi) ->
    P1 = case ((PLo =:= -2) orelse ((PLo >= 0) andalso (PLo < I))) of
        true -> bytes_find_byte(S, I, 112);
        false -> PLo
    end,
    P2 = case ((PHi =:= -2) orelse ((PHi >= 0) andalso (PHi < I))) of
        true -> bytes_find_byte(S, I, 80);
        false -> PHi
    end,
    Hit = xac_min_pos(P1, P2),
    case ((Hit < 0) orelse (Hit > Last)) of
        true -> -1;
        false ->
            St = al_wrap((Hit - 2)),
            case (((bytes_u32_at(S, St) band 3755991007) =:= 1330662729) andalso
                ((bytes_u32_at(S, Hit) band 3755991007) =:= 1414680400)) of
                true -> St;
                false -> xac_find_import_ci_from(S, al_wrap((Hit + 1)), Last, P1, P2)
            end
    end.

%% Return earliest index >= start where case-insensitive "import" occurs in s, or -1.
% local
% -spec xac_find_import_pos(string(), integer(), integer()) -> integer().
xac_find_import_pos(S, Start, N) ->
    case (al_wrap((Start + 6)) > N) of
        true -> -1;
        false -> xac_find_import_ci_from(S, al_wrap((Start + 2)), al_wrap((N - 4)), -2, -2)
    end.

%% Search only at a candidate i/I. Folding bit 5 matches ASCII case pairs without copying the source.
% -spec xac_find_import_case(string(), integer(), integer(), integer()) -> boolean().
xac_find_import_case(S, I, Last, Lead) ->
    P = bytes_find_byte(S, I, Lead),
    case (P >= 0) of
        true ->
            case (P =< Last) of
                true ->
                    case (((bytes_u32_at(S, P) band 3755991007) =:= 1330662729) andalso
                        ((bytes_u32_at(S, al_wrap((P + 2))) band 3755991007) =:= 1414680400)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xac_find_import_case(S, al_wrap((P + 1)), Last, Lead)
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Strictly O(n) string-body skipper retaining the next '"' position across non-quote escapes (\n, \\, etc.).
% local
% -spec xac_skip_str_body_q(string(), integer(), integer(), integer()) -> integer().
xac_skip_str_body_q(S, I, N, Q) ->
    case (I >= N) of
        true -> -1;
        false ->
            Q1 = case ((Q =:= -2) orelse ((Q >= 0) andalso (Q < I))) of
                true -> bytes_find_byte(S, I, 34);
                false -> Q
            end,
            case (Q1 < 0) of
                true -> -1;
                false ->
                    Bs = bytes_find_byte(S, I, 92),
                    case ((Bs < 0) orelse (Bs > Q1)) of
                        true -> al_wrap((Q1 + 1));
                        false -> case (al_wrap((Bs + 1)) >= N) of
                            true -> -1;
                            false -> xac_skip_str_body_q(S, al_wrap((Bs + 2)), N, Q1)
                        end
                    end
            end
    end.

%% Advance past a double-quoted string literal body starting at i in O(n) time, returning index after closing '"' or -1 on EOF.
% -spec xac_skip_str_body(string(), integer(), integer()) -> integer().
xac_skip_str_body(S, I, N) ->
    xac_skip_str_body_q(S, I, N, -2).

%% Jump-scan outside strings and ';' comments for '|' or case-insensitive "import" using cached native byte-search cursors.
% local
% -spec xac_scan_code_import_fast(string(), integer(), integer(), integer(), integer(), integer(), integer()) -> boolean().
xac_scan_code_import_fast(S, I, N, Nq, Ns, Nb, Ni) ->
    case (I >= N) of
        true -> nil;
        false ->
            B1 = case ((Nb =:= -2) orelse ((Nb >= 0) andalso (Nb < I))) of
                true -> bytes_find_byte(S, I, 124);
                false -> Nb
            end,
            I1 = case ((Ni =:= -2) orelse ((Ni >= 0) andalso (Ni < I))) of
                true -> xac_find_import_pos(S, I, N);
                false -> Ni
            end,
            Hit = xac_min_pos(B1, I1),
            case (Hit < 0) of
                true -> nil;
                false ->
                    Q1 = case ((Nq =:= -2) orelse ((Nq >= 0) andalso (Nq < I))) of
                        true -> bytes_find_byte(S, I, 34);
                        false -> Nq
                    end,
                    S1 = case ((Ns =:= -2) orelse ((Ns >= 0) andalso (Ns < I))) of
                        true -> bytes_find_byte(S, I, 59);
                        false -> Ns
                    end,
                    Delim = xac_min_pos(Q1, S1),
                    case ((Delim < 0) orelse (Hit < Delim)) of
                        true -> true;
                        false -> case (Delim =:= Q1) of
                            true -> Nxt = xac_skip_str_body(S, al_wrap((Delim + 1)), N),
                            case (Nxt < 0) of
                                true -> true;
                                false -> xac_scan_code_import_fast(S, Nxt, N, -2, S1, B1, I1)
                            end;
                            false -> Nl = bytes_find_byte(S, al_wrap((Delim + 1)), 10),
                            case (Nl < 0) of
                                true -> nil;
                                false -> xac_scan_code_import_fast(S, al_wrap((Nl + 1)), N, Q1, -2, B1, I1)
                            end
                        end
                    end
            end
    end.

%% Return nil when no '|' or case-insensitive "import" occurs outside strings and comments, skipping full AST parse.
% -spec xac_src_may_have_import_code_p(string()) -> boolean().
xac_src_may_have_import_code_p(S) ->
    N = al_len(S),
    St = xac_skip_shebang(S, N),
    xac_scan_code_import_fast(S, St, N, -2, -2, -2, -2).

%% Preserve the conservative reader gate: import text anywhere, bars, or backslashes trigger the full parse.
% -spec xac_may_have_import_p(any()) -> boolean().
xac_may_have_import_p(S) ->
    ((not (S =:= nil orelse S =:= [])) andalso
        ((bytes_find_byte(S, 0, 124) >= 0) orelse
            (bytes_find_byte(S, 0, 92) >= 0) orelse
            (xac_find_import_pos(S, 0, al_len(S)) >= 0))).

%% Check whether a byte is a valid leading character of a dotted module path segment (letter or underscore).
% -spec xac_mod_seg_start_p(integer()) -> boolean().
xac_mod_seg_start_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse ((C >= 97) andalso (C =< 122)) orelse (C =:= 95)).

%% Check whether a byte is valid inside a module path segment (alphanumeric, underscore, or hyphen).
% -spec xac_mod_seg_char_p(integer()) -> boolean().
xac_mod_seg_char_p(C) ->
    case xac_mod_seg_start_p(C) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (((C >= 48) andalso (C =< 57)) orelse (C =:= 45))
    end.

%% Validate dot-separated module segments (at most 8 segments, no empty segments, safe identifier charset).
% -spec xac_valid_mod_name_loop(string(), integer(), integer(), integer(), integer()) -> boolean().
xac_valid_mod_name_loop(S, I, N, SegLen, SegCnt) ->
    case (I >= N) of
        true -> ((SegLen > 0) andalso (SegCnt =< 8));
        false ->
            C = al_at(S, I),
            case (C =:= 46) of
                true -> case ((SegLen =:= 0) orelse (SegCnt >= 8)) of
                    true -> nil;
                    false -> xac_valid_mod_name_loop(S, al_wrap((I + 1)), N, 0, al_wrap((SegCnt + 1)))
                end;
                false -> case (SegLen =:= 0) of
                    true -> case al_truthy(xac_mod_seg_start_p(C)) of
                        true -> xac_valid_mod_name_loop(S, al_wrap((I + 1)), N, 1, SegCnt);
                        false -> nil
                    end;
                    false -> case al_truthy(xac_mod_seg_char_p(C)) of
                        true -> xac_valid_mod_name_loop(S, al_wrap((I + 1)), N, al_wrap((SegLen + 1)), SegCnt);
                        false -> nil
                    end
                end
            end
    end.

%% Enforce module name syntax (1..64 bytes, safe dotted segments) to block path traversal in (import ...).
% -spec xac_valid_mod_name_p(any()) -> boolean().
xac_valid_mod_name_p(Name) ->
    case ((Name =:= nil orelse Name =:= []) orelse (not is_list(Name))) of
        true -> nil;
        false ->
            N = al_len(Name),
            case ((N =:= 0) orelse (N > 64)) of
                true -> nil;
                false -> xac_valid_mod_name_loop(Name, 0, N, 0, 1)
            end
    end.

%% Tail-recursively split a validated dotted module name on '.' into path segments.
% -spec xac_split_mod_segs_loop(string(), integer(), integer(), integer(), xac_strlist()) -> xac_strlist().
xac_split_mod_segs_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse(al_cons(al_sub(S, Start, N), Acc));
        false -> case (al_at(S, I) =:= 46) of
            true -> xac_split_mod_segs_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(al_sub(S, Start, I), Acc));
            false -> xac_split_mod_segs_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Split a module name like 'a.b.c' into relative directory/file segments.
% -spec xac_split_mod_segs(string()) -> xac_strlist().
xac_split_mod_segs(Name) ->
    xac_split_mod_segs_loop(Name, 0, al_len(Name), 0, nil).

%% Test via sys-lstat whether a path (with trailing slashes stripped) is itself a symbolic link.
% !caps: (!fs-ro !try)
% -spec xac_symlink_p(any()) -> boolean().
xac_symlink_p(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse
        (al_len(Path) =:= 0) orelse
        al_truthy(xac_has_bad_path_ctrl_p(Path))) of
        true -> nil;
        false -> xac_lstat_symlink_p(xac_strip_trailing_slashes(Path))
    end.

%% Check via sys-stat that a path exists and is a directory.
% !caps: (!fs-ro !try)
% -spec xac_dir_p(string()) -> boolean().
xac_dir_p(P) ->
    St = xac_try_stat(P),
    ((not (St =:= nil orelse St =:= [])) andalso (not al_null(al_nth(3, St)))).

%% Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match.
% -spec xac_proc_env_find_loop(string(), integer(), integer(), string(), integer()) -> any().
xac_proc_env_find_loop(Buf, Pos, N, Name, Nlen) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Nul = bytes_find_byte(Buf, Pos, 0),
            End = case (Nul < 0) of
                true -> N;
                false -> Nul
            end,
            Elen = al_wrap((End - Pos)),
            case ((Elen > Nlen) andalso
                (al_at(Buf, al_wrap((Pos + Nlen))) =:= 61) andalso
                al_truthy(xac_match_at_loop(Buf, Pos, Name, 0, Nlen))) of
                true -> al_cons(true, al_sub(Buf, al_wrap((Pos + al_wrap((Nlen + 1)))), End));
                false -> xac_proc_env_find_loop(Buf, al_wrap((End + 1)), N, Name, Nlen)
            end
    end.

%% Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
% !caps: (!fs-ro !exec !try)
% -spec xac_getenv(string()) -> any().
xac_getenv(Name) ->
    Pr = al_try(fun() -> read_file("/proc/self/environ") end),
    case (al_at(Pr, 0) =:= ok) of
        true ->
            Buf = al_at(Pr, 1),
            Hit = xac_proc_env_find_loop(Buf, 0, al_len(Buf), Name, al_len(Name)),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> nil;
                false -> al_cdr(Hit)
            end;
        false ->
            ShCmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"",
            Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Name], ""),
            case (al_nth(0, Ex) =:= 0) of
                true -> al_nth(1, Ex);
                false -> nil
            end
    end.

%% Check whether a segment list contains "." or ".." traversal components.
% -spec xac_has_dot_seg_p(xac_strlist()) -> boolean().
xac_has_dot_seg_p(Segs) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false -> case ((al_car(Segs) =:= ".") orelse (al_car(Segs) =:= "..")) of
            true -> true;
            false -> xac_has_dot_seg_p(al_cdr(Segs))
        end
    end.

%% Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else sys-getcwd) or nil on error.
% !caps: (!fs-ro !exec !try)
% -spec xac_logical_cwd() -> any().
xac_logical_cwd() ->
    Phys = xac_current_dir(),
    case (Phys =:= nil orelse Phys =:= []) of
        true -> nil;
        false ->
            PwdRaw = xac_getenv("PWD"),
            case ((not (PwdRaw =:= nil orelse PwdRaw =:= [])) andalso
                al_truthy(xac_abs_path_p(PwdRaw)) andalso
                (not al_truthy(xac_has_bad_path_ctrl_p(PwdRaw)))) of
                true ->
                    PwdClean = xac_strip_trailing_slashes(PwdRaw),
                    case ((not al_truthy(xac_has_dot_seg_p(xac_split_path_segs(PwdClean)))) andalso
                        al_truthy(xac_dir_p(PwdClean)) andalso
                        (xac_realpath(PwdClean) =:= Phys)) of
                        true -> PwdClean;
                        false -> Phys
                    end;
                false -> Phys
            end
    end.

%% Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
% !caps: (!fs-ro !try)
% -spec xac_walk_abs_symlink_stack(xac_strlist(), xac_strlist()) -> any().
xac_walk_abs_symlink_stack(Segs, Stk) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false ->
            Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xac_walk_abs_symlink_stack(Rem, Stk);
                false -> case (Seg =:= "..") of
                    true -> xac_walk_abs_symlink_stack(
                        Rem,
                        case (Stk =:= nil orelse Stk =:= []) of
                            true -> nil;
                            false -> al_cdr(Stk)
                        end
                    );
                    false -> NextP = case (Stk =:= nil orelse Stk =:= []) of
                        true -> ("/" ++ Seg);
                        false -> (al_car(Stk) ++ "/" ++ Seg)
                    end,
                    case al_truthy(xac_lstat_symlink_p(NextP)) of
                        true ->
                            Os = case (Stk =:= nil orelse Stk =:= []) of
                                true -> xac_apple_os_symlink_target(NextP);
                                false -> nil
                            end,
                            case (Os =:= nil orelse Os =:= []) of
                                true -> NextP;
                                false -> xac_walk_abs_symlink_stack(Rem, [Os, "/private"])
                            end;
                        false -> xac_walk_abs_symlink_stack(Rem, al_cons(NextP, Stk))
                    end
                end
            end
    end.

%% Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it.
% !caps: (!fs-ro !try)
% -spec xac_walk_rel_symlink_stack(xac_strlist(), any()) -> any().
xac_walk_rel_symlink_stack(Segs, Stk) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false ->
            Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xac_walk_rel_symlink_stack(Rem, Stk);
                false -> case (Seg =:= "..") of
                    true -> case ((not (Stk =:= nil orelse Stk =:= [])) andalso (not (al_car(al_car(Stk)) =:= ".."))) of
                        true -> xac_walk_rel_symlink_stack(Rem, al_cdr(Stk));
                        false ->
                            NextP = case (Stk =:= nil orelse Stk =:= []) of
                                true -> "..";
                                false -> (al_cdr(al_car(Stk)) ++ "/..")
                            end,
                            xac_walk_rel_symlink_stack(Rem, al_cons(al_cons("..", NextP), Stk))
                    end;
                    false -> NextP_1 = case (Stk =:= nil orelse Stk =:= []) of
                        true -> Seg;
                        false -> (al_cdr(al_car(Stk)) ++ "/" ++ Seg)
                    end,
                    case al_truthy(xac_lstat_symlink_p(NextP_1)) of
                        true -> NextP_1;
                        false -> xac_walk_rel_symlink_stack(Rem, al_cons(al_cons(Seg, NextP_1), Stk))
                    end
                end
            end
    end.

%% Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards.
% !caps: (!fs-ro !try)
% -spec xac_check_abs_symlink_hit(string()) -> any().
xac_check_abs_symlink_hit(AbsPath) ->
    xac_walk_abs_symlink_stack(xac_split_path_segs(AbsPath), nil).

%% Check every incrementally-pushed prefix of a relative path without prepending $PWD.
% !caps: (!fs-ro !try)
% -spec xac_check_rel_symlink_hit(string()) -> any().
xac_check_rel_symlink_hit(RelPath) ->
    xac_walk_rel_symlink_stack(xac_split_path_segs(RelPath), nil).

%% Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths.
% !caps: (!fs-ro !try)
% -spec xac_mod_path_symlink_hit(any()) -> any().
xac_mod_path_symlink_hit(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0)) of
        true -> nil;
        false -> case al_truthy(xac_has_bad_path_ctrl_p(Path)) of
            true -> Path;
            false -> P = xac_strip_trailing_slashes(Path),
            case al_truthy(xac_abs_path_p(P)) of
                true -> xac_check_abs_symlink_hit(P);
                false -> xac_check_rel_symlink_hit(P)
            end
        end
    end.

%% Walk every prefix component of a writable path (expanding logical $PWD for relative paths and incrementally checking every segment) via sys-lstat.
% !caps: (!fs-ro !exec !try)
% -spec xac_path_symlink_hit(any()) -> any().
xac_path_symlink_hit(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0)) of
        true -> nil;
        false -> case al_truthy(xac_has_bad_path_ctrl_p(Path)) of
            true -> Path;
            false -> P = xac_strip_trailing_slashes(Path),
            case al_truthy(xac_abs_path_p(P)) of
                true -> xac_check_abs_symlink_hit(P);
                false ->
                    Lcwd = xac_logical_cwd(),
                    case (Lcwd =:= nil orelse Lcwd =:= []) of
                        true -> Path;
                        false -> xac_check_abs_symlink_hit(xac_path_join(Lcwd, P))
                    end
            end
        end
    end.

%% Validate that --lib-dir has no control chars, contains no symlinks along its path, and is an existing directory.
% !caps: (!fs-ro !try)
% -spec xac_validate_lib_dir(xac_opts()) -> any().
xac_validate_lib_dir(Opts) ->
    Ld = maps:get("lib-dir", Opts, nil),
    case (Ld =:= nil orelse Ld =:= []) of
        true -> nil;
        false -> case ((al_len(Ld) =:= 0) orelse al_truthy(xac_has_bad_path_ctrl_p(Ld))) of
            true -> ("--lib-dir is invalid: " ++ Ld);
            false -> Shit = xac_mod_path_symlink_hit(Ld),
            case (not (Shit =:= nil orelse Shit =:= [])) of
                true -> ("Security error: refusing symlinked --lib-dir path: " ++ Shit);
                false ->
                    St = xac_try_stat(Ld),
                    case ((St =:= nil orelse St =:= []) orelse al_null(al_nth(3, St))) of
                        true -> ("--lib-dir is not an existing directory: " ++ Ld);
                        false -> nil
                    end
            end
        end
    end.

%% Walk module segments under a verified root via sys-lstat, refusing symlinks and non-regular leaf files.
% !caps: (!fs-ro !try)
% -spec xac_probe_mod_segs_loop(string(), xac_strlist()) -> xac_tagged(any()).
xac_probe_mod_segs_loop(Cur, Segs) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> [missing];
        false ->
            LastP = al_null(al_cdr(Segs)),
            Seg = case al_truthy(LastP) of
                true -> (al_car(Segs) ++ ".aln");
                false -> al_car(Segs)
            end,
            NextP = case (al_at(Cur, -1) =:= 47) of
                true -> (Cur ++ Seg);
                false -> (Cur ++ "/" ++ Seg)
            end,
            St = xac_try_lstat(NextP),
            case (St =:= nil orelse St =:= []) of
                true -> [missing];
                false -> case ((al_nth(2, St) band 61440) =:= 40960) of
                    true -> al_cons(sec, ("Security error: refusing symlinked module path: " ++ NextP));
                    false -> case al_truthy(LastP) of
                        true -> case ((al_nth(2, St) band 61440) =:= 32768) of
                            true -> al_cons(ok, NextP);
                            false -> al_cons(sec, ("Security error: module path is not a regular file: " ++ NextP))
                        end;
                        false -> case al_null(al_nth(3, St)) of
                            true -> [missing];
                            false -> xac_probe_mod_segs_loop(NextP, al_cdr(Segs))
                        end
                    end
                end
            end
    end.

%% Safely resolve a module under a trusted root via native sys-lstat, refusing symlinks at any ancestor or leaf and requiring a regular file.
% !caps: (!fs-ro !try)
% -spec xac_probe_mod_in_root(string(), xac_strlist()) -> xac_tagged(any()).
xac_probe_mod_in_root(Root, Segs) ->
    case al_truthy(xac_has_bad_path_ctrl_p(Root)) of
        true -> al_cons(sec, ("Security error: invalid search root: " ++ Root));
        false ->
            R = xac_strip_trailing_slashes(Root),
            case (al_len(R) =:= 0) of
                true -> [missing];
                false ->
                    Shit = xac_mod_path_symlink_hit(R),
                    case (not (Shit =:= nil orelse Shit =:= [])) of
                        true -> al_cons(sec, ("Security error: refusing symlinked module path: " ++ Shit));
                        false ->
                            Rst = xac_try_lstat(R),
                            case ((Rst =:= nil orelse Rst =:= []) orelse al_null(al_nth(3, Rst))) of
                                true -> [missing];
                                false -> xac_probe_mod_segs_loop(R, Segs)
                            end
                    end
            end
    end.

%% Locate an imported module file by probing the entry directory first and optional --lib-dir second.
% !caps: (!fs-ro !try)
% -spec xac_find_mod_file(string(), string(), any()) -> xac_tagged(string()).
xac_find_mod_file(ModName, EntryDir, LibDir) ->
    case (not al_truthy(xac_valid_mod_name_p(ModName))) of
        true -> al_cons(err, ("Security error: invalid module name: " ++ ModName));
        false ->
            Segs = xac_split_mod_segs(ModName),
            R1 = xac_probe_mod_in_root(EntryDir, Segs),
            case (al_car(R1) =:= ok) of
                true -> R1;
                false -> case (al_car(R1) =:= sec) of
                    true -> al_cons(err, al_cdr(R1));
                    false -> case (not (LibDir =:= nil orelse LibDir =:= [])) of
                        true -> R2 = xac_probe_mod_in_root(LibDir, Segs),
                        case (al_car(R2) =:= ok) of
                            true -> R2;
                            false -> case (al_car(R2) =:= sec) of
                                true -> al_cons(err, al_cdr(R2));
                                false -> al_cons(err, ("Module error: module '" ++ ModName ++ "' not found in " ++ EntryDir ++ " or " ++ LibDir))
                            end
                        end;
                        false -> al_cons(err, ("Module error: module '" ++ ModName ++ "' not found in " ++ EntryDir))
                    end
                end
            end
    end.

%% Format a non-symbol (import ...) argument for security error reporting.
% -spec xac_format_bad_mod_arg(any()) -> string().
xac_format_bad_mod_arg(Arg) ->
    case is_list(Arg) of
        true -> Arg;
        false -> case (Arg =:= nil orelse Arg =:= []) of
            true -> "nil";
            false -> case (Arg =:= true) of
                true -> "t";
                false -> case is_atom(Arg) of
                    true -> al_str(Arg);
                    false -> format_sexp(Arg)
                end
            end
        end
    end.

%% Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating seen imports.
% -spec xac_check_import_form({any(), any()}, any(), xac_strset(), xac_strlist()) -> xac_result(any()).
xac_check_import_form(Form, CurMod, SeenImps, ImpsRev) ->
    case (not al_pairp(al_cdr(Form))) of
        true -> al_cons(nil, "Security error: invalid module name: ");
        false ->
            Arg = al_car(al_cdr(Form)),
            case (not is_atom(Arg)) of
                true -> al_cons(nil, ("Security error: invalid module name: " ++ xac_format_bad_mod_arg(Arg)));
                false ->
                    Nm = al_str(Arg),
                    case (not al_truthy(xac_valid_mod_name_p(Nm))) of
                        true -> al_cons(nil, ("Security error: invalid module name: " ++ Nm));
                        false -> case ((not (CurMod =:= nil orelse CurMod =:= [])) andalso (Nm =:= CurMod)) of
                            true -> al_cons(nil, ("Module error: circular import detected: " ++ CurMod ++ " -> " ++ CurMod));
                            false -> case maps:is_key(Nm, SeenImps) of
                                true -> [true | al_cons(SeenImps, ImpsRev)];
                                false -> [true | [al_put(SeenImps, Nm, true) | al_cons(Nm, ImpsRev)]]
                            end
                        end
                    end
            end
    end.

%% Scan direct child forms inside a (module ...) block to collect and validate its (import ...) declarations.
% -spec xac_scan_mod_children(any(), any(), xac_strset(), xac_strlist()) -> xac_result(any()).
xac_scan_mod_children(Forms, CurMod, SeenImps, ImpsRev) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> [true | al_cons(SeenImps, ImpsRev)];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                true ->
                    xac_let_ok(
                        (ir(xac_check_import_form(F, CurMod, SeenImps, ImpsRev)))(),
                        [xac_scan_mod_children(al_cdr(Forms), CurMod, al_car(ir), al_cdr(ir))]
                    );
                false -> xac_scan_mod_children(al_cdr(Forms), CurMod, SeenImps, ImpsRev)
            end
    end.

%% Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) dependencies.
% -spec xac_scan_ast_mods_loop(any(), xac_strset(), xac_strset(), xac_strlist()) -> xac_result(any()).
xac_scan_ast_mods_loop(Forms, Inlines, SeenImps, ImpsRev) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> al_cons(true, al_vec([Inlines, lists:reverse(ImpsRev)]));
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= module)) of
                true -> Mname = case (al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                    true -> al_str(al_car(al_cdr(F)));
                    false -> nil
                end,
                In2 = case (not (Mname =:= nil orelse Mname =:= [])) of
                    true -> al_put(Inlines, Mname, true);
                    false -> Inlines
                end,
                xac_let_ok(
                    (cr(
                        case al_pairp(al_cdr(F)) of
                            true -> xac_scan_mod_children(al_cdr(al_cdr(F)), Mname, SeenImps, ImpsRev);
                            false -> [true | al_cons(SeenImps, ImpsRev)]
                        end
                    ))(),
                    [xac_scan_ast_mods_loop(al_cdr(Forms), In2, al_car(cr), al_cdr(cr))]
                );
                false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                    true -> xac_let_ok(
                        (ir(xac_check_import_form(F, nil, SeenImps, ImpsRev)))(),
                        [xac_scan_ast_mods_loop(al_cdr(Forms), Inlines, al_car(ir), al_cdr(ir))]
                    );
                    false -> xac_scan_ast_mods_loop(al_cdr(Forms), Inlines, SeenImps, ImpsRev)
                end
            end
    end.

%% Scan a parsed file's top-level forms for inline module declarations and imported module names.
% -spec xac_scan_ast_mods_imports(any()) -> xac_result(any()).
xac_scan_ast_mods_imports(Forms) ->
    xac_scan_ast_mods_loop(Forms, #{}, #{}, nil).

%% Filter out inline-defined modules from an import list, retaining only external file dependencies.
% -spec xac_filter_ext_imports_loop(xac_strlist(), xac_strset(), xac_strlist()) -> xac_strlist().
xac_filter_ext_imports_loop(Imps, Inlines, Acc) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = al_car(Imps),
            case maps:is_key(M, Inlines) of
                true -> xac_filter_ext_imports_loop(al_cdr(Imps), Inlines, Acc);
                false -> xac_filter_ext_imports_loop(al_cdr(Imps), Inlines, al_cons(M, Acc))
            end
    end.

%% Format a circular (import ...) chain from the active DFS stack for module error diagnostics.
% -spec xac_format_cycle_loop(xac_strlist(), string(), xac_strlist()) -> string().
xac_format_cycle_loop(Active, Target, Acc) ->
    case (Active =:= nil orelse Active =:= []) of
        true -> string_join(al_cons(Target, Acc), " -> ");
        false ->
            M = al_car(Active),
            case (M =:= Target) of
                true -> string_join(al_cons(M, Acc), " -> ");
                false -> xac_format_cycle_loop(al_cdr(Active), Target, al_cons(M, Acc))
            end
    end.

%% Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
% -spec xac_push_visit_frames(xac_strlist(), integer(), list(any())) -> list(any()).
xac_push_visit_frames(Imps, Depth, Stack) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> Stack;
        false -> xac_push_visit_frames(al_cdr(Imps), Depth, al_cons([visit, al_car(Imps), Depth], Stack))
    end.

%% Parse an Alien source file and extract its inline module names and external import list.
% -spec xac_scan_file_imports(string(), string()) -> xac_result(any()).
xac_scan_file_imports(Path, Txt) ->
    xac_let_ok_with(
        e(al_cons(nil, ("parse error in " ++ Path ++ ": " ++ e))),
        (forms(xac_parse_lisp(Txt)))(),
        [xac_let_ok(
            (info(xac_scan_ast_mods_imports(forms)))(),
            [al_cons(true, al_vec([
                al_at(info, 0),
                al_at(info, 1),
                ((is_list(forms) andalso forms =/= []) andalso
                    al_null(al_cdr(forms)) andalso
                    al_pairp(al_car(forms)) andalso
                    (al_car(al_car(forms)) =:= module))
            ]))]
        )]
    ).

%% Resolve dependencies in topological order, retaining each file's name, imports and single-module flag for Tier 1.
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_dfs_loop(list(any()), xac_strset(), xac_strlist(), xac_strset(), integer(), list(any()), string(), any()) -> xac_result(any()).
xac_resolve_dfs_loop(Stack, Visiting, Active, Visited, Cnt, OrderedRev, EntryDir, LibDir) ->
    case (Stack =:= nil orelse Stack =:= []) of
        true -> al_cons(true, lists:reverse(OrderedRev));
        false ->
            Fr = al_car(Stack),
            Rem = al_cdr(Stack),
            Tag = al_car(Fr),
            Mname = al_nth(1, Fr),
            case (Tag =:= finish) of
                true ->
                    xac_resolve_dfs_loop(
                        Rem,
                        maps:remove(Mname, Visiting),
                        al_cdr(Active),
                        al_put(Visited, Mname, true),
                        Cnt,
                        al_cons(al_nth(2, Fr), OrderedRev),
                        EntryDir,
                        LibDir
                    );
                false ->
                    Depth = al_nth(2, Fr),
                    case maps:is_key(Mname, Visited) of
                        true -> xac_resolve_dfs_loop(Rem, Visiting, Active, Visited, Cnt, OrderedRev, EntryDir, LibDir);
                        false -> case maps:is_key(Mname, Visiting) of
                            true -> al_cons(nil, ("Module error: circular import detected: " ++ xac_format_cycle_loop(Active, Mname, [Mname])));
                            false -> case (Depth > 64) of
                                true -> al_cons(nil, "Module error: import recursion depth exceeds limit (64)");
                                false -> case (Cnt >= 256) of
                                    true -> al_cons(nil, "Module error: resolved module count exceeds limit (256)");
                                    false -> xac_let_err_with(
                                        e(al_cons(nil, e)),
                                        (mpath(xac_find_mod_file(Mname, EntryDir, LibDir)))(),
                                        [begin
                                            Mtxt = read_file(mpath),
                                            xac_let_ok(
                                                (info(xac_scan_file_imports(mpath, Mtxt)))(),
                                                [begin
                                                    Inlines = al_at(info, 0),
                                                    Imps = al_at(info, 1),
                                                    case (not maps:is_key(Mname, Inlines)) of
                                                        true -> al_cons(nil, ("Module error: file " ++ mpath ++ " must declare (module " ++ Mname ++ " ...)"));
                                                        false -> case al_truthy(xac_str_list_contains_p(Imps, Mname)) of
                                                            true -> al_cons(nil, ("Module error: circular import detected: " ++ Mname ++ " -> " ++ Mname));
                                                            false -> ExtImps = xac_filter_ext_imports_loop(Imps, Inlines, nil),
                                                            Part = al_vec([al_cons(mpath, Mtxt), Mname, ExtImps, al_at(info, 2)]),
                                                            St1 = al_cons([finish, Mname, Part], Rem),
                                                            St2 = xac_push_visit_frames(lists:reverse(ExtImps), al_wrap((Depth + 1)), St1),
                                                            xac_resolve_dfs_loop(
                                                                St2,
                                                                al_put(Visiting, Mname, true),
                                                                al_cons(Mname, Active),
                                                                Visited,
                                                                al_wrap((Cnt + 1)),
                                                                OrderedRev,
                                                                EntryDir,
                                                                LibDir
                                                            )
                                                        end
                                                    end
                                                end]
                                            )
                                        end]
                                    )
                                end
                            end
                        end
                    end
            end
    end.

%% Tail-recursively check whether output (with precomputed sys-stat tuple out-st) aliases any resolved module path.
% !caps: (!fs-ro !exec !try)
xac_module_output_alias_loop(Output, OutSt, Modules) ->
    case (Modules =:= nil orelse Modules =:= []) of
        true -> nil;
        false ->
            case xac_output_alias_st_p(Output, OutSt, al_car(al_car(Modules))) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xac_module_output_alias_loop(Output, OutSt, al_cdr(Modules))
            end
    end.

%% Check whether a build output path aliases any resolved imported module file.
% !caps: (!fs-ro !exec !try)
% -spec xac_module_output_alias_p(any(), list(xac_strpair())) -> boolean().
xac_module_output_alias_p(Output, Modules) ->
    case ((Output =:= nil orelse Output =:= []) orelse (Modules =:= nil orelse Modules =:= [])) of
        true -> nil;
        false ->
            OutSt = xac_try_stat(Output),
            case (OutSt =:= nil orelse OutSt =:= []) of
                true -> nil;
                false -> xac_module_output_alias_loop(Output, OutSt, Modules)
            end
    end.

%% Project resolved records back to source pairs for bundling and output-alias checks.
% local
% -spec xac_dep_source_pairs(list(any()), list(xac_strpair())) -> list(xac_strpair()).
xac_dep_source_pairs(Parts, Acc) ->
    case (Parts =:= nil orelse Parts =:= []) of
        true -> lists:reverse(Acc);
        false -> xac_dep_source_pairs(al_cdr(Parts), al_cons(al_at(al_car(Parts), 0), Acc))
    end.

%% Resolve transitive imports and retain their metadata for macro expansion, with the entry record last.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_entry_deps_info(xac_opts(), string(), boolean()) -> xac_tagged(any()).
xac_resolve_entry_deps_info(Opts, EntryPath, LibOk) ->
    LibErr = case al_truthy(LibOk) of
        true -> nil;
        false -> xac_validate_lib_dir(Opts)
    end,
    case (not (LibErr =:= nil orelse LibErr =:= [])) of
        true -> al_cons(err, LibErr);
        false ->
            Src = read_file(EntryPath),
            case (not al_truthy(xac_src_may_have_import_code_p(Src))) of
                true -> [direct | al_cons(EntryPath, Src)];
                false ->
                    xac_let_ok_with(
                        e(al_cons(err, e)),
                        (info(xac_scan_file_imports(EntryPath, Src)))(),
                        [begin
                            Inlines = al_at(info, 0),
                            Imps = al_at(info, 1),
                            ExtImps = xac_filter_ext_imports_loop(Imps, Inlines, nil),
                            case (ExtImps =:= nil orelse ExtImps =:= []) of
                                true -> [direct | al_cons(EntryPath, Src)];
                                false ->
                                    EntryDir = xac_dirname(EntryPath),
                                    LibDir = maps:get("lib-dir", Opts, nil),
                                    InitSt = xac_push_visit_frames(lists:reverse(ExtImps), 1, nil),
                                    xac_let_ok_with(
                                        e(al_cons(err, e)),
                                        (mods(xac_resolve_dfs_loop(InitSt, #{}, nil, #{}, 0, nil, EntryDir, LibDir)))(),
                                        [begin
                                            Pairs = xac_dep_source_pairs(mods, nil),
                                            case (al_truthy(xac_module_output_alias_p(maps:get("bin", Opts, nil), Pairs)) orelse
                                                (al_truthy(maps:get("expand-macros", Opts, nil)) andalso
                                                    al_truthy(xac_module_output_alias_p(maps:get("lean-out", Opts, nil), Pairs)))) of
                                                true -> al_cons(err, "output aliases an imported source");
                                                false -> al_cons(mods, (mods ++ [al_vec([al_cons(EntryPath, Src), nil, nil, nil])]))
                                            end
                                        end]
                                    )
                            end
                        end]
                    )
            end
    end.

%% Return the original source pairs to callers that do not need Tier 1 dependency metadata.
% local
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_entry_deps_ex(xac_opts(), string(), boolean()) -> xac_tagged(any()).
xac_resolve_entry_deps_ex(Opts, EntryPath, LibOk) ->
    R = xac_resolve_entry_deps_info(Opts, EntryPath, LibOk),
    case (al_car(R) =:= mods) of
        true -> al_cons(mods, xac_dep_source_pairs(al_cdr(R), nil));
        false -> R
    end.

%% Resolve transitive external imports for an entry file, guarding --lib-dir and output aliasing.
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_entry_deps(xac_opts(), string()) -> xac_tagged(any()).
xac_resolve_entry_deps(Opts, EntryPath) ->
    xac_resolve_entry_deps_ex(Opts, EntryPath, nil).

%% Concatenate ordered (path . source) module pairs with trailing newlines into a single bundle string,
%% stripping any byte-0 `#!` shebang from each file (replacing with LF so line 2 cannot become a shebang).
% -spec xac_concat_pair_contents_loop(list(xac_strpair()), xac_strlist()) -> string().
xac_concat_pair_contents_loop(Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Raw = al_cdr(al_car(Pairs)),
            N = al_len(Raw),
            Sb = xac_skip_shebang(Raw, N),
            Txt = case (Sb > 0) of
                true -> ("\n" ++ al_sub(Raw, Sb, N));
                false -> Raw
            end,
            Tn = al_len(Txt),
            Acc1 = al_cons(Txt, Acc),
            Acc2 = case ((Tn > 0) andalso (al_at(Txt, -1) =:= 10)) of
                true -> Acc1;
                false -> al_cons("\n", Acc1)
            end,
            xac_concat_pair_contents_loop(al_cdr(Pairs), Acc2)
    end.

%% Check raw bundle parts so macro-free builds never resolve or hash a compiler for the cache.
% local
% -spec xac_macro_pairs_p(list(xac_strpair())) -> boolean().
xac_macro_pairs_p(Pairs) ->
    case al_truthy(Pairs) of
        true ->
            case xac_may_have_defmacro_p(al_cdr(al_car(Pairs))) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xac_macro_pairs_p(al_cdr(Pairs))
            end;
        false -> nil
    end.

%% Extract the lowercased declared name from a bare symbol or generic `(name ...)` header, or nil if invalid.
% local
% -spec xac_macro_hdr_name(any()) -> any().
xac_macro_hdr_name(Hdr) ->
    S = case (is_list(Hdr) andalso Hdr =/= []) of
        true -> al_car(Hdr);
        false -> Hdr
    end,
    case (is_atom(S) andalso (not (S =:= nil orelse S =:= []))) of
        true -> string:lowercase(al_str(S));
        false -> nil
    end.

%% Record a lowercased ambient top-level name unless it is missing or collides with reserved `__mg_` gensyms.
% local
% -spec xac_macro_add_name(any(), xac_strset()) -> any().
xac_macro_add_name(Nm, Names) ->
    case (is_list(Nm) andalso (al_len(Nm) > 0) andalso (not al_truthy(xac_starts_with_p(Nm, "__mg_")))) of
        true -> al_put(Names, Nm, true);
        false -> nil
    end.

%% Record conservative `<struct>-<sym>` and `<struct>-with-<sym>` names for every symbol in a struct's field specs.
% local
% -spec xac_macro_add_struct_fields(string(), list(any()), xac_strset()) -> any().
xac_macro_add_struct_fields(Sname, Stk, Names) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Names;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (X =:= nil orelse X =:= []) of
                true -> xac_macro_add_struct_fields(Sname, Rem, Names);
                false -> case is_atom(X) of
                    true -> Fn = string:lowercase(al_str(X)),
                    A = xac_macro_add_name((Sname ++ "-" ++ Fn), Names),
                    B = case al_truthy(A) of
                        true -> xac_macro_add_name((Sname ++ "-with-" ++ Fn), A);
                        false -> nil
                    end,
                    case al_truthy(B) of
                        true -> xac_macro_add_struct_fields(Sname, Rem, B);
                        false -> nil
                    end;
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> xac_macro_add_struct_fields(Sname, [al_car(X) | al_cons(al_cdr(X), Rem)], Names);
                        false -> xac_macro_add_struct_fields(Sname, Rem, Names)
                    end
                end
            end
    end.

%% Record `<variant>-<field>` accessor names for a top-level `data` variant's field list.
% local
% -spec xac_macro_add_data_fields(string(), any(), xac_strset()) -> any().
xac_macro_add_data_fields(Vname, Fields, Names) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Names;
        false -> case (not (is_list(Fields) andalso Fields =/= [])) of
            true -> nil;
            false -> Fl = al_car(Fields),
            Fs = case (is_list(Fl) andalso Fl =/= []) of
                true -> al_car(Fl);
                false -> Fl
            end,
            N1 = case (is_atom(Fs) andalso (not (Fs =:= nil orelse Fs =:= []))) of
                true -> xac_macro_add_name((Vname ++ "-" ++ string:lowercase(al_str(Fs))), Names);
                false -> Names
            end,
            case al_truthy(N1) of
                true -> xac_macro_add_data_fields(Vname, al_cdr(Fields), N1);
                false -> nil
            end
        end
    end.

%% Record constructor, predicate, field-accessor, and nullary variant names for every variant of a top-level `data` form.
% local
% -spec xac_macro_add_data_vars_ex(any(), xac_strset(), xac_strset()) -> any().
xac_macro_add_data_vars_ex(Vars, Names, Nulls) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> al_cons(Names, Nulls);
        false -> case (not (is_list(Vars) andalso Vars =/= [])) of
            true -> nil;
            false -> V = al_car(Vars),
            Vs = case (is_list(V) andalso V =/= []) of
                true -> al_car(V);
                false -> V
            end,
            Vn = case (is_atom(Vs) andalso (not (Vs =:= nil orelse Vs =:= []))) of
                true -> string:lowercase(al_str(Vs));
                false -> nil
            end,
            N1 = case al_truthy(Vn) of
                true -> xac_macro_add_name(Vn, Names);
                false -> nil
            end,
            N2 = case al_truthy(N1) of
                true -> xac_macro_add_name((Vn ++ "-p"), N1);
                false -> nil
            end,
            N3 = case (al_truthy(N2) andalso (is_list(V) andalso V =/= [])) of
                true -> xac_macro_add_data_fields(Vn, al_cdr(V), N2);
                false -> N2
            end,
            IsNullary = (is_atom(V) orelse ((is_list(V) andalso V =/= []) andalso al_null(al_cdr(V)))),
            Nu1 = case (al_truthy(N3) andalso al_truthy(IsNullary) andalso al_truthy(Vn)) of
                true -> al_put(Nulls, Vn, true);
                false -> Nulls
            end,
            case al_truthy(N3) of
                true -> xac_macro_add_data_vars_ex(al_cdr(Vars), N3, Nu1);
                false -> nil
            end
        end
    end.

%% Record method names declared by a top-level `trait` form.
% local
% -spec xac_macro_add_trait_methods(any(), xac_strset()) -> any().
xac_macro_add_trait_methods(Ms, Names) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Names;
        false -> case (not (is_list(Ms) andalso Ms =/= [])) of
            true -> nil;
            false -> M = al_car(Ms),
            Mn = case ((is_list(M) andalso M =/= []) andalso is_atom(al_car(M)) andalso (not al_null(al_car(M)))) of
                true -> string:lowercase(al_str(al_car(M)));
                false -> nil
            end,
            N1 = case al_truthy(Mn) of
                true -> xac_macro_add_name(Mn, Names);
                false -> nil
            end,
            case al_truthy(N1) of
                true -> xac_macro_add_trait_methods(al_cdr(Ms), N1);
                false -> nil
            end
        end
    end.

%% Collect top-level `(vec all-names type-names nullary-variants)` outside `(module ...)` blocks; return nil on
%% top-level `defmacro`, `progn`, bare expressions, or malformed forms.
% local
% -spec xac_macro_ambient_forms(any(), xac_strset(), xac_strset(), xac_strset()) -> any().
xac_macro_ambient_forms(Forms, Names, Typs, Nulls) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_vec([Names, Typs, Nulls]);
        false -> case (not (is_list(Forms) andalso Forms =/= [])) of
            true -> nil;
            false -> F = al_car(Forms),
            case ((not (is_list(F) andalso F =/= [])) orelse
                (not is_atom(al_car(F))) orelse
                al_null(al_car(F)) orelse
                (xac_proper_list_len_loop(F, 0) < 2)) of
                true -> nil;
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    St = case ((Hn =:= "module") orelse
                        (Hn =:= "import") orelse
                        (Hn =:= "export") orelse
                        (Hn =:= "impl") orelse
                        (Hn =:= "export-c")) of
                        true -> al_vec([Names, Typs, Nulls]);
                        false -> case ((Hn =:= "def") orelse
                            (Hn =:= "def-") orelse
                            (Hn =:= "defun") orelse
                            (Hn =:= "defun-local") orelse
                            (Hn =:= "defvar") orelse
                            (Hn =:= "extern-c")) of
                            true -> N1 = xac_macro_add_name(xac_macro_hdr_name(al_car(al_cdr(F))), Names),
                            case al_truthy(N1) of
                                true -> al_vec([N1, Typs, Nulls]);
                                false -> nil
                            end;
                            false -> case (Hn =:= "type") of
                                true -> Tn = xac_macro_hdr_name(al_car(al_cdr(F))),
                                N1_1 = case al_truthy(Tn) of
                                    true -> xac_macro_add_name(Tn, Names);
                                    false -> nil
                                end,
                                case al_truthy(N1_1) of
                                    true -> al_vec([N1_1, al_put(Typs, Tn, true), Nulls]);
                                    false -> nil
                                end;
                                false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct")) of
                                    true -> Sn = xac_macro_hdr_name(al_car(al_cdr(F))),
                                    A = case al_truthy(Sn) of
                                        true -> xac_macro_add_name(Sn, Names);
                                        false -> nil
                                    end,
                                    B = case al_truthy(A) of
                                        true -> xac_macro_add_name(("make-" ++ Sn), A);
                                        false -> nil
                                    end,
                                    C = case al_truthy(B) of
                                        true -> xac_macro_add_name((Sn ++ "-p"), B);
                                        false -> nil
                                    end,
                                    D = case al_truthy(C) of
                                        true -> xac_macro_add_struct_fields(Sn, al_cdr(al_cdr(F)), C);
                                        false -> nil
                                    end,
                                    case al_truthy(D) of
                                        true -> al_vec([D, al_put(Typs, Sn, true), Nulls]);
                                        false -> nil
                                    end;
                                    false -> case (Hn =:= "data") of
                                        true -> Dn = xac_macro_hdr_name(al_car(al_cdr(F))),
                                        A_1 = case al_truthy(Dn) of
                                            true -> xac_macro_add_name(Dn, Names);
                                            false -> nil
                                        end,
                                        B_1 = case al_truthy(A_1) of
                                            true -> xac_macro_add_name((Dn ++ "-p"), A_1);
                                            false -> nil
                                        end,
                                        Pr = case al_truthy(B_1) of
                                            true -> xac_macro_add_data_vars_ex(al_cdr(al_cdr(F)), B_1, Nulls);
                                            false -> nil
                                        end,
                                        case al_truthy(Pr) of
                                            true -> al_vec([al_car(Pr), al_put(Typs, Dn, true), al_cdr(Pr)]);
                                            false -> nil
                                        end;
                                        false -> case (Hn =:= "trait") of
                                            true -> Tn_1 = xac_macro_hdr_name(al_car(al_cdr(F))),
                                            A_2 = case al_truthy(Tn_1) of
                                                true -> xac_macro_add_name(Tn_1, Names);
                                                false -> nil
                                            end,
                                            B_2 = case al_truthy(A_2) of
                                                true -> xac_macro_add_trait_methods(al_cdr(al_cdr(F)), A_2);
                                                false -> nil
                                            end,
                                            case al_truthy(B_2) of
                                                true -> al_vec([B_2, Typs, Nulls]);
                                                false -> nil
                                            end;
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end,
                    case al_truthy(St) of
                        true -> xac_macro_ambient_forms(al_cdr(Forms), al_at(St, 0), al_at(St, 1), al_at(St, 2));
                        false -> nil
                    end
            end
        end
    end.

%% Scan all non-single-module bundle parts (entry file and multi-form files) for ambient top-level names;
%% return `(vec amb-all amb-types amb-nullaries)` or nil if any part is unparseable or holds a top-level macro/progn/expr.
% local
% -spec xac_macro_ambient_scope(list(any()), xac_strset(), xac_strset(), xac_strset()) -> any().
xac_macro_ambient_scope(Parts, Names, Typs, Nulls) ->
    case (Parts =:= nil orelse Parts =:= []) of
        true -> al_vec([Names, Typs, Nulls]);
        false ->
            Part = al_car(Parts),
            case al_truthy(al_at(Part, 3)) of
                true -> xac_macro_ambient_scope(al_cdr(Parts), Names, Typs, Nulls);
                false ->
                    R = xac_parse_lisp(al_cdr(al_at(Part, 0))),
                    case al_truthy(al_car(R)) of
                        true ->
                            St = xac_macro_ambient_forms(al_cdr(R), Names, Typs, Nulls),
                            case al_truthy(St) of
                                true -> xac_macro_ambient_scope(al_cdr(Parts), al_at(St, 0), al_at(St, 1), al_at(St, 2));
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Push vector elements onto an iterative AST worklist.
% local
% -spec xac_macro_push_vec(any(), integer(), integer(), list(any())) -> list(any()).
xac_macro_push_vec(V, I, N, Stk) ->
    case (I >= N) of
        true -> Stk;
        false -> xac_macro_push_vec(V, al_wrap((I + 1)), N, al_cons(al_at(V, I), Stk))
    end.

%% Collect all lowercased symbol names appearing anywhere in an AST worklist.
% local
% -spec xac_mac_all_syms(list(any()), xac_strlist()) -> xac_strlist().
xac_mac_all_syms(Stk, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Out;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> xac_mac_all_syms(Rem, al_cons(string:lowercase(al_str(X)), Out));
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xac_mac_all_syms([al_car(X) | al_cons(al_cdr(X), Rem)], Out);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xac_mac_all_syms(xac_macro_push_vec(X, 0, al_len(X), Rem), Out);
                        false -> xac_mac_all_syms(Rem, Out)
                    end
                end
            end
    end.

%% Add one parameter or binder name (ignoring `&rest`) into a lexical-shadowing set.
% local
% -spec xac_mac_bind_one(any(), xac_strset()) -> xac_strset().
xac_mac_bind_one(P, Lex) ->
    S = case (is_list(P) andalso P =/= []) of
        true -> al_car(P);
        false -> P
    end,
    case (is_atom(S) andalso (not (S =:= nil orelse S =:= []))) of
        true ->
            Sn = string:lowercase(al_str(S)),
            case (Sn =:= "&rest") of
                true -> Lex;
                false -> al_put(Lex, Sn, true)
            end;
        false -> Lex
    end.

%% Add all parameter names from a proper or dotted parameter list into a lexical-shadowing set.
% local
% -spec xac_mac_bind_ps(any(), xac_strset()) -> xac_strset().
xac_mac_bind_ps(Ps, Lex) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Lex;
        false -> case (is_list(Ps) andalso Ps =/= []) of
            true -> xac_mac_bind_ps(al_cdr(Ps), xac_mac_bind_one(al_car(Ps), Lex));
            false -> xac_mac_bind_one(Ps, Lex)
        end
    end.

%% Push proper or dotted list elements paired with lexical set `lex` onto the eval-symbol worklist.
% local
% -spec xac_mac_push_lex(any(), xac_strset(), list(any())) -> list(any()).
xac_mac_push_lex(Xs, Lex, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xac_mac_push_lex(al_cdr(Xs), Lex, al_cons(al_cons(al_car(Xs), Lex), Stk));
            false -> al_cons(al_cons(Xs, Lex), Stk)
        end
    end.

%% Push all elements (including dotted tail) onto a plain AST worklist.
% local
% -spec xac_mac_push_any(any(), list(any())) -> list(any()).
xac_mac_push_any(Xs, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xac_mac_push_any(al_cdr(Xs), al_cons(al_car(Xs), Stk));
            false -> al_cons(Xs, Stk)
        end
    end.

%% Push vector elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack.
% local
% -spec xac_mac_push_qq_vec(any(), integer(), integer(), integer(), list(any())) -> list(any()).
xac_mac_push_qq_vec(V, I, N, D, Stk) ->
    case (I >= N) of
        true -> Stk;
        false -> xac_mac_push_qq_vec(V, al_wrap((I + 1)), N, D, al_cons(al_cons(al_at(V, I), D), Stk))
    end.

%% Push list elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack.
% local
% -spec xac_mac_push_qq_list(any(), integer(), list(any())) -> list(any()).
xac_mac_push_qq_list(Xs, D, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xac_mac_push_qq_list(al_cdr(Xs), D, al_cons(al_cons(al_car(Xs), D), Stk));
            false -> al_cons(al_cons(Xs, D), Stk)
        end
    end.

%% Walk a quasiquote template (including `#(...)` vectors) and enqueue only depth-0 `unquote`/`unquote-splicing` expressions.
% local
% -spec xac_mac_push_qq_unq(list(any()), xac_strset(), list(any())) -> list(any()).
xac_mac_push_qq_unq(Stk, Lex, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Out;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            D = al_cdr(It),
            case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                true -> xac_mac_push_qq_unq(xac_mac_push_qq_vec(E, 0, al_len(E), D, Rem), Lex, Out);
                false -> case (not (is_list(E) andalso E =/= [])) of
                    true -> xac_mac_push_qq_unq(Rem, Lex, Out);
                    false -> Hd = al_car(E),
                    Tl = al_cdr(E),
                    case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "__xa_vec_lit")) of
                        true -> xac_mac_push_qq_unq(xac_mac_push_qq_list(Tl, D, Rem), Lex, Out);
                        false -> case (is_atom(Hd) andalso
                            ((string:lowercase(al_str(Hd)) =:= "unquote") orelse
                                (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) andalso
                            (is_list(Tl) andalso Tl =/= []) andalso
                            al_null(al_cdr(Tl))) of
                            true -> case (D =:= 0) of
                                true -> xac_mac_push_qq_unq(Rem, Lex, al_cons(al_cons(al_car(Tl), Lex), Out));
                                false -> xac_mac_push_qq_unq(al_cons(al_cons(al_car(Tl), al_wrap((D - 1))), Rem), Lex, Out)
                            end;
                            false -> case (is_atom(Hd) andalso
                                (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso
                                (is_list(Tl) andalso Tl =/= []) andalso
                                al_null(al_cdr(Tl))) of
                                true -> xac_mac_push_qq_unq(al_cons(al_cons(al_car(Tl), al_wrap((D + 1))), Rem), Lex, Out);
                                false -> xac_mac_push_qq_unq([al_cons(Hd, D) | al_cons(al_cons(Tl, D), Rem)], Lex, Out)
                            end
                        end
                    end
                end
            end
    end.

%% Collect pattern-bound variable names (excluding `_`) from a `match`/`recv-match` pattern.
% local
% -spec xac_mac_pat_lex(list(any()), xac_strset()) -> xac_strset().
xac_mac_pat_lex(Stk, Lex) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Lex;
        false ->
            P = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((P =:= nil orelse P =:= []) orelse
                (P =:= true) orelse
                is_number(P) orelse
                is_float(P) orelse
                is_list(P)) of
                true -> xac_mac_pat_lex(Rem, Lex);
                false -> case is_atom(P) of
                    true -> Sn = string:lowercase(al_str(P)),
                    case (Sn =:= "_") of
                        true -> xac_mac_pat_lex(Rem, Lex);
                        false -> xac_mac_pat_lex(Rem, al_put(Lex, Sn, true))
                    end;
                    false -> case (is_list(P) andalso P =/= []) of
                        true -> case (is_atom(al_car(P)) andalso
                            ((string:lowercase(al_str(al_car(P))) =:= "quote") orelse
                                (string:lowercase(al_str(al_car(P))) =:= "__xa_vec_lit"))) of
                            true -> xac_mac_pat_lex(Rem, Lex);
                            false -> xac_mac_pat_lex(xac_mac_push_any(al_cdr(P), Rem), Lex)
                        end;
                        false -> xac_mac_pat_lex(Rem, Lex)
                    end
                end
            end
    end.

%% Shadowing set of one `match` clause pattern (bare top-level `else` binds nothing).
% local
% -spec xac_mac_clause_pat_lex(any(), xac_strset()) -> xac_strset().
xac_mac_clause_pat_lex(Pat, Lex) ->
    case (is_atom(Pat) andalso
        (not (Pat =:= nil orelse Pat =:= [])) andalso
        (string:lowercase(al_str(Pat)) =:= "else")) of
        true -> Lex;
        false -> xac_mac_pat_lex([Pat], Lex)
    end.

%% Enqueue constructor heads appearing inside `match` patterns so top-level/module ADTs are tracked.
% local
% -spec xac_mac_push_pat_ctors(list(any()), xac_strset(), list(any())) -> list(any()).
xac_mac_push_pat_ctors(Pstk, Lex, Stk) ->
    case (Pstk =:= nil orelse Pstk =:= []) of
        true -> Stk;
        false ->
            P = al_car(Pstk),
            Rem = al_cdr(Pstk),
            case (not (is_list(P) andalso P =/= [])) of
                true -> xac_mac_push_pat_ctors(Rem, Lex, Stk);
                false ->
                    Hd = al_car(P),
                    case (not is_atom(Hd)) of
                        true -> xac_mac_push_pat_ctors(Rem, Lex, Stk);
                        false ->
                            Hn = string:lowercase(al_str(Hd)),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xac_mac_push_pat_ctors(Rem, Lex, Stk);
                                false -> case ((Hn =:= "or") orelse
                                    (Hn =:= "cons") orelse
                                    (Hn =:= "list") orelse
                                    (Hn =:= "vec") orelse
                                    (Hn =:= "and") orelse
                                    (Hn =:= "as")) of
                                    true -> xac_mac_push_pat_ctors(xac_mac_push_any(al_cdr(P), Rem), Lex, Stk);
                                    false -> xac_mac_push_pat_ctors(xac_mac_push_any(al_cdr(P), Rem), Lex, al_cons(al_cons(Hd, Lex), Stk))
                                end
                            end
                    end
            end
    end.

%% Enqueue `let`/`let*`/`par-let` binding RHSs and typed-binder type annotations, returning `(vec stk blex out)`.
% local
% -spec xac_mac_scan_let_bnds(any(), xac_strset(), xac_strset(), boolean(), list(any()), xac_strlist()) -> any().
xac_mac_scan_let_bnds(Bnds, Lex, Blex, IsSt, Stk, Out) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> al_vec([Stk, Blex, Out]);
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B)))) of
                true ->
                    Lhs = al_car(B),
                    S1 = al_cons(al_cons(al_car(al_cdr(B)), case al_truthy(IsSt) of
    true -> Blex;
    false -> Lex
end), Stk),
                    Nb = xac_mac_bind_one(Lhs, Blex),
                    Out1 = case ((is_list(Lhs) andalso Lhs =/= []) andalso al_pairp(al_cdr(Lhs))) of
                        true -> xac_mac_all_syms([al_cdr(Lhs)], Out);
                        false -> Out
                    end,
                    xac_mac_scan_let_bnds(al_cdr(Bnds), Lex, Nb, IsSt, S1, Out1);
                false ->
                    Nb_1 = xac_mac_bind_one(
                        case (is_list(B) andalso B =/= []) of
                            true -> al_car(B);
                            false -> B
                        end,
                        Blex
                    ),
                    xac_mac_scan_let_bnds(al_cdr(Bnds), Lex, Nb_1, IsSt, Stk, Out)
            end
    end.

%% Enqueue parameter type annotations and refinement predicates of a `def*` or `lambda` parameter list.
% local
% -spec xac_mac_scan_param_meta(any(), xac_strset(), list(any()), xac_strlist()) -> {list(any()), xac_strlist()}.
xac_mac_scan_param_meta(Ps, Lex, Stk, Out) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> al_cons(Stk, Out);
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P))) of
                true ->
                    Out1 = xac_mac_all_syms([al_car(al_cdr(P))], Out),
                    Stk1 = case al_pairp(al_cdr(al_cdr(P))) of
                        true -> al_cons(al_cons(al_nth(2, P), Lex), Stk);
                        false -> Stk
                    end,
                    xac_mac_scan_param_meta(al_cdr(Ps), Lex, Stk1, Out1);
                false -> xac_mac_scan_param_meta(al_cdr(Ps), Lex, Stk, Out)
            end
    end.

%% Enqueue `case` clause bodies (skipping datum keys) for free-symbol scanning.
% local
% -spec xac_mac_scan_case_cls(any(), xac_strset(), list(any())) -> list(any()).
xac_mac_scan_case_cls(Cls, Lex, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xac_mac_scan_case_cls(al_cdr(Cls), Lex, xac_mac_push_lex(al_cdr(Cl), Lex, Stk));
                false -> xac_mac_scan_case_cls(al_cdr(Cls), Lex, Stk)
            end
    end.

%% Enqueue `match`/`recv-match` pattern constructors, `:after` timeouts, and arm bodies with pattern vars shadowed.
% local
% -spec xac_mac_scan_match_cls(any(), boolean(), xac_strset(), list(any())) -> list(any()).
xac_mac_scan_match_cls(Cls, Isrecv, Lex, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xac_mac_scan_match_cls(al_cdr(Cls), Isrecv, Lex, Stk);
                false ->
                    Pat = al_car(Cl),
                    Crem = al_cdr(Cl),
                    case (al_truthy(Isrecv) andalso
                        (is_list(Pat) andalso Pat =/= []) andalso
                        is_atom(al_car(Pat)) andalso
                        (string:lowercase(al_str(al_car(Pat))) =:= ":after") andalso
                        al_pairp(al_cdr(Pat))) of
                        true ->
                            xac_mac_scan_match_cls(
                                al_cdr(Cls),
                                Isrecv,
                                Lex,
                                al_cons(al_cons(al_car(al_cdr(Pat)), Lex), xac_mac_push_lex(Crem, Lex, Stk))
                            );
                        false ->
                            Nlex = xac_mac_clause_pat_lex(Pat, Lex),
                            Stk1 = xac_mac_push_pat_ctors([Pat], Lex, xac_mac_push_lex(Crem, Nlex, Stk)),
                            xac_mac_scan_match_cls(al_cdr(Cls), Isrecv, Lex, Stk1)
                    end
            end
    end.

%% Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`, `case`).
% local
% -spec xac_mac_scan_eval_syms(list(any()), xac_strlist()) -> xac_strlist().
xac_mac_scan_eval_syms(Stk, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Out;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            Lex = al_cdr(It),
            case is_atom(E) of
                true -> Sn = string:lowercase(al_str(E)),
                case maps:is_key(Sn, Lex) of
                    true -> xac_mac_scan_eval_syms(Rem, Out);
                    false -> xac_mac_scan_eval_syms(Rem, al_cons(Sn, Out))
                end;
                false -> case (not (is_list(E) andalso E =/= [])) of
                    true -> xac_mac_scan_eval_syms(Rem, Out);
                    false -> case (not is_atom(al_car(E))) of
                        true -> xac_mac_scan_eval_syms(xac_mac_push_lex(E, Lex, Rem), Out);
                        false -> Hd = al_car(E),
                        Args = al_cdr(E),
                        Hn = string:lowercase(al_str(al_car(E))),
                        case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                            true -> xac_mac_scan_eval_syms(Rem, Out);
                            false -> case ((Hn =:= "quasiquote") andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                al_null(al_cdr(Args))) of
                                true -> xac_mac_scan_eval_syms(xac_mac_push_qq_unq([al_cons(al_car(Args), 0)], Lex, Rem), Out);
                                false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                    (is_list(Args) andalso Args =/= [])) of
                                    true -> Pr = xac_mac_scan_let_bnds(al_car(Args), Lex, Lex, (Hn =:= "let*"), Rem, Out),
                                    xac_mac_scan_eval_syms(xac_mac_push_lex(al_cdr(Args), al_at(Pr, 1), al_at(Pr, 0)), al_at(Pr, 2));
                                    false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso
                                        (is_list(Args) andalso Args =/= []) andalso
                                        al_pairp(al_cdr(Args))) of
                                        true -> Nlex = xac_mac_bind_ps(al_car(Args), Lex),
                                        xac_mac_scan_eval_syms(
                                            al_cons(al_cons(al_car(al_cdr(Args)), Lex), xac_mac_push_lex(al_cdr(al_cdr(Args)), Nlex, Rem)),
                                            Out
                                        );
                                        false -> case ((Hn =:= "lambda") andalso (is_list(Args) andalso Args =/= [])) of
                                            true -> Nlex_1 = xac_mac_bind_ps(al_car(Args), Lex),
                                            Pm = xac_mac_scan_param_meta(al_car(Args), Nlex_1, Rem, Out),
                                            Aft0 = al_cdr(Args),
                                            HasRet = case (is_list(Aft0) andalso Aft0 =/= []) of
                                                true ->
                                                    case al_truthy(xac_arrow_sym_p(al_car(Aft0))) of
                                                        true ->
                                                            al_pairp(al_cdr(Aft0));
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end,
                                            Out1 = case al_truthy(HasRet) of
                                                true -> xac_mac_all_syms([al_car(al_cdr(Aft0))], al_cdr(Pm));
                                                false -> al_cdr(Pm)
                                            end,
                                            Stk1 = case (al_truthy(HasRet) andalso
                                                al_pairp(al_car(al_cdr(Aft0))) andalso
                                                al_pairp(al_cdr(al_car(al_cdr(Aft0))))) of
                                                true -> al_cons(al_cons(al_car(al_cdr(al_car(al_cdr(Aft0)))), al_put(Nlex_1, "result", true)), al_car(Pm));
                                                false -> al_car(Pm)
                                            end,
                                            Aft1 = case al_truthy(HasRet) of
                                                true -> al_cdr(al_cdr(Aft0));
                                                false -> Aft0
                                            end,
                                            Body = xac_skip_cap_spec(Aft1),
                                            xac_mac_scan_eval_syms(xac_mac_push_lex(Body, Nlex_1, Stk1), Out1);
                                            false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                                                true -> xac_mac_scan_eval_syms(
                                                    al_cons(al_cons(al_car(Args), Lex), xac_mac_scan_case_cls(al_cdr(Args), Lex, Rem)),
                                                    Out
                                                );
                                                false -> case ((Hn =:= "match") andalso (is_list(Args) andalso Args =/= [])) of
                                                    true -> xac_mac_scan_eval_syms(
                                                        al_cons(al_cons(al_car(Args), Lex), xac_mac_scan_match_cls(al_cdr(Args), nil, Lex, Rem)),
                                                        Out
                                                    );
                                                    false -> case (Hn =:= "recv-match") of
                                                        true -> xac_mac_scan_eval_syms(xac_mac_scan_match_cls(Args, true, Lex, Rem), Out);
                                                        false -> xac_mac_scan_eval_syms(al_cons(al_cons(Hd, Lex), xac_mac_push_lex(Args, Lex, Rem)), Out)
                                                    end
                                                end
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

%% Add lowercased symbols from an `(export ...)` or `:only (...)` list into an `xac-StrSet`.
% local
% -spec xac_mac_add_sym_list(any(), xac_strset()) -> xac_strset().
xac_mac_add_sym_list(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false ->
            S = al_car(Xs),
            xac_mac_add_sym_list(
                al_cdr(Xs),
                case (is_atom(S) andalso (not (S =:= nil orelse S =:= []))) of
                    true -> al_put(Acc, string:lowercase(al_str(S)), true);
                    false -> Acc
                end
            )
    end.

%% Collect all names defined inside one module body (used for local def sets and `(export *)` resolution).
% local
% -spec xac_mac_mod_def_set(any(), xac_strset(), xac_strset()) -> {xac_strset(), xac_strset()}.
xac_mac_mod_def_set(Body, Defs, Typs) ->
    case (not (is_list(Body) andalso Body =/= [])) of
        true -> al_cons(Defs, Typs);
        false ->
            F = al_car(Body),
            case ((not (is_list(F) andalso F =/= [])) orelse
                (not is_atom(al_car(F))) orelse
                (not al_pairp(al_cdr(F)))) of
                true -> xac_mac_mod_def_set(al_cdr(Body), Defs, Typs);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "def") orelse
                        (Hn =:= "def-") orelse
                        (Hn =:= "defun") orelse
                        (Hn =:= "defun-local") orelse
                        (Hn =:= "defmacro")) of
                        true -> Nm = xac_macro_hdr_name(al_car(al_cdr(F))),
                        xac_mac_mod_def_set(
                            al_cdr(Body),
                            case al_truthy(Nm) of
                                true -> al_put(Defs, Nm, true);
                                false -> Defs
                            end,
                            Typs
                        );
                        false -> case (Hn =:= "type") of
                            true -> Tn = xac_macro_hdr_name(al_car(al_cdr(F))),
                            xac_mac_mod_def_set(
                                al_cdr(Body),
                                case al_truthy(Tn) of
                                    true -> al_put(Defs, Tn, true);
                                    false -> Defs
                                end,
                                case al_truthy(Tn) of
                                    true -> al_put(Typs, Tn, true);
                                    false -> Typs
                                end
                            );
                            false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct")) of
                                true -> Sn = xac_macro_hdr_name(al_car(al_cdr(F))),
                                D1 = case al_truthy(Sn) of
                                    true -> al_put(al_put(al_put(Defs, Sn, true), ("make-" ++ Sn), true), (Sn ++ "-p"), true);
                                    false -> Defs
                                end,
                                D2 = case al_truthy(Sn) of
                                    true ->
                                        case xac_macro_add_struct_fields(Sn, al_cdr(al_cdr(F)), D1) of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                D1
                                        end;
                                    false -> D1
                                end,
                                xac_mac_mod_def_set(
                                    al_cdr(Body),
                                    D2,
                                    case al_truthy(Sn) of
                                        true -> al_put(Typs, Sn, true);
                                        false -> Typs
                                    end
                                );
                                false -> case (Hn =:= "data") of
                                    true -> Dn = xac_macro_hdr_name(al_car(al_cdr(F))),
                                    D1_1 = case al_truthy(Dn) of
                                        true -> al_put(al_put(Defs, Dn, true), (Dn ++ "-p"), true);
                                        false -> Defs
                                    end,
                                    Pr = case al_truthy(Dn) of
                                        true -> xac_macro_add_data_vars_ex(al_cdr(al_cdr(F)), D1_1, #{});
                                        false -> nil
                                    end,
                                    D2_1 = case al_truthy(Pr) of
                                        true -> al_car(Pr);
                                        false -> D1_1
                                    end,
                                    xac_mac_mod_def_set(
                                        al_cdr(Body),
                                        D2_1,
                                        case al_truthy(Dn) of
                                            true -> al_put(Typs, Dn, true);
                                            false -> Typs
                                        end
                                    );
                                    false -> case (Hn =:= "trait") of
                                        true -> Tn_1 = xac_macro_hdr_name(al_car(al_cdr(F))),
                                        D1_2 = case al_truthy(Tn_1) of
                                            true -> al_put(Defs, Tn_1, true);
                                            false -> Defs
                                        end,
                                        D2_2 = case al_truthy(Tn_1) of
                                            true ->
                                                case xac_macro_add_trait_methods(al_cdr(al_cdr(F)), D1_2) of
                                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                    _ ->
                                                        D1_2
                                                end;
                                            false -> D1_2
                                        end,
                                        xac_mac_mod_def_set(al_cdr(Body), D2_2, Typs);
                                        false -> xac_mac_mod_def_set(al_cdr(Body), Defs, Typs)
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Collect exported names of a dependency `(module dname ...)` form into an `xac-StrSet`.
% local
% -spec xac_mac_mod_exports(any(), xac_strset(), xac_strset()) -> xac_strset().
xac_mac_mod_exports(Body, AllDefs, Exps) ->
    case (not (is_list(Body) andalso Body =/= [])) of
        true -> Exps;
        false ->
            F = al_car(Body),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "export")) of
                true ->
                    Syms = al_cdr(F),
                    case ((is_list(Syms) andalso Syms =/= []) andalso
                        is_atom(al_car(Syms)) andalso
                        (al_str(al_car(Syms)) =:= "*")) of
                        true -> AllDefs;
                        false -> xac_mac_mod_exports(al_cdr(Body), AllDefs, xac_mac_add_sym_list(Syms, Exps))
                    end;
                false -> xac_mac_mod_exports(al_cdr(Body), AllDefs, Exps)
            end
    end.

%% Check whether an `(import mod ...)` clause is unqualified (no `:as`), returning `(cons t only-list-or-nil)` or `nil`.
% local
% -spec xac_mac_unqual_imp_opts(any(), any()) -> any().
xac_mac_unqual_imp_opts(Opts, Only) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> al_cons(true, Only);
        false -> case (not (is_list(Opts) andalso Opts =/= [])) of
            true -> nil;
            false -> case (not is_atom(al_car(Opts))) of
                true -> nil;
                false -> K = string:lowercase(al_str(al_car(Opts))),
                case (K =:= ":as") of
                    true -> nil;
                    false -> case ((K =:= ":only") andalso al_pairp(al_cdr(Opts))) of
                        true -> xac_mac_unqual_imp_opts(al_cdr(al_cdr(Opts)), al_car(al_cdr(Opts)));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Put every key from `src` into `dst`.
% local
% -spec xac_mac_union_set(xac_strlist(), xac_strset()) -> xac_strset().
xac_mac_union_set(Ks, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false -> xac_mac_union_set(al_cdr(Ks), al_put(Dst, al_car(Ks), true))
    end.

%% Index struct generated accessors/updaters into `vmap` pointing to the defining `struct` form.
% local
% -spec xac_mac_put_struct_vmap(string(), list(any()), any(), #{string() => any()}) -> #{string() => any()}.
xac_mac_put_struct_vmap(Sname, Stk, F, Vmap) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Vmap;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (X =:= nil orelse X =:= []) of
                true -> xac_mac_put_struct_vmap(Sname, Rem, F, Vmap);
                false -> case is_atom(X) of
                    true -> Fn = string:lowercase(al_str(X)),
                    xac_mac_put_struct_vmap(
                        Sname,
                        Rem,
                        F,
                        al_put(al_put(Vmap, (Sname ++ "-" ++ Fn), F), (Sname ++ "-with-" ++ Fn), F)
                    );
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> xac_mac_put_struct_vmap(Sname, [al_car(X) | al_cons(al_cdr(X), Rem)], F, Vmap);
                        false -> xac_mac_put_struct_vmap(Sname, Rem, F, Vmap)
                    end
                end
            end
    end.

%% Index data variant constructors/predicates into `vmap` pointing to the defining `data` form.
% local
% -spec xac_mac_put_data_vmap(any(), any(), #{string() => any()}) -> #{string() => any()}.
xac_mac_put_data_vmap(Vars, F, Vmap) ->
    case (not (is_list(Vars) andalso Vars =/= [])) of
        true -> Vmap;
        false ->
            V = al_car(Vars),
            Vs = case (is_list(V) andalso V =/= []) of
                true -> al_car(V);
                false -> V
            end,
            V1 = case (is_atom(Vs) andalso (not (Vs =:= nil orelse Vs =:= []))) of
                true ->
                    Vn = string:lowercase(al_str(Vs)),
                    al_put(al_put(Vmap, Vn, F), (Vn ++ "-p"), F);
                false -> Vmap
            end,
            xac_mac_put_data_vmap(al_cdr(Vars), F, V1)
    end.

%% Index target module macros, local+imported defs, pure helper value map, and type map in one body pass.
% local
% -spec xac_mac_index_target(any(), #{string() => xac_strset()}, list(any()), xac_strset(), xac_strset(), #{string() => any()}, #{string() => any()}) -> any().
xac_mac_index_target(Body, DepExps, Macs, Mset, Defs, Vmap, Tmap) ->
    case (not (is_list(Body) andalso Body =/= [])) of
        true -> al_vec([lists:reverse(Macs), Mset, Defs, Vmap, Tmap]);
        false ->
            F = al_car(Body),
            case ((not (is_list(F) andalso F =/= [])) orelse
                (not is_atom(al_car(F))) orelse
                (not al_pairp(al_cdr(F)))) of
                true -> xac_mac_index_target(al_cdr(Body), DepExps, Macs, Mset, Defs, Vmap, Tmap);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "defmacro") of
                        true -> Mn = xac_macro_hdr_name(al_car(al_cdr(F))),
                        xac_mac_index_target(
                            al_cdr(Body),
                            DepExps,
                            al_cons(F, Macs),
                            case al_truthy(Mn) of
                                true -> al_put(Mset, Mn, true);
                                false -> Mset
                            end,
                            case al_truthy(Mn) of
                                true -> al_put(Defs, Mn, true);
                                false -> Defs
                            end,
                            Vmap,
                            Tmap
                        );
                        false -> case (Hn =:= "import") of
                            true -> Dn = case is_atom(al_car(al_cdr(F))) of
                                true -> string:lowercase(al_str(al_car(al_cdr(F))));
                                false -> nil
                            end,
                            Uo = case al_truthy(Dn) of
                                true -> xac_mac_unqual_imp_opts(al_cdr(al_cdr(F)), nil);
                                false -> nil
                            end,
                            Defs1 = case (Uo =:= nil orelse Uo =:= []) of
                                true -> Defs;
                                false -> case (not al_null(al_cdr(Uo))) of
                                    true -> xac_mac_add_sym_list(al_cdr(Uo), Defs);
                                    false -> case (al_truthy(Dn) andalso maps:is_key(Dn, DepExps)) of
                                        true -> xac_mac_union_set(maps:keys(maps:get(Dn, DepExps, nil)), Defs);
                                        false -> Defs
                                    end
                                end
                            end,
                            xac_mac_index_target(al_cdr(Body), DepExps, Macs, Mset, Defs1, Vmap, Tmap);
                            false -> case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) of
                                true -> Nm = xac_macro_hdr_name(al_car(al_cdr(F))),
                                xac_mac_index_target(
                                    al_cdr(Body),
                                    DepExps,
                                    Macs,
                                    Mset,
                                    case al_truthy(Nm) of
                                        true -> al_put(Defs, Nm, true);
                                        false -> Defs
                                    end,
                                    case (al_truthy(Nm) andalso (xac_proper_list_len_loop(F, 0) >= 4)) of
                                        true -> al_put(Vmap, Nm, F);
                                        false -> Vmap
                                    end,
                                    Tmap
                                );
                                false -> case (Hn =:= "type") of
                                    true -> Tn = xac_macro_hdr_name(al_car(al_cdr(F))),
                                    xac_mac_index_target(
                                        al_cdr(Body),
                                        DepExps,
                                        Macs,
                                        Mset,
                                        case al_truthy(Tn) of
                                            true -> al_put(Defs, Tn, true);
                                            false -> Defs
                                        end,
                                        Vmap,
                                        case al_truthy(Tn) of
                                            true -> al_put(Tmap, Tn, F);
                                            false -> Tmap
                                        end
                                    );
                                    false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct")) of
                                        true -> Sn = xac_macro_hdr_name(al_car(al_cdr(F))),
                                        D1 = case al_truthy(Sn) of
                                            true -> al_put(al_put(al_put(Defs, Sn, true), ("make-" ++ Sn), true), (Sn ++ "-p"), true);
                                            false -> Defs
                                        end,
                                        D2 = case al_truthy(Sn) of
                                            true ->
                                                case xac_macro_add_struct_fields(Sn, al_cdr(al_cdr(F)), D1) of
                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                    _ ->
                                                        D1
                                                end;
                                            false -> D1
                                        end,
                                        V1 = case al_truthy(Sn) of
                                            true ->
                                                xac_mac_put_struct_vmap(
                                                    Sn,
                                                    al_cdr(al_cdr(F)),
                                                    F,
                                                    al_put(al_put(Vmap, ("make-" ++ Sn), F), (Sn ++ "-p"), F)
                                                );
                                            false -> Vmap
                                        end,
                                        xac_mac_index_target(
                                            al_cdr(Body),
                                            DepExps,
                                            Macs,
                                            Mset,
                                            D2,
                                            V1,
                                            case al_truthy(Sn) of
                                                true -> al_put(Tmap, Sn, F);
                                                false -> Tmap
                                            end
                                        );
                                        false -> case (Hn =:= "data") of
                                            true -> Dn_1 = xac_macro_hdr_name(al_car(al_cdr(F))),
                                            D1_1 = case al_truthy(Dn_1) of
                                                true -> al_put(al_put(Defs, Dn_1, true), (Dn_1 ++ "-p"), true);
                                                false -> Defs
                                            end,
                                            Pr = case al_truthy(Dn_1) of
                                                true -> xac_macro_add_data_vars_ex(al_cdr(al_cdr(F)), D1_1, #{});
                                                false -> nil
                                            end,
                                            D2_1 = case al_truthy(Pr) of
                                                true -> al_car(Pr);
                                                false -> D1_1
                                            end,
                                            V1_1 = case al_truthy(Dn_1) of
                                                true -> xac_mac_put_data_vmap(al_cdr(al_cdr(F)), F, al_put(Vmap, (Dn_1 ++ "-p"), F));
                                                false -> Vmap
                                            end,
                                            xac_mac_index_target(
                                                al_cdr(Body),
                                                DepExps,
                                                Macs,
                                                Mset,
                                                D2_1,
                                                V1_1,
                                                case al_truthy(Dn_1) of
                                                    true -> al_put(Tmap, Dn_1, F);
                                                    false -> Tmap
                                                end
                                            );
                                            false -> case (Hn =:= "trait") of
                                                true -> Tn_1 = xac_macro_hdr_name(al_car(al_cdr(F))),
                                                D1_2 = case al_truthy(Tn_1) of
                                                    true -> al_put(Defs, Tn_1, true);
                                                    false -> Defs
                                                end,
                                                D2_2 = case al_truthy(Tn_1) of
                                                    true ->
                                                        case xac_macro_add_trait_methods(al_cdr(al_cdr(F)), D1_2) of
                                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                            _ ->
                                                                D1_2
                                                        end;
                                                    false -> D1_2
                                                end,
                                                xac_mac_index_target(al_cdr(Body), DepExps, Macs, Mset, D2_2, Vmap, Tmap);
                                                false -> xac_mac_index_target(al_cdr(Body), DepExps, Macs, Mset, Defs, Vmap, Tmap)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Collect symbols from `all-s` that appear in `vmap` (ADT constructors) or `tmap` (local types).
% local
% -spec xac_mac_filter_local_refs(xac_strlist(), #{string() => any()}, #{string() => any()}, xac_strlist()) -> xac_strlist().
xac_mac_filter_local_refs(AllS, Vmap, Tmap, Acc) ->
    case (AllS =:= nil orelse AllS =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(AllS),
            case (maps:is_key(Nm, Tmap) orelse
                (maps:is_key(Nm, Vmap) andalso
                    al_truthy(begin
                        Hf = maps:get(Nm, Vmap, nil),
                        ((is_list(Hf) andalso Hf =/= []) andalso
                            is_atom(al_car(Hf)) andalso
                            (string:lowercase(al_str(al_car(Hf))) =:= "data"))
                    end))) of
                true -> xac_mac_filter_local_refs(al_cdr(AllS), Vmap, Tmap, al_cons(Nm, Acc));
                false -> xac_mac_filter_local_refs(al_cdr(AllS), Vmap, Tmap, Acc)
            end
    end.

%% Test whether any symbol in `xs` is present in `sset`.
% local
% -spec xac_mac_any_in_set_p(xac_strlist(), xac_strset()) -> boolean().
xac_mac_any_in_set_p(Xs, Sset) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Xs), Sset) of
            true -> true;
            false -> xac_mac_any_in_set_p(al_cdr(Xs), Sset)
        end
    end.

%% Check whether any `defmacro` in `macs` is multi-wave (evaluates another module macro or mentions `defmacro`).
% local
% -spec xac_mac_any_multi_wave_p(list(any()), xac_strset()) -> boolean().
xac_mac_any_multi_wave_p(Macs, Mset) ->
    case (Macs =:= nil orelse Macs =:= []) of
        true -> nil;
        false ->
            Mf = al_car(Macs),
            case (xac_proper_list_len_loop(Mf, 0) < 4) of
                true -> true;
                false ->
                    Ps = al_nth(2, Mf),
                    Body = al_cdr(al_cdr(al_cdr(Mf))),
                    Mlex = xac_mac_bind_ps(Ps, #{}),
                    Esyms = xac_mac_scan_eval_syms(xac_mac_push_lex(Body, Mlex, nil), nil),
                    AllS = xac_mac_all_syms([Body], nil),
                    case (al_truthy(xac_mac_any_in_set_p(Esyms, Mset)) orelse
                        al_truthy(xac_str_list_contains_p(AllS, "defmacro"))) of
                        true -> true;
                        false -> xac_mac_any_multi_wave_p(al_cdr(Macs), Mset)
                    end
            end
    end.

%% Extract all compile-time referenced symbols (evaluated body, param/return types & refinements) of a module helper form.
%% When `multi-wave` is true, include all symbols in the helper body so quoted Wave-2 code cannot bypass conflict checks.
% local
% -spec xac_mac_helper_syms(any(), #{string() => any()}, #{string() => any()}, boolean()) -> xac_strlist().
xac_mac_helper_syms(Hf, Vmap, Tmap, MultiWave) ->
    Hhd = string:lowercase(al_str(al_car(Hf))),
    case ((Hhd =:= "struct") orelse
        (Hhd =:= "defstruct") orelse
        (Hhd =:= "data") orelse
        (Hhd =:= "type")) of
        true -> xac_mac_all_syms([al_cdr(al_cdr(Hf))], nil);
        false -> case (((Hhd =:= "def") orelse
                (Hhd =:= "defun") orelse
                (Hhd =:= "def-") orelse
                (Hhd =:= "defun-local")) andalso
            (xac_proper_list_len_loop(Hf, 0) >= 4)) of
            true -> Ps = al_nth(2, Hf),
            Hlex = xac_mac_bind_ps(Ps, #{}),
            Pm = xac_mac_scan_param_meta(Ps, Hlex, nil, nil),
            Rest0 = al_cdr(al_cdr(al_cdr(Hf))),
            HasRet = case (is_list(Rest0) andalso Rest0 =/= []) of
                true ->
                    case al_truthy(xac_arrow_sym_p(al_car(Rest0))) of
                        true ->
                            al_pairp(al_cdr(Rest0));
                        false -> nil
                    end;
                false -> nil
            end,
            Out1 = case al_truthy(HasRet) of
                true -> xac_mac_all_syms([al_car(al_cdr(Rest0))], al_cdr(Pm));
                false -> al_cdr(Pm)
            end,
            Stk1 = case (al_truthy(HasRet) andalso
                al_pairp(al_car(al_cdr(Rest0))) andalso
                al_pairp(al_cdr(al_car(al_cdr(Rest0))))) of
                true -> al_cons(al_cons(al_car(al_cdr(al_car(al_cdr(Rest0)))), al_put(Hlex, "result", true)), al_car(Pm));
                false -> al_car(Pm)
            end,
            Rest1 = case al_truthy(HasRet) of
                true -> al_cdr(al_cdr(Rest0));
                false -> Rest0
            end,
            Hbody = xac_skip_cap_spec(Rest1),
            Es = xac_mac_scan_eval_syms(xac_mac_push_lex(Hbody, Hlex, Stk1), Out1),
            AllB = xac_mac_all_syms([Hbody], nil),
            case al_truthy(MultiWave) of
                true -> (AllB ++ Es);
                false -> xac_mac_filter_local_refs(AllB, Vmap, Tmap, Es)
            end;
            false -> nil
        end
    end.

%% Collect initial compile-time symbol roots from all `defmacro` bodies in `macs`.
% local
% -spec xac_mac_macro_roots(list(any()), #{string() => any()}, #{string() => any()}, boolean(), xac_strlist()) -> xac_strlist().
xac_mac_macro_roots(Macs, Vmap, Tmap, MultiWave, Acc) ->
    case (Macs =:= nil orelse Macs =:= []) of
        true -> Acc;
        false ->
            Mf = al_car(Macs),
            case (xac_proper_list_len_loop(Mf, 0) < 4) of
                true -> xac_mac_macro_roots(al_cdr(Macs), Vmap, Tmap, MultiWave, xac_mac_all_syms([Mf], Acc));
                false ->
                    Ps = al_nth(2, Mf),
                    Body = al_cdr(al_cdr(al_cdr(Mf))),
                    Mlex = xac_mac_bind_ps(Ps, #{}),
                    Esyms = xac_mac_scan_eval_syms(xac_mac_push_lex(Body, Mlex, nil), nil),
                    AllS = xac_mac_all_syms([Body], nil),
                    Acc1 = case al_truthy(MultiWave) of
                        true -> (AllS ++ Acc);
                        false -> xac_mac_filter_local_refs(AllS, Vmap, Tmap, (Esyms ++ Acc))
                    end,
                    xac_mac_macro_roots(al_cdr(Macs), Vmap, Tmap, MultiWave, Acc1)
            end
    end.

%% Follow reachable module-internal macro helpers and return true iff any genuinely free compile-time symbol hits
%% `amb-all`; if a reachable helper calls another module macro (indirect multi-wave), restart conservatively.
% local
% -spec xac_mac_reach_conflict_loop(xac_strlist(), list(any()), xac_strset(), xac_strset(), #{string() => any()}, #{string() => any()}, xac_strset(), boolean(), xac_strset()) -> boolean().
xac_mac_reach_conflict_loop(Todo, Macs, Mset, MDefs, Vmap, Tmap, AmbAll, MultiWave, Seen) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> nil;
        false ->
            Nm = al_car(Todo),
            Rem = al_cdr(Todo),
            case ((string_find(Nm, "/", 0) >= 0) orelse maps:is_key(Nm, Seen)) of
                true -> xac_mac_reach_conflict_loop(Rem, Macs, Mset, MDefs, Vmap, Tmap, AmbAll, MultiWave, Seen);
                false -> case ((not al_truthy(MultiWave)) andalso maps:is_key(Nm, Mset)) of
                    true -> xac_mac_reach_conflict_loop(
                        xac_mac_macro_roots(Macs, Vmap, Tmap, true, nil),
                        Macs,
                        Mset,
                        MDefs,
                        Vmap,
                        Tmap,
                        AmbAll,
                        true,
                        #{}
                    );
                    false -> case (not maps:is_key(Nm, MDefs)) of
                        true -> case maps:is_key(Nm, AmbAll) of
                            true -> true;
                            false ->
                                xac_mac_reach_conflict_loop(
                                    Rem,
                                    Macs,
                                    Mset,
                                    MDefs,
                                    Vmap,
                                    Tmap,
                                    AmbAll,
                                    MultiWave,
                                    al_put(Seen, Nm, true)
                                )
                        end;
                        false -> S1 = al_put(Seen, Nm, true),
                        T1 = case maps:is_key(Nm, Vmap) of
                            true -> (xac_mac_helper_syms(maps:get(Nm, Vmap, nil), Vmap, Tmap, MultiWave) ++ Rem);
                            false -> Rem
                        end,
                        T2 = case maps:is_key(Nm, Tmap) of
                            true -> (xac_mac_helper_syms(maps:get(Nm, Tmap, nil), Vmap, Tmap, MultiWave) ++ T1);
                            false -> T1
                        end,
                        xac_mac_reach_conflict_loop(T2, Macs, Mset, MDefs, Vmap, Tmap, AmbAll, MultiWave, S1)
                    end
                end
            end
    end.

%% Check whether any `(struct ...)`/`(defstruct ...)` field spec in `body` references an ambient type not defined locally.
% local
% -spec xac_mac_struct_type_conflict_p(any(), xac_strset(), xac_strset()) -> boolean().
xac_mac_struct_type_conflict_p(Body, LocalTyps, AmbTyps) ->
    case (not (is_list(Body) andalso Body =/= [])) of
        true -> nil;
        false ->
            F = al_car(Body),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                al_truthy(begin
                    Hn = string:lowercase(al_str(al_car(F))),
                    ((Hn =:= "struct") orelse (Hn =:= "defstruct"))
                end) andalso
                al_pairp(al_cdr(F))) of
                true ->
                    Syms = xac_mac_all_syms([al_cdr(al_cdr(F))], nil),
                    case al_truthy(xac_mac_any_outside_p(Syms, LocalTyps, AmbTyps)) of
                        true -> true;
                        false -> xac_mac_struct_type_conflict_p(al_cdr(Body), LocalTyps, AmbTyps)
                    end;
                false -> xac_mac_struct_type_conflict_p(al_cdr(Body), LocalTyps, AmbTyps)
            end
    end.

%% Return true iff any symbol in `syms` is in `target` and NOT in `local`.
% local
% -spec xac_mac_any_outside_p(xac_strlist(), xac_strset(), xac_strset()) -> boolean().
xac_mac_any_outside_p(Syms, Local, Target) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> nil;
        false ->
            S = al_car(Syms),
            case (maps:is_key(S, Target) andalso (not maps:is_key(S, Local))) of
                true -> true;
                false -> xac_mac_any_outside_p(al_cdr(Syms), Local, Target)
            end
    end.

%% Check whether any `match`/`recv-match` pattern in `stk` mentions an ambient nullary ADT variant not defined in `m-defs`.
% local
% -spec xac_mac_match_nullary_conflict_p(list(any()), xac_strset(), xac_strset()) -> boolean().
xac_mac_match_nullary_conflict_p(Stk, MDefs, AmbNulls) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(X) andalso X =/= [])) of
                true -> xac_mac_match_nullary_conflict_p(Rem, MDefs, AmbNulls);
                false ->
                    Hd = al_car(X),
                    case (is_atom(Hd) andalso
                        al_truthy(begin
                            Hn = string:lowercase(al_str(Hd)),
                            ((Hn =:= "match") orelse (Hn =:= "recv-match"))
                        end)) of
                        true ->
                            Cls = case (string:lowercase(al_str(Hd)) =:= "match") of
                                true ->
                                    case al_pairp(al_cdr(X)) of
                                        true -> al_cdr(al_cdr(X));
                                        false -> nil
                                    end;
                                false -> al_cdr(X)
                            end,
                            case al_truthy(xac_mac_match_cls_nullary_p(Cls, MDefs, AmbNulls)) of
                                true -> true;
                                false -> xac_mac_match_nullary_conflict_p(xac_mac_push_any(al_cdr(X), Rem), MDefs, AmbNulls)
                            end;
                        false -> xac_mac_match_nullary_conflict_p([Hd | al_cons(al_cdr(X), Rem)], MDefs, AmbNulls)
                    end
            end
    end.

%% Check clause heads of one `match`/`recv-match` against `amb-nulls` (ignoring local defs).
% local
% -spec xac_mac_match_cls_nullary_p(any(), xac_strset(), xac_strset()) -> boolean().
xac_mac_match_cls_nullary_p(Cls, MDefs, AmbNulls) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xac_mac_any_outside_p(xac_mac_all_syms([al_car(Cl)], nil), MDefs, AmbNulls))) of
                true -> true;
                false -> xac_mac_match_cls_nullary_p(al_cdr(Cls), MDefs, AmbNulls)
            end
    end.

%% Validate `(dep_1 ... dep_k target)`, check ambient type conflicts on deps, and collect `dep-exps`; returns `(cons target dep-exps)` or `nil`.
% local
% -spec xac_mac_scan_input_mods(any(), xac_strset(), #{string() => xac_strset()}) -> any().
xac_mac_scan_input_mods(Forms, AmbTyps, DepExps) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false ->
            M = al_car(Forms),
            Rest = al_cdr(Forms),
            case ((not (is_list(M) andalso M =/= [])) orelse
                (not is_atom(al_car(M))) orelse
                (not (string:lowercase(al_str(al_car(M))) =:= "module")) orelse
                (not al_pairp(al_cdr(M))) orelse
                (not is_atom(al_car(al_cdr(M))))) of
                true -> nil;
                false ->
                    Body = al_cdr(al_cdr(M)),
                    Dt = xac_mac_mod_def_set(Body, #{}, #{}),
                    case ((al_len(AmbTyps) > 0) andalso
                        al_truthy(xac_mac_struct_type_conflict_p(Body, al_cdr(Dt), AmbTyps))) of
                        true -> nil;
                        false -> case (Rest =:= nil orelse Rest =:= []) of
                            true -> al_cons(M, DepExps);
                            false -> Dname = string:lowercase(al_str(al_car(al_cdr(M)))),
                            Exps = xac_mac_mod_exports(Body, al_car(Dt), #{}),
                            xac_mac_scan_input_mods(Rest, AmbTyps, al_put(DepExps, Dname, Exps))
                        end
                    end
            end
    end.

%% Return true if `input` fails to parse or its compile-time macro scope, struct field types, or match patterns
%% can observe any ambient top-level declaration in `amb = (vec amb-all amb-types amb-nullaries)`.
% local
% -spec xac_macro_input_conflicts_p(string(), any()) -> boolean().
xac_macro_input_conflicts_p(Input, Amb) ->
    AmbAll = al_at(Amb, 0),
    AmbTyps = al_at(Amb, 1),
    AmbNulls = al_at(Amb, 2),
    case (al_len(AmbAll) =:= 0) of
        true -> nil;
        false ->
            R = xac_parse_lisp(Input),
            case (not al_truthy(al_car(R))) of
                true -> true;
                false ->
                    Scanned = xac_mac_scan_input_mods(al_cdr(R), AmbTyps, #{}),
                    case (Scanned =:= nil orelse Scanned =:= []) of
                        true -> true;
                        false ->
                            Target = al_car(Scanned),
                            DepExps = al_cdr(Scanned),
                            Body = al_cdr(al_cdr(Target)),
                            Idx = xac_mac_index_target(Body, DepExps, nil, #{}, #{}, #{}, #{}),
                            Macs = al_at(Idx, 0),
                            Mset = al_at(Idx, 1),
                            MDefs = al_at(Idx, 2),
                            Vmap = al_at(Idx, 3),
                            Tmap = al_at(Idx, 4),
                            case case (al_len(AmbNulls) > 0) of
                                true ->
                                    xac_mac_match_nullary_conflict_p(Body, MDefs, AmbNulls);
                                false -> nil
                            end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    begin
                                        Mw = xac_mac_any_multi_wave_p(Macs, Mset),
                                        Roots = xac_mac_macro_roots(Macs, Vmap, Tmap, Mw, nil),
                                        xac_mac_reach_conflict_loop(Roots, Macs, Mset, MDefs, Vmap, Tmap, AmbAll, Mw, #{})
                                    end
                            end
                    end
            end
    end.

%% Order a target's clean dependency closure by its own imports, independent of the caller's DFS order.
%% Pending names visit dependencies; pending source pairs finish visits. Ambient-bypassed deps return `'conflict`.
% local
% -spec xac_macro_deps_loop(list(any()), #{string() => any()}, xac_strset(), xac_strset(), list(xac_strpair())) -> xac_tagged(any()).
xac_macro_deps_loop(Pending, CleanDeps, ConflictDeps, Seen, Acc) ->
    case (Pending =:= nil orelse Pending =:= []) of
        true -> al_cons(ok, lists:reverse(Acc));
        false ->
            Item = al_car(Pending),
            Rest = al_cdr(Pending),
            case (is_list(Item) andalso Item =/= []) of
                true -> xac_macro_deps_loop(Rest, CleanDeps, ConflictDeps, Seen, al_cons(Item, Acc));
                false -> case maps:is_key(Item, Seen) of
                    true -> xac_macro_deps_loop(Rest, CleanDeps, ConflictDeps, Seen, Acc);
                    false -> case maps:is_key(Item, ConflictDeps) of
                        true -> [conflict];
                        false -> case maps:is_key(Item, CleanDeps) of
                            true -> Dep = maps:get(Item, CleanDeps, nil),
                            xac_macro_deps_loop(
                                (al_at(Dep, 1) ++ al_cons(al_at(Dep, 0), Rest)),
                                CleanDeps,
                                ConflictDeps,
                                al_put(Seen, Item, true),
                                Acc
                            );
                            false -> [miss]
                        end
                    end
                end
            end
    end.

%% Build the exact compiler input, return `'conflict` if a dependency was bypassed for caller shadowing, or `nil` if uncached.
% local
% -spec xac_macro_module_input(any(), #{string() => any()}, xac_strset()) -> any().
xac_macro_module_input(Part, CleanDeps, ConflictDeps) ->
    case al_truthy(al_at(Part, 3)) of
        true ->
            Imports = al_at(Part, 2),
            Pair = al_at(Part, 0),
            case (Imports =:= nil orelse Imports =:= []) of
                true -> al_cdr(Pair);
                false ->
                    Deps = xac_macro_deps_loop(Imports, CleanDeps, ConflictDeps, #{}, nil),
                    case (al_car(Deps) =:= ok) of
                        true -> xac_concat_pair_contents_loop((al_cdr(Deps) ++ [Pair]), nil);
                        false -> case (al_car(Deps) =:= conflict) of
                            true -> conflict;
                            false -> nil
                        end
                    end
            end;
        false -> nil
    end.

%% Only a single macro-free module with the target name can replace one source pair in the bundle.
% local
% -spec xac_macro_module_output_p(string(), string()) -> boolean().
xac_macro_module_output_p(Out, Name) ->
    case (not al_truthy(xac_may_have_defmacro_p(Out))) of
        true ->
            begin
                R = xac_parse_lisp(Out),
                Forms = al_cdr(R),
                Form = case (is_list(Forms) andalso Forms =/= []) of
                    true -> al_car(Forms);
                    false -> nil
                end,
                case al_truthy(al_car(R)) of
                    true ->
                        ((is_list(Form) andalso Form =/= []) andalso
                            al_null(al_cdr(Forms)) andalso
                            (al_car(Form) =:= module) andalso
                            al_pairp(al_cdr(Form)) andalso
                            is_atom(al_car(al_cdr(Form))) andalso
                            (al_str(al_car(al_cdr(Form))) =:= Name) andalso
                            (xac_proper_list_len_loop(Form, 0) >= 2));
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Cache only the expanded target. Keep its raw text when the closure is incomplete or expansion is rejected.
% local
% !caps: (!fs !exec !try)
% -spec xac_macro_module(any(), any(), string(), any(), string()) -> string().
xac_macro_module(Runner, Ctx, Src, Input, Name) ->
    Entry = case al_truthy(Input) of
        true -> xac_macro_entry(Ctx, "mod", xac_macro_key(Ctx, "mod", Input));
        false -> nil
    end,
    Hit = case al_truthy(Entry) of
        true -> xac_macro_read(Entry);
        false -> nil
    end,
    case is_list(Hit) of
        true -> Hit;
        false ->
            Skip = xac_macro_entry(
                Ctx,
                "skip",
                xac_macro_key(
                    Ctx,
                    "skip",
                    case al_truthy(Input) of
                        true -> Input;
                        false -> Src
                    end
                )
            ),
            case (xac_macro_read(Skip) =:= "skip") of
                true -> Src;
                false -> case (Input =:= nil orelse Input =:= []) of
                    true -> xac_macro_publish(Ctx, Skip, "skip"),
                    Src;
                    false -> R = xac_macro_run_snapshot(Runner, "xa-expand-module-private-macros-source", Input),
                    Rc = al_nth(0, R),
                    Out = al_nth(1, R),
                    case ((Rc =:= 0) andalso al_truthy(xac_macro_module_output_p(Out, Name))) of
                        true ->
                            xac_macro_publish(Ctx, Entry, Out),
                            Out;
                        false ->
                            Msg = (Out ++ al_nth(2, R)),
                            case ((Rc =:= 0) orelse
                                (string_find(Msg, "NOT_PRIVATE_MODULE:", 0) >= 0) orelse
                                (string_find(Msg, "Unknown exported function", 0) >= 0)) of
                                true -> xac_macro_publish(Ctx, Skip, "skip");
                                false -> nil
                            end,
                            Src
                    end
                end
            end
    end.

%% Preserve bundle order and index preceding macro-free modules, bypassing Tier 1 without publishing `skip_` when
%% caller top-level names overlap free compile-time references of the target's macros or its type/pattern scopes.
% local
% !caps: (!fs !exec !try)
% -spec xac_macro_modules_loop(any(), any(), list(any()), any(), #{string() => any()}, xac_strset(), list(xac_strpair())) -> list(xac_strpair()).
xac_macro_modules_loop(Runner, Ctx, Parts, Amb, CleanDeps, ConflictDeps, Acc) ->
    Part = al_car(Parts),
    Item = al_at(Part, 0),
    case al_null(al_cdr(Parts)) of
        true -> lists:reverse(al_cons(Item, Acc));
        false ->
            Src = al_cdr(Item),
            HasMac = xac_may_have_defmacro_p(Src),
            Input = case al_truthy(HasMac) of
                true -> xac_macro_module_input(Part, CleanDeps, ConflictDeps);
                false -> nil
            end,
            Conflict = case al_truthy(HasMac) of
                true ->
                    case (Input =:= conflict) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case is_list(Input) of true -> xac_macro_input_conflicts_p(Input, Amb); false -> nil end
                    end;
                false -> nil
            end,
            Next = case (not al_truthy(HasMac)) of
                true -> Item;
                false -> case al_truthy(Conflict) of
                    true -> Item;
                    false -> al_cons(al_car(Item), xac_macro_module(Runner, Ctx, Src, Input, al_at(Part, 1)))
                end
            end,
            Cdeps = case (al_truthy(Conflict) andalso is_list(al_at(Part, 1))) of
                true -> al_put(ConflictDeps, al_at(Part, 1), true);
                false -> ConflictDeps
            end,
            Clean = case (al_truthy(al_at(Part, 3)) andalso al_null(xac_may_have_defmacro_p(al_cdr(Next)))) of
                true -> al_put(CleanDeps, al_at(Part, 1), al_vec([Next, al_at(Part, 2)]));
                false -> CleanDeps
            end,
            xac_macro_modules_loop(Runner, Ctx, al_cdr(Parts), Amb, Clean, Cdeps, al_cons(Next, Acc))
    end.

%% Materialize imports and carry one cache context through both expansion tiers.
% local
% !caps: (!fs !exec !try)
% -spec xac_prepare_bundled_file_ex(xac_opts(), string(), boolean(), string(), any()) -> xac_tagged(any()).
xac_prepare_bundled_file_ex(Opts, EntryPath, LibOk, SelfDir, Runner) ->
    Dres = xac_resolve_entry_deps_info(Opts, EntryPath, LibOk),
    case (al_car(Dres) =:= err) of
        true -> Dres;
        false -> case (al_car(Dres) =:= direct) of
            true -> al_cons(direct, EntryPath);
            false -> Resolved = al_cdr(Dres),
            Pairs = xac_dep_source_pairs(Resolved, nil),
            MacRunner = case (al_truthy(xac_macro_cache_enabled_p(Opts)) andalso al_truthy(xac_macro_pairs_p(Pairs))) of
                true ->
                    case al_truthy(Runner) of
                        true -> Runner;
                        false ->
                            R = xac_resolve_compiler(Opts, SelfDir),
                            case al_truthy(al_car(R)) of
                                true -> al_cons(nil, al_cdr(R));
                                false -> nil
                            end
                    end;
                false -> nil
            end,
            Ctx = case al_truthy(MacRunner) of
                true -> xac_macro_context(Opts, al_cdr(MacRunner));
                false -> nil
            end,
            Amb = case al_truthy(Ctx) of
                true -> xac_macro_ambient_scope(Resolved, #{}, #{}, #{});
                false -> nil
            end,
            Parts = case al_truthy(Amb) of
                true -> xac_macro_modules_loop(MacRunner, Ctx, Resolved, Amb, #{}, #{}, nil);
                false -> Pairs
            end,
            Src = xac_concat_pair_contents_loop(Parts, nil),
            xac_let_ok_with(
                e(al_cons(err, e)),
                (stage(xac_stage_source(Src)))(),
                [[bundled | al_cons(al_vec([stage, Ctx, MacRunner]), al_cdr(stage))]]
            )
        end
    end.

%% Return a self-contained entry directly or snapshot resolved imports for source tooling.
% !caps: (!fs !exec !try)
% -spec xac_prepare_bundled_file(xac_opts(), string(), string()) -> xac_tagged(any()).
xac_prepare_bundled_file(Opts, EntryPath, SelfDir) ->
    xac_prepare_bundled_file_ex(Opts, EntryPath, nil, SelfDir, nil).

%% Release only the staging snapshot, not the cache context or any of its entries.
% !caps: (!fs !exec !try)
% -spec xac_cleanup_bundle(any()) -> any().
xac_cleanup_bundle(Bpair) ->
    case al_truthy(Bpair) of
        true -> xac_cleanup_source_stage(al_at(al_car(Bpair), 0));
        false -> nil
    end.

%% Return the length of a proper list, or -1 if the list is dotted/improper.
% -spec xac_proper_list_len_loop(any(), integer()) -> integer().
xac_proper_list_len_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xac_proper_list_len_loop(al_cdr(Xs), al_wrap((Acc + 1)));
            false -> -1
        end
    end.

%% Test whether an AST node is a symbol beginning with '!' (capability annotation).
% -spec xac_bang_sym_p(any()) -> boolean().
xac_bang_sym_p(X) ->
    case is_atom(X) of
        true ->
            begin
                S = al_str(X),
                ((al_len(S) > 0) andalso (al_at(S, 0) =:= 33))
            end;
        false -> nil
    end.

%% Lowercase a symbol name and strip a leading '!' if present.
% -spec xac_unbang_str(atom()) -> string().
xac_unbang_str(Sym) ->
    S = string:lowercase(al_str(Sym)),
    case ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)) of
        true -> al_sub(S, 1, al_len(S));
        false -> S
    end.

%% Test whether an AST node is the return-type arrow symbol '->'.
% -spec xac_arrow_sym_p(any()) -> boolean().
xac_arrow_sym_p(X) ->
    (is_atom(X) andalso (string:lowercase(al_str(X)) =:= "->")).

%% Check whether a lowercased capability name (including 'dyn') is recognized in function signatures.
% -spec xac_valid_cap_name_p(string()) -> boolean().
xac_valid_cap_name_p(Low) ->
    ((Low =:= "io") orelse
        (Low =:= "fs-ro") orelse
        (Low =:= "fs-rw") orelse
        (Low =:= "fs") orelse
        (Low =:= "net") orelse
        (Low =:= "exec") orelse
        (Low =:= "actors") orelse
        (Low =:= "jit") orelse
        (Low =:= "try") orelse
        (Low =:= "dyn")).

%% Check whether an AST node is a valid '!cap' capability symbol.
% -spec xac_valid_cap_sym_p(any()) -> boolean().
xac_valid_cap_sym_p(X) ->
    case al_truthy(xac_bang_sym_p(X)) of
        true ->
            xac_valid_cap_name_p(xac_unbang_str(X));
        false -> nil
    end.

%% Check whether an AST node is a non-empty proper list of valid '!cap' capability symbols.
% -spec xac_valid_cap_list_p(any()) -> boolean().
xac_valid_cap_list_p(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (not (is_list(Xs) andalso Xs =/= []))) of
        true -> nil;
        false -> case al_null(al_cdr(Xs)) of
            true -> xac_valid_cap_sym_p(al_car(Xs));
            false -> case al_truthy(xac_valid_cap_sym_p(al_car(Xs))) of
                true ->
                    xac_valid_cap_list_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% Test whether an AST node is a valid capability annotation (single '!cap' or list of them).
% -spec xac_cap_form_p(any()) -> boolean().
xac_cap_form_p(X) ->
    case xac_valid_cap_sym_p(X) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xac_valid_cap_list_p(X)
    end.

%% Skip an optional leading capability annotation before a function's contract/body forms.
% -spec xac_skip_cap_spec(any()) -> any().
xac_skip_cap_spec(Forms) ->
    case ((is_list(Forms) andalso Forms =/= []) andalso
        al_truthy(xac_cap_form_p(al_car(Forms))) andalso
        al_pairp(al_cdr(Forms))) of
        true -> al_cdr(Forms);
        false -> Forms
    end.

%% Check whether a symbol names a built-in primitive or container type in contract/refinement scanning.
% -spec xac_known_prim_type_p(any()) -> boolean().
xac_known_prim_type_p(Sym) ->
    case (not is_atom(Sym)) of
        true -> nil;
        false ->
            S = xac_unbang_str(Sym),
            ((S =:= "i64") orelse
                (S =:= "int") orelse
                (S =:= "integer") orelse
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
                (S =:= "any") orelse
                (S =:= "val") orelse
                (S =:= "list") orelse
                (S =:= "pair") orelse
                (S =:= "fn") orelse
                (S =:= "function") orelse
                (S =:= "values") orelse
                (S =:= "struct") orelse
                (S =:= "future"))
    end.

%% Count the number of type parameters declared on a struct or ADT header form.
% -spec xac_tparam_cnt(any()) -> integer().
xac_tparam_cnt(Hdr) ->
    case is_atom(Hdr) of
        true -> 0;
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr)) andalso al_pairp(al_cdr(Hdr))) of
            true -> N = xac_proper_list_len_loop(al_cdr(Hdr), 0),
            case (N > 0) of
                true -> N;
                false -> 0
            end;
            false -> 0
        end
    end.

%% Extract the lowercased type name from a struct/data header symbol or parameterized list.
% -spec xac_type_hdr_name(any()) -> any().
xac_type_hdr_name(Hdr) ->
    case is_atom(Hdr) of
        true -> string:lowercase(al_str(Hdr));
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
            true -> string:lowercase(al_str(al_car(Hdr)));
            false -> nil
        end
    end.

%% Find the index of the final '/' byte in a string, scanning forward.
% -spec xac_last_slash_idx(string(), integer(), integer()) -> integer().
xac_last_slash_idx(S, I, Last) ->
    case (I >= al_len(S)) of
        true -> Last;
        false ->
            xac_last_slash_idx(
                S,
                al_wrap((I + 1)),
                case (al_at(S, I) =:= 47) of
                    true -> I;
                    false -> Last
                end
            )
    end.

%% Parse optional :as alias and :only symbol-list clauses from an (import ...) form.
% -spec xac_parse_imp_alias_only(any(), any(), list(any()), boolean()) -> list(any()).
xac_parse_imp_alias_only(Opts, Alias, Onlys, HasOnly) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> al_vec([Alias, Onlys, HasOnly]);
        false -> case (not (is_list(Opts) andalso Opts =/= [])) of
            true -> al_vec([Alias, Onlys, HasOnly]);
            false -> Kw = al_car(Opts),
            case (is_atom(Kw) andalso al_pairp(al_cdr(Opts))) of
                true ->
                    Ks = string:lowercase(al_str(Kw)),
                    case (Ks =:= ":as") of
                        true -> Al = case is_atom(al_car(al_cdr(Opts))) of
                            true -> string:lowercase(al_str(al_car(al_cdr(Opts))));
                            false -> Alias
                        end,
                        xac_parse_imp_alias_only(al_cdr(al_cdr(Opts)), Al, Onlys, HasOnly);
                        false -> case (Ks =:= ":only") of
                            true -> Ol = case (xac_proper_list_len_loop(al_car(al_cdr(Opts)), 0) >= 0) of
                                true -> al_car(al_cdr(Opts));
                                false -> Onlys
                            end,
                            xac_parse_imp_alias_only(al_cdr(al_cdr(Opts)), Alias, Ol, true);
                            false -> al_vec([Alias, Onlys, HasOnly])
                        end
                    end;
                false -> al_vec([Alias, Onlys, HasOnly])
            end
        end
    end.

%% Bind imported module type arities into the active type map under qualified and/or unqualified names.
% -spec xac_bind_imported_tkeys(xac_strlist(), string(), any(), boolean(), xac_strintmap()) -> xac_strintmap().
xac_bind_imported_tkeys(Keys, Tm, Pfx, Unqual, Tmap) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Tmap;
        false ->
            K = al_car(Keys),
            Ar = maps:get((Tm ++ "/" ++ K), Tmap, nil),
            case (Ar =:= nil orelse Ar =:= []) of
                true -> xac_bind_imported_tkeys(al_cdr(Keys), Tm, Pfx, Unqual, Tmap);
                false ->
                    T1 = case (not (Pfx =:= nil orelse Pfx =:= [])) of
                        true -> al_put(Tmap, (Pfx ++ "/" ++ K), Ar);
                        false -> Tmap
                    end,
                    T2 = case al_truthy(Unqual) of
                        true -> al_put(T1, K, Ar);
                        false -> T1
                    end,
                    xac_bind_imported_tkeys(al_cdr(Keys), Tm, Pfx, Unqual, T2)
            end
    end.

%% Collect lowercased string names from a list of symbol AST nodes.
% -spec xac_sym_names_loop(list(any()), xac_strlist()) -> xac_strlist().
xac_sym_names_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case is_atom(al_car(Xs)) of
            true -> xac_sym_names_loop(al_cdr(Xs), al_cons(string:lowercase(al_str(al_car(Xs))), Acc));
            false -> xac_sym_names_loop(al_cdr(Xs), Acc)
        end
    end.

%% Apply an (import ...) form's exported type declarations into the current scope's type map.
% -spec xac_apply_imp_types({any(), any()}, any(), xac_strintmap(), xac_opts(), xac_modtypemap()) -> xac_strintmap().
xac_apply_imp_types(F, CurMod, Tmap, Mexps, Mtyps) ->
    case (not (al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F))))) of
        true -> Tmap;
        false ->
            Tm = string:lowercase(al_str(al_car(al_cdr(F)))),
            Parsed = xac_parse_imp_alias_only(al_cdr(al_cdr(F)), nil, nil, nil),
            Al = al_at(Parsed, 0),
            Onlys = al_at(Parsed, 1),
            Hason = al_at(Parsed, 2),
            Allkeys = begin
                Mt = maps:get(Tm, Mtyps, nil),
                case (Mt =:= nil orelse Mt =:= []) of
                    true -> nil;
                    false -> maps:keys(Mt)
                end
            end,
            Keys = case al_truthy(Hason) of
                true -> xac_sym_names_loop(Onlys, nil);
                false -> Allkeys
            end,
            Pfx = case (Al =:= nil orelse Al =:= []) of
                true -> Tm;
                false -> Al
            end,
            T1 = xac_bind_imported_tkeys(Allkeys, Tm, Pfx, nil, Tmap),
            case (Al =:= nil orelse Al =:= []) of
                true -> xac_bind_imported_tkeys(Keys, Tm, nil, true, T1);
                false -> T1
            end
    end.

%% Collect struct/data/type-alias arities and imported type bindings across top-level and module forms.
% -spec xac_collect_tdecls_loop(list(any()), any(), xac_strintmap(), xac_opts(), xac_modtypemap()) -> xac_strintmap().
xac_collect_tdecls_loop(Forms, CurMod, Tmap, Mexps, Mtyps) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Tmap;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xac_collect_tdecls_loop(Rem, CurMod, Tmap, Mexps, Mtyps);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "module") andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                        InTmap = xac_collect_tdecls_loop(al_cdr(al_cdr(F)), Mname, Tmap, Mexps, Mtyps),
                        xac_collect_tdecls_loop(Rem, CurMod, InTmap, Mexps, Mtyps);
                        false -> case (((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "type")) andalso
                            al_pairp(al_cdr(F))) of
                            true -> Nm = xac_type_hdr_name(al_car(al_cdr(F))),
                            case (Nm =:= nil orelse Nm =:= []) of
                                true -> xac_collect_tdecls_loop(Rem, CurMod, Tmap, Mexps, Mtyps);
                                false ->
                                    Ar = xac_tparam_cnt(al_car(al_cdr(F))),
                                    T1 = case (CurMod =:= nil orelse CurMod =:= []) of
                                        true -> al_put(Tmap, Nm, Ar);
                                        false -> al_put(Tmap, (CurMod ++ "/" ++ Nm), Ar)
                                    end,
                                    Mt1 = case (CurMod =:= nil orelse CurMod =:= []) of
                                        true -> Mtyps;
                                        false -> al_put(Mtyps, CurMod, al_put(al_map_get_or(Mtyps, CurMod, #{}), Nm, true))
                                    end,
                                    xac_collect_tdecls_loop(Rem, CurMod, T1, Mexps, Mt1)
                            end;
                            false -> case (Hn =:= "import") of
                                true -> xac_collect_tdecls_loop(
                                    Rem,
                                    CurMod,
                                    xac_apply_imp_types(F, CurMod, Tmap, Mexps, Mtyps),
                                    Mexps,
                                    Mtyps
                                );
                                false -> xac_collect_tdecls_loop(Rem, CurMod, Tmap, Mexps, Mtyps)
                            end
                        end
                    end
            end
    end.

%% Apply top-level (import ...) type bindings to build the effective type map for a scope.
% -spec xac_resolve_imp_tmap_loop(list(any()), any(), xac_strintmap(), xac_opts(), xac_modtypemap()) -> xac_strintmap().
xac_resolve_imp_tmap_loop(Forms, CurMod, Tmap, Mexps, Mtyps) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Tmap;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xac_resolve_imp_tmap_loop(Rem, CurMod, Tmap, Mexps, Mtyps);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "module") andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                        Mt = maps:get(Mname, Mtyps, nil),
                        ModT = case (Mt =:= nil orelse Mt =:= []) of
                            true -> Tmap;
                            false -> xac_bind_imported_tkeys(maps:keys(Mt), Mname, nil, true, Tmap)
                        end,
                        _Sub = xac_resolve_imp_tmap_loop(al_cdr(al_cdr(F)), Mname, ModT, Mexps, Mtyps),
                        xac_resolve_imp_tmap_loop(Rem, CurMod, Tmap, Mexps, Mtyps);
                        false -> case (Hn =:= "import") of
                            true -> xac_resolve_imp_tmap_loop(
                                Rem,
                                CurMod,
                                xac_apply_imp_types(F, CurMod, Tmap, Mexps, Mtyps),
                                Mexps,
                                Mtyps
                            );
                            false -> xac_resolve_imp_tmap_loop(Rem, CurMod, Tmap, Mexps, Mtyps)
                        end
                    end
            end
    end.

%% Check whether every element of a list is a well-formed Alien type expression under tmap.
% -spec xac_type_expr_list_p(any(), xac_strintmap()) -> boolean().
xac_type_expr_list_p(Xs, Tmap) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xac_type_expr_p(al_car(Xs), Tmap))) of
            true -> xac_type_expr_list_p(al_cdr(Xs), Tmap);
            false -> nil
        end
    end.

%% Check closed-union members, where the nullable `nil` member is legal beside ordinary type expressions.
% -spec xac_union_member_list_p(any(), xac_strintmap()) -> boolean().
xac_union_member_list_p(Xs, Tmap) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            (al_null(al_car(Xs)) orelse al_truthy(xac_type_expr_p(al_car(Xs), Tmap)))) of
            true -> xac_union_member_list_p(al_cdr(Xs), Tmap);
            false -> nil
        end
    end.

%% Recognize a well-formed closed union so `(list (or i64 str))` is read as a type, never as a refinement predicate.
% -spec xac_or_type_expr_p(any(), xac_strintmap()) -> boolean().
xac_or_type_expr_p(P0, Tmap) ->
    case (is_list(P0) andalso P0 =/= []) of
        true ->
            case is_atom(al_car(P0)) of
                true ->
                    case (not al_null(al_car(P0))) of
                        true ->
                            case (string:lowercase(al_str(al_car(P0))) =:= "or") of
                                true ->
                                    xac_type_expr_p(P0, Tmap);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check whether an AST node is a syntactically valid `!cap` or `!e` effect symbol inside a 3-arg `fn` type.
% -spec xac_fn_eff_sym_p(any(), boolean()) -> boolean().
xac_fn_eff_sym_p(X, AllowPure) ->
    case (not is_atom(X)) of
        true -> nil;
        false ->
            Raw = al_str(X),
            case (al_len(Raw) > 1) of
                true ->
                    case (al_at(Raw, 0) =:= 33) of
                        true ->
                            case (bytes_find_byte(Raw, 0, 47) < 0) of
                                true ->
                                    begin
                                        Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
                                        case (al_truthy(AllowPure) orelse (not (Low =:= "pure"))) of
                                            true ->
                                                case (Low =:= "pure") of
                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                    _ ->
                                                        case xac_valid_cap_name_p(Low) of
                                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                            _ ->
                                                                (not ((Low =:= "vec") orelse
    (Low =:= "map") orelse
    (Low =:= "i64-vec") orelse
    (Low =:= "f64-vec") orelse
    (Low =:= "f32-vec") orelse
    (Low =:= "i32-vec") orelse
    (Low =:= "u8-vec")))
                                                        end
                                                end;
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Check whether a non-empty proper list contains only valid `!cap`/`!e` effect symbols (excluding `!pure`).
% -spec xac_fn_eff_list_p(any()) -> boolean().
xac_fn_eff_list_p(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (not (is_list(Xs) andalso Xs =/= []))) of
        true -> nil;
        false -> case al_null(al_cdr(Xs)) of
            true -> xac_fn_eff_sym_p(al_car(Xs), nil);
            false -> case al_truthy(xac_fn_eff_sym_p(al_car(Xs), nil)) of
                true ->
                    xac_fn_eff_list_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% Check whether the 3rd argument of `(fn (A ...) R eff)` is a valid effect annotation (`()`, `!pure`, `!cap`/`!e`, or list).
% -spec xac_fn_eff_syntax_p(any()) -> boolean().
xac_fn_eff_syntax_p(Eff) ->
    case (Eff =:= nil orelse Eff =:= []) of
        true -> true;
        false -> case is_atom(Eff) of
            true -> xac_fn_eff_sym_p(Eff, true);
            false -> case (is_list(Eff) andalso Eff =/= []) of
                true -> xac_fn_eff_list_p(Eff);
                false -> nil
            end
        end
    end.

%% Largest element count a length-indexed vector type may declare, matching the compiler's static bound.
% -spec xac_vec_len_max() -> integer().
xac_vec_len_max() ->
    1048576.

%% Check whether an AST node is a usable length index of `(vec T N)` / `(f64-vec N)`: an integer in `0..1048576`.
% -spec xac_vec_len_ok_p(any()) -> boolean().
xac_vec_len_ok_p(X) ->
    (is_number(X) andalso (not is_float(X)) andalso (X >= 0) andalso (X =< xac_vec_len_max())).

%% Recognize the five unboxed typed-array heads that accept a length index, e.g. `(f64-vec 4)`.
% -spec xac_typed_vec_head_p(string()) -> boolean().
xac_typed_vec_head_p(S) ->
    ((S =:= "f64-vec") orelse
        (S =:= "i64-vec") orelse
        (S =:= "f32-vec") orelse
        (S =:= "i32-vec") orelse
        (S =:= "u8-vec")).

%% Check whether every argument of a user-declared parameterized type parses, allowing effect arguments
%% (`(Router !io)`, `(Router !pure)`, `(Router !e)`, `(Handler ())`, `(Handler (!io !fs))`) where bound.
% -spec xac_targ_list_p(any(), xac_strintmap()) -> boolean().
xac_targ_list_p(Xs, Tmap) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            (al_truthy(xac_fn_eff_syntax_p(al_car(Xs))) orelse al_truthy(xac_type_expr_p(al_car(Xs), Tmap)))) of
            true -> xac_targ_list_p(al_cdr(Xs), Tmap);
            false -> nil
        end
    end.

%% Validate whether an AST form is a recognized primitive, compound, or declared user type expression.
% -spec xac_type_expr_p(any(), xac_strintmap()) -> boolean().
xac_type_expr_p(Expr, Tmap) ->
    case is_atom(Expr) of
        true -> Ls = string:lowercase(al_str(Expr)),
        case xac_known_prim_type_p(Expr) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                (al_map_get_or(Tmap, Ls, -1) =:= 0)
        end;
        false -> case ((is_list(Expr) andalso Expr =/= []) andalso
            (xac_proper_list_len_loop(Expr, 0) >= 0) andalso
            is_atom(al_car(Expr)) andalso
            (not al_null(al_car(Expr))) andalso
            (not (al_car(Expr) =:= true))) of
            true -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            Hs = string:lowercase(al_str(Hd)),
            S = xac_unbang_str(Hd),
            N = xac_proper_list_len_loop(Args, 0),
            case (S =:= "vec") of
                true -> case ((N =:= 1) orelse ((N =:= 2) andalso al_truthy(xac_vec_len_ok_p(al_car(al_cdr(Args)))))) of
                    true ->
                        xac_type_expr_p(al_car(Args), Tmap);
                    false -> nil
                end;
                false -> case al_truthy(xac_typed_vec_head_p(S)) of
                    true -> case (N =:= 1) of true -> xac_vec_len_ok_p(al_car(Args)); false -> nil end;
                    false -> case ((Hs =:= "list") orelse (Hs =:= "pvec") orelse (Hs =:= "?") orelse (Hs =:= "future")) of
                        true -> case (N =:= 1) of true -> xac_type_expr_p(al_car(Args), Tmap); false -> nil end;
                        false -> case ((Hs =:= "pair") orelse (S =:= "map")) of
                            true -> case (N =:= 2) of true -> xac_type_expr_list_p(Args, Tmap); false -> nil end;
                            false -> case (Hs =:= "pid") of
                                true -> case (N =:= 1) of true -> xac_type_expr_p(al_car(Args), Tmap); false -> nil end;
                                false -> case (Hs =:= "or") of
                                    true -> case (N >= 2) of true -> xac_union_member_list_p(Args, Tmap); false -> nil end;
                                    false -> case (Hs =:= "values") of
                                        true -> xac_type_expr_list_p(Args, Tmap);
                                        false -> case (Hs =:= "tuple") of
                                            true -> case (N >= 1) of true -> xac_type_expr_list_p(Args, Tmap); false -> nil end;
                                            false -> case (Hs =:= "struct") of
                                                true -> case (N =:= 1) of true -> xac_type_expr_p(al_car(Args), Tmap); false -> nil end;
                                                false -> case ((Hs =:= "fn") orelse (Hs =:= "function")) of
                                                    true -> case ((N =:= 2) orelse ((N =:= 3) andalso al_truthy(xac_fn_eff_syntax_p(al_nth(2, Args))))) of
                                                        true ->
                                                            case (xac_proper_list_len_loop(al_car(Args), 0) >= 0) of
                                                                true ->
                                                                    case al_truthy(xac_type_expr_list_p(al_car(Args), Tmap)) of
                                                                        true ->
                                                                            xac_type_expr_p(al_car(al_cdr(Args)), Tmap);
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                    false -> Nt = al_map_get_or(Tmap, Hs, 0),
                                                    case (Nt > 0) of
                                                        true ->
                                                            case (N =:= Nt) of true -> xac_targ_list_p(Args, Tmap); false -> nil end;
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
            end;
            false -> nil
        end
    end.

%% Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: true when an unquoted `result`
%% symbol occurs anywhere in a form, call heads included (skips quote and __xa_vec_lit subforms).
% -spec xac_ret_mentions_result_loop(list(any())) -> boolean().
xac_ret_mentions_result_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> case (string:lowercase(al_str(E)) =:= "result") of
                    true -> true;
                    false -> xac_ret_mentions_result_loop(Rem)
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> Hd = al_car(E),
                    case (is_atom(Hd) andalso
                        ((string:lowercase(al_str(Hd)) =:= "quote") orelse (al_str(Hd) =:= "__xa_vec_lit"))) of
                        true -> xac_ret_mentions_result_loop(Rem);
                        false -> xac_ret_mentions_result_loop([al_car(E) | al_cons(al_cdr(E), Rem)])
                    end;
                    false -> xac_ret_mentions_result_loop(Rem)
                end
            end
    end.

%% Mirror of the compiler's xa-ret-pred-head-p: does a return spec's second item start with a refinement predicate?
% -spec xac_ret_pred_head_p(any()) -> boolean().
xac_ret_pred_head_p(P0) ->
    case (is_list(P0) andalso P0 =/= []) of
        true ->
            case is_atom(al_car(P0)) of
                true ->
                    begin
                        S = string:lowercase(al_str(al_car(P0))),
                        ((S =:= "=") orelse
                            (S =:= "<") orelse
                            (S =:= ">") orelse
                            (S =:= "<=") orelse
                            (S =:= ">=") orelse
                            (S =:= "fx=") orelse
                            (S =:= "fx<") orelse
                            (S =:= "fx>") orelse
                            (S =:= "fx<=") orelse
                            (S =:= "fx>=") orelse
                            (S =:= "f64=") orelse
                            (S =:= "f64<") orelse
                            (S =:= "f64>") orelse
                            (S =:= "and") orelse
                            (S =:= "or") orelse
                            (S =:= "not") orelse
                            (S =:= "eq") orelse
                            (S =:= "equal") orelse
                            (S =:= "null") orelse
                            (S =:= "pairp") orelse
                            (S =:= "vecp") orelse
                            (S =:= "pvecp") orelse
                            (S =:= "mapp") orelse
                            (S =:= "numberp") orelse
                            (S =:= "stringp") orelse
                            (S =:= "symbolp") orelse
                            (S =:= "futurep"))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Mirror the compiler's return splitter (xa-split-ret-refinement-tp): is a 2-element return spec `(T0 P0)` a
%% refinement (runtime ensures P0)? Keeps the anti-skip contract count >= the contracts the compiler emits.
% -spec xac_ret_has_refinement_p(any(), xac_strintmap(), boolean()) -> boolean().
xac_ret_has_refinement_p(Rawret, Tmap, ResIsTp) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso (xac_proper_list_len_loop(Rawret, 0) =:= 2)) of
        true ->
            T0 = al_car(Rawret),
            P0 = al_car(al_cdr(Rawret)),
            Ment = case (not al_truthy(ResIsTp)) of true -> xac_ret_mentions_result_loop([P0]); false -> nil end,
            case (not (is_list(P0) andalso P0 =/= [])) of
                true -> nil;
                false -> case (not is_atom(T0)) of
                    true -> true;
                    false -> Ts = string:lowercase(al_str(T0)),
                    Ar = al_map_get_or(Tmap, Ts, -1),
                    case ((Ts =:= "values") orelse
                        (Ts =:= "fn") orelse
                        (Ts =:= "struct") orelse
                        (Ts =:= "?") orelse
                        (Ts =:= "tuple")) of
                        true -> nil;
                        false -> case ((Ts =:= "or") orelse (Ts =:= "pid")) of
                            true -> (not al_truthy(xac_type_expr_p(Rawret, Tmap)));
                            false -> case (Ar > 0) of
                                true -> Ment;
                                false -> case ((Ts =:= "list") orelse
                                    (Ts =:= "vec") orelse
                                    (Ts =:= "pvec") orelse
                                    (Ts =:= "!vec") orelse
                                    (Ts =:= "future")) of
                                    true -> case Ment of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case al_truthy(xac_ret_pred_head_p(P0)) of
                                                true ->
                                                    (not al_truthy(xac_or_type_expr_p(P0, Tmap)));
                                                false -> nil
                                            end
                                    end;
                                    false -> true
                                end
                            end
                        end
                    end
                end
            end;
        false -> nil
    end.

%% Return true when a function header's type-parameter list declares a parameter named `result` (case-insensitive).
% -spec xac_hdr_result_tparam_p(any()) -> boolean().
xac_hdr_result_tparam_p(Hdr) ->
    case (is_list(Hdr) andalso Hdr =/= []) of
        true ->
            xac_sym_list_has_result_p(al_cdr(Hdr));
        false -> nil
    end.

%% Scan a (possibly improper) list for a symbol spelled `result` in any letter case, looking inside Wave-T9C
%% `(a Trait ...)` constraint entries so a constrained type parameter named `result` is still seen.
% -spec xac_sym_list_has_result_p(any()) -> boolean().
xac_sym_list_has_result_p(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case (is_atom(al_car(Xs)) andalso (string:lowercase(al_str(al_car(Xs))) =:= "result")) of
            true -> true;
            false -> case (al_pairp(al_car(Xs)) andalso
                is_atom(al_car(al_car(Xs))) andalso
                (string:lowercase(al_str(al_car(al_car(Xs)))) =:= "result")) of
                true -> true;
                false -> xac_sym_list_has_result_p(al_cdr(Xs))
            end
        end
    end.

%% Accept a plain `name` or polymorphic `(name tp ...)` function header (the compiler emits contracts for both).
% -spec xac_def_header_p(any()) -> boolean().
xac_def_header_p(Hdr) ->
    (is_atom(Hdr) orelse ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr)))).

%% Scan leading requires/ensures/decreases contract clauses to check if any non-empty ensures clause is present.
% -spec xac_split_contracts_has_ens_p(any(), boolean()) -> boolean().
xac_split_contracts_has_ens_p(Forms, HasEns) ->
    case ((is_list(Forms) andalso Forms =/= []) andalso
        al_pairp(al_cdr(Forms)) andalso
        al_pairp(al_car(Forms)) andalso
        is_atom(al_car(al_car(Forms)))) of
        true ->
            Hd = string:lowercase(al_str(al_car(al_car(Forms)))),
            case (Hd =:= "ensures") of
                true -> xac_split_contracts_has_ens_p(
                    al_cdr(Forms),
                    case HasEns of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            al_pairp(al_cdr(al_car(Forms)))
                    end
                );
                false -> case ((Hd =:= "requires") orelse (Hd =:= "decreases")) of
                    true -> xac_split_contracts_has_ens_p(al_cdr(Forms), HasEns);
                    false -> HasEns
                end
            end;
        false -> HasEns
    end.

%% Determine whether a top-level function definition (plain or polymorphic header) declares a return refinement or ensures postcondition.
% -spec xac_defun_has_ensures_with(any(), xac_strintmap()) -> boolean().
xac_defun_has_ensures_with(F, Tmap) ->
    case ((is_list(F) andalso F =/= []) andalso
        ((al_car(F) =:= defun) orelse
            (al_car(F) =:= 'defun-local') orelse
            (al_car(F) =:= def) orelse
            (al_car(F) =:= 'def-')) andalso
        (xac_proper_list_len_loop(F, 0) >= 4) andalso
        al_truthy(xac_def_header_p(al_car(al_cdr(F))))) of
        true ->
            After = al_cdr(al_cdr(al_cdr(F))),
            ResTp = xac_hdr_result_tparam_p(al_car(al_cdr(F))),
            case ((is_list(After) andalso After =/= []) andalso al_truthy(xac_arrow_sym_p(al_car(After)))) of
                true ->
                    case (xac_proper_list_len_loop(After, 0) >= 3) of
                        true ->
                            Rawret = al_car(al_cdr(After)),
                            case al_truthy(xac_ret_has_refinement_p(Rawret, Tmap, ResTp)) of
                                true -> true;
                                false -> xac_split_contracts_has_ens_p(xac_skip_cap_spec(al_cdr(al_cdr(After))), nil)
                            end;
                        false -> nil
                    end;
                false -> xac_split_contracts_has_ens_p(xac_skip_cap_spec(After), nil)
            end;
        false -> nil
    end.

%% Check whether a function definition declares an ensures contract using no extra user type map.
% -spec xac_defun_has_ensures_p(any()) -> boolean().
xac_defun_has_ensures_p(F) ->
    xac_defun_has_ensures_with(F, #{}).

%% Test whether a top-level form is a Wave-T9C `(impl (Trait Type) (def m ...) ...)` declaration whose method
%% clauses hold ordinary def bodies the contract and spec scanners must still see.
% -spec xac_is_impl_form_p(any()) -> boolean().
xac_is_impl_form_p(F) ->
    ((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        (string:lowercase(al_str(al_car(F))) =:= "impl") andalso
        al_pairp(al_cdr(F)) andalso
        al_pairp(al_car(al_cdr(F)))).

%% Test whether an impl declaration is the Wave-T11 parameterized spelling `(impl ((a Ord)) (Ord (list a)) ...)`,
%% whose first form is a constraint list (its head is itself a pair) rather than the `(Trait Type)` header.
% -spec xac_impl_constrained_p(any()) -> boolean().
xac_impl_constrained_p(F) ->
    case al_truthy(xac_is_impl_form_p(F)) of
        true ->
            al_pairp(al_car(al_car(al_cdr(F))));
        false -> nil
    end.

%% Method clauses of an impl declaration (its def forms), skipping a Wave-T11 leading constraint list, or nil
%% for any other form.
% -spec xac_impl_clauses(any()) -> any().
xac_impl_clauses(F) ->
    case (not al_truthy(xac_is_impl_form_p(F))) of
        true -> nil;
        false -> case al_truthy(xac_impl_constrained_p(F)) of
            true -> case al_pairp(al_cdr(al_cdr(F))) of
                true -> al_cdr(al_cdr(al_cdr(F)));
                false -> nil
            end;
            false -> al_cdr(al_cdr(F))
        end
    end.

%% Test whether a form introduces a trait default method: the `def` and `defun` heads a `(trait ...)` body may
%% use. The private `def-` and `defun-local` heads are not among them (`xa-tr-trait-def-head-p` in
%% `src/xa_comp_traits.aln` is the compiler's own answer), so a trait entry written with one is never scanned
%% here as a default method the compiler then rejects.
% -spec xac_def_clause_p(any()) -> boolean().
xac_def_clause_p(M) ->
    case (is_list(M) andalso M =/= []) of
        true ->
            case is_atom(al_car(M)) of
                true ->
                    begin
                        H = string:lowercase(al_str(al_car(M))),
                        ((H =:= "def") orelse (H =:= "defun"))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Test whether a trait body entry is the Wave-T11 `:super` keyword introducing a supertrait specification.
% -spec xac_super_kw_p(any()) -> boolean().
xac_super_kw_p(X) ->
    (is_atom(X) andalso
        (not (X =:= nil orelse X =:= [])) andalso
        (string:lowercase(al_str(X)) =:= ":super")).

%% Test whether a top-level form is a `(trait (Ord a) ...)` declaration, whose Wave-T11 body may carry default
%% `(def ...)` methods the contract and spec scanners must still see.
% -spec xac_is_trait_form_p(any()) -> boolean().
xac_is_trait_form_p(F) ->
    ((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        (string:lowercase(al_str(al_car(F))) =:= "trait") andalso
        al_pairp(al_cdr(F))).

%% Collect the default `(def ...)` methods of a trait body, skipping bare method signatures and every
%% `:super <spec>` pair.
% -spec xac_trait_defs_loop(any(), any()) -> any().
xac_trait_defs_loop(Ms, Acc) ->
    case (not (is_list(Ms) andalso Ms =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xac_super_kw_p(al_car(Ms))) of
            true -> xac_trait_defs_loop(
                case al_pairp(al_cdr(Ms)) of
                    true -> al_cdr(al_cdr(Ms));
                    false -> nil
                end,
                Acc
            );
            false -> case al_truthy(xac_def_clause_p(al_car(Ms))) of
                true -> xac_trait_defs_loop(al_cdr(Ms), al_cons(al_car(Ms), Acc));
                false -> xac_trait_defs_loop(al_cdr(Ms), Acc)
            end
        end
    end.

%% Default method clauses of a trait declaration, or nil for any other form.
% -spec xac_trait_clauses(any()) -> any().
xac_trait_clauses(F) ->
    case al_truthy(xac_is_trait_form_p(F)) of
        true -> xac_trait_defs_loop(al_cdr(al_cdr(F)), nil);
        false -> nil
    end.

%% Count functions with ensures/refinement contracts across top-level and module forms to guard against silent proof skipping.
% -spec xac_count_contracts_loop(list(any()), integer(), any(), xac_strintmap(), xac_strintmap(), xac_opts(), xac_modtypemap()) -> integer().
xac_count_contracts_loop(Forms, Acc, CurMod, BaseTmap, Tmap, Mexps, Mtyps) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= module) andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_car(al_cdr(F))) andalso
                al_pairp(al_cdr(al_cdr(F)))) of
                true -> Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                Mt = maps:get(Mname, Mtyps, nil),
                ModT = case (Mt =:= nil orelse Mt =:= []) of
                    true -> BaseTmap;
                    false -> xac_bind_imported_tkeys(maps:keys(Mt), Mname, nil, true, BaseTmap)
                end,
                SubCnt = xac_count_contracts_loop(al_cdr(al_cdr(F)), 0, Mname, ModT, ModT, Mexps, Mtyps),
                xac_count_contracts_loop(Rem, (Acc + SubCnt), CurMod, BaseTmap, Tmap, Mexps, Mtyps);
                false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                    true -> Nt = xac_apply_imp_types(F, CurMod, Tmap, Mexps, Mtyps),
                    xac_count_contracts_loop(Rem, Acc, CurMod, BaseTmap, Nt, Mexps, Mtyps);
                    false -> case al_truthy(xac_is_impl_form_p(F)) of
                        true -> SubCnt_1 = xac_count_contracts_loop(xac_impl_clauses(F), 0, CurMod, BaseTmap, Tmap, Mexps, Mtyps),
                        xac_count_contracts_loop(Rem, (Acc + SubCnt_1), CurMod, BaseTmap, Tmap, Mexps, Mtyps);
                        false -> case al_truthy(xac_is_trait_form_p(F)) of
                            true -> SubCnt_2 = xac_count_contracts_loop(xac_trait_clauses(F), 0, CurMod, BaseTmap, Tmap, Mexps, Mtyps),
                            xac_count_contracts_loop(Rem, (Acc + SubCnt_2), CurMod, BaseTmap, Tmap, Mexps, Mtyps);
                            false -> xac_count_contracts_loop(
                                Rem,
                                case al_truthy(xac_defun_has_ensures_with(F, Tmap)) of
                                    true -> (Acc + 1);
                                    false -> Acc
                                end,
                                CurMod,
                                BaseTmap,
                                Tmap,
                                Mexps,
                                Mtyps
                            )
                        end
                    end
                end
            end
    end.

%% Collect all declared struct/data/type-alias arities and per-module type sets across a parsed program.
% -spec xac_collect_mod_tdecls_state(list(any()), any(), xac_strintmap(), xac_modtypemap()) -> {xac_strintmap(), xac_modtypemap()}.
xac_collect_mod_tdecls_state(Forms, CurMod, Tmap, Mtyps) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Tmap, Mtyps);
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xac_collect_mod_tdecls_state(Rem, CurMod, Tmap, Mtyps);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "module") andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                        Sub = xac_collect_mod_tdecls_state(al_cdr(al_cdr(F)), Mname, Tmap, Mtyps),
                        xac_collect_mod_tdecls_state(Rem, CurMod, al_car(Sub), al_cdr(Sub));
                        false -> case (((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "type")) andalso
                            al_pairp(al_cdr(F))) of
                            true -> Nm = xac_type_hdr_name(al_car(al_cdr(F))),
                            case (Nm =:= nil orelse Nm =:= []) of
                                true -> xac_collect_mod_tdecls_state(Rem, CurMod, Tmap, Mtyps);
                                false ->
                                    Ar = xac_tparam_cnt(al_car(al_cdr(F))),
                                    T1 = case (CurMod =:= nil orelse CurMod =:= []) of
                                        true -> al_put(Tmap, Nm, Ar);
                                        false -> al_put(Tmap, (CurMod ++ "/" ++ Nm), Ar)
                                    end,
                                    Mt1 = case (CurMod =:= nil orelse CurMod =:= []) of
                                        true -> Mtyps;
                                        false -> al_put(Mtyps, CurMod, al_put(al_map_get_or(Mtyps, CurMod, #{}), Nm, true))
                                    end,
                                    xac_collect_mod_tdecls_state(Rem, CurMod, T1, Mt1)
                            end;
                            false -> xac_collect_mod_tdecls_state(Rem, CurMod, Tmap, Mtyps)
                        end
                    end
            end
    end.

%% Parse a source file and count its declared postcondition contracts for --verify completeness checking.
% !caps: !fs-ro
% -spec xac_count_contracts_file(string()) -> xac_result(any()).
xac_count_contracts_file(Path) ->
    xac_let_ok_with(
        e(al_cons(nil, ("parse error in " ++ Path ++ ": " ++ e))),
        (forms(xac_parse_lisp(read_file(Path))))(),
        [begin
            St = xac_collect_mod_tdecls_state(forms, nil, #{}, #{}),
            BaseT = al_car(St),
            Mtyps = al_cdr(St),
            al_cons(true, xac_count_contracts_loop(forms, 0, nil, BaseT, BaseT, #{}, Mtyps))
        end]
    ).

%% Check whether any parameter binding in a function signature carries a refinement predicate.
% -spec xac_params_have_refinement_p(any()) -> boolean().
xac_params_have_refinement_p(Params) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> nil;
        false ->
            P = al_car(Params),
            case ((is_list(P) andalso P =/= []) andalso (xac_proper_list_len_loop(P, 0) >= 3)) of
                true -> true;
                false -> xac_params_have_refinement_p(al_cdr(Params))
            end
    end.

%% Scan leading contract clauses to check if any requires, ensures, or decreases specification is present.
% -spec xac_split_contracts_has_any_p(any(), boolean()) -> boolean().
xac_split_contracts_has_any_p(Forms, HasC) ->
    case ((is_list(Forms) andalso Forms =/= []) andalso
        al_pairp(al_cdr(Forms)) andalso
        al_pairp(al_car(Forms)) andalso
        is_atom(al_car(al_car(Forms)))) of
        true ->
            Hd = string:lowercase(al_str(al_car(al_car(Forms)))),
            case ((Hd =:= "ensures") orelse (Hd =:= "requires") orelse (Hd =:= "decreases")) of
                true ->
                    xac_split_contracts_has_any_p(
                        al_cdr(Forms),
                        case HasC of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                al_pairp(al_cdr(al_car(Forms)))
                        end
                    );
                false -> HasC
            end;
        false -> HasC
    end.

%% Determine whether a function definition (plain or polymorphic header) carries any parameter/return refinement or contract clause.
% -spec xac_defun_has_any_contract_with(any(), xac_strintmap()) -> boolean().
xac_defun_has_any_contract_with(F, Tmap) ->
    case ((is_list(F) andalso F =/= []) andalso
        ((al_car(F) =:= defun) orelse
            (al_car(F) =:= 'defun-local') orelse
            (al_car(F) =:= def) orelse
            (al_car(F) =:= 'def-')) andalso
        (xac_proper_list_len_loop(F, 0) >= 4) andalso
        al_truthy(xac_def_header_p(al_car(al_cdr(F))))) of
        true ->
            Params = al_nth(2, F),
            After = al_cdr(al_cdr(al_cdr(F))),
            ResTp = xac_hdr_result_tparam_p(al_car(al_cdr(F))),
            case al_truthy(xac_params_have_refinement_p(Params)) of
                true -> true;
                false -> case ((is_list(After) andalso After =/= []) andalso al_truthy(xac_arrow_sym_p(al_car(After)))) of
                    true -> case (xac_proper_list_len_loop(After, 0) >= 3) of
                        true ->
                            Rawret = al_car(al_cdr(After)),
                            case al_truthy(xac_ret_has_refinement_p(Rawret, Tmap, ResTp)) of
                                true -> true;
                                false -> xac_split_contracts_has_any_p(xac_skip_cap_spec(al_cdr(al_cdr(After))), nil)
                            end;
                        false -> nil
                    end;
                    false -> xac_split_contracts_has_any_p(xac_skip_cap_spec(After), nil)
                end
            end;
        false -> nil
    end.

%% Test whether an AST form is a proof law declaration (law, bidi-law, or verify-theorem).
% -spec xac_is_law_form_p(any()) -> boolean().
xac_is_law_form_p(F) ->
    ((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        ((al_car(F) =:= law) orelse (al_car(F) =:= 'bidi-law') orelse (al_car(F) =:= 'verify-theorem'))).

%% Validate that a law declaration's bound variable list consists of distinct non-boolean symbols.
% -spec xac_law_binders_valid_p(any(), xac_symset()) -> boolean().
xac_law_binders_valid_p(Vars, Seen) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> true;
        false ->
            case (is_list(Vars) andalso Vars =/= []) of
                true ->
                    begin
                        V = al_car(Vars),
                        case is_atom(V) of
                            true ->
                                case (not (V =:= nil orelse V =:= [])) of
                                    true ->
                                        case (not (V =:= true)) of
                                            true ->
                                                case (not maps:is_key(V, Seen)) of
                                                    true ->
                                                        xac_law_binders_valid_p(al_cdr(Vars), al_put(Seen, V, true));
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
            end
    end.

%% Validate the 5-element shape, name, and distinct binder list of a law/bidi-law/verify-theorem form.
% -spec xac_law_form_valid_p(any()) -> boolean().
xac_law_form_valid_p(F) ->
    case (xac_proper_list_len_loop(F, 0) =:= 5) of
        true ->
            case is_atom(al_car(al_cdr(F))) of
                true ->
                    case (not al_null(al_car(al_cdr(F)))) of
                        true ->
                            case (not (al_car(al_cdr(F)) =:= true)) of
                                true ->
                                    xac_law_binders_valid_p(al_nth(2, F), #{});
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Only verification treats top-level laws as proof declarations. Keep the
%% original source for the extractor, optimizer and source fingerprint.
% -spec xac_verify_project_forms(list(any()), list(any()), integer(), xac_symset()) -> xac_result(any()).
xac_verify_project_forms(Forms, Acc, Laws, Seen) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [true | al_cons(lists:reverse(Acc), Laws)];
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case al_truthy(xac_is_law_form_p(F)) of
                true -> case (not al_truthy(xac_law_form_valid_p(F))) of
                    true -> al_cons(nil, ("Malformed " ++ al_str(al_car(F)) ++ ": expected (name (vars...) lhs rhs) with valid, distinct variables"));
                    false -> case maps:is_key(al_car(al_cdr(F)), Seen) of
                        true -> al_cons(nil, ("Duplicate law name '" ++ al_str(al_car(al_cdr(F))) ++ "'"));
                        false -> xac_verify_project_forms(Rem, Acc, al_wrap((Laws + 1)), al_put(Seen, al_car(al_cdr(F)), true))
                    end
                end;
                false -> case ((is_list(F) andalso F =/= []) andalso
                    (al_car(F) =:= module) andalso
                    (xac_proper_list_len_loop(F, 0) >= 2) andalso
                    is_atom(al_car(al_cdr(F)))) of
                    true -> xac_let_ok(
                        (projected(xac_verify_project_forms(al_cdr(al_cdr(F)), nil, 0, #{})))(),
                        [xac_verify_project_forms(
                            Rem,
                            al_cons([al_car(F) | al_cons(al_car(al_cdr(F)), al_car(projected))], Acc),
                            al_wrap((Laws + al_cdr(projected))),
                            Seen
                        )]
                    );
                    false -> xac_verify_project_forms(Rem, al_cons(F, Acc), Laws, Seen)
                end
            end
    end.

%% Lowercased base name of a symbol after its last '/' module qualifier.
% -spec xac_sym_base_name(any()) -> string().
xac_sym_base_name(S) ->
    Low = string:lowercase(al_str(S)),
    I = xac_last_slash_idx(Low, 0, -1),
    case (I < 0) of
        true -> Low;
        false -> al_sub(Low, al_wrap((I + 1)), al_len(Low))
    end.

%% Push every element of a vector literal onto an explicit scan stack.
% -spec xac_push_vec_elems(any(), integer(), list(any())) -> list(any()).
xac_push_vec_elems(V, I, Stk) ->
    case (I < 0) of
        true -> Stk;
        false -> xac_push_vec_elems(V, al_wrap((I - 1)), al_cons(al_at(V, I), Stk))
    end.

%% Add the base name of every symbol occurring in a form (quoted data included, conservatively) to a set.
% -spec xac_prune_scan_syms(list(any()), xac_strset()) -> xac_strset().
xac_prune_scan_syms(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> xac_prune_scan_syms(Rem, al_put(Acc, xac_sym_base_name(E), true));
                false -> case (is_list(E) andalso E =/= []) of
                    true -> xac_prune_scan_syms([al_car(E) | al_cons(al_cdr(E), Rem)], Acc);
                    false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                        true -> xac_prune_scan_syms(xac_push_vec_elems(E, al_wrap((al_len(E) - 1)), Rem), Acc);
                        false -> xac_prune_scan_syms(Rem, Acc)
                    end
                end
            end
    end.

%% Base name of a def/def-/defun/defun-local form's (plain or polymorphic) header, or nil for other forms.
% -spec xac_prune_def_name(any()) -> any().
xac_prune_def_name(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        ((al_car(F) =:= def) orelse
            (al_car(F) =:= 'def-') orelse
            (al_car(F) =:= defun) orelse
            (al_car(F) =:= 'defun-local')) andalso
        (xac_proper_list_len_loop(F, 0) >= 4)) of
        true ->
            Hdr = al_car(al_cdr(F)),
            case is_atom(Hdr) of
                true -> xac_sym_base_name(Hdr);
                false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
                    true -> xac_sym_base_name(al_car(Hdr));
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Conservative test: could a def carry any contract (parameter refinement, return refinement, or a
%% requires/ensures/decreases clause)? Such defs are never pruned. The return check deliberately consults no user
%% type map: the compiler's splitter treats a `(type ...)` alias head, or a type its scope cannot see, as a
%% refinement head, so only builtin heads like `(? (list i64))` or `(tuple ...)` are ever judged contract-free.
% -spec xac_prune_maybe_contract_p(any()) -> boolean().
xac_prune_maybe_contract_p(F) ->
    After = al_cdr(al_cdr(al_cdr(F))),
    ResTp = xac_hdr_result_tparam_p(al_car(al_cdr(F))),
    case xac_params_have_refinement_p(al_nth(2, F)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case case (is_list(After) andalso After =/= []) of
                true ->
                    case al_truthy(xac_arrow_sym_p(al_car(After))) of
                        true ->
                            case al_pairp(al_cdr(After)) of
                                true ->
                                    xac_ret_has_refinement_p(al_car(al_cdr(After)), #{}, ResTp);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xac_split_contracts_has_any_p(
                        xac_skip_cap_spec(
                            case ((is_list(After) andalso After =/= []) andalso
                                al_truthy(xac_arrow_sym_p(al_car(After))) andalso
                                al_pairp(al_cdr(After))) of
                                true -> al_cdr(al_cdr(After));
                                false -> After
                            end
                        ),
                        nil
                    )
            end
    end.

%% Is a module-body form a prunable candidate (a contract-free def)?
% -spec xac_prune_candidate_p(any()) -> boolean().
xac_prune_candidate_p(F) ->
    ((not al_null(xac_prune_def_name(F))) andalso (not al_truthy(xac_prune_maybe_contract_p(F)))).

%% Split top-level forms into (candidates . roots): candidates are contract-free defs directly inside
%% (module ...) forms; roots are every other form (module export lists excluded).
% -spec xac_prune_split_loop(list(any()), list(any()), list(any())) -> {list(any()), list(any())}.
xac_prune_split_loop(Forms, Cands, Roots) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Cands, Roots);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= module) andalso al_pairp(al_cdr(F))) of
                true ->
                    Sub = xac_prune_split_body(al_cdr(al_cdr(F)), Cands, Roots),
                    xac_prune_split_loop(al_cdr(Forms), al_car(Sub), al_cdr(Sub));
                false -> xac_prune_split_loop(al_cdr(Forms), Cands, al_cons(F, Roots))
            end
    end.

%% Classify the forms of one module body for xac-prune-split-loop.
% -spec xac_prune_split_body(any(), list(any()), list(any())) -> {list(any()), list(any())}.
xac_prune_split_body(Body, Cands, Roots) ->
    case (not (is_list(Body) andalso Body =/= [])) of
        true -> al_cons(Cands, Roots);
        false -> case al_truthy(xac_prune_candidate_p(al_car(Body))) of
            true -> xac_prune_split_body(al_cdr(Body), al_cons(al_car(Body), Cands), Roots);
            false -> case (al_pairp(al_car(Body)) andalso (al_car(al_car(Body)) =:= export)) of
                true -> xac_prune_split_body(al_cdr(Body), Cands, Roots);
                false -> xac_prune_split_body(al_cdr(Body), Cands, al_cons(al_car(Body), Roots))
            end
        end
    end.

%% One pass of the reachability fixpoint over indexed candidates: keep (and scan) every candidate whose base
%% name is referenced. Returns (changed kept-ids names).
% -spec xac_prune_pass(list(any()), integer(), #{integer() => boolean()}, xac_strset(), boolean()) -> list(any()).
xac_prune_pass(Cands, Idx, KeptIds, Names, Changed) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> al_vec([Changed, KeptIds, Names]);
        false ->
            F = al_car(Cands),
            Nm = xac_prune_def_name(F),
            case (maps:is_key(Idx, KeptIds) orelse (not maps:is_key(Nm, Names))) of
                true -> xac_prune_pass(al_cdr(Cands), al_wrap((Idx + 1)), KeptIds, Names, Changed);
                false ->
                    xac_prune_pass(
                        al_cdr(Cands),
                        al_wrap((Idx + 1)),
                        al_put(KeptIds, Idx, true),
                        xac_prune_scan_syms([F], Names),
                        true
                    )
            end
    end.

%% Iterate xac-prune-pass to a fixpoint; returns the final referenced-name set (kept candidates are exactly
%% those whose base name it contains).
% -spec xac_prune_fix(list(any()), #{integer() => boolean()}, xac_strset()) -> xac_strset().
xac_prune_fix(Cands, KeptIds, Names) ->
    R = xac_prune_pass(Cands, 0, KeptIds, Names, nil),
    case al_truthy(al_at(R, 0)) of
        true -> xac_prune_fix(Cands, al_at(R, 1), al_at(R, 2));
        false -> al_at(R, 2)
    end.

%% Base names of all candidates (kept or not) for export-list filtering.
% -spec xac_prune_cand_names(list(any()), xac_strset()) -> xac_strset().
xac_prune_cand_names(Cands, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> Acc;
        false -> xac_prune_cand_names(al_cdr(Cands), al_put(Acc, xac_prune_def_name(al_car(Cands)), true))
    end.

%% Drop exported names that only refer to pruned defs.
% -spec xac_prune_export_syms(any(), xac_strset(), list(any())) -> list(any()).
xac_prune_export_syms(Xs, Dropped, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (is_atom(al_car(Xs)) andalso maps:is_key(xac_sym_base_name(al_car(Xs)), Dropped)) of
            true -> xac_prune_export_syms(al_cdr(Xs), Dropped, Acc);
            false -> xac_prune_export_syms(al_cdr(Xs), Dropped, al_cons(al_car(Xs), Acc))
        end
    end.

%% Rewrite one module body, dropping pruned candidate defs and their export entries.
% -spec xac_prune_body(any(), xac_strset(), xac_strset(), list(any())) -> list(any()).
xac_prune_body(Body, Kept, Dropped, Acc) ->
    case (not (is_list(Body) andalso Body =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (al_truthy(xac_prune_candidate_p(al_car(Body))) andalso
            (not maps:is_key(xac_prune_def_name(al_car(Body)), Kept))) of
            true -> xac_prune_body(al_cdr(Body), Kept, Dropped, Acc);
            false -> case (al_pairp(al_car(Body)) andalso (al_car(al_car(Body)) =:= export)) of
                true -> xac_prune_body(
                    al_cdr(Body),
                    Kept,
                    Dropped,
                    al_cons(al_cons(export, xac_prune_export_syms(al_cdr(al_car(Body)), Dropped, nil)), Acc)
                );
                false -> xac_prune_body(al_cdr(Body), Kept, Dropped, al_cons(al_car(Body), Acc))
            end
        end
    end.

%% Rewrite top-level forms with every module body pruned.
% -spec xac_prune_forms_loop(list(any()), xac_strset(), xac_strset(), list(any())) -> list(any()).
xac_prune_forms_loop(Forms, Kept, Dropped, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            xac_prune_forms_loop(
                al_cdr(Forms),
                Kept,
                Dropped,
                al_cons(case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= module) andalso al_pairp(al_cdr(F))) of
                    true -> [module | al_cons(al_car(al_cdr(F)), xac_prune_body(al_cdr(al_cdr(F)), Kept, Dropped, nil))];
                    false -> F
                end, Acc)
            )
    end.

%% Names of pruned (unreachable) candidates that no kept candidate shares a base name with.
% -spec xac_prune_dropped(list(string()), xac_strset(), xac_strset()) -> xac_strset().
xac_prune_dropped(Names, Kept, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false -> case maps:is_key(al_car(Names), Kept) of
            true -> xac_prune_dropped(al_cdr(Names), Kept, Acc);
            false -> xac_prune_dropped(al_cdr(Names), Kept, al_put(Acc, al_car(Names), true))
        end
    end.

%% Prune a parsed program: returns (cons pruned-forms dropped-count).
% -spec xac_prune_verify_forms(list(any())) -> {list(any()), integer()}.
xac_prune_verify_forms(Forms) ->
    Sp = xac_prune_split_loop(Forms, nil, nil),
    Cands = al_car(Sp),
    Names0 = xac_prune_scan_syms(al_cdr(Sp), #{}),
    Kept = xac_prune_fix(Cands, #{}, Names0),
    Dropped = xac_prune_dropped(maps:keys(xac_prune_cand_names(Cands, #{})), Kept, #{}),
    case al_null(maps:keys(Dropped)) of
        true -> al_cons(Forms, 0);
        false -> al_cons(xac_prune_forms_loop(Forms, Kept, Dropped, nil), al_len(maps:keys(Dropped)))
    end.

%% Write the pruned extractor input next to `src` (or return `src` unchanged when nothing is pruned),
%% failing closed unless the pruned program round-trips through the reader.
% !caps: !fs
% -spec xac_prune_verify_file(string(), string(), string()) -> xac_result(any()).
xac_prune_verify_file(Src, Dir, Tag) ->
    xac_let_ok_with(
        e(al_cons(nil, ("parse error in " ++ Src ++ ": " ++ e))),
        (forms(xac_parse_lisp(read_file(Src))))(),
        [begin
            Pr = xac_prune_verify_forms(forms),
            case (al_cdr(Pr) =:= 0) of
                true -> al_cons(true, Src);
                false ->
                    Text = format_program(al_car(Pr)),
                    Dest = xac_path_join(Dir, (Tag ++ "_pruned.aln")),
                    xac_let_ok(
                        (roundtrip(xac_parse_lisp(Text)))(),
                        [case (roundtrip =:= al_car(Pr)) of
                            true ->
                                write_file(Dest, Text),
                                al_cons(true, Dest);
                            false -> al_cons(nil, "pruned verification source changed a kept form")
                        end]
                    )
            end
        end]
    ).

%% Strip top-level proof law declarations into a verified round-trippable runtime source file for pure compilation.
% !caps: !fs
% -spec xac_verify_runtime_source(string(), string()) -> xac_result(any()).
xac_verify_runtime_source(Source, Dir) ->
    xac_let_ok_with(
        e(al_cons(nil, ("parse error in " ++ Source ++ ": " ++ e))),
        (forms(xac_parse_lisp(read_file(Source))))(),
        [xac_let_ok(
            (projected(xac_verify_project_forms(forms, nil, 0, #{})))(),
            [begin
                Laws = al_cdr(projected),
                case (Laws =:= 0) of
                    true -> [true | al_cons(Source, Laws)];
                    false ->
                        RuntimeSrc = xac_path_join(Dir, "runtime.aln"),
                        RuntimeForms = al_car(projected),
                        RuntimeText = format_program(RuntimeForms),
                        xac_let_ok(
                            (roundtrip(xac_parse_lisp(RuntimeText)))(),
                            [case (roundtrip =:= RuntimeForms) of
                                true ->
                                    write_file(RuntimeSrc, RuntimeText),
                                    [true | al_cons(RuntimeSrc, Laws)];
                                false -> al_cons(nil, "runtime source projection changed an executable form")
                            end]
                        )
                end
            end]
        )]
    ).

%% Count functions with any contract/refinement and top-level law declarations across a parsed program.
% -spec xac_count_native_loop(list(any()), integer(), integer(), any(), xac_strintmap(), xac_strintmap(), xac_opts(), xac_modtypemap()) -> {integer(), integer()}.
xac_count_native_loop(Forms, SAcc, LAcc, CurMod, BaseTmap, Tmap, Mexps, Mtyps) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(SAcc, LAcc);
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= module) andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_car(al_cdr(F))) andalso
                al_pairp(al_cdr(al_cdr(F)))) of
                true -> Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                Mt = maps:get(Mname, Mtyps, nil),
                ModT0 = case (Mt =:= nil orelse Mt =:= []) of
                    true -> BaseTmap;
                    false -> xac_bind_imported_tkeys(maps:keys(Mt), Mname, nil, true, BaseTmap)
                end,
                ModT = xac_resolve_imp_tmap_loop(al_cdr(al_cdr(F)), Mname, ModT0, Mexps, Mtyps),
                Sub = xac_count_native_loop(al_cdr(al_cdr(F)), 0, 0, Mname, ModT, ModT, Mexps, Mtyps),
                xac_count_native_loop(
                    Rem,
                    (SAcc + al_car(Sub)),
                    (LAcc + al_cdr(Sub)),
                    CurMod,
                    BaseTmap,
                    Tmap,
                    Mexps,
                    Mtyps
                );
                false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                    true -> Nt = xac_apply_imp_types(F, CurMod, Tmap, Mexps, Mtyps),
                    xac_count_native_loop(Rem, SAcc, LAcc, CurMod, BaseTmap, Nt, Mexps, Mtyps);
                    false -> case al_truthy(xac_is_law_form_p(F)) of
                        true -> xac_count_native_loop(Rem, SAcc, (LAcc + 1), CurMod, BaseTmap, Tmap, Mexps, Mtyps);
                        false -> case al_truthy(xac_is_impl_form_p(F)) of
                            true -> Sub_1 = xac_count_native_loop(xac_impl_clauses(F), 0, 0, CurMod, BaseTmap, Tmap, Mexps, Mtyps),
                            xac_count_native_loop(
                                Rem,
                                (SAcc + al_car(Sub_1)),
                                (LAcc + al_cdr(Sub_1)),
                                CurMod,
                                BaseTmap,
                                Tmap,
                                Mexps,
                                Mtyps
                            );
                            false -> case al_truthy(xac_is_trait_form_p(F)) of
                                true -> Sub_2 = xac_count_native_loop(xac_trait_clauses(F), 0, 0, CurMod, BaseTmap, Tmap, Mexps, Mtyps),
                                xac_count_native_loop(
                                    Rem,
                                    (SAcc + al_car(Sub_2)),
                                    (LAcc + al_cdr(Sub_2)),
                                    CurMod,
                                    BaseTmap,
                                    Tmap,
                                    Mexps,
                                    Mtyps
                                );
                                false -> xac_count_native_loop(
                                    Rem,
                                    case al_truthy(xac_defun_has_any_contract_with(F, Tmap)) of
                                        true -> (SAcc + 1);
                                        false -> SAcc
                                    end,
                                    LAcc,
                                    CurMod,
                                    BaseTmap,
                                    Tmap,
                                    Mexps,
                                    Mtyps
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Parse a source file and count declared specs and laws for --verify-native completeness checks.
% !caps: !fs-ro
% -spec xac_count_native_specs_and_laws_file(string()) -> xac_result(any()).
xac_count_native_specs_and_laws_file(Path) ->
    xac_let_ok_with(
        e(al_cons(nil, ("parse error in " ++ Path ++ ": " ++ e))),
        (forms(xac_parse_lisp(read_file(Path))))(),
        [begin
            St = xac_collect_mod_tdecls_state(forms, nil, #{}, #{}),
            BaseT = al_car(St),
            Mtyps = al_cdr(St),
            TopT = xac_resolve_imp_tmap_loop(forms, nil, BaseT, #{}, Mtyps),
            al_cons(true, xac_count_native_loop(forms, 0, 0, nil, BaseT, TopT, #{}, Mtyps))
        end]
    ).

%% Advance past consecutive ASCII decimal digits starting at index i.
% -spec xac_scan_digits_end(string(), integer(), integer()) -> integer().
xac_scan_digits_end(S, I, N) ->
    case ((I < N) andalso (al_at(S, I) >= 48) andalso (al_at(S, I) =< 57)) of
        true -> xac_scan_digits_end(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Find the first whitespace-delimited key=<uint> metric in tool output.
% -spec xac_extract_stat_uint_loop(string(), string(), integer(), integer()) -> any().
xac_extract_stat_uint_loop(Text, Key, Klen, Start) ->
    Hit = xac_str_find_from(Text, Key, Start),
    case (Hit < 0) of
        true -> nil;
        false ->
            OkBnd = case (Hit =:= 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xac_ws_byte_p(al_at(Text, al_wrap((Hit - 1))))
            end,
            Dstart = al_wrap((Hit + Klen)),
            case al_truthy(OkBnd) of
                true ->
                    Dend = xac_scan_digits_end(Text, Dstart, al_len(Text)),
                    NumS = al_sub(Text, Dstart, Dend),
                    case ((Dend > Dstart) andalso
                        ((Dend =:= al_len(Text)) orelse al_truthy(xac_ws_byte_p(al_at(Text, Dend))))) of
                        true -> xac_parse_uint(NumS);
                        false -> xac_extract_stat_uint_loop(Text, Key, Klen, Dstart)
                    end;
                false -> xac_extract_stat_uint_loop(Text, Key, Klen, Dstart)
            end
    end.

%% Extract the first unsigned integer metric matching key from verifier or optimizer stats output.
% -spec xac_extract_stat_uint(string(), string()) -> any().
xac_extract_stat_uint(Text, Key) ->
    xac_extract_stat_uint_loop(Text, Key, al_len(Key), 0).

%% Scan tool output for the last whitespace-delimited key=<uint> metric to resist forged earlier lines.
% -spec xac_extract_stat_uint_last_loop(string(), string(), integer(), integer(), any()) -> any().
xac_extract_stat_uint_last_loop(Text, Key, Klen, Start, LastV) ->
    Hit = xac_str_find_from(Text, Key, Start),
    case (Hit < 0) of
        true -> LastV;
        false ->
            OkBnd = case (Hit =:= 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xac_ws_byte_p(al_at(Text, al_wrap((Hit - 1))))
            end,
            Dstart = al_wrap((Hit + Klen)),
            case al_truthy(OkBnd) of
                true ->
                    Dend = xac_scan_digits_end(Text, Dstart, al_len(Text)),
                    NumS = al_sub(Text, Dstart, Dend),
                    V = case ((Dend > Dstart) andalso
                        ((Dend =:= al_len(Text)) orelse al_truthy(xac_ws_byte_p(al_at(Text, Dend))))) of
                        true -> xac_parse_uint(NumS);
                        false -> nil
                    end,
                    xac_extract_stat_uint_last_loop(
                        Text,
                        Key,
                        Klen,
                        case (V =:= nil orelse V =:= []) of
                            true -> Dstart;
                            false -> Dend
                        end,
                        case (V =:= nil orelse V =:= []) of
                            true -> LastV;
                            false -> V
                        end
                    );
                false -> xac_extract_stat_uint_last_loop(Text, Key, Klen, Dstart, LastV)
            end
    end.

%% Extract the final unsigned integer metric matching key from verifier or optimizer stats output.
% -spec xac_extract_stat_uint_last(string(), string()) -> any().
xac_extract_stat_uint_last(Text, Key) ->
    xac_extract_stat_uint_last_loop(Text, Key, al_len(Key), 0, nil).

%% Return the first existing regular file path from a candidate list.
% !caps: (!fs-ro !try)
% -spec xac_probe_regular(xac_strlist()) -> any().
xac_probe_regular(Paths) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> nil;
        false -> case al_truthy(xac_regular_file_p(al_car(Paths))) of
            true -> al_car(Paths);
            false -> xac_probe_regular(al_cdr(Paths))
        end
    end.

%% Locate bench/verify/alien_opt_rules.lean relative to the running binary for --verify --opt certification.
% !caps: (!fs-ro !exec !try)
% -spec xac_resolve_opt_rules_lean(string()) -> any().
xac_resolve_opt_rules_lean(SelfDir) ->
    D = xac_real_self_dir(SelfDir),
    case al_truthy(xac_abs_path_p(D)) of
        true ->
            xac_probe_regular(
                [
                    xac_path_join(D, "../bench/verify/alien_opt_rules.lean"),
                    xac_path_join(D, "bench/verify/alien_opt_rules.lean")
                ]
            );
        false -> nil
    end.

%% Check whether a list of strings contains an exact match for needle.
% -spec xac_str_list_contains_p(xac_strlist(), string()) -> boolean().
xac_str_list_contains_p(Xs, Needle) ->
    xac_list_contains_p(Xs, Needle).

%% Check whether string s ends with suffix suf.
% -spec xac_str_ends_with_p(string(), string()) -> boolean().
xac_str_ends_with_p(S, Suf) ->
    Slen = al_len(S),
    Suflen = al_len(Suf),
    ((Slen >= Suflen) andalso (al_sub(S, al_wrap((Slen - Suflen)), Slen) =:= Suf)).

%% Check whether string s starts with prefix pfx.
% -spec xac_str_starts_with_p(string(), string()) -> boolean().
xac_str_starts_with_p(S, Pfx) ->
    Slen = al_len(S),
    Plen = al_len(Pfx),
    ((Slen >= Plen) andalso (al_sub(S, 0, Plen) =:= Pfx)).

%% Tail-recursively count elements of a list matching a pure predicate.
% -spec xac_list_count_p(list(A), fun((A) -> boolean()), integer()) -> integer().
xac_list_count_p(Xs, Pred, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            xac_list_count_p(
                al_cdr(Xs),
                Pred,
                case al_truthy(Pred(al_car(Xs))) of
                    true -> (Acc + 1);
                    false -> Acc
                end
            )
    end.

%% Count optimizer soundness theorems matching the opt_*_sound naming convention.
% -spec xac_count_opt_sound_thms(xac_strlist(), integer()) -> integer().
xac_count_opt_sound_thms(ThmNames, Acc) ->
    xac_list_count_p(
        ThmNames,
        fun(Nm) -> case al_truthy(xac_str_starts_with_p(Nm, "opt_")) of
                true ->
                    xac_str_ends_with_p(Nm, "_sound");
                false -> nil
            end end,
        Acc
    ).

%% Run alien-opt with --emit-lean-proof for --verify --opt, asserting rewritten == verified and disallowing --opt-laws.
% !caps: (!io !fs !exec !try)
% -spec xac_run_opt_for_verify(xac_opts(), string(), string()) -> xac_result(any()).
xac_run_opt_for_verify(Opts, SelfDir, SrcPath) ->
    case (not al_null(maps:get("opt-laws", Opts, nil))) of
        true -> al_cons(nil, "--verify --opt does not allow --opt-laws (custom uncertified rewrite laws cannot be kernel-certified)");
        false ->
            xac_let_ok(
                (opt_bin(xac_resolve_opt_bin(Opts, SelfDir)))(tmp_dir(xac_mktemp_dir("xa_cli_opt"))),
                [begin
                    TmpOpt = xac_path_join('tmp-dir', "opt.aln"),
                    TmpCert = xac_path_join('tmp-dir', "opt_cert.lean"),
                    WantStats = maps:get("opt-stats", Opts, nil),
                    Cmd = ['opt-bin', "--file", SrcPath, "--out", TmpOpt, "--emit-lean-proof", TmpCert, "--stats"],
                    Ex = sys_exec(Cmd, ""),
                    Rc = al_nth(0, Ex),
                    Out = al_nth(1, Ex),
                    Err = al_nth(2, Ex),
                    case ((not (Rc =:= 0)) orelse
                        (not al_truthy(xac_regular_file_p(TmpOpt))) orelse
                        (not al_truthy(xac_regular_file_p(TmpCert)))) of
                        true ->
                            xac_rm_temp_dir('tmp-dir'),
                            case al_null(maps:get("json", Opts, nil)) of
                                true -> xac_forward_io(Out, Err);
                                false -> nil
                            end,
                            al_cons(nil, case al_truthy(maps:get("json", Opts, nil)) of
                    true -> xac_pick_err_msg(Out, Err, "alien-opt proof-carrying optimization failed");
                    false -> "alien-opt proof-carrying optimization failed"
                end);
                        false ->
                            Combined = (Out ++ "\n" ++ Err),
                            Rw = xac_extract_stat_uint(Combined, "rewritten="),
                            Vf = xac_extract_stat_uint(Combined, "verified="),
                            case ((Rw =:= nil orelse Rw =:= []) orelse (Vf =:= nil orelse Vf =:= []) orelse (not (Rw == Vf))) of
                                true ->
                                    xac_safe_unlink(TmpOpt),
                                    xac_safe_unlink(TmpCert),
                                    xac_rm_temp_dir('tmp-dir'),
                                    al_cons(nil, ("alien-opt rewrite verification failed (rewritten=" ++ case (Rw =:= nil orelse Rw =:= []) of
                    true -> "missing";
                    false -> al_str(Rw)
                end ++ ", verified=" ++ case (Vf =:= nil orelse Vf =:= []) of
                    true -> "missing";
                    false -> al_str(Vf)
                end ++ ")"));
                                false ->
                                    case (al_truthy(WantStats) andalso al_null(maps:get("json", Opts, nil))) of
                                        true ->
                                            xac_write_stdout(Out),
                                            xac_write_stderr(Err);
                                        false -> nil
                                    end,
                                    al_cons(true, al_vec([al_cons('tmp-dir', TmpOpt), Rw]))
                            end
                    end
                end]
            )
    end.

%% Lex Lean 4 source (handling comments, raw/interpolated strings, and guillemets) to collect public theorems, namespace, and forbidden tokens.
% -spec xac_lean_scan_loop(string(), integer(), integer(), integer(), xac_strlist(), xac_strlist(), string(), integer(), list(integer())) -> list(any()).
xac_lean_scan_loop(S, I, N, Thm, ThmNames, Forb, ModName, Expect, Istk) ->
    case (I >= N) of
        true ->
            al_vec([
                Thm,
                lists:reverse(ThmNames),
                lists:reverse(Forb),
                case (al_len(ModName) =:= 0) of
                    true -> "AlienExtracted";
                    false -> ModName
                end
            ]);
        false ->
            C = al_at(S, I),
            case ((C =:= 45) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 45)) of
                true -> xac_lean_scan_loop(
                    S,
                    xac_lean_skip_line_comment(S, al_wrap((I + 2)), N),
                    N,
                    Thm,
                    ThmNames,
                    Forb,
                    ModName,
                    Expect,
                    Istk
                );
                false -> case ((C =:= 47) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 45)) of
                    true -> xac_lean_scan_loop(
                        S,
                        xac_lean_skip_block_comment(S, al_wrap((I + 2)), N, 1),
                        N,
                        Thm,
                        ThmNames,
                        Forb,
                        ModName,
                        Expect,
                        Istk
                    );
                    false -> case ((C =:= 194) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 171)) of
                        true -> xac_lean_scan_loop(S, al_wrap((I + 2)), N, Thm, ThmNames, Forb, ModName, Expect, Istk);
                        false -> case ((C =:= 194) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 187)) of
                            true -> xac_lean_scan_loop(S, al_wrap((I + 2)), N, Thm, ThmNames, Forb, ModName, 0, Istk);
                            false -> case ((C =:= 123) andalso (not (Istk =:= nil orelse Istk =:= []))) of
                                true -> xac_lean_scan_loop(
                                    S,
                                    al_wrap((I + 1)),
                                    N,
                                    Thm,
                                    ThmNames,
                                    Forb,
                                    ModName,
                                    0,
                                    al_cons(al_wrap((al_car(Istk) + 1)), al_cdr(Istk))
                                );
                                false -> case ((C =:= 125) andalso (not (Istk =:= nil orelse Istk =:= []))) of
                                    true -> case (al_car(Istk) =:= 0) of
                                        true ->
                                            Ir = xac_lean_skip_interp_str(S, al_wrap((I + 1)), N),
                                            case al_truthy(al_car(Ir)) of
                                                true -> xac_lean_scan_loop(S, al_cdr(Ir), N, Thm, ThmNames, Forb, ModName, 0, Istk);
                                                false -> xac_lean_scan_loop(S, al_cdr(Ir), N, Thm, ThmNames, Forb, ModName, 0, al_cdr(Istk))
                                            end;
                                        false ->
                                            xac_lean_scan_loop(
                                                S,
                                                al_wrap((I + 1)),
                                                N,
                                                Thm,
                                                ThmNames,
                                                Forb,
                                                ModName,
                                                0,
                                                al_cons(al_wrap((al_car(Istk) - 1)), al_cdr(Istk))
                                            )
                                    end;
                                    false -> case ((C =:= 33) andalso
                                        (al_wrap((I + 1)) < N) andalso
                                        (al_at(S, al_wrap((I + 1))) =:= 34) andalso
                                        (I > 0) andalso
                                        al_truthy(xac_lean_ident_char_p(al_at(S, al_wrap((I - 1)))))) of
                                        true -> Ir_1 = xac_lean_skip_interp_str(S, al_wrap((I + 2)), N),
                                        case al_truthy(al_car(Ir_1)) of
                                            true -> xac_lean_scan_loop(S, al_cdr(Ir_1), N, Thm, ThmNames, Forb, ModName, 0, al_cons(0, Istk));
                                            false -> xac_lean_scan_loop(S, al_cdr(Ir_1), N, Thm, ThmNames, Forb, ModName, 0, Istk)
                                        end;
                                        false -> case ((C =:= 114) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 35)) of
                                            true -> Hr = xac_lean_count_hashes(S, al_wrap((I + 1)), N, 0),
                                            Hashes = al_car(Hr),
                                            Qpos = al_cdr(Hr),
                                            case ((Hashes > 0) andalso (Qpos < N) andalso (al_at(S, Qpos) =:= 34)) of
                                                true ->
                                                    xac_lean_scan_loop(
                                                        S,
                                                        xac_lean_skip_raw_str(S, al_wrap((Qpos + 1)), N, Hashes),
                                                        N,
                                                        Thm,
                                                        ThmNames,
                                                        Forb,
                                                        ModName,
                                                        0,
                                                        Istk
                                                    );
                                                false ->
                                                    End = xac_lean_scan_ident_end(S, al_wrap((I + 1)), N),
                                                    Tok = al_sub(S, I, End),
                                                    Nforb = case al_truthy(xac_lean_forbidden_tok_p(Tok)) of
                                                        true -> al_cons(Tok, Forb);
                                                        false -> Forb
                                                    end,
                                                    case (Expect =:= 1) of
                                                        true -> xac_lean_scan_loop(S, End, N, (Thm + 1), al_cons(Tok, ThmNames), Nforb, ModName, 0, Istk);
                                                        false -> case (Expect =:= 2) of
                                                            true -> Mn = case (al_len(ModName) =:= 0) of
                                                                true -> Tok;
                                                                false -> ModName
                                                            end,
                                                            xac_lean_scan_loop(S, End, N, Thm, ThmNames, Nforb, Mn, 0, Istk);
                                                            false -> xac_lean_scan_loop(S, End, N, Thm, ThmNames, Nforb, ModName, 0, Istk)
                                                        end
                                                    end
                                            end;
                                            false -> case (C =:= 34) of
                                                true -> xac_lean_scan_loop(
                                                    S,
                                                    xac_lean_skip_str(S, al_wrap((I + 1)), N),
                                                    N,
                                                    Thm,
                                                    ThmNames,
                                                    Forb,
                                                    ModName,
                                                    0,
                                                    Istk
                                                );
                                                false -> case (C =:= 39) of
                                                    true -> xac_lean_scan_loop(
                                                        S,
                                                        xac_lean_skip_char(S, al_wrap((I + 1)), N),
                                                        N,
                                                        Thm,
                                                        ThmNames,
                                                        Forb,
                                                        ModName,
                                                        0,
                                                        Istk
                                                    );
                                                    false -> case al_truthy(xac_lean_ident_start_p(C)) of
                                                        true -> End_1 = xac_lean_scan_ident_end(S, al_wrap((I + 1)), N),
                                                        Tok_1 = al_sub(S, I, End_1),
                                                        Nforb_1 = case al_truthy(xac_lean_forbidden_tok_p(Tok_1)) of
                                                            true -> al_cons(Tok_1, Forb);
                                                            false -> Forb
                                                        end,
                                                        case (Expect =:= 1) of
                                                            true -> xac_lean_scan_loop(S, End_1, N, (Thm + 1), al_cons(Tok_1, ThmNames), Nforb_1, ModName, 0, Istk);
                                                            false -> case (Expect =:= 2) of
                                                                true -> Mn_1 = case (al_len(ModName) =:= 0) of
                                                                    true -> Tok_1;
                                                                    false -> ModName
                                                                end,
                                                                xac_lean_scan_loop(S, End_1, N, Thm, ThmNames, Nforb_1, Mn_1, 0, Istk);
                                                                false -> case (Tok_1 =:= "private") of
                                                                    true -> xac_lean_scan_loop(S, End_1, N, Thm, ThmNames, Nforb_1, ModName, 3, Istk);
                                                                    false -> case (Tok_1 =:= "theorem") of
                                                                        true -> xac_lean_scan_loop(
                                                                            S,
                                                                            End_1,
                                                                            N,
                                                                            Thm,
                                                                            ThmNames,
                                                                            Nforb_1,
                                                                            ModName,
                                                                            case (Expect =:= 3) of
                                                                                true -> 0;
                                                                                false -> 1
                                                                            end,
                                                                            Istk
                                                                        );
                                                                        false -> case (Tok_1 =:= "namespace") of
                                                                            true -> xac_lean_scan_loop(S, End_1, N, Thm, ThmNames, Nforb_1, ModName, 2, Istk);
                                                                            false -> xac_lean_scan_loop(S, End_1, N, Thm, ThmNames, Nforb_1, ModName, 0, Istk)
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end;
                                                        false -> case al_truthy(xac_ws_byte_p(C)) of
                                                            true -> xac_lean_scan_loop(S, al_wrap((I + 1)), N, Thm, ThmNames, Forb, ModName, Expect, Istk);
                                                            false -> xac_lean_scan_loop(S, al_wrap((I + 1)), N, Thm, ThmNames, Forb, ModName, 0, Istk)
                                                        end
                                                    end
                                                end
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

%% A `<fn>_spec` theorem name: the extracted proof of a declared user contract. Such a theorem is never a
%% synthetic helper, whatever namespace its function lives in.
% -spec xac_spec_suffix_p(string()) -> boolean().
xac_spec_suffix_p(Tname) ->
    case (al_len(Tname) >= 6) of true -> xac_str_ends_with_p(Tname, "_spec"); false -> nil end.

%% Identify built-in extracted Lean 4 prelude helper theorems, and the synthetic Wave-T9C `__xat_*`
%% monomorphized trait helpers, excluded from user theorem counts. A `*_spec` theorem is excluded from that
%% exclusion: `__xat_impl_<trait>_<ty>_<method>_spec` proves a contract the user declared on a trait impl
%% method, so dropping it would let the proof-count gate pass a program whose contract was never proved.
% -spec xac_prelude_thm_p(string()) -> boolean().
xac_prelude_thm_p(Tname) ->
    case (Tname =:= "aTruth_aBool") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Tname =:= "aTruth_if_true_nil") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xac_str_starts_with_p(Tname, "__xal_vlen_") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case case al_truthy(xac_str_starts_with_p(Tname, "__xat_")) of
                                true ->
                                    (not al_truthy(xac_spec_suffix_p(Tname)));
                                false -> nil
                            end of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    ((Tname =:= "aMapGetList_remove_ne") orelse
                                        (Tname =:= "aMapGetOrList_remove_ne") orelse
                                        (Tname =:= "aMapAnyDataTagCmp_sym") orelse
                                        (Tname =:= "aMapAnyDataTagCmp_str") orelse
                                        (Tname =:= "aMapAnyDataTagCmp_nil") orelse
                                        (Tname =:= "aMapHasList_put_eq") orelse
                                        (Tname =:= "aMapHasList_put_ne") orelse
                                        (Tname =:= "aMapHasList_remove_eq") orelse
                                        (Tname =:= "aMapHasList_remove_ne") orelse
                                        (Tname =:= "aI64VecLenTyped_set") orelse
                                        (Tname =:= "aI32VecLenTyped_set") orelse
                                        (Tname =:= "aU8VecLenTyped_set") orelse
                                        (Tname =:= "aF32VecLenTyped_set") orelse
                                        (Tname =:= "aF32VecLenTyped_scale"))
                            end
                    end
            end
    end.

%% Identify non-prelude extracted Lean 4 contract specification theorems ending in '_spec'.
% -spec xac_spec_thm_p(string()) -> boolean().
xac_spec_thm_p(Tname) ->
    case al_truthy(xac_spec_suffix_p(Tname)) of
        true ->
            (not al_truthy(xac_prelude_thm_p(Tname)));
        false -> nil
    end.

%% Count extracted user *_spec contract theorems in a scanned Lean 4 file.
% -spec xac_count_spec_thms(xac_strlist(), integer()) -> integer().
xac_count_spec_thms(ThmNames, Acc) ->
    xac_list_count_p(ThmNames, fun xac_spec_thm_p/1, Acc).

%% Count non-prelude theorems in a scanned Lean 4 file.
% -spec xac_count_user_thms(xac_strlist(), integer()) -> integer().
xac_count_user_thms(ThmNames, Acc) ->
    xac_list_count_p(ThmNames, fun(Nm) -> (not al_truthy(xac_prelude_thm_p(Nm))) end, Acc).

%% Count extracted law_* theorems in a scanned Lean 4 file.
% -spec xac_count_law_thms(xac_strlist(), integer()) -> integer().
xac_count_law_thms(ThmNames, Acc) ->
    xac_list_count_p(ThmNames, fun(Nm) -> xac_str_starts_with_p(Nm, "law_") end, Acc).

%% Count theorems that are contract specs or laws, each ONCE (F4): a law named `foo-spec` (theorem `law_foo_spec`)
%% must not satisfy both counts and so mask a contract whose spec theorem the extractor dropped.
% -spec xac_count_spec_or_law_thms(xac_strlist(), integer()) -> integer().
xac_count_spec_or_law_thms(ThmNames, Acc) ->
    xac_list_count_p(
        ThmNames,
        fun(Nm) -> case xac_spec_thm_p(Nm) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xac_str_starts_with_p(Nm, "law_")
            end end,
        Acc
    ).

%% Scan a Lean 4 source buffer inside a fresh arena and return theorem list, forbidden tokens, and namespace.
% -spec xac_lean_scan_tokens(any()) -> list(any()).
xac_lean_scan_tokens(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> al_vec([0, nil, nil, "AlienExtracted"]);
        false ->
            % with-arena
            xac_lean_scan_loop(S, 0, al_len(S), 0, nil, nil, "", 0, nil)
    end.

%% Generate '#print axioms <mod>.<thm>' lines for every theorem to be checked by the Lean 4 kernel.
% -spec xac_build_print_axioms_loop(string(), xac_strlist(), xac_strlist()) -> string().
xac_build_print_axioms_loop(ModName, ThmNames, Acc) ->
    case (ThmNames =:= nil orelse ThmNames =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xac_build_print_axioms_loop(
                ModName,
                al_cdr(ThmNames),
                al_cons(("#print axioms " ++ ModName ++ "." ++ al_car(ThmNames) ++ "\n"), Acc)
            )
    end.

%% Whitelist the three standard Lean 4 kernel axioms (propext, Classical.choice, Quot.sound).
% -spec xac_allowed_axiom_p(string()) -> boolean().
xac_allowed_axiom_p(Ax) ->
    ((Ax =:= "propext") orelse (Ax =:= "Classical.choice") orelse (Ax =:= "Quot.sound")).

%% Advance past LF, CR, or CRLF at nl to the start index of the following line.
% local
% -spec xac_next_line_pos(string(), integer(), integer()) -> integer().
xac_next_line_pos(S, Nl, N) ->
    case (Nl >= N) of
        true -> N;
        false -> case ((al_at(S, Nl) =:= 13) andalso
            (al_wrap((Nl + 1)) < N) andalso
            (al_at(S, al_wrap((Nl + 1))) =:= 10)) of
            true -> al_wrap((Nl + 2));
            false -> al_wrap((Nl + 1))
        end
    end.

%% Verify every byte in a reported Lean theorem name is printable non-whitespace without brackets or double quotes.
% local
% -spec xac_axiom_thm_name_ok_loop(string(), integer(), integer()) -> boolean().
xac_axiom_thm_name_ok_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            C = al_at(S, I),
            case ((C =< 32) orelse (C =:= 127) orelse (C =:= 91) orelse (C =:= 93) orelse (C =:= 34)) of
                true -> nil;
                false -> xac_axiom_thm_name_ok_loop(S, al_wrap((I + 1)), N)
            end
    end.

%% Check whether a continuation line starts with horizontal whitespace and holds non-whitespace content.
% local
% -spec xac_axiom_cont_line_p(string()) -> boolean().
xac_axiom_cont_line_p(Line) ->
    ((al_len(Line) > 0) andalso
        ((al_at(Line, 0) =:= 32) orelse (al_at(Line, 0) =:= 9)) andalso
        (al_len(xac_trim(Line)) > 0)).

%% Join bounded indented continuation lines from the opening '[' tail through the closing ']', failing closed on malformed wraps.
% local
% -spec xac_collect_axiom_body(string(), string(), integer(), integer(), integer(), string(), xac_strlist()) -> xac_result(any()).
xac_collect_axiom_body(Text, Seg, Pos, N, ContRem, Tname, Acc) ->
    NestedLb = xac_str_find_from(Seg, "[", 0),
    Rb = xac_str_find_from(Seg, "]", 0),
    case (NestedLb >= 0) of
        true -> al_cons(nil, ("malformed Lean axiom report: nested '[' in " ++ Tname));
        false -> case (Rb >= 0) of
            true -> case (not (al_wrap((Rb + 1)) =:= al_len(Seg))) of
                true -> al_cons(nil, ("malformed Lean axiom report: trailing text after ']' in " ++ Tname));
                false ->
                    Body = bytes_concat(lists:reverse(al_cons(al_sub(Seg, 0, Rb), Acc))),
                    [true | al_cons(Body, Pos)]
            end;
            false -> case (ContRem =< 0) of
                true -> al_cons(nil, ("malformed Lean axiom report: too many continuation lines in " ++ Tname));
                false -> case (Pos >= N) of
                    true -> al_cons(nil, ("malformed Lean axiom report: unclosed '[' in " ++ Tname));
                    false -> Nl2 = xac_find_nl(Text, Pos, N),
                    Cln = al_sub(Text, Pos, Nl2),
                    Nxt2 = xac_next_line_pos(Text, Nl2, N),
                    case (not al_truthy(xac_axiom_cont_line_p(Cln))) of
                        true -> al_cons(nil, ("malformed Lean axiom report: unclosed '[' in " ++ Tname));
                        false ->
                            xac_collect_axiom_body(
                                Text,
                                Cln,
                                Nxt2,
                                N,
                                al_wrap((ContRem - 1)),
                                Tname,
                                ["\n" | al_cons(Seg, Acc)]
                            )
                    end
                end
            end
        end
    end.

%% Check whether a trimmed axiom token contains embedded ASCII whitespace (e.g. a missing comma).
% local
% -spec xac_has_ws_loop(string(), integer(), integer()) -> boolean().
xac_has_ws_loop(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xac_ws_byte_p(al_at(S, I))) of
            true -> true;
            false -> xac_has_ws_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Parse and validate a non-empty comma-separated Lean 4 axiom list against the allowed axiom whitelist.
% -spec xac_split_check_axioms_loop(string(), integer(), integer(), boolean()) -> any().
xac_split_check_axioms_loop(S, I, N, AccOk) ->
    case (I > N) of
        true -> AccOk;
        false ->
            Comma = xac_str_find_from(S, ",", I),
            End = case (Comma < 0) of
                true -> N;
                false -> Comma
            end,
            Item = xac_trim(al_sub(S, I, End)),
            Nxt = case (Comma < 0) of
                true -> al_wrap((N + 1));
                false -> al_wrap((Comma + 1))
            end,
            case (al_len(Item) =:= 0) of
                true -> al_cons(nil, "");
                false -> case al_truthy(xac_has_ws_loop(Item, 0, al_len(Item))) of
                    true -> al_cons(nil, " ");
                    false -> case al_truthy(xac_allowed_axiom_p(Item)) of
                        true -> xac_split_check_axioms_loop(S, Nxt, N, true);
                        false -> al_cons(nil, Item)
                    end
                end
            end
    end.

%% Extract the column-0 single-quoted theorem name ending at pos from a Lean 4 '#print axioms' output line.
% -spec xac_extract_quoted_thm(string(), integer()) -> any().
xac_extract_quoted_thm(Line, Pos) ->
    case ((Pos =< 1) orelse
        (Pos >= al_len(Line)) orelse
        (not (al_at(Line, 0) =:= 39)) orelse
        (not (al_at(Line, Pos) =:= 39))) of
        true -> nil;
        false ->
            Tname = al_sub(Line, 1, Pos),
            case al_truthy(xac_axiom_thm_name_ok_loop(Tname, 0, al_len(Tname))) of
                true -> Tname;
                false -> nil
            end
    end.

%% Parse all '#print axioms' lines (including bounded multi-line wrapped lists) from Lean 4 output, rejecting malformed reports or forbidden axioms.
% -spec xac_scan_axiom_lines(string(), integer(), integer(), xac_strset()) -> xac_result(any()).
xac_scan_axiom_lines(Text, I, N, Reported) ->
    case (I >= N) of
        true -> al_cons(true, Reported);
        false ->
            Nl = xac_find_nl(Text, I, N),
            Line = al_sub(Text, I, Nl),
            Nxt = xac_next_line_pos(Text, Nl, N),
            DepPos = xac_str_find_from(Line, "' depends on axioms: [", 0),
            NoaxPos = xac_str_find_from(Line, "' does not depend on any axioms", 0),
            case (al_len(xac_trim(Line)) =:= 0) of
                true -> xac_scan_axiom_lines(Text, Nxt, N, Reported);
                false -> case (DepPos >= 0) of
                    true -> Tname = xac_extract_quoted_thm(Line, DepPos),
                    case (Tname =:= nil orelse Tname =:= []) of
                        true -> al_cons(nil, ("malformed Lean axiom report: " ++ Line));
                        false ->
                            xac_let_ok(
                                (collected(
                                    xac_collect_axiom_body(
                                        Text,
                                        al_sub(Line, al_wrap((DepPos + 22)), al_len(Line)),
                                        Nxt,
                                        N,
                                        8,
                                        Tname,
                                        nil
                                    )
                                ))(),
                                [begin
                                    AxBody = al_car(collected),
                                    NextI = al_cdr(collected),
                                    Chk = xac_split_check_axioms_loop(AxBody, 0, al_len(AxBody), nil),
                                    case (not (Chk =:= true)) of
                                        true ->
                                            case ((is_list(Chk) andalso Chk =/= []) andalso (al_len(al_cdr(Chk)) =:= 0)) of
                                                true -> al_cons(nil, ("malformed Lean axiom report: empty axiom entry in " ++ Tname));
                                                false -> case ((is_list(Chk) andalso Chk =/= []) andalso (al_cdr(Chk) =:= " ")) of
                                                    true -> al_cons(nil, ("malformed Lean axiom report: missing comma in " ++ Tname));
                                                    false -> al_cons(nil, ("forbidden Lean axiom in " ++ Tname ++ ": " ++ case (is_list(Chk) andalso Chk =/= []) of
                                    true -> al_cdr(Chk);
                                    false -> AxBody
                                end))
                                                end
                                            end;
                                        false -> xac_scan_axiom_lines(Text, NextI, N, al_put(Reported, Tname, true))
                                    end
                                end]
                            )
                    end;
                    false -> case (NoaxPos >= 0) of
                        true -> Tname_1 = xac_extract_quoted_thm(Line, NoaxPos),
                        case ((Tname_1 =:= nil orelse Tname_1 =:= []) orelse
                            (not (al_wrap((NoaxPos + 31)) =:= al_len(Line)))) of
                            true -> al_cons(nil, ("malformed Lean axiom report: " ++ Line));
                            false -> xac_scan_axiom_lines(Text, Nxt, N, al_put(Reported, Tname_1, true))
                        end;
                        false -> al_cons(nil, ("malformed Lean axiom report: " ++ Line))
                    end
                end
            end
    end.

%% Verify that every expected theorem in mod-name appeared in Lean 4's '#print axioms' output.
% -spec xac_check_all_thms_reported(string(), xac_strlist(), xac_strset()) -> xac_result(any()).
xac_check_all_thms_reported(ModName, ThmNames, Reported) ->
    case (ThmNames =:= nil orelse ThmNames =:= []) of
        true -> [true];
        false ->
            Full = (ModName ++ "." ++ al_car(ThmNames)),
            case maps:is_key(Full, Reported) of
                true -> xac_check_all_thms_reported(ModName, al_cdr(ThmNames), Reported);
                false -> al_cons(nil, ("missing Lean #print axioms verification for " ++ Full))
            end
    end.

%% Confirm Lean 4 reported axioms for every theorem and depended only on whitelisted kernel axioms.
% -spec xac_verify_axioms_output(string(), string(), xac_strlist()) -> xac_result(any()).
xac_verify_axioms_output(FullK, ModName, ThmNames) ->
    xac_let_ok(
        (reported(xac_scan_axiom_lines(FullK, 0, al_len(FullK), #{})))(),
        [xac_check_all_thms_reported(ModName, ThmNames, reported)]
    ).

%% Kernel-check alien_opt_rules.lean and the emitted AlienOptCert Lean certificate with zero sorry/warnings/forbidden axioms.
% !caps: (!fs-ro !exec !try)
% -spec xac_verify_opt_cert(string(), string(), string(), integer()) -> xac_result(any()).
xac_verify_opt_cert(LeanExe, OptDir, SelfDir, ExpectedRw) ->
    CertPath = xac_path_join(OptDir, "opt_cert.lean"),
    case (not al_truthy(xac_regular_file_p(CertPath))) of
        true -> al_cons(nil, "alien-opt did not emit Lean proof certificate");
        false ->
            CertTxt = read_file(CertPath),
            Toks = xac_lean_scan_tokens(CertTxt),
            ThmNames = al_at(Toks, 1),
            ThmCnt = xac_proper_list_len_loop(ThmNames, 0),
            SoundCnt = xac_count_opt_sound_thms(ThmNames, 0),
            Forb = al_at(Toks, 2),
            ModName = al_at(Toks, 3),
            case (not (Forb =:= nil orelse Forb =:= [])) of
                true -> al_cons(nil, ("alien-opt Lean certificate contains forbidden token (" ++ al_car(Forb) ++ ")"));
                false -> case (not (ModName =:= "AlienOptCert")) of
                    true -> al_cons(nil, ("alien-opt Lean certificate has unexpected namespace: " ++ ModName));
                    false -> case ((not al_truthy(xac_str_list_contains_p(ThmNames, "opt_cert_laws_certified"))) orelse
                        (not al_truthy(xac_str_list_contains_p(ThmNames, "opt_cert_steps_certified")))) of
                        true -> al_cons(nil, "alien-opt Lean certificate missing opt_cert_laws_certified / opt_cert_steps_certified");
                        false -> case ((ThmCnt < (2 + ExpectedRw)) orelse (SoundCnt < ExpectedRw)) of
                            true -> al_cons(nil, ("alien-opt Lean certificate incomplete: opt_theorems=" ++ al_str(ThmCnt) ++ " (opt_*_sound=" ++ al_str(SoundCnt) ++ "), required >= " ++ al_str((2 + ExpectedRw)) ++ " for rewritten=" ++ al_str(ExpectedRw)));
                            false -> RulesPath = xac_resolve_opt_rules_lean(SelfDir),
                            case (RulesPath =:= nil orelse RulesPath =:= []) of
                                true -> al_cons(nil, "bench/verify/alien_opt_rules.lean not found (required for --verify --opt)");
                                false ->
                                    RulesToks = xac_lean_scan_tokens(read_file(RulesPath)),
                                    RulesThms = al_at(RulesToks, 1),
                                    RulesForb = al_at(RulesToks, 2),
                                    RulesMod = al_at(RulesToks, 3),
                                    case (not (RulesForb =:= nil orelse RulesForb =:= [])) of
                                        true -> al_cons(nil, ("alien_opt_rules.lean contains forbidden token (" ++ al_car(RulesForb) ++ ")"));
                                        false -> case ((not (RulesMod =:= "AlienOptRules")) orelse (RulesThms =:= nil orelse RulesThms =:= [])) of
                                            true -> al_cons(nil, ("alien_opt_rules.lean missing AlienOptRules theorems (mod=" ++ RulesMod ++ ")"));
                                            false -> RulesDir = xac_dirname(RulesPath),
                                            OleanPath = xac_path_join(OptDir, "alien_opt_rules.olean"),
                                            ExR = sys_exec([LeanExe, "-R", RulesDir, "-o", OleanPath, RulesPath], ""),
                                            RcR = al_nth(0, ExR),
                                            OutR = al_nth(1, ExR),
                                            ErrR = al_nth(2, ExR),
                                            FullR = (OutR ++ "\n" ++ ErrR),
                                            BtSorry = ("uses " ++ bytes_byte(96) ++ "sorry" ++ bytes_byte(96)),
                                            case ((not (RcR =:= 0)) orelse (not al_truthy(xac_regular_file_p(OleanPath)))) of
                                                true -> al_cons(nil, xac_pick_lean_err_msg(OutR, ErrR, "Lean 4 compilation of alien_opt_rules.lean failed"));
                                                false -> case (al_truthy(xac_str_contains_p(FullR, "sorryAx")) orelse
                                                    al_truthy(xac_str_contains_p(FullR, "uses 'sorry'")) orelse
                                                    al_truthy(xac_str_contains_p(FullR, BtSorry))) of
                                                    true -> al_cons(nil, "alien_opt_rules.lean output references sorryAx/sorry");
                                                    false -> case al_truthy(xac_has_lean_warning_p(FullR)) of
                                                        true -> al_cons(nil, xac_pick_lean_err_msg(OutR, ErrR, "alien_opt_rules.lean emitted a Lean 4 warning"));
                                                        false -> xac_let_ok_with(
                                                            e(al_cons(nil, ("alien_opt_rules.lean axiom check failed: " ++ e))),
                                                            (a__rules(xac_verify_axioms_output(FullR, RulesMod, RulesThms)))(),
                                                            [begin
                                                                ExC = sys_exec(["/usr/bin/env", ("LEAN_PATH=" ++ OptDir), LeanExe, CertPath], ""),
                                                                RcC = al_nth(0, ExC),
                                                                OutC = al_nth(1, ExC),
                                                                ErrC = al_nth(2, ExC),
                                                                FullC = (OutC ++ "\n" ++ ErrC),
                                                                case (not (RcC =:= 0)) of
                                                                    true -> al_cons(nil, xac_pick_lean_err_msg(OutC, ErrC, "Lean 4 kernel verification of alien-opt certificate failed"));
                                                                    false -> case (al_truthy(xac_str_contains_p(FullC, "sorryAx")) orelse
                                                                        al_truthy(xac_str_contains_p(FullC, "uses 'sorry'")) orelse
                                                                        al_truthy(xac_str_contains_p(FullC, BtSorry))) of
                                                                        true -> al_cons(nil, "alien-opt Lean certificate output references sorryAx/sorry");
                                                                        false -> case al_truthy(xac_has_lean_warning_p(FullC)) of
                                                                            true -> al_cons(nil, xac_pick_lean_err_msg(OutC, ErrC, "alien-opt Lean certificate emitted a Lean 4 warning"));
                                                                            false -> xac_let_ok_with(
                                                                                e(al_cons(nil, ("alien-opt certificate axiom check failed: " ++ e))),
                                                                                (a__ax(xac_verify_axioms_output(FullC, ModName, ThmNames)))(),
                                                                                [al_cons(true, ThmCnt)]
                                                                            )
                                                                        end
                                                                    end
                                                                end
                                                            end]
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

%% Fingerprint the verified source with SHA-256 and print the --verify success report in JSON or text format.
% !caps: (!io !fs !exec)
% -spec xac_emit_verify_ok(xac_opts(), string(), string(), integer(), integer(), integer(), integer(), integer()) -> integer().
xac_emit_verify_ok(Opts, Path, Source, Contracts, Theorems, OptThms, LeanLines, T0) ->
    HashLine = xac_macro_digest(read_file(Source)),
    Ms = xac_format_ms((sys_time_ns() - T0)),
    case (al_len(HashLine) < 64) of
        true -> xac_err_opts(Opts, "verify", "could not fingerprint checked source", 1, T0);
        false ->
            Digest = al_sub(HashLine, 0, 64),
            case al_truthy(maps:get("json", Opts, nil)) of
                true ->
                    print(
                        bytes_concat(
                            [
                                "{\"ok\":true,\"stage\":\"verify\",\"file\":",
                                xac_json_str(Path),
                                ",\"source_sha256\":",
                                xac_json_str(Digest),
                                ",\"optimized_contracts_checked\":",
                                case al_truthy(maps:get("opt", Opts, nil)) of
                                    true -> "true";
                                    false -> "false"
                                end,
                                ",\"pure\":true,\"caps\":\"none\",\"lean_exit\":0,\"contracts\":",
                                al_str(Contracts),
                                ",\"theorems\":",
                                al_str(Theorems),
                                case (OptThms > 0) of
                                    true -> (",\"opt_theorems\":" ++ al_str(OptThms));
                                    false -> ""
                                end,
                                ",\"sorry\":0,\"lean_lines\":",
                                al_str(LeanLines),
                                ",\"ms\":",
                                Ms,
                                "}"
                            ]
                        )
                    );
                false ->
                    print(
                        ("[VERIFIED] " ++ Path ++ " (SHA-256 " ++ Digest ++ ")" ++ ": pure --caps none OK, Lean 4 kernel exit=0" ++ ", contracts=" ++ al_str(Contracts) ++ ", theorems=" ++ al_str(Theorems) ++ case (OptThms > 0) of
                            true -> (", opt_theorems=" ++ al_str(OptThms));
                            false -> ""
                        end ++ ", sorry=0 (" ++ al_str(LeanLines) ++ " lines) in " ++ Ms ++ " ms")
                    )
            end,
            0
    end.

%% Extract the (module-helper-pruned) source via alien-lean, check forbidden tokens and theorem counts, append #print axioms, and run the Lean 4 kernel.
% !caps: (!io !fs !exec !try)
% -spec xac_verify_lean_kernel(xac_opts(), string(), string(), string(), string(), integer(), integer(), integer(), integer(), boolean()) -> integer().
xac_verify_lean_kernel(Opts, FileP, LeanBin, LeanExe, WorkSrc, ContractsCnt, LawsCnt, OptThms, T0, EmitOk) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "verify", e, 1, T0)),
        (lean_dir(xac_mktemp_dir("xa_ver_lean")))(),
        [begin
            TmpLean = xac_path_join('lean-dir', "verify.lean"),
            Pr = xac_prune_verify_file(WorkSrc, 'lean-dir', "lean_input"),
            ExGen = case al_truthy(al_car(Pr)) of
                true -> sys_exec([LeanBin, "--file", al_cdr(Pr), "--out", TmpLean, "--stats"], "");
                false -> [1, "", al_cdr(Pr)]
            end,
            RcGen = al_nth(0, ExGen),
            OutGen = al_nth(1, ExGen),
            ErrGen = al_nth(2, ExGen),
            case ((not (RcGen =:= 0)) orelse (not al_truthy(xac_regular_file_p(TmpLean)))) of
                true ->
                    xac_rm_temp_dir('lean-dir'),
                    xac_err_opts(
                        Opts,
                        "verify",
                        xac_pick_err_msg(OutGen, ErrGen, "alien-lean failed"),
                        case (RcGen =:= 0) of
                            true -> 1;
                            false -> xac_norm_rc(RcGen)
                        end,
                        T0
                    );
                false ->
                    LeanTxt = read_file(TmpLean),
                    Toks = xac_lean_scan_tokens(LeanTxt),
                    ThmNames = al_at(Toks, 1),
                    Theorems = xac_count_user_thms(ThmNames, 0),
                    SpecTheorems = xac_count_spec_thms(ThmNames, 0),
                    LawTheorems = xac_count_law_thms(ThmNames, 0),
                    SpecLawTheorems = xac_count_spec_or_law_thms(ThmNames, 0),
                    Forb = al_at(Toks, 2),
                    ModName = al_at(Toks, 3),
                    LeanLines = xac_count_lines(LeanTxt),
                    case (not (Forb =:= nil orelse Forb =:= [])) of
                        true -> xac_rm_temp_dir('lean-dir'),
                        xac_err_opts(
                            Opts,
                            "verify",
                            ("Lean proof contains forbidden construct (" ++ al_car(Forb) ++ "): sorry/admit/sorryAx/axiom/opaque/unsafe/implemented_by/extern/partial/native_decide are disallowed"),
                            1,
                            T0
                        );
                        false -> case (SpecTheorems < ContractsCnt) of
                            true -> xac_rm_temp_dir('lean-dir'),
                            xac_err_opts(
                                Opts,
                                "verify",
                                ("Lean proof count (" ++ al_str(SpecTheorems) ++ ") < declared contracts (" ++ al_str(ContractsCnt) ++ ")"),
                                1,
                                T0
                            );
                            false -> case (LawTheorems < LawsCnt) of
                                true -> xac_rm_temp_dir('lean-dir'),
                                xac_err_opts(
                                    Opts,
                                    "verify",
                                    ("Lean law proof count (" ++ al_str(LawTheorems) ++ ") < declared laws (" ++ al_str(LawsCnt) ++ ")"),
                                    1,
                                    T0
                                );
                                false -> case (SpecLawTheorems < (ContractsCnt + LawsCnt)) of
                                    true -> xac_rm_temp_dir('lean-dir'),
                                    xac_err_opts(
                                        Opts,
                                        "verify",
                                        ("Lean spec+law proof count (" ++ al_str(SpecLawTheorems) ++ ") < declared contracts + laws (" ++ al_str((ContractsCnt + LawsCnt)) ++ ")"),
                                        1,
                                        T0
                                    );
                                    false -> case (not (ThmNames =:= nil orelse ThmNames =:= [])) of
                                        true ->
                                            AxCmds = xac_build_print_axioms_loop(ModName, ThmNames, nil),
                                            write_file(TmpLean, (LeanTxt ++ "\n" ++ AxCmds));
                                        false -> nil
                                    end,
                                    ExK = sys_exec([LeanExe, TmpLean], ""),
                                    RcK = al_nth(0, ExK),
                                    OutK = al_nth(1, ExK),
                                    ErrK = al_nth(2, ExK),
                                    xac_rm_temp_dir('lean-dir'),
                                    case (not (RcK =:= 0)) of
                                        true ->
                                            xac_err_opts(
                                                Opts,
                                                "verify",
                                                xac_pick_lean_err_msg(OutK, ErrK, "Lean 4 kernel verification failed"),
                                                xac_norm_rc(RcK),
                                                T0
                                            );
                                        false ->
                                            BtSorry = ("uses " ++ bytes_byte(96) ++ "sorry" ++ bytes_byte(96)),
                                            FullK = (OutK ++ "\n" ++ ErrK),
                                            case (al_truthy(xac_str_contains_p(FullK, "sorryAx")) orelse
                                                al_truthy(xac_str_contains_p(FullK, "uses 'sorry'")) orelse
                                                al_truthy(xac_str_contains_p(FullK, BtSorry))) of
                                                true -> xac_err_opts(Opts, "verify", "Lean 4 verification output references sorryAx/sorry", 1, T0);
                                                false -> case al_truthy(xac_has_lean_warning_p(FullK)) of
                                                    true -> xac_err_opts(
                                                        Opts,
                                                        "verify",
                                                        xac_pick_lean_err_msg(OutK, ErrK, "Lean 4 verification emitted a warning"),
                                                        1,
                                                        T0
                                                    );
                                                    false -> xac_let_ok_with(
                                                        e(xac_err_opts(Opts, "verify", e, 1, T0)),
                                                        (a__ax(xac_verify_axioms_output(FullK, ModName, ThmNames)))(),
                                                        [case al_truthy(EmitOk) of
                                                            true -> xac_emit_verify_ok(Opts, FileP, WorkSrc, ContractsCnt, Theorems, OptThms, LeanLines, T0);
                                                            false -> 0
                                                        end]
                                                    )
                                                end
                                            end
                                    end
                                end
                            end
                        end
                    end
            end
        end]
    ).

%% Project out proof laws, pure-compile with --caps none, and run Lean 4 kernel verification on a snapshot.
% !caps: (!io !fs !exec !try)
% -spec xac_verify_file(xac_opts(), string(), string(), string(), string(), string(), string(), integer(), integer(), integer(), boolean()) -> integer().
xac_verify_file(Opts, Compiler, LeanBin, LeanExe, Source, Label, Dir, ContractsCnt, OptThms, T0, EmitOk) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "verify", e, 1, T0)),
        (runtime_source(xac_verify_runtime_source(Source, Dir)))(),
        [begin
            TmpBin = xac_path_join(Dir, "verify_bin"),
            OptsPure = maps:remove("manifest", al_put(al_put(Opts, "caps", "none"), "file", al_car('runtime-source'))),
            _ = xac_safe_unlink(TmpBin),
            Ex = xac_run_elf_compile(OptsPure, Compiler, TmpBin),
            Rc = al_car(Ex),
            case ((not (Rc =:= 0)) orelse (not al_truthy(xac_regular_file_p(TmpBin)))) of
                true ->
                    xac_err_opts(
                        Opts,
                        "verify",
                        xac_pick_err_msg(al_car(al_cdr(Ex)), al_nth(2, Ex), "pure compilation failed"),
                        case (Rc =:= 0) of
                            true -> 1;
                            false -> xac_norm_rc(Rc)
                        end,
                        T0
                    );
                false ->
                    xac_verify_lean_kernel(
                        Opts,
                        Label,
                        LeanBin,
                        LeanExe,
                        Source,
                        ContractsCnt,
                        al_cdr('runtime-source'),
                        OptThms,
                        T0,
                        EmitOk
                    )
            end
        end]
    ).

%% Snapshot input source, count contracts, and run --verify (certifying alien-opt + both optimized and original snapshots if --opt).
% !caps: (!io !fs !exec !try)
% -spec xac_verify_snapshot(xac_opts(), string(), string(), string(), string(), string(), string(), string(), integer()) -> integer().
xac_verify_snapshot(Opts, SelfDir, Compiler, LeanBin, LeanExe, SrcFile, OrigLabel, Dir, T0) ->
    Source = xac_path_join(Dir, "source.aln"),
    _ = write_file(Source, read_file(SrcFile)),
    xac_let_ok_with(
        e(xac_err_opts(Opts, "verify", e, 1, T0)),
        (contracts_cnt(xac_count_contracts_file(Source)))(),
        [case al_null(maps:get("opt", Opts, nil)) of
            true ->
                xac_verify_file(
                    Opts,
                    Compiler,
                    LeanBin,
                    LeanExe,
                    Source,
                    OrigLabel,
                    Dir,
                    'contracts-cnt',
                    0,
                    T0,
                    true
                );
            false ->
                xac_let_ok_with(
                    e(xac_err_opts(Opts, "verify", e, 1, T0)),
                    (opt_info(xac_run_opt_for_verify(Opts, SelfDir, Source)))(),
                    [begin
                        OptPair = al_at('opt-info', 0),
                        OptRw = al_at('opt-info', 1),
                        xac_let_ok_with(
                            e(
                                begin
                                    xac_cleanup_opt_pair(OptPair),
                                    xac_err_opts(Opts, "verify", e, 1, T0)
                                end
                            ),
                            (opt_thms(xac_verify_opt_cert(LeanExe, al_car(OptPair), SelfDir, OptRw)))(),
                            [begin
                                Rc = xac_verify_file(
                                    Opts,
                                    Compiler,
                                    LeanBin,
                                    LeanExe,
                                    al_cdr(OptPair),
                                    OrigLabel,
                                    Dir,
                                    'contracts-cnt',
                                    'opt-thms',
                                    T0,
                                    nil
                                ),
                                xac_cleanup_opt_pair(OptPair),
                                case (Rc =:= 0) of
                                    true ->
                                        xac_verify_file(
                                            Opts,
                                            Compiler,
                                            LeanBin,
                                            LeanExe,
                                            Source,
                                            OrigLabel,
                                            Dir,
                                            'contracts-cnt',
                                            'opt-thms',
                                            T0,
                                            true
                                        );
                                    false -> Rc
                                end
                            end]
                        )
                    end]
                )
        end]
    ).

%% Run alien-opt for --verify-native --opt and independently prove equivalence via alien-verify --equiv-orig.
% !caps: (!io !fs !exec !try)
% -spec xac_run_opt_for_verify_native(xac_opts(), string(), string(), string()) -> xac_result(any()).
xac_run_opt_for_verify_native(Opts, SelfDir, VerifyBin, SrcPath) ->
    case (not al_null(maps:get("opt-laws", Opts, nil))) of
        true -> al_cons(nil, "--verify-native --opt does not allow --opt-laws (custom uncertified rewrite laws are disallowed)");
        false ->
            xac_let_ok(
                (opt_bin(xac_resolve_opt_bin(Opts, SelfDir)))(tmp_dir(xac_mktemp_dir("xa_cli_optn"))),
                [begin
                    TmpOpt = xac_path_join('tmp-dir', "opt.aln"),
                    SnapOpt = xac_path_join('tmp-dir', "opt_snap.aln"),
                    WantStats = maps:get("opt-stats", Opts, nil),
                    Cmd = ['opt-bin', "--file", SrcPath, "--out", TmpOpt, "--stats"],
                    Ex = sys_exec(Cmd, ""),
                    Rc = al_nth(0, Ex),
                    Out = al_nth(1, Ex),
                    Err = al_nth(2, Ex),
                    case ((not (Rc =:= 0)) orelse
                        (not al_truthy(xac_regular_file_p(TmpOpt))) orelse
                        al_truthy(xac_symlink_p(TmpOpt))) of
                        true ->
                            xac_rm_temp_dir('tmp-dir'),
                            case al_null(maps:get("json", Opts, nil)) of
                                true -> xac_forward_io(Out, Err);
                                false -> nil
                            end,
                            al_cons(nil, case al_truthy(maps:get("json", Opts, nil)) of
                    true -> xac_pick_err_msg(Out, Err, "alien-opt proof-carrying optimization failed");
                    false -> "alien-opt proof-carrying optimization failed"
                end);
                        false ->
                            _Snap = write_file(SnapOpt, read_file(TmpOpt)),
                            _Unlk = xac_safe_unlink(TmpOpt),
                            Combined = (Out ++ "\n" ++ Err),
                            Rw = xac_extract_stat_uint_last(Combined, "rewritten="),
                            Vf = xac_extract_stat_uint_last(Combined, "verified="),
                            case ((Rw =:= nil orelse Rw =:= []) orelse (Vf =:= nil orelse Vf =:= []) orelse (not (Rw == Vf))) of
                                true ->
                                    xac_rm_temp_dir('tmp-dir'),
                                    al_cons(nil, ("alien-opt rewrite verification failed (rewritten=" ++ case (Rw =:= nil orelse Rw =:= []) of
                    true -> "missing";
                    false -> al_str(Rw)
                end ++ ", verified=" ++ case (Vf =:= nil orelse Vf =:= []) of
                    true -> "missing";
                    false -> al_str(Vf)
                end ++ ")"));
                                false ->
                                    ExEq = sys_exec([VerifyBin, "--equiv-orig", SrcPath, "--file", SnapOpt, "--stats"], ""),
                                    RcEq = al_nth(0, ExEq),
                                    OutEq = al_nth(1, ExEq),
                                    ErrEq = al_nth(2, ExEq),
                                    CombEq = (OutEq ++ "\n" ++ ErrEq),
                                    EqRw = xac_extract_stat_uint_last(CombEq, "rewritten="),
                                    EqCerts = xac_extract_stat_uint_last(CombEq, "kernel_certs="),
                                    case ((not (RcEq =:= 0)) orelse
                                        (EqRw =:= nil orelse EqRw =:= []) orelse
                                        (EqCerts =:= nil orelse EqCerts =:= [])) of
                                        true -> xac_rm_temp_dir('tmp-dir'),
                                        al_cons(nil, xac_pick_err_msg(OutEq, ErrEq, "alien-verify optimizer equivalence proof failed"));
                                        false -> case (not (Rw == EqRw)) of
                                            true -> xac_rm_temp_dir('tmp-dir'),
                                            al_cons(nil, ("alien-opt rewrite count mismatch (opt reported rewritten=" ++ al_str(Rw) ++ ", verifier observed rewritten=" ++ al_str(EqRw) ++ ")"));
                                            false -> case ((EqRw > 0) andalso (EqCerts =:= 0)) of
                                                true -> xac_rm_temp_dir('tmp-dir'),
                                                al_cons(nil, "alien-verify optimizer equivalence produced 0 kernel certificates for rewritten defuns");
                                                false -> case (al_truthy(WantStats) andalso al_null(maps:get("json", Opts, nil))) of
                                                    true ->
                                                        xac_write_stdout(Out),
                                                        xac_write_stderr(Err);
                                                    false -> nil
                                                end,
                                                al_cons(true, al_vec([al_cons('tmp-dir', SnapOpt), EqRw, EqCerts]))
                                            end
                                        end
                                    end
                            end
                    end
                end]
            )
    end.

%% Fingerprint the verified source with SHA-256 and print the --verify-native success report in JSON or text format.
% !caps: (!io !fs !exec)
% -spec xac_emit_verify_native_ok(xac_opts(), string(), string(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> integer().
xac_emit_verify_native_ok(Opts, Path, Source, Contracts, Specs, Laws, Vcs, Certs, OptRw, OptCerts, T0) ->
    HashLine = xac_macro_digest(read_file(Source)),
    Ms = xac_format_ms((sys_time_ns() - T0)),
    case (al_len(HashLine) < 64) of
        true -> xac_err_opts(Opts, "verify-native", "could not fingerprint checked source", 1, T0);
        false ->
            Digest = al_sub(HashLine, 0, 64),
            case al_truthy(maps:get("json", Opts, nil)) of
                true ->
                    print(
                        bytes_concat(
                            [
                                "{\"ok\":true,\"stage\":\"verify-native\",\"backend\":\"native\",\"file\":",
                                xac_json_str(Path),
                                ",\"source_sha256\":",
                                xac_json_str(Digest),
                                ",\"optimized_contracts_checked\":",
                                case al_truthy(maps:get("opt", Opts, nil)) of
                                    true -> "true";
                                    false -> "false"
                                end,
                                ",\"pure\":true,\"caps\":\"none\",\"contracts\":",
                                al_str(Contracts),
                                ",\"specs\":",
                                al_str(Specs),
                                ",\"laws\":",
                                al_str(Laws),
                                ",\"vcs\":",
                                al_str(Vcs),
                                ",\"kernel_certs\":",
                                al_str(Certs),
                                case (OptRw > 0) of
                                    true -> (",\"opt_rewrites_verified\":" ++ al_str(OptRw));
                                    false -> ""
                                end,
                                case al_truthy(maps:get("opt", Opts, nil)) of
                                    true -> (",\"opt_equiv_verified\":true,\"opt_equiv_certs\":" ++ al_str(OptCerts));
                                    false -> ""
                                end,
                                ",\"ms\":",
                                Ms,
                                "}"
                            ]
                        )
                    );
                false ->
                    print(
                        ("[VERIFIED-NATIVE] " ++ Path ++ " (SHA-256 " ++ Digest ++ ")" ++ ": pure --caps none OK, native kernel exit=0" ++ ", contracts=" ++ al_str(Contracts) ++ ", specs=" ++ al_str(Specs) ++ ", laws=" ++ al_str(Laws) ++ ", vcs=" ++ al_str(Vcs) ++ ", kernel_certs=" ++ al_str(Certs) ++ case (OptRw > 0) of
                            true -> (", opt_verified=" ++ al_str(OptRw));
                            false -> ""
                        end ++ case al_truthy(maps:get("opt", Opts, nil)) of
                            true -> (", opt_equiv_certs=" ++ al_str(OptCerts));
                            false -> ""
                        end ++ " in " ++ Ms ++ " ms")
                    )
            end,
            0
    end.

%% Pure-compile projected runtime source with --caps none and invoke alien-verify on the module-helper-pruned source, checking spec/law/VC/cert counts.
% !caps: (!io !fs !exec !try)
% -spec xac_verify_native_file(xac_opts(), string(), string(), string(), string(), string(), integer(), integer(), integer(), integer(), integer(), boolean()) -> integer().
xac_verify_native_file(Opts, Compiler, VerifyBin, Source, Label, Dir, ContractsCnt, LawsCnt, OptRw, OptCerts, T0, EmitOk) ->
    xac_let_ok_with(
        e(xac_err_opts(Opts, "verify-native", e, 1, T0)),
        (runtime_source(xac_verify_runtime_source(Source, Dir)))(),
        [begin
            TmpBin = xac_path_join(Dir, "verify_native_bin"),
            OptsPure = maps:remove("manifest", al_put(al_put(Opts, "caps", "none"), "file", al_car('runtime-source'))),
            _ = xac_safe_unlink(TmpBin),
            Ex = xac_run_elf_compile(OptsPure, Compiler, TmpBin),
            Rc = al_car(Ex),
            case ((not (Rc =:= 0)) orelse (not al_truthy(xac_regular_file_p(TmpBin)))) of
                true ->
                    xac_err_opts(
                        Opts,
                        "verify-native",
                        xac_pick_err_msg(al_car(al_cdr(Ex)), al_nth(2, Ex), "pure compilation failed"),
                        case (Rc =:= 0) of
                            true -> 1;
                            false -> xac_norm_rc(Rc)
                        end,
                        T0
                    );
                false ->
                    Pr = xac_prune_verify_file(Source, Dir, "native_input"),
                    ExV = case al_truthy(al_car(Pr)) of
                        true -> sys_exec([VerifyBin, "--file", al_cdr(Pr), "--stats"], "");
                        false -> [1, "", al_cdr(Pr)]
                    end,
                    RcV = al_nth(0, ExV),
                    OutV = al_nth(1, ExV),
                    ErrV = al_nth(2, ExV),
                    case (not (RcV =:= 0)) of
                        true ->
                            xac_err_opts(
                                Opts,
                                "verify-native",
                                xac_pick_err_msg(OutV, ErrV, "alien-verify failed"),
                                xac_norm_rc(RcV),
                                T0
                            );
                        false ->
                            Combined = (OutV ++ "\n" ++ ErrV),
                            Specs = xac_extract_stat_uint(Combined, "specs="),
                            Laws = xac_extract_stat_uint(Combined, "laws="),
                            Vcs = xac_extract_stat_uint(Combined, "vcs="),
                            Certs = xac_extract_stat_uint(Combined, "kernel_certs="),
                            case ((Specs =:= nil orelse Specs =:= []) orelse
                                (Laws =:= nil orelse Laws =:= []) orelse
                                (Vcs =:= nil orelse Vcs =:= []) orelse
                                (Certs =:= nil orelse Certs =:= [])) of
                                true -> xac_err_opts(Opts, "verify-native", "alien-verify did not emit verifiable stats", 1, T0);
                                false -> case (Specs < ContractsCnt) of
                                    true -> xac_err_opts(
                                        Opts,
                                        "verify-native",
                                        ("native verifier spec count (" ++ al_str(Specs) ++ ") < declared contracts (" ++ al_str(ContractsCnt) ++ ")"),
                                        1,
                                        T0
                                    );
                                    false -> case (Laws < LawsCnt) of
                                        true -> xac_err_opts(
                                            Opts,
                                            "verify-native",
                                            ("native verifier law count (" ++ al_str(Laws) ++ ") < declared laws (" ++ al_str(LawsCnt) ++ ")"),
                                            1,
                                            T0
                                        );
                                        false -> case al_truthy(EmitOk) of
                                            true -> xac_emit_verify_native_ok(
                                                Opts,
                                                Label,
                                                Source,
                                                ContractsCnt,
                                                Specs,
                                                Laws,
                                                Vcs,
                                                Certs,
                                                OptRw,
                                                OptCerts,
                                                T0
                                            );
                                            false -> 0
                                        end
                                    end
                                end
                            end
                    end
            end
        end]
    ).

%% Snapshot input source, count specs/laws, and run native certification (verifying both optimized and original when --opt is set).
% !caps: (!io !fs !exec !try)
% -spec xac_verify_native_snapshot(xac_opts(), string(), string(), string(), string(), string(), string(), integer()) -> integer().
xac_verify_native_snapshot(Opts, SelfDir, Compiler, VerifyBin, SrcFile, OrigLabel, Dir, T0) ->
    Source = xac_path_join(Dir, "source.aln"),
    _ = write_file(Source, read_file(SrcFile)),
    xac_let_ok_with(
        e(xac_err_opts(Opts, "verify-native", e, 1, T0)),
        (counts(xac_count_native_specs_and_laws_file(Source)))(),
        [begin
            ContractsCnt = al_car(counts),
            LawsCnt = al_cdr(counts),
            case al_null(maps:get("opt", Opts, nil)) of
                true ->
                    xac_verify_native_file(
                        Opts,
                        Compiler,
                        VerifyBin,
                        Source,
                        OrigLabel,
                        Dir,
                        ContractsCnt,
                        LawsCnt,
                        0,
                        0,
                        T0,
                        true
                    );
                false ->
                    xac_let_ok_with(
                        e(xac_err_opts(Opts, "verify-native", e, 1, T0)),
                        (opt_info(xac_run_opt_for_verify_native(Opts, SelfDir, VerifyBin, Source)))(),
                        [begin
                            OptPair = al_at('opt-info', 0),
                            OptRw = al_at('opt-info', 1),
                            OptCerts = al_at('opt-info', 2),
                            Rc = xac_verify_native_file(
                                Opts,
                                Compiler,
                                VerifyBin,
                                al_cdr(OptPair),
                                OrigLabel,
                                Dir,
                                ContractsCnt,
                                LawsCnt,
                                OptRw,
                                OptCerts,
                                T0,
                                nil
                            ),
                            xac_cleanup_opt_pair(OptPair),
                            case (Rc =:= 0) of
                                true ->
                                    xac_verify_native_file(
                                        Opts,
                                        Compiler,
                                        VerifyBin,
                                        Source,
                                        OrigLabel,
                                        Dir,
                                        ContractsCnt,
                                        LawsCnt,
                                        OptRw,
                                        OptCerts,
                                        T0,
                                        true
                                    );
                                false -> Rc
                            end
                        end]
                    )
            end
        end]
    ).

%% Whitelist option keys permitted alongside --verify-native.
% -spec xac_verify_native_allowed_key_p(string()) -> boolean().
xac_verify_native_allowed_key_p(K) ->
    ((K =:= "lean-out-flag") orelse
        (K =:= "verify-native") orelse
        (K =:= "verify") orelse
        (K =:= "native") orelse
        (K =:= "file") orelse
        (K =:= "orig-file") orelse
        (K =:= "caps") orelse
        (K =:= "opt") orelse
        (K =:= "opt-bin") orelse
        (K =:= "opt-stats") orelse
        (K =:= "verify-bin") orelse
        (K =:= "compiler") orelse
        (K =:= "lib-dir") orelse
        (K =:= "no-macro-cache") orelse
        (K =:= "json") orelse
        (K =:= "o2") orelse
        (K =:= "o1-set") orelse
        (K =:= "strict-types")).

%% Find the first active CLI option key incompatible with --verify-native.
% -spec xac_verify_native_bad_key(xac_strlist(), xac_opts()) -> any().
xac_verify_native_bad_key(Ks, Opts) ->
    xac_find_bad_opt_key(Ks, Opts, fun xac_verify_native_allowed_key_p/1).

%% Validate that --verify-native is not combined with disallowed laws, manifests, capabilities, or flags.
% -spec xac_verify_native_conflict_err(xac_opts()) -> any().
xac_verify_native_conflict_err(Opts) ->
    case al_truthy(maps:get("no-typecheck", Opts, nil)) of
        true -> "--verify-native cannot be combined with --no-typecheck (formal verification requires full static type checking)";
        false -> case al_truthy(maps:get("opt-laws", Opts, nil)) of
            true -> "--verify-native requires built-in optimizer laws";
            false -> case (not al_null(maps:get("manifest", Opts, nil))) of
                true -> "--verify-native does not support --aln-manifest (use --file <path>)";
                false -> case ((not al_null(maps:get("caps", Opts, nil))) andalso
                    (not (maps:get("caps", Opts, nil) =:= "none"))) of
                    true -> "--verify-native requires --caps none (or omit --caps)";
                    false -> case (al_null(maps:get("opt", Opts, nil)) andalso
                        ((not al_null(maps:get("opt-bin", Opts, nil))) orelse
                            al_truthy(maps:get("opt-stats", Opts, nil)))) of
                        true -> "--verify-native: --opt-bin and --opt-stats require --opt";
                        false -> Badk = xac_verify_native_bad_key(maps:keys(Opts), Opts),
                        case (Badk =:= nil orelse Badk =:= []) of
                            true -> nil;
                            false -> ("--verify-native cannot be combined with " ++ xac_flag_for_key(Opts, Badk))
                        end
                    end
                end
            end
        end
    end.

%% Handle --verify-native / --verify --native: bundle imports, expand macros, resolve tools, and verify in a temp dir.
% !caps: (!io !fs !exec !try)
% -spec xac_do_verify_native(xac_opts(), string(), integer()) -> integer().
xac_do_verify_native(Opts, SelfDir, T0) ->
    FileP = maps:get("file", Opts, nil),
    ConfErr = xac_verify_native_conflict_err(Opts),
    case (not (ConfErr =:= nil orelse ConfErr =:= [])) of
        true -> xac_err_opts(Opts, "verify-native", ConfErr, 1, T0);
        false -> case (FileP =:= nil orelse FileP =:= []) of
            true -> xac_err_opts(Opts, "verify-native", "--verify-native requires --file <path>", 1, T0);
            false -> case (not al_truthy(xac_regular_file_p(FileP))) of
                true -> xac_err_opts(Opts, "verify-native", ("input file not found: " ++ FileP), 1, T0);
                false -> xac_let_tagged(
                    e(xac_err_opts(Opts, "verify-native", e, 1, T0)),
                    bundled,
                    'work-src0',
                    bpair,
                    xac_prepare_bundled_file(Opts, FileP, SelfDir),
                    [xac_let_tagged(
                        e(
                            begin
                                xac_cleanup_bundle(bpair),
                                xac_err_opts(Opts, "verify-native", e, 1, T0)
                            end
                        ),
                        expanded,
                        'work-src',
                        mpair,
                        xac_maybe_expand_macros(Opts, SelfDir, 'work-src0', bpair),
                        [xac_let_ok_with(
                            e(
                                begin
                                    xac_cleanup_mac(mpair),
                                    xac_cleanup_bundle(bpair),
                                    xac_err_opts(Opts, "verify-native", e, 1, T0)
                                end
                            ),
                            (compiler(xac_resolve_compiler(Opts, SelfDir)))(verify_bin(xac_resolve_verify_bin(Opts, SelfDir)), td(xac_mktemp_dir("xa_verify_nat"))),
                            [begin
                                Rc = xac_verify_native_snapshot(
                                    Opts,
                                    SelfDir,
                                    compiler,
                                    'verify-bin',
                                    'work-src',
                                    xac_orig_label(Opts, "file"),
                                    td,
                                    T0
                                ),
                                xac_rm_temp_dir(td),
                                xac_cleanup_mac(mpair),
                                xac_cleanup_bundle(bpair),
                                Rc
                            end]
                        )]
                    )]
                )
            end
        end
    end.

%% Handle --verify: route --native to alien-verify, otherwise validate flags, locate Lean 4, and run full Lean kernel verification.
% !caps: (!io !fs !exec !try)
% -spec xac_do_verify(xac_opts(), string(), integer()) -> integer().
xac_do_verify(Opts, SelfDir, T0) ->
    case al_truthy(maps:get("native", Opts, nil)) of
        true -> xac_do_verify_native(Opts, SelfDir, T0);
        false ->
            FileP = maps:get("file", Opts, nil),
            case al_truthy(maps:get("no-typecheck", Opts, nil)) of
                true -> xac_err_opts(
                    Opts,
                    "verify",
                    "--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)",
                    1,
                    T0
                );
                false -> case (not al_null(maps:get("manifest", Opts, nil))) of
                    true -> xac_err_opts(Opts, "verify", "--verify does not support --aln-manifest (use --file <path>)", 1, T0);
                    false -> case (FileP =:= nil orelse FileP =:= []) of
                        true -> xac_err_opts(Opts, "verify", "--verify requires --file <path>", 1, T0);
                        false -> case (not al_truthy(xac_regular_file_p(FileP))) of
                            true -> xac_err_opts(Opts, "verify", ("input file not found: " ++ FileP), 1, T0);
                            false -> case al_truthy(xac_non_x64_target_p(Opts)) of
                                true -> xac_err_opts(
                                    Opts,
                                    "verify",
                                    ("--verify does not support --target " ++ maps:get("target", Opts, nil)),
                                    1,
                                    T0
                                );
                                false -> case (not al_null(maps:get("xao-cache", Opts, nil))) of
                                    true -> xac_err_opts(Opts, "verify", "--verify does not support --xao-cache", 1, T0);
                                    false -> case ((not al_null(maps:get("caps", Opts, nil))) andalso
                                        (not (maps:get("caps", Opts, nil) =:= "none"))) of
                                        true -> xac_err_opts(Opts, "verify", "--verify requires --caps none (or omit --caps)", 1, T0);
                                        false -> case al_truthy(maps:get("opt-laws", Opts, nil)) of
                                            true -> xac_err_opts(Opts, "verify", "--verify requires built-in optimizer laws", 1, T0);
                                            false -> xac_let_tagged(
                                                e(xac_err_opts(Opts, "verify", e, 1, T0)),
                                                bundled,
                                                'work-src0',
                                                bpair,
                                                xac_prepare_bundled_file(Opts, FileP, SelfDir),
                                                [xac_let_tagged(
                                                    e(
                                                        begin
                                                            xac_cleanup_bundle(bpair),
                                                            xac_err_opts(Opts, "verify", e, 1, T0)
                                                        end
                                                    ),
                                                    expanded,
                                                    'work-src',
                                                    mpair,
                                                    xac_maybe_expand_macros(Opts, SelfDir, 'work-src0', bpair),
                                                    [xac_let_ok_with(
                                                        e(
                                                            begin
                                                                xac_cleanup_mac(mpair),
                                                                xac_cleanup_bundle(bpair),
                                                                xac_err_opts(Opts, "verify", e, 1, T0)
                                                            end
                                                        ),
                                                        (compiler(xac_resolve_compiler(Opts, SelfDir)))(lean_bin(xac_resolve_lean_bin(Opts, SelfDir))),
                                                        [begin
                                                            LeanExe = xac_probe_lean_exe(),
                                                            case (LeanExe =:= nil orelse LeanExe =:= []) of
                                                                true ->
                                                                    xac_cleanup_mac(mpair),
                                                                    xac_cleanup_bundle(bpair),
                                                                    xac_err_opts(
                                                                        Opts,
                                                                        "verify",
                                                                        "Lean 4 binary not found on PATH or $HOME/.local/lean4/bin/lean",
                                                                        1,
                                                                        T0
                                                                    );
                                                                false ->
                                                                    xac_let_ok_with(
                                                                        e(
                                                                            begin
                                                                                xac_cleanup_mac(mpair),
                                                                                xac_cleanup_bundle(bpair),
                                                                                xac_err_opts(Opts, "verify", e, 1, T0)
                                                                            end
                                                                        ),
                                                                        (td(xac_mktemp_dir("xa_verify")))(),
                                                                        [begin
                                                                            Rc = xac_verify_snapshot(
                                                                                Opts,
                                                                                SelfDir,
                                                                                compiler,
                                                                                'lean-bin',
                                                                                LeanExe,
                                                                                'work-src',
                                                                                xac_orig_label(Opts, "file"),
                                                                                td,
                                                                                T0
                                                                            ),
                                                                            xac_rm_temp_dir(td),
                                                                            xac_cleanup_mac(mpair),
                                                                            xac_cleanup_bundle(bpair),
                                                                            Rc
                                                                        end]
                                                                    )
                                                            end
                                                        end]
                                                    )]
                                                )]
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

%% Return the 16 MiB cap enforced when snapshotting non-regular stream inputs (pipes, FIFOs, /dev/fd).
% -spec xac_input_cap() -> integer().
xac_input_cap() ->
    16777216.

%% Check whether a string is a 1..9-digit ASCII decimal file descriptor number.
% -spec xac_all_digits_p(string()) -> boolean().
xac_all_digits_p(S) ->
    case (al_len(S) > 0) of
        true ->
            case (al_len(S) =< 9) of true -> xac_all_digits_loop(S, 0, al_len(S)); false -> nil end;
        false -> nil
    end.

%% Tail-recursively verify every byte in a string is an ASCII digit ('0'..'9').
% -spec xac_all_digits_loop(string(), integer(), integer()) -> boolean().
xac_all_digits_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case ((al_at(S, I) >= 48) andalso (al_at(S, I) =< 57)) of
            true -> xac_all_digits_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Test whether string s starts with literal prefix pfx.
% -spec xac_has_prefix_p(string(), string()) -> boolean().
xac_has_prefix_p(S, Pfx) ->
    ((al_len(S) >= al_len(Pfx)) andalso (al_sub(S, 0, al_len(Pfx)) =:= Pfx)).

%% Return (fd-or-nil . stat-or-nil) for p so callers can reuse the sys-stat tuple on ordinary regular files.
% local
% !caps: (!fs-ro !try)
% -spec xac_stream_fd_with_stat(string()) -> {any(), any()}.
xac_stream_fd_with_stat(P) ->
    case (P =:= "/dev/stdin") of
        true -> ["0"];
        false -> case (al_truthy(xac_has_prefix_p(P, "/dev/fd/")) andalso
            al_truthy(xac_all_digits_p(al_sub(P, 8, al_len(P))))) of
            true -> [al_sub(P, 8, al_len(P))];
            false -> case (al_truthy(xac_has_prefix_p(P, "/proc/self/fd/")) andalso
                al_truthy(xac_all_digits_p(al_sub(P, 14, al_len(P))))) of
                true -> [al_sub(P, 14, al_len(P))];
                false -> St = xac_try_stat(P),
                case ((not (St =:= nil orelse St =:= [])) andalso
                    (not al_truthy(al_nth(3, St))) andalso
                    al_truthy(begin
                        Ty = (al_nth(2, St) band 61440),
                        ((Ty =:= 4096) orelse (Ty =:= 8192) orelse (Ty =:= 49152))
                    end)) of
                    true -> al_cons("", St);
                    false -> al_cons(nil, St)
                end
            end
        end
    end.

%% Returns the fd number string for fd-style paths, "" for other stream
%% paths (FIFO, char device, socket), nil for ordinary paths.
% !caps: (!fs-ro !try)
% -spec xac_stream_fd(string()) -> any().
xac_stream_fd(P) ->
    al_car(xac_stream_fd_with_stat(P)).

%% fd paths are read through /proc/<our pid>/fd/N (the child sees its own fds
%% on /dev/fd), everything is capped with head -c.
% !caps: !exec
% -spec xac_read_stream(string(), string()) -> xac_result(string()).
xac_read_stream(P, Fdn) ->
    Cap = xac_input_cap(),
    Script = case (al_len(Fdn) > 0) of
        true -> "exec /usr/bin/head -c \"$1\" \"/proc/$PPID/fd/$2\"";
        false -> "exec /usr/bin/head -c \"$1\" -- \"$2\""
    end,
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            Script,
            "_",
            al_str(al_wrap((Cap + 1))),
            case (al_len(Fdn) > 0) of
                true -> Fdn;
                false -> P
            end
        ],
        ""
    ),
    Out = al_nth(1, Ex),
    case (not (al_nth(0, Ex) =:= 0)) of
        true -> al_cons(nil, ("cannot read input " ++ P ++ ": " ++ xac_trim(al_nth(2, Ex))));
        false -> case (al_len(Out) > Cap) of
            true -> al_cons(nil, ("input " ++ P ++ " exceeds " ++ al_str(Cap) ++ " byte limit"));
            false -> al_cons(true, Out)
        end
    end.

%% -> (ok . #(opts tmpdir file-st)) | (nil . (msg . tmpdir))
%% Snapshot any non-regular stream inputs referenced by the listed CLI option keys into private temp files,
%% returning any cached stat tuple for ordinary --file paths separately so opts stays pure CLI flags.
% !caps: (!fs !exec !try)
% -spec xac_mat_keys(xac_strlist(), xac_opts(), any()) -> xac_result(any()).
xac_mat_keys(Keys, Opts, Td) ->
    xac_mat_keys_seen(Keys, Opts, Td, #{}, nil).

%% seen: map from normalized stream key to snapshot path so each distinct stream is read once
%% and shared by every option that names it (a pipe cannot be read twice).
% !caps: (!fs !exec !try)
% -spec xac_mat_keys_seen(xac_strlist(), xac_opts(), any(), xac_strmap(), any()) -> xac_result(any()).
xac_mat_keys_seen(Keys, Opts, Td, Seen, FileSt) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> al_cons(true, al_vec([Opts, Td, FileSt]));
        false ->
            K = al_car(Keys),
            P = maps:get(K, Opts, nil),
            Sres = case ((not (P =:= nil orelse P =:= [])) andalso is_list(P) andalso (al_len(P) > 0)) of
                true -> xac_stream_fd_with_stat(P);
                false -> [nil]
            end,
            Fdn = al_car(Sres),
            St = al_cdr(Sres),
            case (Fdn =:= nil orelse Fdn =:= []) of
                true -> Fst1 = case ((K =:= "file") andalso (not (St =:= nil orelse St =:= []))) of
                    true -> St;
                    false -> FileSt
                end,
                xac_mat_keys_seen(al_cdr(Keys), Opts, Td, Seen, Fst1);
                false -> case maps:is_key(xac_seen_key(P, Fdn), Seen) of
                    true -> xac_mat_keys_seen(
                        al_cdr(Keys),
                        xac_mat_note(K, P, al_put(Opts, K, maps:get(xac_seen_key(P, Fdn), Seen, nil))),
                        Td,
                        Seen,
                        FileSt
                    );
                    false -> xac_let_ok_with(
                        e([nil | al_cons(e, Td)]),
                        (bytes(xac_read_stream(P, Fdn)))(dir(
                            case (Td =:= nil orelse Td =:= []) of
                                true -> xac_mktemp_dir("xa_cli_in");
                                false -> al_cons(true, Td)
                            end
                        )),
                        [begin
                            Dest = xac_path_join(dir, (K ++ ".in")),
                            W = al_try(fun() -> bytes_write_file(bytes, Dest, 384) end),
                            case (al_at(W, 0) =:= ok) of
                                true ->
                                    xac_mat_keys_seen(
                                        al_cdr(Keys),
                                        xac_mat_note(K, P, al_put(Opts, K, Dest)),
                                        dir,
                                        al_put(Seen, xac_seen_key(P, Fdn), Dest),
                                        FileSt
                                    );
                                false -> [nil | al_cons(("cannot snapshot input " ++ P), dir)]
                            end
                        end]
                    )
                end
            end
    end.

%% Remember the path the user typed (snapshot paths are temp files).
%% Normalize a stream path or numeric fd into a deduplication key so pipes are never read twice.
% -spec xac_seen_key(string(), string()) -> string().
xac_seen_key(P, Fdn) ->
    case (al_len(Fdn) > 0) of
        true -> ("fd:" ++ Fdn);
        false -> P
    end.

%% Record the original user-supplied path under 'orig-<key>' before replacing it with a temp snapshot path.
% -spec xac_mat_note(string(), string(), xac_opts()) -> xac_opts().
xac_mat_note(K, P, Opts) ->
    al_put(Opts, ("orig-" ++ K), P).

%% Return the user's original path label for an option key, falling back to its current value.
% -spec xac_orig_label(xac_opts(), string()) -> any().
xac_orig_label(Opts, K) ->
    al_map_get_or(Opts, ("orig-" ++ K), maps:get(K, Opts, nil)).

%% Whitelist option keys permitted alongside --fmt / --fmt-in-place / --fmt-check.
% -spec xac_fmt_allowed_key_p(string()) -> boolean().
xac_fmt_allowed_key_p(K) ->
    ((K =:= "lean-out-flag") orelse
        (K =:= "fmt") orelse
        (K =:= "fmt-in-place") orelse
        (K =:= "fmt-check") orelse
        (K =:= "fmt-bin") orelse
        (K =:= "no-letstar") orelse
        (K =:= "no-thread") orelse
        (K =:= "no-cond") orelse
        (K =:= "no-and") orelse
        (K =:= "file") orelse
        (K =:= "orig-file") orelse
        (K =:= "json")).

%% Convert an internal options map key back into its user-facing '--flag' spelling for error messages.
% -spec xac_flag_for_key(xac_opts(), string()) -> string().
xac_flag_for_key(Opts, K) ->
    case (K =:= "lean-out") of
        true -> al_map_get_or(Opts, "lean-out-flag", "--lean-out");
        false -> case (K =:= "aln-manifest") of
            true -> "--aln-manifest";
            false -> case (K =:= "link-libs-rev") of
                true -> "--link-lib";
                false -> case (K =:= "link-dirs-rev") of
                    true -> "--link-dir";
                    false -> ("--" ++ K)
                end
            end
        end
    end.

%% Find the first active CLI option key incompatible with --fmt mode.
% -spec xac_fmt_bad_key(xac_strlist(), xac_opts()) -> any().
xac_fmt_bad_key(Ks, Opts) ->
    xac_find_bad_opt_key(Ks, Opts, fun xac_fmt_allowed_key_p/1).

%% Reject formatter-only flags (--fmt-bin, --no-letstar/thread/cond/and) when --fmt is not enabled.
% -spec xac_fmt_only_opt_err(xac_opts()) -> any().
xac_fmt_only_opt_err(Opts) ->
    case al_truthy(maps:get("fmt", Opts, nil)) of
        true -> nil;
        false -> case (not al_null(maps:get("fmt-bin", Opts, nil))) of
            true -> "--fmt-bin is only valid with --fmt/--fmt-in-place/--fmt-check";
            false -> case al_truthy(maps:get("no-letstar", Opts, nil)) of
                true -> "--no-letstar is only valid with --fmt/--fmt-in-place/--fmt-check";
                false -> case al_truthy(maps:get("no-thread", Opts, nil)) of
                    true -> "--no-thread is only valid with --fmt/--fmt-in-place/--fmt-check";
                    false -> case al_truthy(maps:get("no-cond", Opts, nil)) of
                        true -> "--no-cond is only valid with --fmt/--fmt-in-place/--fmt-check";
                        false -> case al_truthy(maps:get("no-and", Opts, nil)) of
                            true -> "--no-and is only valid with --fmt/--fmt-in-place/--fmt-check";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Reject mutually exclusive or incompatible flag combinations with --fmt mode.
% -spec xac_fmt_conflict_err(xac_opts()) -> any().
xac_fmt_conflict_err(Opts) ->
    case (al_truthy(maps:get("fmt-in-place", Opts, nil)) andalso
        al_truthy(maps:get("fmt-check", Opts, nil))) of
        true -> "--fmt-in-place and --fmt-check are mutually exclusive";
        false -> case al_truthy(maps:get("o1-set", Opts, nil)) of
            true -> "--fmt cannot be combined with -O1";
            false -> case (not al_null(maps:get("manifest", Opts, nil))) of
                true -> "--fmt cannot be combined with --aln-manifest (use --file <path>)";
                false -> Badk = xac_fmt_bad_key(maps:keys(Opts), Opts),
                case (Badk =:= nil orelse Badk =:= []) of
                    true -> nil;
                    false -> ("--fmt cannot be combined with " ++ xac_flag_for_key(Opts, Badk))
                end
            end
        end
    end.

%% Check for tool modes that bypass AOT compilation, even if a source input is present.
% -spec xac_non_compile_mode_p(xac_opts()) -> boolean().
xac_non_compile_mode_p(Opts) ->
    case maps:get("reader-self-test", Opts, nil) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case maps:get("verify", Opts, nil) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case maps:get("verify-native", Opts, nil) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case maps:get("compile-daemon", Opts, nil) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case maps:get("daemon-start", Opts, nil) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case maps:get("daemon-stop", Opts, nil) of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case maps:get("daemon-status", Opts, nil) of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case maps:get("eval-fast", Opts, nil) of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    case maps:get("setup-git-diff", Opts, nil) of
                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                        _ ->
                                                                            case maps:get("jit-aln", Opts, nil) of
                                                                                AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                _ ->
                                                                                    case maps:get("lean", Opts, nil) of
                                                                                        AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                        _ ->
                                                                                            case maps:get("expand-macros", Opts, nil) of
                                                                                                AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                _ ->
                                                                                                    case maps:get("emit-air", Opts, nil) of
                                                                                                        AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                        _ ->
                                                                                                            case maps:get("emit-air-l", Opts, nil) of
                                                                                                                AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                _ ->
                                                                                                                    case maps:get("render", Opts, nil) of
                                                                                                                        AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                                                                                                                        _ ->
                                                                                                                            maps:get("fmt", Opts, nil)
                                                                                                                    end
                                                                                                            end
                                                                                                    end
                                                                                            end
                                                                                    end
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

%% Check whether assembly can chain into another mode or an AOT compile.
% -spec xac_has_action_after_assemble(xac_opts()) -> boolean().
xac_has_action_after_assemble(Opts) ->
    case xac_non_compile_mode_p(Opts) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case maps:get("file", Opts, nil) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    maps:get("manifest", Opts, nil)
            end
    end.

%% Reject incompatible source inputs before dispatch, stream reads, or other side effects.
% -spec xac_source_output_conflict_err(xac_opts()) -> any().
xac_source_output_conflict_err(Opts) ->
    FileP = maps:get("file", Opts, nil),
    ManP = maps:get("manifest", Opts, nil),
    AutoXao = maps:get("auto-xao", Opts, nil),
    case (al_truthy(FileP) andalso al_truthy(ManP)) of
        true -> "--file and --aln-manifest are mutually exclusive";
        false -> case (al_truthy(maps:get("jit-aln", Opts, nil)) andalso (al_truthy(FileP) orelse al_truthy(ManP))) of
            true -> "--jit-aln is mutually exclusive with --file and --aln-manifest";
            false -> case (al_truthy(AutoXao) andalso al_truthy(ManP)) of
                true -> "--auto-xao cannot be combined with --aln-manifest (use --file <path>)";
                false -> nil
            end
        end
    end.

%% Top-level mode dispatcher with optional cached sys-stat tuple for --file.
% local
% !caps: (!io !fs !net !exec !try)
% -spec xac_dispatch_st(xac_opts(), string(), integer(), any()) -> integer().
xac_dispatch_st(Opts, SelfDir, T0, FileSt) ->
    case al_truthy(maps:get("help", Opts, nil)) of
        true -> xac_print_help();
        false -> case (al_truthy(maps:get("native", Opts, nil)) andalso
            al_null(maps:get("verify", Opts, nil)) andalso
            al_null(maps:get("verify-native", Opts, nil))) of
            true -> xac_err_opts(
                Opts,
                "cli",
                "--native is only valid with --verify (use --verify --native or --verify-native)",
                1,
                T0
            );
            false -> case (al_truthy(maps:get("verify-native", Opts, nil)) orelse
                (al_truthy(maps:get("verify", Opts, nil)) andalso al_truthy(maps:get("native", Opts, nil)))) of
                true -> xac_do_verify_native(Opts, SelfDir, T0);
                false -> AsmDir = maps:get("assemble", Opts, nil),
                case (not (AsmDir =:= nil orelse AsmDir =:= [])) of
                    true ->
                        HasNext = xac_has_action_after_assemble(Opts),
                        EmitAsm = (al_null(maps:get("json", Opts, nil)) orelse (not al_truthy(HasNext))),
                        Arc = xac_do_assemble(AsmDir, Opts, EmitAsm, T0),
                        case ((not (Arc =:= 0)) orelse (not al_truthy(HasNext))) of
                            true -> Arc;
                            false -> xac_dispatch_build_st(Opts, SelfDir, T0, nil)
                        end;
                    false -> xac_dispatch_build_st(Opts, SelfDir, T0, FileSt)
                end
            end
        end
    end.

%% Top-level mode dispatcher handling --help, --verify-native, optional chained --assemble, and build/tool modes.
% !caps: (!io !fs !net !exec !try)
% -spec xac_dispatch(xac_opts(), string(), integer()) -> integer().
xac_dispatch(Opts, SelfDir, T0) ->
    xac_dispatch_st(Opts, SelfDir, T0, nil).

%% Dispatch parsed CLI options with optional cached sys-stat tuple for --file.
% local
% !caps: (!io !fs !net !exec !try)
% -spec xac_dispatch_build_st(xac_opts(), string(), integer(), any()) -> integer().
xac_dispatch_build_st(Opts, SelfDir, T0, FileSt) ->
    case al_truthy(maps:get("reader-self-test", Opts, nil)) of
        true -> xac_reader_self_test();
        false -> case (al_truthy(maps:get("native", Opts, nil)) andalso
            al_null(maps:get("verify", Opts, nil)) andalso
            al_null(maps:get("verify-native", Opts, nil))) of
            true -> xac_err_opts(
                Opts,
                "cli",
                "--native is only valid with --verify (use --verify --native or --verify-native)",
                1,
                T0
            );
            false -> case al_truthy(maps:get("verify-native", Opts, nil)) of
                true -> xac_do_verify_native(Opts, SelfDir, T0);
                false -> case al_truthy(maps:get("verify", Opts, nil)) of
                    true -> xac_do_verify(Opts, SelfDir, T0);
                    false -> case al_truthy(maps:get("compile-daemon", Opts, nil)) of
                        true -> xac_do_daemon(Opts, SelfDir, T0);
                        false -> case al_truthy(maps:get("daemon-start", Opts, nil)) of
                            true -> xac_do_daemon_start(Opts, SelfDir, T0);
                            false -> case al_truthy(maps:get("daemon-stop", Opts, nil)) of
                                true -> xac_do_daemon_stop(Opts, T0);
                                false -> case al_truthy(maps:get("daemon-status", Opts, nil)) of
                                    true -> xac_do_daemon_status(Opts, T0);
                                    false -> case (not al_null(maps:get("eval-fast", Opts, nil))) of
                                        true -> xac_do_eval_fast(Opts, SelfDir, T0);
                                        false -> case (not al_null(maps:get("setup-git-diff", Opts, nil))) of
                                            true -> xac_do_setup_git_diff(Opts, SelfDir, T0);
                                            false -> case (not al_null(maps:get("jit-aln", Opts, nil))) of
                                                true -> xac_do_jit(Opts, SelfDir, T0);
                                                false -> case al_truthy(maps:get("lean", Opts, nil)) of
                                                    true -> xac_do_lean(Opts, SelfDir, T0);
                                                    false -> case al_truthy(maps:get("expand-macros", Opts, nil)) of
                                                        true -> xac_do_expand_macros(Opts, SelfDir, T0);
                                                        false -> case (al_truthy(maps:get("emit-air", Opts, nil)) orelse al_truthy(maps:get("emit-air-l", Opts, nil))) of
                                                            true -> xac_do_emit_air(Opts, SelfDir, T0);
                                                            false -> case (not al_null(maps:get("render", Opts, nil))) of
                                                                true -> xac_do_render(Opts, SelfDir, T0);
                                                                false -> case al_truthy(maps:get("fmt", Opts, nil)) of
                                                                    true -> xac_do_fmt(Opts, SelfDir, T0);
                                                                    false -> xac_do_compile_st(Opts, SelfDir, T0, FileSt)
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Dispatch parsed CLI options to the active tool, daemon, verification, JIT, formatting, or compilation handler.
% !caps: (!io !fs !net !exec !try)
% -spec xac_dispatch_build(xac_opts(), string(), integer()) -> integer().
xac_dispatch_build(Opts, SelfDir, T0) ->
    xac_dispatch_build_st(Opts, SelfDir, T0, nil).

%% Return embedded reader edge-case snippets (|...| escapes, quasiquote, BOM/NBSP/CR comments, shebang, malformed forms) for --reader-self-test.
% -spec xac_rc_snippets() -> xac_strlist().
xac_rc_snippets() ->
    [
        "(def f (x) (+ x 1) '|;| (+ x 1000))",
        "(def zz () '|nil)|) (def y () 1)",
        "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
        "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "; only a comment |\n",
        "`(a ,x ,@xs) `(a `(b ,(c ,d)))",
        "'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
        "#!/usr/bin/env alien-run\n(+ 1 2)",
        "#!/bin/sh",
        "#!/bin/sh\n; comment\n(list 1 2)",
        "#!/bin/sh (unclosed \"quote\n(+ 3 4)",
        " #!/bin/sh\n(a)",
        "(a)\n#!/bin/sh",
        (bytes_byte(239) ++ bytes_byte(187) ++ bytes_byte(191) ++ "#!/bin/sh\n(a)"),
        " #!/bin/sh (\n1",
        "(a)\n#!/bin/sh (\n",
        ("(a" ++ bytes_byte(12) ++ "b" ++ bytes_byte(11) ++ "c " ++ bytes_byte(194) ++ bytes_byte(160) ++ "d " ++ bytes_byte(239) ++ bytes_byte(187) ++ bytes_byte(191) ++ "e)"),
        (bytes_byte(239) ++ bytes_byte(187) ++ bytes_byte(191) ++ "(a) (b)"),
        ("(a) ; c" ++ bytes_byte(13) ++ "(b)" ++ bytes_byte(10) ++ "(d)"),
        ("(a) ; c" ++ bytes_byte(12) ++ "(b)" ++ bytes_byte(11) ++ "(c)" ++ bytes_byte(10) ++ "(d)"),
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|"
    ].

%% Agreed behaviour (readers review): these must be ACCEPTED by the native reader (agreement alone would also
%% pass if every reader rejected them).  \f, \v, NBSP and the BOM are ordinary symbol bytes; `;` comments end only at \n;
%% `#!` at byte offset 0 skips to `\n` or EOF.
% !caps: !try
% -spec xac_rc_must_parse_p() -> boolean().
xac_rc_must_parse_p() ->
    xac_rc_must_parse_loop(
        [
            "`(a ,x ,@xs) `(a `(b ,(c ,d)))",
            "'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
            "#!/usr/bin/env alien-run\n(+ 1 2)",
            "#!/bin/sh",
            "#!/bin/sh\n; comment\n(list 1 2)",
            "#!/bin/sh (unclosed \"quote\n(+ 3 4)",
            ("(a" ++ bytes_byte(12) ++ "b" ++ bytes_byte(11) ++ "c)"),
            ("(" ++ bytes_byte(194) ++ bytes_byte(160) ++ "d)"),
            (bytes_byte(239) ++ bytes_byte(187) ++ bytes_byte(191) ++ "(a) (b)"),
            ("(a) ; c" ++ bytes_byte(13) ++ "(b)" ++ bytes_byte(10) ++ "(d)")
        ]
    ).

%% Verify every snippet in the required-acceptance list parses cleanly under builtin parse-lisp.
% !caps: !try
% -spec xac_rc_must_parse_loop(xac_strlist()) -> boolean().
xac_rc_must_parse_loop(Items) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> true;
        false -> case (al_at(al_try(fun() -> parse_lisp(al_car(Items)) end), 0) =:= ok) of
            true -> xac_rc_must_parse_loop(al_cdr(Items));
            false -> nil
        end
    end.

%% Assert exact parsed form counts for form-feed, CR-in-comment, comma-in-quoted-list, and line-0-only shebang edge cases.
% !caps: !try
% -spec xac_rc_form_count_ok_p() -> boolean().
xac_rc_form_count_ok_p() ->
    A = al_try(fun() -> parse_lisp(("(a" ++ bytes_byte(12) ++ "b)")) end),
    C = al_try(fun() -> parse_lisp(("(a) ; c" ++ bytes_byte(13) ++ "(b)" ++ bytes_byte(10) ++ "(d)")) end),
    Q = al_try(fun() -> parse_lisp("'(a,b)") end),
    Sb1 = al_try(fun() -> parse_lisp("#!/usr/bin/env alien-run\n(+ 1 2)") end),
    Sb0 = al_try(fun() -> parse_lisp("#!/bin/sh") end),
    Sbs = al_try(fun() -> parse_lisp(" #!/bin/sh\n(a)") end),
    Sb2 = al_try(fun() -> parse_lisp("(a)\n#!/bin/sh") end),
    Sbb = al_try(fun() -> parse_lisp((bytes_byte(239) ++ bytes_byte(187) ++ bytes_byte(191) ++ "#!/bin/sh\n(a)")) end),
    Sbe1 = al_try(fun() -> parse_lisp(" #!/bin/sh (\n1") end),
    Sbe2 = al_try(fun() -> parse_lisp("(a)\n#!/bin/sh (\n") end),
    ((al_at(A, 0) =:= ok) andalso
        (al_at(C, 0) =:= ok) andalso
        (al_at(Q, 0) =:= ok) andalso
        (al_at(Sb1, 0) =:= ok) andalso
        (al_at(Sb0, 0) =:= ok) andalso
        (al_at(Sbs, 0) =:= ok) andalso
        (al_at(Sb2, 0) =:= ok) andalso
        (al_at(Sbb, 0) =:= ok) andalso
        (not (al_at(Sbe1, 0) =:= ok)) andalso
        (not (al_at(Sbe2, 0) =:= ok)) andalso
        (al_len(al_car(al_at(A, 1))) =:= 1) andalso
        (al_len(al_at(C, 1)) =:= 2) andalso
        (al_len(al_car(al_cdr(al_car(al_at(Q, 1))))) =:= 2) andalso
        (al_len(al_at(Sb1, 1)) =:= 1) andalso
        (al_car(al_at(Sb1, 1)) =:= ['+', 1, 2]) andalso
        al_null(al_at(Sb0, 1)) andalso
        (al_len(al_at(Sbs, 1)) =:= 2) andalso
        (al_len(al_at(Sb2, 1)) =:= 2) andalso
        (al_len(al_at(Sbb, 1)) =:= 2)).

%% Check that two parsed ASTs are structurally equal and format identically via format-program.
% -spec xac_rc_same(any(), any()) -> boolean().
xac_rc_same(A, B) ->
    ((A =:= B) andalso (format_program(A) =:= format_program(B))).

%% Compare xac-parse-lisp against builtin parse-lisp on one input, requiring matching accept/reject and AST.
% !caps: !try
% -spec xac_rc_check(string()) -> any().
xac_rc_check(Txt) ->
    B = al_try(fun() -> parse_lisp(Txt) end),
    M = xac_parse_lisp(Txt),
    case (al_at(B, 0) =:= ok) of
        true -> case al_null(al_car(M)) of
            true -> "tool rejects input the compiler accepts";
            false -> case al_truthy(xac_rc_same(al_at(B, 1), al_cdr(M))) of
                true -> nil;
                false -> "AST differs from the compiler's reader"
            end
        end;
        false -> case al_truthy(al_car(M)) of
            true -> "tool accepts input the compiler rejects";
            false -> nil
        end
    end.

%% Run reader-parity checks over every embedded snippet, returning the first failure message or nil.
% !caps: !try
% -spec xac_rc_check_all(xac_strlist(), integer()) -> any().
xac_rc_check_all(Items, I) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false ->
            E = xac_rc_check(al_car(Items)),
            case (E =:= nil orelse E =:= []) of
                true -> xac_rc_check_all(al_cdr(Items), al_wrap((I + 1)));
                false -> ("snippet " ++ al_str(I) ++ ": " ++ E)
            end
    end.

%% Locate tests/reader_corpus.aln from the repo root or one directory below.
% !caps: (!fs-ro !try)
% -spec xac_rc_corpus_path() -> any().
xac_rc_corpus_path() ->
    case (not al_null(sys_stat("tests/reader_corpus.aln"))) of
        true -> "tests/reader_corpus.aln";
        false -> case (not al_null(sys_stat("../tests/reader_corpus.aln"))) of
            true -> "../tests/reader_corpus.aln";
            false -> nil
        end
    end.

%% Handle --reader-self-test: verify CLI reader parity and import prescan against the compiler's builtin reader.
% !caps: (!io !fs-ro !try)
% -spec xac_reader_self_test() -> integer().
xac_reader_self_test() ->
    E1 = xac_rc_check_all(xac_rc_snippets(), 0),
    ImpOk = case al_truthy(xac_may_have_import_p("(def a () '|\"|) (import m)")) of
        true ->
            case al_truthy(xac_may_have_import_p("(def a () '|;|) (IMPORT m)")) of
                true ->
                    case al_truthy(xac_may_have_import_p("(ImPoRt m)")) of
                        true ->
                            case al_truthy(xac_may_have_import_p("(|i\\mport| m)")) of
                                true ->
                                    case al_truthy(xac_may_have_import_p("\\")) of
                                        true ->
                                            (not al_truthy(xac_may_have_import_p("(def a () 1)")));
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
    ArgsOk = case al_truthy(al_car(xac_validate_args(""))) of
        true ->
            case al_truthy(al_car(xac_validate_args("  "))) of
                true ->
                    case al_truthy(al_car(xac_validate_args("; comment"))) of
                        true ->
                            case al_truthy(al_car(xac_validate_args("()"))) of
                                true ->
                                    case al_truthy(al_car(xac_validate_args("(|a b| 2.5) ; comment"))) of
                                        true ->
                                            (al_null(al_car(xac_validate_args("(42) (43)"))) andalso
                                                al_null(al_car(xac_validate_args("(42) tail"))) andalso
                                                al_null(al_car(xac_validate_args("(42 . 43)"))));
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
    Cp = xac_rc_corpus_path(),
    E2 = case (Cp =:= nil orelse Cp =:= []) of
        true -> nil;
        false -> xac_rc_check(read_file(Cp))
    end,
    E3 = case (al_truthy(xac_rc_must_parse_p()) andalso al_truthy(xac_rc_form_count_ok_p())) of
        true -> nil;
        false -> "agreed reader syntax or whitespace bytes not accepted"
    end,
    BOk = begin
        B1 = xac_concat_pair_contents_loop(
            [
                al_cons("a.aln", "(module a (export f) (def f () 1))"),
                al_cons("b.aln", "#!/usr/bin/env alien\n(import a)\n(def main () (a/f))")
            ],
            nil
        ),
        P1 = al_try(fun() -> parse_lisp(B1) end),
        B2 = xac_concat_pair_contents_loop([al_cons("a.aln", "#!/bin/sh\n#!/not-a-shebang\n(a)")], nil),
        P2 = al_try(fun() -> parse_lisp(B2) end),
        ((al_at(P1, 0) =:= ok) andalso
            (al_len(al_at(P1, 1)) =:= 3) andalso
            (al_at(P2, 0) =:= ok) andalso
            (al_len(al_at(P2, 1)) =:= 2))
    end,
    DupOk = begin
        F1 = al_cdr(xac_parse_lisp("(def (gid a) ((x a)) -> a x)")),
        F2 = al_cdr(xac_parse_lisp("(def (gid a) ((x a)) -> a x)")),
        S1 = xac_dup_scan_forms(F1, "a.aln", #{}, nil),
        R2 = case is_map(S1) of
            true -> xac_dup_scan_forms(F2, "b.aln", S1, nil);
            false -> ""
        end,
        (is_list(R2) andalso (string_find(R2, "Duplicate definition of gid", 0) >= 0))
    end,
    case (Cp =:= nil orelse Cp =:= []) of
        true -> print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
        false ->
            print(
                (case (E2 =:= nil orelse E2 =:= []) of
                    true -> "[PASS] ";
                    false -> "[FAIL] "
                end ++ "reader-corpus " ++ Cp ++ case (E2 =:= nil orelse E2 =:= []) of
                    true -> "";
                    false -> (": " ++ E2)
                end)
            )
    end,
    print(
        (case (E1 =:= nil orelse E1 =:= []) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "reader-snippets" ++ case (E1 =:= nil orelse E1 =:= []) of
            true -> "";
            false -> (": " ++ E1)
        end)
    ),
    print(
        (case (E3 =:= nil orelse E3 =:= []) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "reader-agreed-syntax" ++ case (E3 =:= nil orelse E3 =:= []) of
            true -> "";
            false -> (": " ++ E3)
        end)
    ),
    print(
        (case al_truthy(ImpOk) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "import-prescan sees import after |...| tokens")
    ),
    print(
        (case al_truthy(BOk) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "bundle-concat strips per-file byte-0 shebangs safely")
    ),
    print(
        (case al_truthy(ArgsOk) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "--args accepts one proper list")
    ),
    print(
        (case al_truthy(DupOk) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "dup-scan detects cross-file generic (def (f a) ...) duplicates")
    ),
    case ((E1 =:= nil orelse E1 =:= []) andalso
        (E2 =:= nil orelse E2 =:= []) andalso
        (E3 =:= nil orelse E3 =:= []) andalso
        al_truthy(ImpOk) andalso
        al_truthy(BOk) andalso
        al_truthy(ArgsOk) andalso
        al_truthy(DupOk)) of
        true -> 0;
        false -> 1
    end.

%% Reject --strict-types when combined with --no-typecheck or with non-compiling modes.
% -spec xac_strict_types_conflict_err(xac_opts()) -> any().
xac_strict_types_conflict_err(Opts) ->
    case al_null(maps:get("strict-types", Opts, nil)) of
        true -> nil;
        false -> case al_truthy(maps:get("no-typecheck", Opts, nil)) of
            true -> al_cons("cli", "--strict-types cannot be combined with --no-typecheck");
            false -> case al_truthy(maps:get("lean", Opts, nil)) of
                true -> al_cons("lean", "--lean cannot be combined with --strict-types");
                false -> case (not al_null(maps:get("render", Opts, nil))) of
                    true -> al_cons("render", "--render cannot be combined with --strict-types");
                    false -> case al_truthy(maps:get("daemon-start", Opts, nil)) of
                        true -> al_cons("daemon-start", "--daemon-start cannot be combined with --strict-types (pass --strict-types per request on --fast or --eval-fast)");
                        false -> case al_truthy(maps:get("daemon-stop", Opts, nil)) of
                            true -> al_cons("daemon-stop", "--daemon-stop cannot be combined with --strict-types");
                            false -> case al_truthy(maps:get("daemon-status", Opts, nil)) of
                                true -> al_cons("daemon-status", "--daemon-status cannot be combined with --strict-types");
                                false -> case (not al_null(maps:get("setup-git-diff", Opts, nil))) of
                                    true -> al_cons("setup-git-diff", "--setup-git-diff cannot be combined with --strict-types");
                                    false -> case al_truthy(maps:get("reader-self-test", Opts, nil)) of
                                        true -> al_cons("cli", "--reader-self-test cannot be combined with --strict-types");
                                        false -> case ((not al_null(maps:get("assemble", Opts, nil))) andalso
                                            (not al_truthy(xac_has_action_after_assemble(Opts)))) of
                                            true -> al_cons("assemble", "--assemble cannot be combined with --strict-types");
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

%% Map a stock ACR compile entry onto its `--acr-rt-qos` variant (mirrors xa-acr-rt-qos-entry in
%% src/xa_acr_driver.aln), so the flag swaps exactly the compiler `--call` target and nothing else.
% -spec xac_acr_rt_qos_entry(string()) -> string().
xac_acr_rt_qos_entry(Base) ->
    case (Base =:= "xa-acr-compile-elf-packed") of
        true -> "xa-acr-compile-elf-rt-qos-packed";
        false -> case (Base =:= "xa-acr-compile-elf-o2-packed") of
            true -> "xa-acr-compile-elf-o2-rt-qos-packed";
            false -> case (Base =:= "xa-acr-compile-elf-coop-packed") of
                true -> "xa-acr-compile-elf-coop-rt-qos-packed";
                false -> case (Base =:= "xa-acr-compile-a64-elf-packed") of
                    true -> "xa-acr-compile-a64-elf-rt-qos-packed";
                    false -> case (Base =:= "xa-acr-compile-a64-elf-o2-packed") of
                        true -> "xa-acr-compile-a64-elf-o2-rt-qos-packed";
                        false -> case (Base =:= "xa-acr-compile-a64-elf-coop-packed") of
                            true -> "xa-acr-compile-a64-elf-coop-rt-qos-packed";
                            false -> error(("--acr-rt-qos: no rt-qos variant of " ++ Base))
                        end
                    end
                end
            end
        end
    end.

%% Reject invalid --acr option combinations and ACR-only flags used without --acr.
% -spec xac_acr_conflict_err(xac_opts()) -> any().
xac_acr_conflict_err(Opts) ->
    case al_null(maps:get("acr", Opts, nil)) of
        true -> case al_truthy(maps:get("acr-coop", Opts, nil)) of
            true -> al_cons("cli", "--acr-coop requires --acr (or --runtime acr)");
            false -> case al_truthy(maps:get("acr-rt-qos", Opts, nil)) of
                true -> al_cons("cli", "--acr-rt-qos requires --acr (or --runtime acr)");
                false -> case (not al_null(maps:get("acr-workers", Opts, nil))) of
                    true -> al_cons("cli", "--acr-workers requires --acr (or --runtime acr)");
                    false -> case al_truthy(maps:get("no-actor-fastpath", Opts, nil)) of
                        true -> al_cons("cli", "--no-actor-fastpath requires --acr (or --runtime acr)");
                        false -> nil
                    end
                end
            end
        end;
        false -> case (al_truthy(xac_acr_obj_target_p(Opts)) andalso (not al_truthy(xac_obj_mode_p(Opts)))) of
            true -> al_cons("compile", ("--acr on " ++ maps:get("target", Opts, nil) ++ " builds " ++ xac_acr_obj_kind(Opts) ++ " object: use --out-obj (or --link-*)"));
            false -> case (al_truthy(xac_acr_obj_target_p(Opts)) andalso
                (al_truthy(maps:get("acr-coop", Opts, nil)) orelse al_truthy(maps:get("acr-rt-qos", Opts, nil)))) of
                true -> al_cons("compile", ("--acr-coop and --acr-rt-qos are not supported for " ++ maps:get("target", Opts, nil) ++ " ACR objects"));
                false -> case (al_truthy(xac_acr_obj_target_p(Opts)) andalso
                    ((not al_null(maps:get("acr-workers", Opts, nil))) orelse
                        al_truthy(maps:get("no-actor-fastpath", Opts, nil)))) of
                    true -> al_cons("cli", "--acr-workers / --no-actor-fastpath apply to --acr runs; set ALIEN_ACR_WORKERS in the host process");
                    false -> case (al_truthy(xac_acr_obj_target_p(Opts)) andalso
                        ((not al_null(maps:get("manifest", Opts, nil))) orelse
                            (not al_null(maps:get("minos", Opts, nil))) orelse
                            (not al_null(maps:get("sdk-version", Opts, nil))))) of
                        true -> al_cons("compile", ("--acr on " ++ maps:get("target", Opts, nil) ++ " supports only --file, --lib, --lib-prefix, --emit-header, --emit-modulemap, --gc-size and" ++ " -O2"));
                        false -> case (al_truthy(xac_acr_obj_target_p(Opts)) andalso
                            (al_truthy(maps:get("strict-types", Opts, nil)) orelse
                                al_truthy(maps:get("no-typecheck", Opts, nil)))) of
                            true -> al_cons("compile", ("--acr on " ++ maps:get("target", Opts, nil) ++ " does not support --strict-types or --no-typecheck"));
                            false -> case ((not al_truthy(xac_acr_obj_target_p(Opts))) andalso
                                (not al_truthy(xac_elf_exe_target_p(Opts)))) of
                                true -> al_cons("compile", ("--acr is not supported on " ++ maps:get("target", Opts, nil) ++ " (ACR targets: x86-64-linux, aarch64-linux, and Apple / Android --out-obj objects)"));
                                false -> case ((not al_truthy(xac_acr_obj_target_p(Opts))) andalso
                                    (al_truthy(xac_obj_mode_p(Opts)) orelse al_truthy(maps:get("lib", Opts, nil)))) of
                                    true -> al_cons("compile", "--acr can only be used with ELF compilation (--file or --aln-manifest)");
                                    false -> case (al_truthy(maps:get("acr-coop", Opts, nil)) andalso al_truthy(maps:get("o2", Opts, nil))) of
                                        true -> al_cons("compile", "--acr-coop cannot be combined with -O2");
                                        false -> case (not al_null(maps:get("jit-aln", Opts, nil))) of
                                            true -> al_cons("cli", "--acr cannot be combined with --jit-aln");
                                            false -> case (al_truthy(maps:get("sandbox", Opts, nil)) orelse al_truthy(maps:get("safe-jit", Opts, nil))) of
                                                true -> al_cons("cli", "--acr cannot be combined with --sandbox or --safe-jit");
                                                false -> case al_truthy(maps:get("fast", Opts, nil)) of
                                                    true -> al_cons("compile", "--acr cannot be combined with --fast");
                                                    false -> case (al_truthy(maps:get("xao-cache", Opts, nil)) orelse al_truthy(maps:get("auto-xao", Opts, nil))) of
                                                        true -> al_cons("compile", "--acr cannot be combined with --xao-cache or --auto-xao");
                                                        false -> case (not al_null(maps:get("eval-fast", Opts, nil))) of
                                                            true -> al_cons("cli", "--acr cannot be combined with --eval-fast");
                                                            false -> case (al_truthy(maps:get("compile-daemon", Opts, nil)) orelse
                                                                al_truthy(maps:get("daemon-start", Opts, nil)) orelse
                                                                al_truthy(maps:get("daemon-stop", Opts, nil)) orelse
                                                                al_truthy(maps:get("daemon-status", Opts, nil))) of
                                                                true -> al_cons("cli", "--acr cannot be combined with daemon modes");
                                                                false -> case (al_truthy(maps:get("verify", Opts, nil)) orelse
                                                                    al_truthy(maps:get("verify-native", Opts, nil)) orelse
                                                                    al_truthy(maps:get("lean", Opts, nil)) orelse
                                                                    (not al_null(maps:get("render", Opts, nil))) orelse
                                                                    al_truthy(maps:get("fmt", Opts, nil)) orelse
                                                                    al_truthy(maps:get("expand-macros", Opts, nil)) orelse
                                                                    al_truthy(maps:get("emit-air", Opts, nil)) orelse
                                                                    al_truthy(maps:get("emit-air-l", Opts, nil)) orelse
                                                                    (not al_null(maps:get("setup-git-diff", Opts, nil))) orelse
                                                                    al_truthy(maps:get("reader-self-test", Opts, nil))) of
                                                                    true -> al_cons("cli", "--acr can only be used with ELF compilation (--file or --aln-manifest)");
                                                                    false -> case ((not al_null(maps:get("caps", Opts, nil))) andalso
                                                                        (not (maps:get("caps", Opts, nil) =:= "all"))) of
                                                                        true -> al_cons("compile", ("--acr does not support --caps " ++ maps:get("caps", Opts, nil) ++ " (ACR builds are not capability-restricted; omit --caps or use --caps all)"));
                                                                        false -> case al_truthy(maps:get("check-contracts", Opts, nil)) of
                                                                            true -> al_cons("compile", "--acr does not support --check-contracts");
                                                                            false -> case (not al_null(maps:get("trace", Opts, nil))) of
                                                                                true -> al_cons("compile", "--acr does not support --trace");
                                                                                false -> case al_truthy(maps:get("profile", Opts, nil)) of
                                                                                    true -> al_cons("compile", case al_truthy(maps:get("profile-json", Opts, nil)) of
    true -> "--acr does not support --profile-json";
    false -> "--acr does not support --profile"
end);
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
                    end
                end
            end
        end
    end.

%% Name the batch-compile, daemon-control or warm-eval mode selected in opts (the CLI stage label), or nil.
% -spec xac_daemon_like_mode(xac_opts()) -> any().
xac_daemon_like_mode(Opts) ->
    case al_truthy(maps:get("compile-daemon", Opts, nil)) of
        true -> "compile-daemon";
        false -> case al_truthy(maps:get("daemon-start", Opts, nil)) of
            true -> "daemon-start";
            false -> case al_truthy(maps:get("daemon-stop", Opts, nil)) of
                true -> "daemon-stop";
                false -> case al_truthy(maps:get("daemon-status", Opts, nil)) of
                    true -> "daemon-status";
                    false -> case (not al_null(maps:get("eval-fast", Opts, nil))) of
                        true -> "eval-fast";
                        false -> nil
                    end
                end
            end
        end
    end.

%% First per-build flag in opts that mode cannot honor, as it would be spelled on the command line, or nil:
%% `--compile-daemon` serves every batch request with the default packed x86-64 `-O1` shaken build and all capabilities,
%% the daemon controls build nothing, and `--eval-fast` runs in the daemon's sandboxed eval worker (which validates
%% `--caps` itself).
% -spec xac_daemon_dropped_flag(xac_opts(), string()) -> any().
xac_daemon_dropped_flag(Opts, Mode) ->
    Caps = maps:get("caps", Opts, nil),
    case ((not (Caps =:= nil orelse Caps =:= [])) andalso
        (not (Mode =:= "eval-fast")) andalso
        (not (Caps =:= "all"))) of
        true -> ("--caps " ++ Caps);
        false -> case al_truthy(maps:get("check-contracts", Opts, nil)) of
            true -> "--check-contracts";
            false -> case (not al_null(maps:get("trace", Opts, nil))) of
                true -> "--trace";
                false -> case al_truthy(maps:get("profile", Opts, nil)) of
                    true -> case al_truthy(maps:get("profile-json", Opts, nil)) of
                        true -> "--profile-json";
                        false -> "--profile"
                    end;
                    false -> case al_truthy(maps:get("o2", Opts, nil)) of
                        true -> "-O2";
                        false -> case al_truthy(xac_non_x64_target_p(Opts)) of
                            true -> ("--target " ++ maps:get("target", Opts, nil));
                            false -> case al_truthy(maps:get("no-shake", Opts, nil)) of
                                true -> "--no-shake";
                                false -> case (al_truthy(maps:get("shake", Opts, nil)) andalso (not (Mode =:= "compile-daemon"))) of
                                    true -> "--shake";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Fail closed instead of silently dropping a capability restriction, contract checks, tracing, profiling, -O2, an
%% AArch64 target or a shake setting that the batch compile daemon, the daemon controls or `--eval-fast` cannot apply.
% -spec xac_daemon_flags_conflict_err(xac_opts()) -> any().
xac_daemon_flags_conflict_err(Opts) ->
    Mode = xac_daemon_like_mode(Opts),
    Bad = case (Mode =:= nil orelse Mode =:= []) of
        true -> nil;
        false -> xac_daemon_dropped_flag(Opts, Mode)
    end,
    case (Bad =:= nil orelse Bad =:= []) of
        true -> nil;
        false -> case (Mode =:= "compile-daemon") of
            true -> al_cons(Mode, ("--compile-daemon does not support " ++ Bad ++ " (batch requests always build the default x86-64 -O1 binary with all capabilities)"));
            false -> case (Mode =:= "eval-fast") of
                true -> al_cons(Mode, ("--eval-fast does not support " ++ Bad));
                false -> al_cons(Mode, ("--" ++ Mode ++ " does not support " ++ Bad ++ " (pass build flags per request on --fast)"))
            end
        end
    end.

%% Reject --no-typecheck in verification, extraction, rendering, daemon-control, and non-compiling modes.
% -spec xac_no_typecheck_conflict_err(xac_opts()) -> any().
xac_no_typecheck_conflict_err(Opts) ->
    case al_null(maps:get("no-typecheck", Opts, nil)) of
        true -> nil;
        false -> case al_truthy(maps:get("verify", Opts, nil)) of
            true -> al_cons("verify", "--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)");
            false -> case al_truthy(maps:get("lean", Opts, nil)) of
                true -> al_cons("lean", "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)");
                false -> case (not al_null(maps:get("render", Opts, nil))) of
                    true -> al_cons("render", "--render cannot be combined with --no-typecheck");
                    false -> case al_truthy(maps:get("daemon-start", Opts, nil)) of
                        true -> al_cons("daemon-start", "--daemon-start cannot be combined with --no-typecheck (pass --no-typecheck per request on --fast or --eval-fast)");
                        false -> case al_truthy(maps:get("daemon-stop", Opts, nil)) of
                            true -> al_cons("daemon-stop", "--daemon-stop cannot be combined with --no-typecheck");
                            false -> case al_truthy(maps:get("daemon-status", Opts, nil)) of
                                true -> al_cons("daemon-status", "--daemon-status cannot be combined with --no-typecheck");
                                false -> case (not al_null(maps:get("setup-git-diff", Opts, nil))) of
                                    true -> al_cons("setup-git-diff", "--setup-git-diff cannot be combined with --no-typecheck");
                                    false -> case al_truthy(maps:get("reader-self-test", Opts, nil)) of
                                        true -> al_cons("cli", "--reader-self-test cannot be combined with --no-typecheck");
                                        false -> case ((not al_null(maps:get("assemble", Opts, nil))) andalso
                                            (not al_truthy(xac_has_action_after_assemble(Opts)))) of
                                            true -> al_cons("assemble", "--assemble cannot be combined with --no-typecheck");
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

%% Count how many mutually exclusive primary build output flags are set in opts.
% -spec xac_output_mode_count(xac_opts()) -> integer().
xac_output_mode_count(Opts) ->
    al_wrap((case (not al_null(maps:get("bin", Opts, nil))) of
    true -> 1;
    false -> 0
end + al_wrap((case (not al_null(maps:get("out-obj", Opts, nil))) of
    true -> 1;
    false -> 0
end + al_wrap((case (not al_null(maps:get("link-exe", Opts, nil))) of
    true -> 1;
    false -> 0
end + al_wrap((case (not al_null(maps:get("link-shared", Opts, nil))) of
    true -> 1;
    false -> 0
end + case (not al_null(maps:get("link-staticlib", Opts, nil))) of
    true -> 1;
    false -> 0
end)))))))).

%% Return the first active multi-target/object/link flag name in opts, or nil if none is set.
% -spec xac_first_mt_flag(xac_opts()) -> any().
xac_first_mt_flag(Opts) ->
    case (not al_null(maps:get("out-obj", Opts, nil))) of
        true -> "--out-obj";
        false -> case (not al_null(maps:get("link-exe", Opts, nil))) of
            true -> "--link-exe";
            false -> case (not al_null(maps:get("link-shared", Opts, nil))) of
                true -> "--link-shared";
                false -> case (not al_null(maps:get("link-staticlib", Opts, nil))) of
                    true -> "--link-staticlib";
                    false -> case al_truthy(maps:get("lib", Opts, nil)) of
                        true -> "--lib";
                        false -> case (not al_null(maps:get("lib-prefix", Opts, nil))) of
                            true -> "--lib-prefix";
                            false -> case (not al_null(maps:get("emit-header", Opts, nil))) of
                                true -> "--emit-header";
                                false -> case (not al_null(maps:get("emit-modulemap", Opts, nil))) of
                                    true -> "--emit-modulemap";
                                    false -> case (not al_null(maps:get("android-api", Opts, nil))) of
                                        true -> "--android-api";
                                        false -> case (not al_null(maps:get("minos", Opts, nil))) of
                                            true -> "--minos";
                                            false -> case (not al_null(maps:get("sdk-version", Opts, nil))) of
                                                true -> "--sdk-version";
                                                false -> case (not al_null(maps:get("link-libs-rev", Opts, nil))) of
                                                    true -> "--link-lib";
                                                    false -> case (not al_null(maps:get("link-dirs-rev", Opts, nil))) of
                                                        true -> "--link-dir";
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
    end.

%% Return the active non-compile mode flag name for conflict diagnostics, or nil.
% -spec xac_active_non_compile_flag(xac_opts()) -> any().
xac_active_non_compile_flag(Opts) ->
    case al_truthy(maps:get("emit-air", Opts, nil)) of
        true -> "--emit-air";
        false -> case al_truthy(maps:get("emit-air-l", Opts, nil)) of
            true -> "--emit-air-l";
            false -> case al_truthy(maps:get("lean", Opts, nil)) of
                true -> "--lean";
                false -> case (not al_null(maps:get("render", Opts, nil))) of
                    true -> "--render";
                    false -> case al_truthy(maps:get("fmt", Opts, nil)) of
                        true -> "--fmt";
                        false -> case al_truthy(maps:get("verify", Opts, nil)) of
                            true -> "--verify";
                            false -> case al_truthy(maps:get("verify-native", Opts, nil)) of
                                true -> "--verify-native";
                                false -> case al_truthy(maps:get("expand-macros", Opts, nil)) of
                                    true -> "--expand-macros";
                                    false -> case (not al_null(maps:get("jit-aln", Opts, nil))) of
                                        true -> "--jit-aln";
                                        false -> case al_truthy(maps:get("compile-daemon", Opts, nil)) of
                                            true -> "--compile-daemon";
                                            false -> case al_truthy(maps:get("daemon-start", Opts, nil)) of
                                                true -> "--daemon-start";
                                                false -> case al_truthy(maps:get("daemon-stop", Opts, nil)) of
                                                    true -> "--daemon-stop";
                                                    false -> case al_truthy(maps:get("daemon-status", Opts, nil)) of
                                                        true -> "--daemon-status";
                                                        false -> case (not al_null(maps:get("eval-fast", Opts, nil))) of
                                                            true -> "--eval-fast";
                                                            false -> case (not al_null(maps:get("setup-git-diff", Opts, nil))) of
                                                                true -> "--setup-git-diff";
                                                                false -> case al_truthy(maps:get("reader-self-test", Opts, nil)) of
                                                                    true -> "--reader-self-test";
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

%% Validate multi-target, --out-obj, --lib, Apple version, and --link-* flag combinations fail-closed.
% !caps: !exec
% -spec xac_mt_conflict_err(xac_opts()) -> any().
xac_mt_conflict_err(Opts) ->
    Apple = xac_apple_target_p(Opts),
    Ios = xac_ios_target_p(Opts),
    Tgt = xac_target_name(Opts),
    NcFlag = xac_active_non_compile_flag(Opts),
    MtFlag = xac_first_mt_flag(Opts),
    Wasm = xac_wasm_target_p(Opts),
    Xtgt = case xac_android_target_p(Opts) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xac_windows_target_p(Opts) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    Wasm
            end
    end,
    case (al_truthy(Apple) andalso al_truthy(maps:get("safe-jit", Opts, nil))) of
        true -> al_cons("jit", ("--safe-jit is not supported on " ++ Tgt));
        false -> case (al_truthy(Apple) andalso al_truthy(maps:get("sandbox", Opts, nil))) of
            true -> al_cons("jit", ("--sandbox is not supported on " ++ Tgt));
            false -> case (al_truthy(Apple) andalso (not al_null(maps:get("jit-aln", Opts, nil)))) of
                true -> al_cons("jit", ("--jit-aln is not supported on " ++ Tgt));
                false -> case (al_truthy(Xtgt) andalso al_truthy(maps:get("safe-jit", Opts, nil))) of
                    true -> al_cons("jit", ("--safe-jit is not supported on " ++ Tgt));
                    false -> case (al_truthy(Xtgt) andalso al_truthy(maps:get("sandbox", Opts, nil))) of
                        true -> al_cons("jit", ("--sandbox is not supported on " ++ Tgt));
                        false -> case (al_truthy(Xtgt) andalso (not al_null(maps:get("jit-aln", Opts, nil)))) of
                            true -> al_cons("jit", ("--jit-aln is not supported on " ++ Tgt));
                            false -> case ((not (NcFlag =:= nil orelse NcFlag =:= [])) andalso
                                (not (MtFlag =:= nil orelse MtFlag =:= []))) of
                                true -> al_cons("cli", (MtFlag ++ " cannot be combined with " ++ NcFlag));
                                false -> case ((not al_truthy(xac_elf_exe_target_p(Opts))) andalso (not al_null(maps:get("bin", Opts, nil)))) of
                                    true -> al_cons("compile", ("--out-elf is not supported on " ++ Tgt ++ " (" ++ xac_obj_only_hint(Opts) ++ ")"));
                                    false -> case (al_truthy(Wasm) andalso (not al_null(xac_link_mode(Opts)))) of
                                        true -> al_cons("compile", ("--" ++ xac_link_mode(Opts) ++ " is not supported on " ++ Tgt ++ " (wasm32 has no native link step; the --out-obj <path.wasm> module is the final artifact)"));
                                        false -> case (al_truthy(Xtgt) andalso (not al_truthy(Ios)) andalso (not al_null(maps:get("run", Opts, nil)))) of
                                            true -> al_cons("run", ("--run is not supported on " ++ Tgt ++ " (cross-compiled artifact; run it on the target host)"));
                                            false -> case ((not al_null(maps:get("android-api", Opts, nil))) andalso
                                                (not al_truthy(xac_android_target_p(Opts)))) of
                                                true -> al_cons("cli", ("--android-api is only supported on Android targets (aarch64-linux-android, x86-64-linux-android); got " ++ Tgt));
                                                false -> case ((not al_null(maps:get("emit-modulemap", Opts, nil))) andalso
                                                    al_null(maps:get("emit-header", Opts, nil))) of
                                                    true -> al_cons("cli", "--emit-modulemap requires --emit-header <path>");
                                                    false -> case (al_truthy(Ios) andalso (not al_null(maps:get("link-exe", Opts, nil)))) of
                                                        true -> al_cons("compile", ("--link-exe is not supported on " ++ Tgt ++ " (iOS targets are library-only; use --out-obj or --link-staticlib)"));
                                                        false -> case (al_truthy(Ios) andalso (not al_null(maps:get("run", Opts, nil)))) of
                                                            true -> al_cons("run", ("--run is not supported on " ++ Tgt ++ " (iOS targets are library-only)"));
                                                            false -> case (al_truthy(xac_darwin_target_p(Opts)) andalso
                                                                (not al_null(maps:get("run", Opts, nil))) andalso
                                                                (not al_truthy(xac_host_darwin_p()))) of
                                                                true -> al_cons("run", "--run on aarch64-apple-darwin is not supported on a non-Darwin host");
                                                                false -> case ((not al_null(maps:get("minos", Opts, nil))) andalso (not al_truthy(Apple))) of
                                                                    true -> al_cons("cli", ("--minos is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got " ++ Tgt));
                                                                    false -> case ((not al_null(maps:get("sdk-version", Opts, nil))) andalso (not al_truthy(Apple))) of
                                                                        true -> al_cons("cli", ("--sdk-version is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got " ++ Tgt));
                                                                        false -> case ((not al_null(maps:get("out-obj", Opts, nil))) andalso
                                                                            (not al_null(maps:get("bin", Opts, nil)))) of
                                                                            true -> al_cons("cli", "--out-obj cannot be combined with --out-elf/--bin");
                                                                            false -> case (xac_output_mode_count(Opts) > 1) of
                                                                                true -> al_cons("cli", "--out-elf/--bin, --out-obj, --link-exe, --link-shared, and --link-staticlib are mutually exclusive");
                                                                                false -> case (al_truthy(maps:get("lib", Opts, nil)) andalso (not al_null(maps:get("bin", Opts, nil)))) of
                                                                                    true -> al_cons("cli", "--lib cannot be combined with --out-elf (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)");
                                                                                    false -> case (al_truthy(maps:get("lib", Opts, nil)) andalso (not al_null(maps:get("link-exe", Opts, nil)))) of
                                                                                        true -> al_cons("cli", "--lib cannot be combined with --link-exe (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)");
                                                                                        false -> case (al_truthy(maps:get("lib", Opts, nil)) andalso (not al_truthy(xac_obj_mode_p(Opts)))) of
                                                                                            true -> al_cons("cli", "--lib requires --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>");
                                                                                            false -> case ((not al_null(maps:get("lib-prefix", Opts, nil))) andalso
                                                                                                (not al_truthy(xac_effective_lib_p(Opts)))) of
                                                                                                true -> al_cons("cli", "--lib-prefix requires --lib (or --link-shared/--link-staticlib, or an iOS target)");
                                                                                                false -> case ((not al_null(maps:get("emit-header", Opts, nil))) andalso
                                                                                                    (not al_truthy(xac_obj_mode_p(Opts)))) of
                                                                                                    true -> al_cons("cli", "--emit-header requires --out-obj, --link-exe, --link-shared, or --link-staticlib");
                                                                                                    false -> case (((not al_null(maps:get("link-libs-rev", Opts, nil))) orelse
                                                                                                            (not al_null(maps:get("link-dirs-rev", Opts, nil)))) andalso
                                                                                                        al_null(maps:get("link-exe", Opts, nil)) andalso
                                                                                                        al_null(maps:get("link-shared", Opts, nil))) of
                                                                                                        true -> al_cons("cli", "--link-lib and --link-dir require --link-exe or --link-shared");
                                                                                                        false -> case ((not al_null(maps:get("run", Opts, nil))) andalso
                                                                                                            ((not al_null(maps:get("out-obj", Opts, nil))) orelse
                                                                                                                (not al_null(maps:get("link-shared", Opts, nil))) orelse
                                                                                                                (not al_null(maps:get("link-staticlib", Opts, nil))) orelse
                                                                                                                al_truthy(maps:get("lib", Opts, nil)))) of
                                                                                                            true -> al_cons("cli", "--run cannot be combined with --out-obj, --lib, --link-shared, or --link-staticlib");
                                                                                                            false -> case (((not al_null(maps:get("xao-cache", Opts, nil))) orelse
                                                                                                                    al_truthy(maps:get("auto-xao", Opts, nil))) andalso
                                                                                                                (al_truthy(xac_obj_mode_p(Opts)) orelse (not al_truthy(xac_elf_exe_target_p(Opts))))) of
                                                                                                                true -> al_cons("compile", "--xao-cache/--auto-xao only supports Linux ELF builds (not --out-obj, --link-*, or Apple/Android/Windows/wasm32 targets)");
                                                                                                                false -> case ((not al_truthy(xac_elf_exe_target_p(Opts))) andalso
                                                                                                                    (NcFlag =:= nil orelse NcFlag =:= []) andalso
                                                                                                                    (not al_truthy(xac_obj_mode_p(Opts))) andalso
                                                                                                                    ((not al_null(maps:get("file", Opts, nil))) orelse
                                                                                                                        (not al_null(maps:get("manifest", Opts, nil))))) of
                                                                                                                    true -> al_cons("compile", ("--out-elf is not supported on " ++ Tgt ++ " (" ++ xac_obj_only_hint(Opts) ++ ")"));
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
                                                    end
                                                end
                                            end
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

%% Exported standalone xa_cli entrypoint: handle internal daemon RPC worker, parse/validate args, snapshot streams, and dispatch.
% !caps: (!io !fs !net !exec !try)
% -spec xa_cli_main() -> integer().
xa_cli_main() ->
    T0 = sys_time_ns(),
    Argv = sys_argv(),
    Argv0 = al_list_head_or(Argv, ""),
    Args = case (Argv =:= nil orelse Argv =:= []) of
        true -> nil;
        false -> al_cdr(Argv)
    end,
    SelfDir = Argv0,
    case (al_car(Args) =:= "--internal-daemon-rpc") of
        true -> Ms = xac_parse_uint(al_nth(2, Args)),
        case ((not al_null(al_car(al_cdr(Args)))) andalso
            al_truthy(Ms) andalso
            (Ms >= 1) andalso
            (Ms =< 60000)) of
            true ->
                xac_ux_rpc_worker(
                    al_car(al_cdr(Args)),
                    Ms,
                    (al_list_head_or(al_cdr(al_cdr(al_cdr(Args))), nil) =:= "pipe")
                );
            false -> 1
        end;
        false -> case (Args =:= nil orelse Args =:= []) of
            true -> xac_err("no arguments given (use --help for usage)");
            false -> xac_let_ok_with(
                e(
                    case al_truthy(xac_list_contains_p(Args, "--json")) of
                        true -> xac_emit_json_err("cli", e, 1, T0);
                        false -> xac_err(e)
                    end
                ),
                (opts00(xac_host_darwin_result(xac_parse_args_loop(Args, xac_default_opts()))))(a__args(xac_validate_args(maps:get("args", opts00, nil)))),
                [begin
                    Opts0 = case (al_null(maps:get("a64-lse", opts00, nil)) andalso (xac_getenv("ALIEN_A64_LSE") =:= "1")) of
                        true -> al_put(opts00, "a64-lse", true);
                        false -> opts00
                    end,
                    SourceOutputErr = xac_source_output_conflict_err(Opts0),
                    PreErr = case al_truthy(maps:get("help", Opts0, nil)) of
                        true -> nil;
                        false -> case (al_truthy(maps:get("strict-types", Opts0, nil)) andalso
                            al_truthy(maps:get("no-typecheck", Opts0, nil))) of
                            true -> al_cons("cli", "--strict-types cannot be combined with --no-typecheck");
                            false -> case al_truthy(SourceOutputErr) of
                                true -> al_cons("cli", SourceOutputErr);
                                false -> case (al_truthy(maps:get("native", Opts0, nil)) andalso
                                    al_null(maps:get("verify", Opts0, nil)) andalso
                                    al_null(maps:get("verify-native", Opts0, nil))) of
                                    true -> al_cons("cli", "--native is only valid with --verify (use --verify --native or --verify-native)");
                                    false -> case (al_truthy(maps:get("verify-native", Opts0, nil)) orelse
                                        (al_truthy(maps:get("verify", Opts0, nil)) andalso al_truthy(maps:get("native", Opts0, nil)))) of
                                        true -> Ce = xac_verify_native_conflict_err(Opts0),
                                        case (Ce =:= nil orelse Ce =:= []) of
                                            true -> nil;
                                            false -> al_cons("verify-native", Ce)
                                        end;
                                        false -> case (not al_null(xac_strict_types_conflict_err(Opts0))) of
                                            true -> xac_strict_types_conflict_err(Opts0);
                                            false -> case (not al_null(xac_acr_conflict_err(Opts0))) of
                                                true -> xac_acr_conflict_err(Opts0);
                                                false -> case (not al_null(xac_daemon_flags_conflict_err(Opts0))) of
                                                    true -> xac_daemon_flags_conflict_err(Opts0);
                                                    false -> case (not al_null(xac_no_typecheck_conflict_err(Opts0))) of
                                                        true -> xac_no_typecheck_conflict_err(Opts0);
                                                        false -> case (not al_null(xac_fmt_only_opt_err(Opts0))) of
                                                            true -> al_cons("cli", xac_fmt_only_opt_err(Opts0));
                                                            false -> case al_truthy(maps:get("fmt", Opts0, nil)) of
                                                                true -> Ce_1 = xac_fmt_conflict_err(Opts0),
                                                                case (Ce_1 =:= nil orelse Ce_1 =:= []) of
                                                                    true -> nil;
                                                                    false -> al_cons("fmt", Ce_1)
                                                                end;
                                                                false -> case al_truthy(maps:get("expand-macros", Opts0, nil)) of
                                                                    true -> Ce_2 = xac_expand_macros_conflict_err(Opts0),
                                                                    case (Ce_2 =:= nil orelse Ce_2 =:= []) of
                                                                        true -> nil;
                                                                        false -> al_cons("expand-macros", Ce_2)
                                                                    end;
                                                                    false -> case (al_truthy(maps:get("emit-air", Opts0, nil)) orelse
                                                                        al_truthy(maps:get("emit-air-l", Opts0, nil))) of
                                                                        true -> Ce_3 = xac_emit_air_conflict_err(Opts0),
                                                                        case (Ce_3 =:= nil orelse Ce_3 =:= []) of
                                                                            true -> nil;
                                                                            false ->
                                                                                al_cons(case al_truthy(maps:get("emit-air-l", Opts0, nil)) of
                    true -> "emit-air-l";
                    false -> "emit-air"
                end, Ce_3)
                                                                        end;
                                                                        false -> case (not al_null(xac_mt_conflict_err(Opts0))) of
                                                                            true -> xac_mt_conflict_err(Opts0);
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
                    end,
                    case (not (PreErr =:= nil orelse PreErr =:= [])) of
                        true -> xac_err_opts(Opts0, al_car(PreErr), al_cdr(PreErr), 1, T0);
                        false ->
                            Mres = xac_mat_keys(
                                case al_truthy(maps:get("fmt-in-place", Opts0, nil)) of
                                    true -> ["file-arg", "aln-file-arg", "jit-aln"];
                                    false -> ["file", "file-arg", "aln-file-arg", "jit-aln"]
                                end,
                                Opts0,
                                nil
                            ),
                            case al_null(al_car(Mres)) of
                                true ->
                                    Rc = xac_err_opts(Opts0, "cli", al_car(al_cdr(Mres)), 1, T0),
                                    xac_rm_temp_dir(al_cdr(al_cdr(Mres))),
                                    Rc;
                                false ->
                                    Mp = al_cdr(Mres),
                                    Rc_1 = xac_dispatch_st(al_at(Mp, 0), SelfDir, T0, al_at(Mp, 2)),
                                    xac_rm_temp_dir(al_at(Mp, 1)),
                                    Rc_1
                            end
                    end
                end]
            )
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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

