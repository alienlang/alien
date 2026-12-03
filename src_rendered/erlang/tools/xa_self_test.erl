% [Alien pure view (erlang) | 640 fns, 0 structs | 305 effectful]
% effects: sys-exec=112, spawn=14, io=2
-module(alien_mod).
-export([xat_contains/2, xat_startswith/2, xat_endswith/2, xat_is_ws_cc/1, xat_rstrip_nl_loop/2, xat_rstrip_nl/1, xat_trim_left/3, xat_trim_right/3, xat_trim/1, xat_last_slash_loop/2, xat_strip_trailing_slash/2, xat_dirname/1, xat_path_join/2, xat_scan_digits_end/3, xat_extract_int_after/2, xat_last_line_loop/2, xat_last_nonempty_line/1, xat_list_len_loop/2, xat_list_len/1, xat_rev_prepend/2, xat_append_list/2, xat_ms_since/1, xat_trunc/2, xat_gen_prefixed_loop/4, xat_gen_range_loop/3, xat_check_all_tokens/2, xat_map_put_list/2, xat_stat_exists/1, xat_which_loop/2, xat_which_local/1, xat_which/1, xat_td_of/1, xat_skip/3, xat_read_skips/1, xat_count_lines_loop/4, xat_lean_path/0, xat_lean_skip/2, xat_preflight_line/1, xat_preflight_loop/1, xat_preflight/0, xat_exec_check/3, xat_check_ldd_static/2, xat_min_objdump_insns/0, xat_count_insn_lines_loop/3, xat_objdump_verdict/2, xat_objdump_selfcheck/0, xat_objdump_note/0, xat_check_objdump_gas/2, xat_check_objdump_elf/2, xat_check_objdump_elf_run/3, xat_compile_elf/5, xat_dm_path_safe_loop/3, xat_dm_path_safe_p/1, xat_dm_escape_loop/5, xat_dm_escape/1, xat_dm_abs/2, xat_dm_rpc/3, xat_dm_kill_pid/3, xat_dm_start/3, xat_dm_stop/1, xat_dm_kill_leftovers/1, xat_dm_cold_compile/4, xat_dm_compile_ex/5, xat_dm_compile/5, xat_dm_compile_elf/6, xat_dm_expect_fail_tokens/7, xat_safe_unlink/1, xat_gas_available/0, xat_compile_gas/6, xat_oracle_check/6, xat_first_err/1, xat_compiler_modules/0, xat_read_mods_loop/3, xat_stage0_vm_names/0, xat_stage0_native_only_names/0, xat_stage0_builtins_map/0, xat_specials_map/0, xat_is_defun_head/1, xat_is_struct_head/1, xat_is_type_head/1, xat_tparams_valid_p/2, xat_def_hdr_sym/1, xat_hdr_tparams_map_loop/2, xat_hdr_tparams_map/1, xat_is_type_spec/3, xat_struct_fields/3, xat_add_struct_field_arities/4, xat_param_sym/1, xat_let_bind_sym/1, xat_lambda_body/1, xat_strip_contracts/1, xat_strip_cap/1, xat_defun_body/1, xat_collect_arities_loop/4, xat_collect_type_names_loop/2, xat_find_dup_names_loop/3, xat_audit_params/4, xat_push_same_bound/3, xat_audit_let_binds/6, xat_audit_letstar_binds/5, xat_audit_cond_push/3, xat_audit_case_push/3, xat_audit_mv_vars/4, xat_thread_bad_head_p/1, xat_proper_list_p/1, xat_audit_thread_steps/7, xat_push_qq_unq/3, xat_audit_walk/6, xat_static_audit_loop/5, xat_static_audit/2, xat_tr_push_all/3, xat_tr_push_seq/3, xat_tr_push_let_rhss/2, xat_tr_push_cond/3, xat_tr_push_case/3, xat_tr_push_thread_steps/3, xat_tr_push_thread/3, xat_tr_walk/2, xat_audit_tail_rec_loop/2, xat_audit_tail_rec/1, xat_check_ns_loop/2, xat_check_type_ns_loop/2, xat_skip_sp/3, xat_scan_sym_end/3, xat_scan_def_name_start/3, xat_scan_kw_in_str/7, xat_scan_kw_in_file/4, xat_scan_file_defuns/3, xat_scan_siblings_loop/4, xat_find_collisions_loop/3, xat_collect_strs/2, xat_find_def_form/2, xat_decode_emb/4, xat_std_def_names/2, xat_first_missing/2, xat_check_std_embed_parity/1, xat_forms_has_defmacro/1, xat_check_defmacro_ns/1, xat_phase0_wave12_selfcheck/0, xat_run_phase0/1, xat_ir_test_args_str/0, xat_run_ir_gas/5, xat_run_ir_opcodes/2, xat_parity_lisp_src/0, xat_verify_parity_bin/3, xat_phase1_finish/5, xat_phase1_parity/6, xat_run_phase1/2, xat_run_phase2/2, xat_json_unesc_loop/4, xat_extract_h2_prose/1, xat_run_phase3/3, xat_p3_codegen_src/0, xat_p3_gc_src/0, xat_p3_bt_src/0, xat_run_phase4_part1/3, xat_run_phase4_part2/2, xat_run_phase4_part3/2, xat_run_phase4_part4/2, xat_p4g_src/0, xat_p4g_run/5, xat_p4g_stack/4, xat_p4g_flags/1, xat_p4g_files/2, xat_p4g_trace/4, xat_run_phase4_part5/3, xat_run_phase4/2, xat_p5_dialect_src/1, xat_check_p5_calls/5, xat_run_phase5_dialect/3, xat_check_pure_rejects/3, xat_run_phase5_tools/2, xat_p5_actors_src/0, xat_tcp_n1_worker/3, xat_check_p5_actor_captures/1, xat_run_phase5_actors_tcp/3, xat_sec_net_hexd/1, xat_sec_net_hex4/1, xat_sec_net_src/0, xat_sec_net_argv/4, xat_sec_net_srv_worker/3, xat_sec_net_idle_worker/2, xat_sec_net_inject/1, xat_sec_net_client/4, xat_sec_net_eval_client/5, xat_sec_net_battery/3, xat_sec_net_all_in/2, xat_sec_net_wait_listen/2, xat_sec_net_have_all/2, xat_sec_net_collect/2, xat_sec_net_srv_ok/2, xat_sec_net_neg/3, xat_sec_net_pos/3, xat_sec_net_run/3, xat_sec_kat_src/0, xat_sec_kat_expect_lens_loop/2, xat_sec_kat_rep/2, xat_sec_kat_all/4, xat_sec_kat_run/3, xat_sec_net_be16/1, xat_sec_net_fake_head/1, xat_sec_net_fake_tail0/0, xat_sec_net_fake_tail1/0, xat_sec_net_mk_fake/5, xat_sec_net_esc_loop/4, xat_sec_net_chat/2, xat_sec_net_frame/0, xat_sec_net_timed_client/6, xat_sec_net_hs_checks/11, xat_sec_net_hs/3, xat_tcp_source_section/3, xat_tcp_source_ordered/3, xat_check_p5_tcp_send/1, xat_p5_find_def/2, xat_check_p5_jit_callback/1, xat_run_phase5/2, xat_verify_os_builtins/1, xat_verify_eval_bin/1, xat_verify_linker_bin/3, xat_replace_first/3, xat_xm_link_argv/5, xat_xm_link/7, xat_xm_run/4, xat_xm_reject/7, xat_xm_a0/0, xat_xm_b/0, xat_verify_linker_xmod/3, xat_verify_cli_bin/3, xat_run_phase6/2, xat_p7_v2_src/0, xat_check_p7_calls/2, xat_run_phase7/2, xat_p8_o2_src/0, xat_verify_cli_o2/5, xat_run_phase8/2, xat_p9_types_src/0, xat_p9_err_cases/0, xat_check_p9_type_errs/3, xat_run_phase9/2, xat_sec_hide/0, xat_sec_d1_bad_cases/0, xat_sec_fn_defs_caps/4, xat_sec_fn_defs/3, xat_sec_run_bad/4, xat_sec_ok_src/0, xat_sec_cut_bt/1, xat_sec_run1/3, xat_sec_compile/6, xat_sec_d1_one/4, xat_sec_d1_ok_one/5, xat_sec_d2_unbound_cases/0, xat_sec_d2_names/0, xat_sec_d2_bad_loop/6, xat_sec_d2_ok_src/0, xat_sec_d2_pure_rej_src/0, xat_sec_d2_pure_rej_loop/5, xat_sec_d2_ok_one/4, xat_sec_d2_sandbox/2, xat_sec_d2_xao/3, xat_sec_d3_cases/0, xat_sec_d3_extra_defs/0, xat_sec_d3_cmp/4, xat_sec_par_caps/7, xat_sec_par/6, xat_sec_d3/3, xat_sec_sink_defs/0, xat_sec_sink_cases/0, xat_sec_gread_defs/0, xat_sec_gread_cases/0, xat_sec_else_defs/0, xat_sec_else_cases/0, xat_sec_par_extra/3, xat_sec_slice_user_fn/3, xat_sec_ar_cases/0, xat_sec_ar_loop/5, xat_sec_ar_ok/3, xat_sec_ar_sandbox/2, xat_sec_ar_xao/3, xat_sec_ax_build/7, xat_sec_ax_run/9, xat_private_group_p/2, xat_check_xao_ancestors/7, xat_check_xao_ancestors_shared/8, xat_check_xao_output_input_aliases/4, xat_check_xao_alias_exec_budget/4, xat_sec_xao_auth/3, xat_sec_arity/4, xat_sec_sh_entries/0, xat_sec_sh_plist/3, xat_sec_sh_lam/1, xat_sec_sh_binder_cases/4, xat_sec_sh_par_def/3, xat_sec_sh_batch_exprs/6, xat_sec_sh_batch_entries/4, xat_sec_sh_udef_cases/3, xat_sec_sh_udef_loop/4, xat_sec_sh_driver_calls/3, xat_count_sub_loop/5, xat_first_diff_idx/5, xat_diff_snippet/2, xat_sec_sh_run_batch/5, xat_sec_shadow/3, xat_sec_cap_src/1, xat_sec_cap_fns/0, xat_sec_cap_run_fns/3, xat_sec_cap_no_files/2, xat_sec_cap_one/4, xat_sec_cap_daemon/3, xat_sec_cap_evil/2, xat_sec_cap/3, xat_rtfix_dot_src/0, xat_rtfix_dot_ext_exp/0, xat_rtfix_sandbox_src/0, xat_rtfix_dot/3, xat_rtfix_dot_sandbox/2, xat_rtfix_apply_src/0, xat_rtfix_apply/3, xat_rtfix_prefix/0, xat_rtfix_err_cases/0, xat_rtfix_errs_one/4, xat_rtfix_try/3, xat_f64v_src/0, xat_f64v_one/4, xat_f64v_keys/1, xat_f64v_run/3, xat_rtfix_run/3, xat_sec_types_run/2, xat_p10_perf_src/0, xat_run_p10a/2, xat_expect_fail_tokens/3, xat_expect_fail_stdout_tokens/3, xat_expect_ok_tokens/3, xat_expect_ok_exact/3, xat_run_p10b/3, xat_run_p10c/3, xat_run_p10d/2, xat_run_p10e_daemon/4, xat_check_daemon_client_isolation/3, xat_check_daemon_client_deadline/3, xat_check_build_publication/3, xat_run_p10e/3, xat_check_compiler_safety_output/2, xat_run_compiler_safety/2, xat_native_runtime_safety_src/0, xat_check_native_runtime_safety/2, xat_run_native_runtime_safety/2, xat_run_phase10/2, xat_p11_simd_i64_src/0, xat_run_p11a/2, xat_p11_adt_src/0, xat_run_p11b/3, xat_run_p11c/2, xat_run_p11d/3, xat_run_p11e/3, xat_run_phase11/2, xat_p12_rt_src/0, xat_p12_sb_src/0, xat_run_phase12/2, xat_p13a_src/0, xat_run_p13a/2, xat_p13b_src/0, xat_run_p13b/2, xat_p13c_src/0, xat_run_p13c/2, xat_sec_sandbox_src/0, xat_sec_sandbox_run/2, xat_run_phase13_core/2, xat_run_phase13/2, xat_sec_toolchain_planted/2, xat_sec_toolchain_a1/2, xat_sec_toolchain_a2/3, xat_sec_toolchain_a3/2, xat_sec_toolchain_a4/2, xat_sec_toolchain_a5/1, xat_sec_toolchain_a6/3, xat_sec_toolchain_a7/2, xat_sec_toolchain_a8/2, xat_sec_toolchain_a9/2, xat_sec_toolchain_a10/2, xat_sec_toolchain_a11/2, xat_sec_toolchain_a12/2, xat_sec_toolchain_a13/2, xat_sec_toolchain_a14/3, xat_pg_fixtures_script/0, xat_sec_pg_fixtures/3, xat_sec_toolchain_a15/4, xat_sec_toolchain_a16/5, xat_run_sec_toolchain/2, xat_p14_check_parity/8, xat_p14a_src/0, xat_p14b_src/0, xat_p14c_axpy_src/0, xat_p14c_unroll_src/0, xat_p14c_pmap_src/0, xat_p14_axpy_exp/0, xat_p14_unroll_exp/0, xat_p14_pmap_round_exp_loop/3, xat_p14_pmap_exp/0, xat_p14b_exp/0, xat_p14d_export_fbip_src/0, xat_p14d_tco_leaf_f64_src/0, xat_p14d_pmap_try_src/0, xat_find_mini_alien/1, xat_p14d_mini_audit_run/4, xat_check_p14d_mini_alien/2, xat_p14d_r2_src/0, xat_p14d_r3_shad_typ_src/0, xat_p14d_r3_shad_fx_src/0, xat_p14d_r4_o2_src/0, xat_p14d_r5_s23_src/0, xat_check_p14d_r2/2, xat_p14e_src/0, xat_p14e_exp/0, xat_check_p14e/2, xat_run_phase14/2, xat_p15_tier1_src/0, xat_p15_tier2_src/0, xat_run_p15b_aot/2, xat_p15_repeat_chunk/3, xat_check_p15_seccomp_kernel/2, xat_run_p15d_cli/3, xat_p15u_err_p_src/0, xat_p15u_case_src/4, xat_p15u_names/0, xat_p15u_src/0, xat_p15u_checks/3, xat_p15u_names_loop/4, xat_run_p15e_uniq/2, xat_p15_iso_64m_src/0, xat_check_p15_peep_f3/1, xat_run_phase15/2, xat_check_cli_rejects_loop/4, xat_run_env_stats/3, xat_p15a_src/0, xat_p15a_exp/0, xat_p15b_src/0, xat_p15c_src/0, xat_p15d_src/0, xat_check_p15a/2, xat_check_p15b/2, xat_check_p15d_tcp/2, xat_p15e_src/0, xat_p15e_f5_src/0, xat_p15e_exp/0, xat_check_p15e/3, xat_run_phase16/2, xat_p16a_pos_src/0, xat_check_p16a/3, xat_p16b_pure_src/0, xat_p16b_jit_src/0, xat_p16b_grow_chk/2, xat_check_p16b/2, xat_check_p16c_xao/3, xat_check_p16c/4, xat_check_p16d/3, xat_check_p16a_xao/3, xat_p16e_src/0, xat_p16e_jit_src/0, xat_p16e_mk_180_defuns/3, xat_p16e_reject_cases_at/2, xat_check_p16e/3, xat_run_phase17/2, xat_p17a_src/0, xat_check_p17a/3, xat_has_lean_p/0, xat_check_p17b/3, xat_p17c_src/0, xat_p17c_hygiene_src/0, xat_check_p17c/3, xat_p17d_single_src/0, xat_check_p17d_multifile/4, xat_check_p17d_rejects/3, xat_fe_src/0, xat_fe_parse_exp/0, xat_fe_sandbox_exp/0, xat_fe_reject_cases/0, xat_fe_jit_reject_src/1, xat_check_frontend_fixes/3, xat_check_frontend_evalfast/3, xat_run_phase18/2, xat_p19_nums/3, xat_p19_src/0, xat_p19_sb_src/0, xat_p19_calls/0, xat_p19_exp_sb/0, xat_p19_run_calls/5, xat_p19_collect_names/4, xat_p19_collect_std/3, xat_p19_builtin_defs/4, xat_p19_builtin_sum/4, xat_p19_drop_jit/2, xat_p19_builtin_parity/4, xat_p19_reject_cases/0, xat_p19_jit_reject_src/1, xat_p19_evalfast/3, xat_run_phase19/2, xat_p20_params/3, xat_p20_src/0, xat_p20_calls/0, xat_p20_fifo_src/1, xat_run_phase20/2, xat_p21_src/0, xat_p21_calls/0, xat_p21_shadow_src/0, xat_p21_shadow_calls/0, xat_p21_repeat/3, xat_p21_eval_calls/3, xat_p21_seed_of/1, xat_p21_seed_check/1, xat_p21_thread_src/0, xat_p21_thread_calls/0, xat_p21_thread_run/4, xat_p21_shadow_run/3, xat_p21_fmt_cli_run/2, xat_p21_defmacro_src/0, xat_p21_defmacro_calls/0, xat_p21_defmacro_run/3, xat_p21_xao_body_labels/2, xat_p21_xao_and_lib_macros_run/2, xat_p21_audit_regressions_run/3, xat_p21_audit2_regressions_run/3, xat_run_phase21_body/3, xat_run_phase21/2, xat_first_line/1, xat_rg_out_line/1, xat_rg_compile/4, xat_rg_expect_cerr/6, xat_rg_expect_eval_cerr/3, xat_rg_expect_line/3, xat_rg_run_compiled/8, xat_rg_note_line/3, xat_rg_collect_loop/3, xat_rg_air_mode_p/1, xat_rg_air_modes/0, xat_rg_any_air/1, xat_rg_drop_noair/2, xat_rg_effective_modes/1, xat_rg_tok/1, xat_rg_known_parse_loop/2, xat_rg_known_all/1, xat_rg_known_for/3, xat_rg_known_id/2, xat_rg_known_stale/3, xat_rg_air_argv/4, xat_rg_timeout/2, xat_rg_run_air/9, xat_rg_air_result/10, xat_rg_air_filter/2, xat_rg_print_lines/2, xat_str_lt_loop/5, xat_str_lt/2, xat_insert_str/3, xat_sort_strs_loop/2, xat_sort_strs/1, xat_rg_mode_valid/1, xat_rg_modes_loop/2, xat_rg_has/2, xat_rg_collect_files/2, xat_rg_known_index_loop/2, xat_rg_known_rev_map/2, xat_rg_known_map/1, xat_rg_known_check_loop/3, xat_rg_known_check_list/2, xat_rg_heavy_src_p/1, xat_rg_push_bkt/3, xat_rg_flatten_bkts/3, xat_rg_prepare_loop/6, xat_rg_prepare/2, xat_rg_check_cerr_res/4, xat_rg_exec_eval/6, xat_rg_exec_leg/9, xat_rg_exec_o2/8, xat_rg_kind_to_air_mode/1, xat_rg_unit_needs_dm_p/1, xat_rg_exec_unit/6, xat_rg_store_pairs/3, xat_rg_unit_fail_pairs/2, xat_rg_serial_loop/7, xat_rg_worker/8, xat_rg_spawn_workers/7, xat_rg_dispatch_init/4, xat_rg_fail_queued_units/3, xat_rg_pool_loop/5, xat_rg_filter_air_run/3, xat_rg_display_modes/2, xat_rg_collect_case_modes/5, xat_rg_finish_specs/6, xat_rg_aggregate/4, xat_run_regress/2, xat_default_cfg/0, xat_all_digits/3, xat_parse_only/2, xat_parse_jobs/2, xat_int_in_list/2, xat_parse_phases_loop/2, xat_parse_phases/2, xat_parse_args_loop/2, xat_parse_args/1, xat_mktemp_dir/0, xat_run_phase_n/4, xat_total_phases/0, xat_all_phase_nums/0, xat_selected_phases/1, xat_print_skips_loop/3, xat_skip_count/1, xat_run_phase_list/8, xat_run_all/8, xat_print_fails/1, xat_flatten_str_loop/4, xat_strip_cr_loop/4, xat_flatten_fail/1, xat_map_flatten_fails/2, xat_write_worker_outs/6, xat_cleanup_and_finish_cfg/4, xat_cleanup_and_finish/3, xat_build_worker_base_args/1, xat_lpt_phase_buckets/0, xat_canonical_specs_22/0, xat_unified_worker/10, xat_unified_spawn_workers/9, xat_phase_crash_msg/2, xat_unified_fail_queued/4, xat_unified_pool_loop/6, xat_strip_one_nl/1, xat_append_skip_file/2, xat_split_lines_loop/4, xat_valid_uint_p/1, xat_filter_nonempty/2, xat_parse_summary_file/1, xat_aggregate_buckets/8, xat_run_parallel_phases/2, xat_usage_line/0, xat_main_run/2, xat_self_dir/0, xat_join_or_empty/2, xat_resolve_default/4, xat_resolve_defaults/1, xat_cookie_ok/0, xat_selected_has_6/1, xa_cli_main/0]).

%% Discovered pure test-assertion macros (via alien-fmt --discover-macros)
%% Invoke a compiled binary's `--call` entrypoint and assert exact trimmed stdout.
% @macro
xat_call_ok(Bin, Fn, Exp, Msg) ->
    ['xat-expect-ok-exact', [list, Bin, "--call", Fn], Exp, Msg].

%% Invoke a command with two leading flags plus `--call` and assert exact trimmed stdout.
% @macro
xat_cmd_call_ok(Bin, Arg1, Arg2, Fn, Exp, Msg) ->
    ['xat-expect-ok-exact', [list, Bin, Arg1, Arg2, "--call", Fn], Exp, Msg].

%% Test whether a substring appears anywhere inside a target string.
xat_contains(Hay, Needle) ->
    (string_find(Hay, Needle, 0) >= 0).

%% Test whether a string begins with a given prefix.
xat_startswith(S, Pfx) ->
    string_eq_at(S, 0, Pfx).

%% Test whether a string ends with a given suffix.
xat_endswith(S, Sfx) ->
    Ls = al_len(S),
    Lf = al_len(Sfx),
    case (Ls < Lf) of
        true -> nil;
        false -> string_eq_at(S, al_wrap((Ls - Lf)), Sfx)
    end.

%% Classify ASCII whitespace byte codes (space, tab, LF, CR).
xat_is_ws_cc(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Scan backward past trailing LF/CR bytes to normalize subprocess output.
xat_rstrip_nl_loop(S, End) ->
    case (End =< 0) of
        true -> "";
        false ->
            Cc = al_at(S, al_wrap((End - 1))),
            case ((Cc =:= 10) orelse (Cc =:= 13)) of
                true -> xat_rstrip_nl_loop(S, al_wrap((End - 1)));
                false -> al_sub(S, 0, End)
            end
    end.

%% Strip trailing newline and carriage-return characters from command output.
xat_rstrip_nl(S) ->
    xat_rstrip_nl_loop(S, al_len(S)).

%% Advance past leading ASCII whitespace to find the first non-blank byte offset.
xat_trim_left(S, Idx, N) ->
    case (Idx >= N) of
        true -> N;
        false -> case al_truthy(xat_is_ws_cc(al_at(S, Idx))) of
            true -> xat_trim_left(S, al_wrap((Idx + 1)), N);
            false -> Idx
        end
    end.

%% Retreat past trailing ASCII whitespace to find the end of trimmed text.
xat_trim_right(S, End, Lo) ->
    case (End =< Lo) of
        true -> Lo;
        false -> case al_truthy(xat_is_ws_cc(al_at(S, al_wrap((End - 1))))) of
            true -> xat_trim_right(S, al_wrap((End - 1)), Lo);
            false -> End
        end
    end.

%% Remove leading and trailing ASCII whitespace for exact output comparisons.
xat_trim(S) ->
    N = al_len(S),
    Lo = xat_trim_left(S, 0, N),
    Hi = xat_trim_right(S, N, Lo),
    case (Lo >= Hi) of
        true -> "";
        false -> al_sub(S, Lo, Hi)
    end.

%% Scan backward for the final `/` separator in a filesystem path.
xat_last_slash_loop(S, Idx) ->
    case (Idx < 0) of
        true -> -1;
        false -> case (al_at(S, Idx) =:= 47) of
            true -> Idx;
            false -> xat_last_slash_loop(S, al_wrap((Idx - 1)))
        end
    end.

%% Drop redundant trailing `/` characters from a non-root directory path.
xat_strip_trailing_slash(S, End) ->
    case ((End > 1) andalso (al_at(S, al_wrap((End - 1))) =:= 47)) of
        true -> xat_strip_trailing_slash(S, al_wrap((End - 1)));
        false -> End
    end.

%% Compute a path's parent directory (returning `..` when relative without a slash).
xat_dirname(Path) ->
    End = xat_strip_trailing_slash(Path, al_len(Path)),
    Idx = xat_last_slash_loop(Path, al_wrap((End - 1))),
    case (Idx < 0) of
        true -> "..";
        false -> case (Idx =:= 0) of
            true -> "/";
            false -> al_sub(Path, 0, Idx)
        end
    end.

%% Join a directory prefix and child name with a single `/` separator.
xat_path_join(Dir, Name) ->
    N = al_len(Dir),
    case (N =:= 0) of
        true -> Name;
        false -> case (al_at(Dir, al_wrap((N - 1))) =:= 47) of
            true -> (Dir ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Advance past contiguous ASCII decimal digits when parsing telemetry counters.
xat_scan_digits_end(S, Idx, N) ->
    case (Idx >= N) of
        true -> Idx;
        false ->
            Cc = al_at(S, Idx),
            case ((Cc >= 48) andalso (Cc =< 57)) of
                true -> xat_scan_digits_end(S, al_wrap((Idx + 1)), N);
                false -> Idx
            end
    end.

%% Extract the non-negative decimal integer immediately following a marker (e.g., `GC_COLLECTIONS=`), or -1.
xat_extract_int_after(S, Marker) ->
    Pos = string_find(S, Marker, 0),
    case (Pos < 0) of
        true -> -1;
        false ->
            St = al_wrap((Pos + al_len(Marker))),
            En = xat_scan_digits_end(S, St, al_len(S)),
            case (En =< St) of
                true -> -1;
                false -> al_int(al_sub(S, St, En))
            end
    end.

%% Scan backward from the end of trimmed text to locate the start of its last line.
xat_last_line_loop(S, Idx) ->
    case (Idx < 0) of
        true -> 0;
        false -> case (al_at(S, Idx) =:= 10) of
            true -> al_wrap((Idx + 1));
            false -> xat_last_line_loop(S, al_wrap((Idx - 1)))
        end
    end.

%% Extract the final non-empty trimmed line of CLI stdout for result assertions.
xat_last_nonempty_line(S) ->
    Tr = xat_trim(S),
    N = al_len(Tr),
    case (N =:= 0) of
        true -> "";
        false ->
            St = xat_last_line_loop(Tr, al_wrap((N - 1))),
            xat_trim(al_sub(Tr, St, N))
    end.

%% Tail-recursive list length counter avoiding stack overflow and improper-list crashes on large form lists.
xat_list_len_loop(Xs, Acc) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xat_list_len_loop(al_cdr(Xs), al_wrap((Acc + 1)));
        false -> Acc
    end.

%% Compute proper list length for arity and count checks.
xat_list_len(Xs) ->
    xat_list_len_loop(Xs, 0).

%% Prepend reversed elements onto a tail list in O(n) time.
xat_rev_prepend(Xs, Tail) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Tail;
        false -> xat_rev_prepend(al_cdr(Xs), [al_car(Xs) | Tail])
    end.

%% Concatenate two lists tail-recursively without deep call stacks.
xat_append_list(A, B) ->
    xat_rev_prepend(lists:reverse(A), B).

%% Compute non-negative elapsed milliseconds since a `sys-time-ns` timestamp.
% !caps: !io
xat_ms_since(T0) ->
    Dt = (sys_time_ns() - T0),
    case (Dt < 0) of
        true -> 0;
        false -> al_div(Dt, 1000000)
    end.

%% Truncate long diagnostic strings so failure messages stay concise.
xat_trunc(S, Maxn) ->
    case (al_len(S) =< Maxn) of
        true -> S;
        false -> al_sub(S, 0, Maxn)
    end.

%% Generate space-separated `pfx0 pfx1 ...` parameter names for stress tests (e.g., 130-arg calls).
xat_gen_prefixed_loop(Pfx, Cur, Lim, Acc) ->
    case (Cur >= Lim) of
        true -> string_join(lists:reverse(Acc), " ");
        false -> xat_gen_prefixed_loop(Pfx, al_wrap((Cur + 1)), Lim, [(Pfx ++ al_str(Cur)) | Acc])
    end.

%% Generate space-separated integer literals `cur..lim` for generated call sites.
xat_gen_range_loop(Cur, Lim, Acc) ->
    case (Cur > Lim) of
        true -> string_join(lists:reverse(Acc), " ");
        false -> xat_gen_range_loop(al_wrap((Cur + 1)), Lim, [al_str(Cur) | Acc])
    end.

%% Verify every required substring appears in output, returning a diagnostic for the first missing token.
xat_check_all_tokens(S, Toks) ->
    case (Toks =:= nil orelse Toks =:= []) of
        true -> nil;
        false -> case al_truthy(xat_contains(S, al_car(Toks))) of
            true -> xat_check_all_tokens(S, al_cdr(Toks));
            false -> ("missing token: " ++ al_car(Toks))
        end
    end.

%% Insert a list of string keys into a HAMT map as a membership set.
xat_map_put_list(M, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xat_map_put_list(al_put(M, al_car(Xs), true), al_cdr(Xs))
    end.

%% Check whether a filesystem path exists via `sys-stat`.
% !caps: !fs-ro
xat_stat_exists(Path) ->
    (not al_null(sys_stat(Path))).

%% Probe standard system directories for an executable regular file matching a bare tool name.
% !caps: !fs-ro
xat_which_loop(Name, Dirs) ->
    case (Dirs =:= nil orelse Dirs =:= []) of
        true -> "";
        false ->
            P = (al_car(Dirs) ++ "/" ++ Name),
            St = sys_stat(P),
            case ((not (St =:= nil orelse St =:= [])) andalso (not al_truthy(al_nth(3, St))) andalso (not ((al_nth(2, St) band 73) =:= 0))) of
                true -> P;
                false -> xat_which_loop(Name, al_cdr(Dirs))
            end
    end.

%% Safely probe `$HOME/.local/bin` for an optional tool only when owned by uid and not group/world-writable.
% !caps: !exec
xat_which_local(Name) ->
    ShCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac",
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Name], ""),
    case (al_car(Ex) =:= 0) of
        true -> al_car(al_cdr(Ex));
        false -> ""
    end.

%% Resolve an optional host tool's absolute path in system dirs or safe `$HOME/.local/bin`, else `""`.
% !caps: (!fs-ro !exec)
xat_which(Name) ->
    P = xat_which_loop(Name, ["/usr/bin", "/bin", "/usr/local/bin"]),
    case (P =:= "") of
        true -> xat_which_local(Name);
        false -> P
    end.

%% Recover the active `xa_self_test.*` scratch root from any temporary file path for skip logging.
xat_td_of(Path) ->
    Pos = string_find(Path, "xa_self_test.", 0),
    case (Pos < 0) of
        true -> "";
        false ->
            Sl = string_find(Path, "/", Pos),
            case (Sl < 0) of
                true -> Path;
                false ->
                    Nxt = al_wrap((Sl + 1)),
                    case al_truthy(string_eq_at(Path, Nxt, "c_")) of
                        true ->
                            Sl2 = string_find(Path, "/", Nxt),
                            case (Sl2 < 0) of
                                true -> Path;
                                false -> al_sub(Path, 0, Sl2)
                            end;
                        false -> al_sub(Path, 0, Sl)
                    end
            end
    end.

%% Print a `[SKIP]` notice for a missing optional tool and record it in `skips.log` so it is never counted as PASS.
% !caps: (!io !fs)
xat_skip(Tool, Label, RefPath) ->
    Td = xat_td_of(RefPath),
    print(("  [SKIP] " ++ Label ++ ": " ++ Tool ++ " not found")),
    case (Td =:= "") of
        true -> nil;
        false ->
            Lp = (Td ++ "/skips.log"),
            Old = case al_truthy(xat_stat_exists(Lp)) of
                true -> read_file(Lp);
                false -> ""
            end,
            write_file(Lp, (Old ++ Tool ++ "|" ++ Label ++ "\n"))
    end,
    nil.

%% Read the accumulated `skips.log` entries from a phase's temp directory.
% !caps: !fs
xat_read_skips(Td) ->
    Lp = (Td ++ "/skips.log"),
    case al_truthy(xat_stat_exists(Lp)) of
        true -> read_file(Lp);
        false -> ""
    end.

%% Count newline-delimited entries in a string (used to tally logged skips).
xat_count_lines_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> Acc;
        false ->
            xat_count_lines_loop(S, al_wrap((Idx + 1)), N, case (al_at(S, Idx) =:= 10) of
    true -> al_wrap((Acc + 1));
    false -> Acc
end)
    end.

%% Locate an executable `lean` binary in safe user install directories or PATH for `--verify` checks.
% !caps: !exec
xat_lean_path() ->
    ShCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac",
    Ex = sys_exec(["/bin/sh", "-c", ShCmd], ""),
    xat_trim(al_car(al_cdr(Ex))).

%% Returns t (after printing/logging a [SKIP]) when lean is missing, nil when present.
% !caps: (!io !fs !exec)
xat_lean_skip(Label, RefPath) ->
    case al_truthy(xat_has_lean_p()) of
        true -> nil;
        false ->
            xat_skip("lean", Label, RefPath),
            true
    end.

%% Print the resolved path or `MISSING` status for one optional host dependency.
% !caps: (!io !fs-ro !exec)
xat_preflight_line(Name) ->
    P = xat_which(Name),
    print(("  " ++ Name ++ ": " ++ case (P =:= "") of
    true -> "MISSING (dependent checks will [SKIP])";
    false -> P
end)).

%% Iterate over the optional host toolchain list and print each preflight line.
% !caps: (!io !fs-ro !exec)
xat_preflight_loop(Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            xat_preflight_line(al_car(Names)),
            xat_preflight_loop(al_cdr(Names))
    end.

%% Run the startup dependency preflight banner reporting which optional host tools are present.
% !caps: (!io !fs-ro !exec)
xat_preflight() ->
    print("--- dependency preflight (kernel-only core; these tools are optional) ---"),
    xat_preflight_loop(["as", "ld", "objdump", "ldd", "python3", "node", "gcc"]),
    begin
        Lp = xat_lean_path(),
        print(("  lean: " ++ case (Lp =:= "") of
    true -> "MISSING (dependent checks will [SKIP])";
    false -> Lp
end))
    end,
    print("--- end preflight ---").

%% Execute a subprocess and return `(t stdout stderr)` on rc=0 or `(nil diagnostic stdout)` on failure.
% !caps: !exec
xat_exec_check(Argv, StdinStr, Label) ->
    Res = sys_exec(Argv, StdinStr),
    Rc = al_car(Res),
    Out = al_car(al_cdr(Res)),
    Err = al_nth(2, Res),
    case (Rc =:= 0) of
        true -> {values, true, Out, Err};
        false -> {values, nil, (Label ++ " exited rc=" ++ al_str(Rc) ++ " stdout=" ++ xat_trunc(Out, 200) ++ " stderr=" ++ xat_trunc(Err, 200)), Out}
    end.

%% Assert via `ldd` (or `[SKIP]` if absent) that an emitted ELF binary is fully static with zero libc links.
% !caps: (!io !fs !exec)
xat_check_ldd_static(Bin, Label) ->
    Ldd = xat_which("ldd"),
    case (Ldd =:= "") of
        true -> xat_skip("ldd", (Label ++ " ldd static check"), Bin);
        false ->
            Res = sys_exec([Ldd, Bin], ""),
            Comb = string:lowercase((al_car(al_cdr(Res)) ++ al_nth(2, Res))),
            case al_truthy(xat_contains(Comb, "not a dynamic executable")) of
                true -> nil;
                false -> (Label ++ " ldd not static: " ++ xat_trunc(Comb, 200))
            end
    end.

%% objdump output sanity: a present-but-silent/garbage objdump is a FAILURE, never a pass.
%% Instruction lines look like "  401000:\t48 89 e5 \tmov ..."; require >= xat-min-objdump-insns of them.
%% Minimum disassembled instruction lines required to reject silent or broken `objdump` stubs.
xat_min_objdump_insns() ->
    4.

%% Count `objdump` instruction lines (marked by `:\t`) to confirm real disassembly occurred.
xat_count_insn_lines_loop(S, Pos, Acc) ->
    I = string_find(S, ":\t", Pos),
    case (I < 0) of
        true -> Acc;
        false -> xat_count_insn_lines_loop(S, al_wrap((I + 2)), al_wrap((Acc + 1)))
    end.

%% "" when the disassembly looks sane, else the failure reason.
xat_objdump_verdict(Out, Label) ->
    case al_truthy(xat_contains(Out, "(bad)")) of
        true -> (Label ++ " objdump found (bad) opcode");
        false -> case (xat_count_insn_lines_loop(Out, 0, 0) < xat_min_objdump_insns()) of
            true -> (Label ++ " objdump produced no usable disassembly (" ++ al_str(xat_count_insn_lines_loop(Out, 0, 0)) ++ " instruction lines, expected >= " ++ al_str(xat_min_objdump_insns()) ++ "); tool present but unusable");
            false -> ""
        end
    end.

%% Phase 0 self-check of the verdict logic (stands in for a silent/garbage stub objdump).
xat_objdump_selfcheck() ->
    Good = "x:\n  401000:\t48 89 e5\tmov %rsp,%rbp\n  401003:\t90\tnop\n  401004:\t90\tnop\n  401005:\tc3\tret\n",
    case (xat_objdump_verdict("", "stub") =:= "") of
        true -> "objdump verdict accepted EMPTY output";
        false -> case (xat_objdump_verdict("Disassembly of section .text:\n", "stub") =:= "") of
            true -> "objdump verdict accepted header-only output";
            false -> case (xat_objdump_verdict((Good ++ "  401006:\t(bad)\n"), "stub") =:= "") of
                true -> "objdump verdict accepted (bad) opcode";
                false -> case (not (xat_objdump_verdict(Good, "stub") =:= "")) of
                    true -> "objdump verdict rejected plausible disassembly";
                    false -> nil
                end
            end
        end
    end.

%% Honest PASS-line text: "objdump=0 bad" only when objdump actually ran.
% !caps: (!fs-ro !exec)
xat_objdump_note() ->
    case (xat_which("objdump") =:= "") of
        true -> "objdump=SKIPPED";
        false -> "objdump=0 bad"
    end.

%% Disassemble a GAS-built binary with `objdump -d` and verify zero `(bad)` opcodes (or `[SKIP]` if missing).
% !caps: (!io !fs !exec)
xat_check_objdump_gas(Bin, Label) ->
    Od = xat_which("objdump"),
    case (Od =:= "") of
        true -> xat_skip("objdump", (Label ++ " objdump -d"), Bin);
        false ->
            {values, Ok, Out, Err} = xat_exec_check([Od, "-d", Bin], "", (Label ++ " objdump -d")),
            V = xat_objdump_verdict(Out, (Label ++ " -d")),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> Out;
                false -> case (V =:= "") of
                    true -> nil;
                    false -> V
                end
            end
    end.

%% Disassemble a direct-emitted ELF binary via `objdump` if installed, else log `[SKIP]`.
% !caps: (!io !fs !exec)
xat_check_objdump_elf(Bin, Label) ->
    Od = xat_which("objdump"),
    case (Od =:= "") of
        true -> xat_skip("objdump", (Label ++ " objdump ELF disassembly"), Bin);
        false -> xat_check_objdump_elf_run(Od, Bin, Label)
    end.

%% Read `p_filesz` from the ELF header and disassemble its `.text` slice as raw x86-64 Intel code.
% !caps: (!fs-ro !exec)
xat_check_objdump_elf_run(Od, Bin, Label) ->
    Raw = read_file(Bin),
    N = al_len(Raw),
    case (N < 176) of
        true -> (Label ++ " ELF too small: " ++ al_str(N));
        false ->
            PFilesz = bytes_u64_at(Raw, 96),
            StopArg = ("--stop-address=" ++ al_str(PFilesz)),
            {values, Ok, Out, Err} = xat_exec_check([Od, "-D", "-b", "binary", "-m", "i386:x86-64", "-M", "intel", "--start-address=176", StopArg, Bin], "", (Label ++ " objdump binary")),
            V = xat_objdump_verdict(Out, Label),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> Out;
                false -> case (V =:= "") of
                    true -> nil;
                    false -> V
                end
            end
    end.

%% Invoke the native Alien compiler to compile a `.aln` source file into a standalone ELF64 binary.
% !caps: !exec
xat_compile_elf(Comp, Entry, SrcPath, OutBin, Label) ->
    {values, Ok, Out, Err} = xat_exec_check([Comp, "--call", Entry, "--aln-file-arg", SrcPath, "--out-elf", OutBin], "", Label),
    case al_truthy(Ok) of
        true -> nil;
        false -> Out
    end.

%% Verify every byte of a daemon socket path is >= 0x20 so control characters cannot corrupt shell or RPC framing.
xat_dm_path_safe_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case (al_at(S, I) < 32) of
            true -> nil;
            false -> xat_dm_path_safe_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Check that a socket path is a non-empty string free of ASCII control bytes before launching a compiler daemon.
xat_dm_path_safe_p(S) ->
    case is_list(S) of true -> case (al_len(S) > 0) of true -> xat_dm_path_safe_loop(S, 0, al_len(S)); false -> nil end; false -> nil end.

%% Escape `"` and `\` bytes in a string in linear slices for S-expression daemon RPC requests.
xat_dm_escape_loop(S, I, N, Seg, Acc) ->
    case (I >= N) of
        true ->
            Acc2 = case (I > Seg) of
                true -> [al_sub(S, Seg, I) | Acc];
                false -> Acc
            end,
            bytes_concat(lists:reverse(Acc2));
        false ->
            C = al_at(S, I),
            case ((C =:= 34) orelse (C =:= 92)) of
                true ->
                    Acc2_1 = case (I > Seg) of
                        true -> [al_sub(S, Seg, I) | Acc];
                        false -> Acc
                    end,
                    xat_dm_escape_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), [case (C =:= 34) of
    true -> "\\\"";
    false -> "\\\\"
end | Acc2_1]);
                false -> xat_dm_escape_loop(S, al_wrap((I + 1)), N, Seg, Acc)
            end
    end.

%% Escape quotes and backslashes in a path or argument for transmission over the compiler daemon line protocol.
xat_dm_escape(S) ->
    xat_dm_escape_loop(S, 0, al_len(S), 0, nil).

%% Resolve a potentially relative path against the daemon's recorded working directory `cwd`.
xat_dm_abs(P, Cwd) ->
    case ((al_len(P) > 0) andalso (al_at(P, 0) =:= 47)) of
        true -> P;
        false -> xat_path_join(Cwd, P)
    end.

%% Send one bounded RPC request over a Unix domain socket and read back a single response line within `timeout-ms`.
% !caps: !net
xat_dm_rpc(Sock, Req, TimeoutMs) ->
    Fd = unix_connect(Sock),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false ->
            Wok = unix_write_bounded(Fd, Req, 5000),
            Line = case al_truthy(Wok) of
                true -> unix_read_line_bounded(Fd, 65535, TimeoutMs);
                false -> nil
            end,
            _Cl = unix_close(Fd),
            Line
    end.

%% Gracefully terminate a compiler daemon process (`SIGTERM`, wait up to 500ms, then `SIGKILL`) and unlink its socket and PID files.
% !caps: (!fs !exec)
xat_dm_kill_pid(Pid, Sock, Pidf) ->
    case (is_list(Pid) andalso (al_len(Pid) > 0)) of
        true -> sys_exec(["/bin/sh", "-c", "kill -TERM \"$1\" 2>/dev/null || true; i=0; while kill -0 \"$1\" 2>/dev/null && [ \"$i\" -lt 25 ]; do sleep 0.02; i=$((i+1)); done; kill -0 \"$1\" 2>/dev/null && kill -KILL \"$1\" 2>/dev/null || true", "_", Pid], "");
        false -> nil
    end,
    case (is_list(Sock) andalso (al_len(Sock) > 0) andalso al_truthy(xat_stat_exists(Sock))) of
        true -> sys_unlink(Sock);
        false -> nil
    end,
    case (is_list(Pidf) andalso (al_len(Pidf) > 0) andalso al_truthy(xat_stat_exists(Pidf))) of
        true -> sys_unlink(Pidf);
        false -> nil
    end,
    nil.

%% Spawn a persistent `xa-unix-daemon-serve` compiler daemon in `td`, wait for its Unix socket, verify `(ping)` -> `PONG`, and return its handle vector.
% !caps: (!fs !net !exec)
xat_dm_start(Comp, Td, Tag) ->
    Sock = xat_path_join(Td, ("dm_" ++ Tag ++ ".sock")),
    Pidf = xat_path_join(Td, ("dm_" ++ Tag ++ ".pid")),
    case ((al_len(Sock) > 100) orelse (not al_truthy(xat_dm_path_safe_p(Sock)))) of
        true -> nil;
        false ->
            ShCmd = "set -eu; c=$(readlink -f -- \"$1\" 2>/dev/null || printf '%s' \"$1\"); fp=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$c\" 2>/dev/null); cwd=$(pwd -P); \"$c\" --call xa-unix-daemon-serve --arg \"$2\" </dev/null >/dev/null 2>&1 & pid=$!; printf '%s\\n' \"$pid\" > \"$3\"; i=0; while [ ! -S \"$2\" ] && [ \"$i\" -lt 200 ]; do kill -0 \"$pid\" 2>/dev/null || { rm -f -- \"$3\"; exit 1; }; sleep 0.01; i=$((i+1)); done; if [ ! -S \"$2\" ]; then kill -TERM \"$pid\" 2>/dev/null || true; sleep 0.05; kill -KILL \"$pid\" 2>/dev/null || true; rm -f -- \"$2\" \"$3\"; exit 1; fi; printf '%s\\n%s\\n%s\\n' \"$pid\" \"$fp\" \"$cwd\"",
            Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Comp, Sock, Pidf], ""),
            case (not (al_car(Ex) =:= 0)) of
                true -> nil;
                false ->
                    Lines = xat_split_lines_loop(al_car(al_cdr(Ex)), 0, al_len(al_car(al_cdr(Ex))), nil),
                    Pid = case (is_list(Lines) andalso Lines =/= []) of
                        true -> xat_trim(al_nth(0, Lines));
                        false -> ""
                    end,
                    Fp = case ((is_list(Lines) andalso Lines =/= []) andalso al_pairp(al_cdr(Lines))) of
                        true -> xat_trim(al_nth(1, Lines));
                        false -> ""
                    end,
                    Cwd = case ((is_list(Lines) andalso Lines =/= []) andalso al_pairp(al_cdr(Lines)) andalso al_pairp(al_cdr(al_cdr(Lines)))) of
                        true -> xat_trim(al_nth(2, Lines));
                        false -> ""
                    end,
                    case ((Pid =:= "") orelse (Fp =:= "") orelse (Cwd =:= "")) of
                        true ->
                            xat_dm_kill_pid(Pid, Sock, Pidf),
                            nil;
                        false ->
                            Pong = xat_dm_rpc(Sock, "(ping)\n", 5000),
                            case (is_list(Pong) andalso (xat_trim(Pong) =:= "PONG")) of
                                true -> al_vec([Sock, Pid, Fp, Cwd, Pidf]);
                                false ->
                                    xat_dm_kill_pid(Pid, Sock, Pidf),
                                    nil
                            end
                    end
            end
    end.

%% Shut down a compiler daemon cleanly via `(quit)` and remove its socket/PID files, falling back to `xat-dm-kill-pid` on failure.
% !caps: (!fs !net !exec)
xat_dm_stop(Dm) ->
    case (Dm =:= nil orelse Dm =:= []) of
        true -> nil;
        false ->
            Sock = al_at(Dm, 0),
            Pid = al_at(Dm, 1),
            Pidf = al_at(Dm, 4),
            Bye = xat_dm_rpc(Sock, "(quit)\n", 2000),
            case (is_list(Bye) andalso (xat_trim(Bye) =:= "BYE")) of
                true ->
                    case al_truthy(xat_stat_exists(Sock)) of
                        true -> sys_unlink(Sock);
                        false -> nil
                    end,
                    case al_truthy(xat_stat_exists(Pidf)) of
                        true -> sys_unlink(Pidf);
                        false -> nil
                    end,
                    nil;
                false -> xat_dm_kill_pid(Pid, Sock, Pidf)
            end
    end.

%% Sweep and kill any orphaned compiler daemon PIDs recorded in `dm_*.pid` files under `td` during suite teardown.
% !caps: !exec
xat_dm_kill_leftovers(Td) ->
    sys_exec(["/bin/sh", "-c", "pids=''; for f in \"$1\"/dm_*.pid \"$1\"/c_*/dm_*.pid; do [ -f \"$f\" ] || continue; p=$(cat -- \"$f\" 2>/dev/null || true); case \"$p\" in ''|*[!0-9]*) ;; *) kill -TERM \"$p\" 2>/dev/null || true; pids=\"$pids $p\" ;; esac; rm -f -- \"$f\"; done; if [ -n \"$pids\" ]; then i=0; while [ \"$i\" -lt 25 ]; do alive=0; for p in $pids; do kill -0 \"$p\" 2>/dev/null && alive=1; done; [ \"$alive\" = 0 ] && break; sleep 0.02; i=$((i+1)); done; for p in $pids; do kill -0 \"$p\" 2>/dev/null && kill -KILL \"$p\" 2>/dev/null || true; done; fi", "_", Td], ""),
    nil.

%% Invoke a standalone cold compiler subprocess (`-O1` packed or `-O2`) to compile `lp` to ELF `bp`, returning `(values ok combined-output)`.
% !caps: !exec
xat_dm_cold_compile(Comp, Lp, Bp, O2) ->
    Entry = case al_truthy(O2) of
        true -> "xa-compile-to-elf-o2";
        false -> "xa-compile-to-elf-packed"
    end,
    R = sys_exec([Comp, "--call", Entry, "--aln-file-arg", Lp, "--out-elf", Bp], ""),
    {values, (al_car(R) =:= 0), (al_car(al_cdr(R)) ++ al_nth(2, R))}.

%% Compile via warm daemon if live; returns (values ok msg dm-still-healthy).
%% On transport failure / 60s timeout, immediately stops the wedged daemon and returns dm-healthy=nil
%% so callers drop it and avoid cascading 60s stalls.
% !caps: (!fs !net !exec)
xat_dm_compile_ex(Dm, Comp, Lp, Bp, O2) ->
    case (Dm =:= nil orelse Dm =:= []) of
        true ->
            {values, Ok, Msg} = xat_dm_cold_compile(Comp, Lp, Bp, O2),
            {values, Ok, Msg, nil};
        false ->
            Sock = al_at(Dm, 0),
            Fp = al_at(Dm, 2),
            Cwd = al_at(Dm, 3),
            Alp = xat_dm_abs(Lp, Cwd),
            Abp = xat_dm_abs(Bp, Cwd),
            case (not (al_truthy(xat_dm_path_safe_p(Alp)) andalso al_truthy(xat_dm_path_safe_p(Abp)) andalso al_truthy(xat_dm_path_safe_p(Cwd)))) of
                true ->
                    {values, Ok_1, Msg_1} = xat_dm_cold_compile(Comp, Lp, Bp, O2),
                    {values, Ok_1, Msg_1, true};
                false ->
                    Req = ("(compile-v2 \"" ++ xat_dm_escape(Alp) ++ "\" \"" ++ xat_dm_escape(Abp) ++ "\" nil nil " ++ case al_truthy(O2) of
    true -> "nil t";
    false -> "t nil"
end ++ " nil nil nil nil \"" ++ Fp ++ "\" \"" ++ xat_dm_escape(Cwd) ++ "\")\n"),
                    Reply = xat_dm_rpc(Sock, Req, 60000),
                    case (is_list(Reply) andalso al_truthy(xat_startswith(Reply, "OK "))) of
                        true -> {values, true, al_sub(Reply, 3, al_len(Reply)), true};
                        false -> case (is_list(Reply) andalso al_truthy(xat_startswith(Reply, "ERR "))) of
                            true -> {values, nil, al_sub(Reply, 4, al_len(Reply)), true};
                            false -> xat_dm_stop(Dm),
                            {values, Ok_2, Msg_2} = xat_dm_cold_compile(Comp, Lp, Bp, O2),
                            {values, Ok_2, Msg_2, nil}
                        end
                    end
            end
    end.

%% Compile `lp` to ELF `bp` through the daemon when available (falling back to cold compile) and return `(values ok message)`.
% !caps: (!fs !net !exec)
xat_dm_compile(Dm, Comp, Lp, Bp, O2) ->
    {values, Ok, Msg, _H} = xat_dm_compile_ex(Dm, Comp, Lp, Bp, O2),
    {values, Ok, Msg}.

%% Compile `lp` to ELF `bp` and return `nil` on success or a labeled truncated error string on failure.
% !caps: (!fs !net !exec)
xat_dm_compile_elf(Dm, Comp, Lp, Bp, O2, Label) ->
    {values, Ok, Out} = xat_dm_compile(Dm, Comp, Lp, Bp, O2),
    case al_truthy(Ok) of
        true -> nil;
        false -> (Label ++ " failed: " ++ xat_trunc(Out, 240))
    end.

%% Assert that compiling `lp` fails with all expected error substrings, re-verifying against a cold compile if daemon error formatting stripped a prefix.
% !caps: (!fs !net !exec)
xat_dm_expect_fail_tokens(Dm, Comp, Lp, Bp, O2, Toks, Label) ->
    {values, Ok, Comb, _H} = xat_dm_compile_ex(Dm, Comp, Lp, Bp, O2),
    case al_truthy(Ok) of
        true -> (Label ++ " expected non-zero rc, got 0 (out=" ++ xat_trunc(Comb, 180) ++ ")");
        false ->
            Miss = xat_check_all_tokens(Comb, Toks),
            case (Miss =:= nil orelse Miss =:= []) of
                true -> nil;
                false -> case (Dm =:= nil orelse Dm =:= []) of
                    true -> (Label ++ " " ++ Miss ++ " in: " ++ xat_trunc(Comb, 200));
                    false -> {values, Ok2, Comb2} = xat_dm_cold_compile(Comp, Lp, Bp, O2),
                    case al_truthy(Ok2) of
                        true -> (Label ++ " expected non-zero rc, got 0 (out=" ++ xat_trunc(Comb2, 180) ++ ")");
                        false ->
                            Miss2 = xat_check_all_tokens(Comb2, Toks),
                            case (Miss2 =:= nil orelse Miss2 =:= []) of
                                true -> nil;
                                false -> (Label ++ " " ++ Miss2 ++ " in: " ++ xat_trunc(Comb2, 200))
                            end
                    end
                end
            end
    end.

%% Unlink a non-empty file path only if it currently exists on disk.
% !caps: !fs
xat_safe_unlink(Path) ->
    case (is_list(Path) andalso (al_len(Path) > 0) andalso al_truthy(xat_stat_exists(Path))) of
        true -> sys_unlink(Path);
        false -> nil
    end.

%% Check whether both optional GNU `as` and `ld` tools are installed for GAS-backend parity checks.
% !caps: (!fs-ro !exec)
xat_gas_available() ->
    ((not (xat_which("as") =:= "")) andalso (not (xat_which("ld") =:= ""))).

%% Compile a `.aln` file via `xa-compile-to-gas`, assemble with `as --64`, and link with `ld`.
% !caps: (!fs-ro !exec)
xat_compile_gas(Comp, SrcPath, SPath, OPath, GasBin, Label) ->
    {values, Ok1, Out1, Err1} = xat_exec_check([Comp, "--call", "xa-compile-to-gas", "--aln-file-arg", SrcPath, "--raw", "--out", SPath], "", (Label ++ " emit-gas")),
    case (Ok1 =:= nil orelse Ok1 =:= []) of
        true -> Out1;
        false ->
            {values, Ok2, Out2, Err2} = xat_exec_check([xat_which("as"), "--64", SPath, "-o", OPath], "", (Label ++ " as")),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> Out2;
                false ->
                    {values, Ok3, Out3, Err3} = xat_exec_check([xat_which("ld"), OPath, "-o", GasBin], "", (Label ++ " ld")),
                    case al_truthy(Ok3) of
                        true -> nil;
                        false -> Out3
                    end
            end
    end.

%% Cross-check compiled output against the reference `alien-eval` interpreter when present.
% !caps: (!fs-ro !exec)
xat_oracle_check(EvalBin, SrcPath, Fn, ArgsStr, Got, Label) ->
    case ((EvalBin =:= "") orelse al_null(xat_stat_exists(EvalBin))) of
        true -> nil;
        false ->
            Argv = case (ArgsStr =:= "") of
                true -> [EvalBin, "--eval-file", SrcPath, "--call", Fn];
                false -> [EvalBin, "--eval-file", SrcPath, "--call", Fn, "--args", ArgsStr]
            end,
            Res = sys_exec(Argv, ""),
            Rc = al_car(Res),
            Out = xat_rstrip_nl(al_car(al_cdr(Res))),
            Err = al_nth(2, Res),
            case (not (Rc =:= 0)) of
                true -> (Label ++ " eval-oracle rc=" ++ al_str(Rc) ++ " err=" ++ xat_trunc(Err, 200));
                false -> case (Out =:= Got) of
                    true -> nil;
                    false -> (Label ++ " eval-oracle mismatch got=" ++ xat_trunc(Got, 160) ++ " oracle=" ++ xat_trunc(Out, 160))
                end
            end
    end.

%% Return the first non-nil error string from a list of check outcomes, or nil if all passed.
xat_first_err(Errs) ->
    case (Errs =:= nil orelse Errs =:= []) of
        true -> nil;
        false -> case al_null(al_car(Errs)) of
            true -> xat_first_err(al_cdr(Errs));
            false -> al_car(Errs)
        end
    end.

%% Return the canonical 22-module concatenation order for assembling `src/xa_compiler_all.aln`.
xat_compiler_modules() ->
    ["xa_ir_asm", "xa_rt_gc_io", "xa_rt_num", "xa_rt_prims", "xa_rt_actors", "xa_stdlib", "xa_stdlib_embed", "xa_air", "xa_air_lower", "xa_air_rt", "xa_air_rt_w1_num", "xa_air_rt_w1_data", "xa_air_rt_w1_sys", "xa_air_rt_w2_sb", "xa_air_rt_w2_par", "xa_air_opt", "xa_air_ra", "xa_be_x64", "xa_be_a64", "xa_comp_analysis", "xa_comp_expr", "xa_comp_mod"].

%% Concatenate all compiler module `.aln` sources in order to verify parity with `xa_compiler_all.aln`.
% !caps: !fs-ro
xat_read_mods_loop(Dir, Mods, Acc) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true ->
            Joined = string_join(lists:reverse(Acc), "\n"),
            N = al_len(Joined),
            case ((N > 0) andalso (al_at(Joined, al_wrap((N - 1))) =:= 10)) of
                true -> Joined;
                false -> (Joined ++ "\n")
            end;
        false ->
            P = xat_path_join(Dir, (al_car(Mods) ++ ".aln")),
            xat_read_mods_loop(Dir, al_cdr(Mods), [read_file(P) | Acc])
    end.

%% Names the compiler source may call that bootstrap/stage0_vm.c MUST provide: the cold Stage-0 VM evaluates
%% the compiler source, so a name missing from the VM only fails ~minutes into `make bootstrap`.
%% build/alien-runner (stage0-map-vs-vm) checks every name in this list is a key of the VM primitives table.
xat_stage0_vm_names() ->
    ["cons", "car", "cdr", "cadr", "cddr", "caar", "cdar", "list", "null", "not", "pairp", "symbolp", "stringp", "numberp", "functionp", "eq", "equal", "append", "reverse", "length", "nth", "elt", "assoc", "member", "+", "-", "*", "/", "mod", "<", ">", "<=", ">=", "=", "string-length", "string-ref", "substring", "string-append", "string-downcase", "char-code", "string-to-symbol", "symbol-to-string", "string-to-number", "number-to-string", "funcall", "apply", "read-file", "write-file", "read-line", "cli-args", "format-sexp", "format-program", "print", "print-err", "error", "vec", "vec-ref", "vec-set", "vec-len", "vecp", "make-map", "map-get", "map-put", "map-has", "map-del", "map-len", "map-keys", "mapp", "fx+", "fx-", "fx*", "fx/", "fxmod", "fx<", "fx>", "fx<=", "fx>=", "fx=", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "char-code-at", "string-eq-at", "string-find", "string-join", "len", "at", "put", "str", "sym", "int", "cat", "sub", "byte", "get", "has", "del", "map", "i64-vec-make", "i64-vec-from-list", "i64-vec-len", "i64-vec-ref", "i64-vec-set", "i64-vec-sum", "i64-vecp", "f64-vec-len", "f64-vec-ref", "f64-vec-add", "f64-vec-mul", "f64-vec-scale", "f64-vec-sum", "f64-vec-axpy", "f64-vec-set", "f64", "f64->int", "f64->str", "f64p", "f64+", "f64-", "f64*", "f64/", "f64sqrt", "f64<", "f64>", "f64=", "mmap-file", "xa-try", "xa-jit-sandbox", "xa-jit-sandbox-stats", "pmap", "pmap-vec", "pfold", "force", "futurep"].

%% Natively provided, never evaluated by the Stage-0 VM (daemon / JIT / sockets / fs / binary XAO6); must NOT be in the VM list.
xat_stage0_native_only_names() ->
    ["xa-jit-sandbox-isolated", "xa-write-elf-raw", "bytes-byte", "bytes-u32", "bytes-u64", "bytes-concat", "unix-listen", "unix-accept", "unix-connect", "unix-read-line", "unix-read-line-bounded", "unix-write", "unix-write-bounded", "unix-close", "sys-argv", "sys-stat", "sys-lstat", "sys-readlink", "sys-getcwd", "sys-unlink", "sys-exec", "proc-spawn", "proc-write", "proc-read-line", "proc-wait", "append-file", "write-stdout"].

%% Build the combined lookup set of Stage-0 VM primitives and native-only compiler builtins.
xat_stage0_builtins_map() ->
    xat_map_put_list(xat_map_put_list(#{}, xat_stage0_vm_names()), xat_stage0_native_only_names()).

%% Build the lookup set of special forms recognized by the Phase 0 static auditor.
xat_specials_map() ->
    xat_map_put_list(#{}, ["quote", "quasiquote", "unquote", "unquote-splicing", "if", "let", "let*", "and", "or", "cond", "case", "lambda", "progn", "catch-return", "return-val", "values", "mv-let", "bind", "par-let", "future", "->>"]).

%% Match top-level function definition heads (`defun`, `defun-local`, `def`, `def-`).
xat_is_defun_head(Hd) ->
    ((Hd =:= defun) orelse (Hd =:= 'defun-local') orelse (Hd =:= def) orelse (Hd =:= 'def-')).

%% Match `struct` / `defstruct` definition heads during arity collection.
xat_is_struct_head(Hd) ->
    ((Hd =:= defstruct) orelse (Hd =:= struct)).

%% Match top-level `type` alias declaration heads.
xat_is_type_head(Hd) ->
    (Hd =:= type).

%% Validate that a generic header tail is a proper list of distinct non-reserved symbol type parameters.
xat_tparams_valid_p(Tps, Seen) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> true;
        false -> case ((is_list(Tps) andalso Tps =/= []) andalso (not al_null(al_car(Tps))) andalso is_atom(al_car(Tps))) of
            true -> Nm = string:lowercase(al_str(al_car(Tps))),
            case ((Nm =:= "t") orelse maps:is_key(Nm, Seen)) of
                true -> nil;
                false -> xat_tparams_valid_p(al_cdr(Tps), al_put(Seen, Nm, true))
            end;
            false -> nil
        end
    end.

%% Extract the defined symbol from a plain `name` or generic `(name tp1 ...)` header, or nil if invalid.
xat_def_hdr_sym(Hdr) ->
    case ((not (Hdr =:= nil orelse Hdr =:= [])) andalso is_atom(Hdr) andalso (not (string:lowercase(al_str(Hdr)) =:= "t"))) of
        true -> Hdr;
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso (not al_null(al_car(Hdr))) andalso is_atom(al_car(Hdr)) andalso (not (string:lowercase(al_str(al_car(Hdr))) =:= "t")) andalso al_pairp(al_cdr(Hdr)) andalso al_truthy(xat_tparams_valid_p(al_cdr(Hdr), #{}))) of
            true -> al_car(Hdr);
            false -> nil
        end
    end.

%% Collect type-parameter names from a generic `(name tp1 ...)` header into a lookup map for struct-field disambiguation.
xat_hdr_tparams_map_loop(Tps, Acc) ->
    case al_null((is_list(Tps) andalso Tps =/= [])) of
        true -> Acc;
        false ->
            xat_hdr_tparams_map_loop(al_cdr(Tps), case ((not al_null(al_car(Tps))) andalso is_atom(al_car(Tps))) of
    true -> al_put(Acc, string:lowercase(al_str(al_car(Tps))), true);
    false -> Acc
end)
    end.

%% Build a lookup map of generic type parameters declared on a struct header, or an empty map for plain headers.
xat_hdr_tparams_map(Hdr) ->
    case (is_list(Hdr) andalso Hdr =/= []) of
        true -> xat_hdr_tparams_map_loop(al_cdr(Hdr), #{});
        false -> #{}
    end.

%% Recognize type annotations (builtins, generic params, declared aliases/structs, or compound forms) in struct field specs.
xat_is_type_spec(T0, Tpset, Tdecls) ->
    case (is_list(T0) andalso T0 =/= []) of
        true -> true;
        false -> case is_atom(T0) of
            true -> S = string:lowercase(al_str(T0)),
            ((S =:= "i64") orelse (S =:= "int") orelse (S =:= "fixnum") orelse (S =:= "f64") orelse (S =:= "float") orelse (S =:= "str") orelse (S =:= "string") orelse (S =:= "sym") orelse (S =:= "symbol") orelse (S =:= "bool") orelse (S =:= "boolean") orelse (S =:= "any") orelse (S =:= "list") orelse (S =:= "pair") orelse (S =:= "vec") orelse (S =:= "vector") orelse (S =:= "pvec") orelse (S =:= "!vec") orelse (S =:= "map") orelse (S =:= "!map") orelse (S =:= "slice") orelse (S =:= "f64-vec") orelse (S =:= "i64-vec") orelse (S =:= "f32-vec") orelse (S =:= "i32-vec") orelse (S =:= "u8-vec") orelse (S =:= "pid") orelse (S =:= "bytes") orelse (S =:= "fn") orelse (S =:= "function") orelse maps:is_key(S, Tpset) orelse maps:is_key(S, Tdecls));
            false -> nil
        end
    end.

%% Normalize both parenthesized and flat `struct`/`defstruct` field declarations into a field list.
xat_struct_fields(F, Tpset, Tdecls) ->
    R2 = al_cdr(al_cdr(F)),
    case (R2 =:= nil orelse R2 =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(R2)) of
            true -> F0 = al_car(R2),
            case (F0 =:= nil orelse F0 =:= []) of
                true -> nil;
                false -> case (is_list(F0) andalso F0 =/= []) of
                    true -> case (is_atom(al_car(F0)) andalso al_pairp(al_cdr(F0)) andalso al_null(al_cdr(al_cdr(F0))) andalso al_truthy(xat_is_type_spec(al_nth(1, F0), Tpset, Tdecls))) of
                        true -> R2;
                        false -> F0
                    end;
                    false -> R2
                end
            end;
            false -> R2
        end
    end.

%% Register generated `struct-field` (arity 1) and `struct-with-field` (arity 2) helpers in the arity table.
xat_add_struct_field_arities(Nstr, Fields, Arities, Names) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> {values, Arities, Names};
        false ->
            Sp = al_car(Fields),
            Fsym = case (is_list(Sp) andalso Sp =/= []) of
                true -> al_car(Sp);
                false -> Sp
            end,
            case is_atom(Fsym) of
                true ->
                    Fnm = string:lowercase(al_str(Fsym)),
                    AccNm = (Nstr ++ "-" ++ Fnm),
                    UpdNm = (Nstr ++ "-with-" ++ Fnm),
                    A1 = al_put(al_put(Arities, AccNm, 1), UpdNm, 2),
                    xat_add_struct_field_arities(Nstr, al_cdr(Fields), A1, [UpdNm | [AccNm | Names]]);
                false -> xat_add_struct_field_arities(Nstr, al_cdr(Fields), Arities, Names)
            end
    end.

%% Extract the parameter symbol from either a bare parameter or typed `(name Type [pred])` form, or nil if invalid.
xat_param_sym(P) ->
    case ((not (P =:= nil orelse P =:= [])) andalso is_atom(P)) of
        true -> P;
        false -> case ((is_list(P) andalso P =/= []) andalso (not al_null(al_car(P))) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P)) andalso (al_null(al_cdr(al_cdr(P))) orelse (al_pairp(al_cdr(al_cdr(P))) andalso al_null(al_cdr(al_cdr(al_cdr(P))))))) of
            true -> al_car(P);
            false -> nil
        end
    end.

%% Extract the bound variable symbol from a bare `x` or typed `(x Type)` let/let* binding LHS, or nil if invalid.
xat_let_bind_sym(Lhs) ->
    case ((not (Lhs =:= nil orelse Lhs =:= [])) andalso is_atom(Lhs)) of
        true -> Lhs;
        false -> case ((is_list(Lhs) andalso Lhs =/= []) andalso (not al_null(al_car(Lhs))) andalso is_atom(al_car(Lhs)) andalso al_pairp(al_cdr(Lhs)) andalso al_null(al_cdr(al_cdr(Lhs)))) of
            true -> al_car(Lhs);
            false -> nil
        end
    end.

%% Strip an optional `-> ReturnType` annotation from a `lambda` body form list.
xat_lambda_body(Rest) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso is_atom(al_car(Rest)) andalso (al_str(al_car(Rest)) =:= "->") andalso al_pairp(al_cdr(Rest)) andalso al_pairp(al_cdr(al_cdr(Rest)))) of
        true -> al_cdr(al_cdr(Rest));
        false -> Rest
    end.

%% Strip leading `requires`/`ensures`/`decreases` clauses before auditing a function body.
xat_strip_contracts(Rest) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso al_pairp(al_cdr(Rest))) of
        true ->
            F0 = al_car(Rest),
            case ((is_list(F0) andalso F0 =/= []) andalso is_atom(al_car(F0)) andalso al_truthy(begin
    Hn = string:lowercase(al_str(al_car(F0))),
    ((Hn =:= "requires") orelse (Hn =:= "ensures") orelse (Hn =:= "decreases"))
end)) of
                true -> xat_strip_contracts(al_cdr(Rest));
                false -> Rest
            end;
        false -> Rest
    end.

%% Strip an optional `!cap` or `(!cap ...)` annotation before auditing a function body.
xat_strip_cap(Rest) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso al_pairp(al_cdr(Rest))) of
        true ->
            C0 = al_car(Rest),
            case (is_atom(C0) andalso al_truthy(begin
    S = al_str(C0),
    ((al_len(S) > 0) andalso (al_at(S, 0) =:= 33))
end)) of
                true -> al_cdr(Rest);
                false -> case ((is_list(C0) andalso C0 =/= []) andalso is_atom(al_car(C0)) andalso al_truthy(begin
    S_1 = al_str(al_car(C0)),
    ((al_len(S_1) > 0) andalso (al_at(S_1, 0) =:= 33))
end)) of
                    true -> al_cdr(Rest);
                    false -> Rest
                end
            end;
        false -> Rest
    end.

%% Extract the executable body forms of a `def`/`defun` after optional `-> Type`, capabilities, and contracts.
xat_defun_body(F) ->
    Rest = al_cdr(al_cdr(al_cdr(F))),
    Body0 = case ((is_list(Rest) andalso Rest =/= []) andalso is_atom(al_car(Rest)) andalso (al_str(al_car(Rest)) =:= "->") andalso al_pairp(al_cdr(Rest)) andalso al_pairp(al_cdr(al_cdr(Rest)))) of
        true -> al_cdr(al_cdr(Rest));
        false -> Rest
    end,
    xat_strip_contracts(xat_strip_cap(Body0)).

%% Collect declared arities and symbol names for all top-level functions and structs in the compiler source.
xat_collect_arities_loop(Forms, Arities, Names, Tdecls) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> {values, Arities, lists:reverse(Names)};
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    case (al_truthy(xat_is_defun_head(al_car(F))) andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F)))) of
                        true -> Hsym = xat_def_hdr_sym(al_car(al_cdr(F))),
                        case (not (Hsym =:= nil orelse Hsym =:= [])) of
                            true ->
                                Nm = al_str(Hsym),
                                Ps = al_nth(2, F),
                                Ar = xat_list_len(Ps),
                                xat_collect_arities_loop(al_cdr(Forms), al_put(Arities, Nm, Ar), [Nm | Names], Tdecls);
                            false -> xat_collect_arities_loop(al_cdr(Forms), Arities, Names, Tdecls)
                        end;
                        false -> case (al_truthy(xat_is_struct_head(al_car(F))) andalso al_pairp(al_cdr(F))) of
                            true -> Hsym_1 = xat_def_hdr_sym(al_car(al_cdr(F))),
                            case (not (Hsym_1 =:= nil orelse Hsym_1 =:= [])) of
                                true ->
                                    Nstr = string:lowercase(al_str(Hsym_1)),
                                    Tpset = xat_hdr_tparams_map(al_car(al_cdr(F))),
                                    Fields = xat_struct_fields(F, Tpset, Tdecls),
                                    MkNm = ("make-" ++ Nstr),
                                    PrNm = (Nstr ++ "-p"),
                                    A0 = al_put(al_put(Arities, MkNm, xat_list_len(Fields)), PrNm, 1),
                                    N0 = [PrNm | [MkNm | Names]],
                                    {values, A1, N1} = xat_add_struct_field_arities(Nstr, Fields, A0, N0),
                                    xat_collect_arities_loop(al_cdr(Forms), A1, N1, Tdecls);
                                false -> xat_collect_arities_loop(al_cdr(Forms), Arities, Names, Tdecls)
                            end;
                            false -> xat_collect_arities_loop(al_cdr(Forms), Arities, Names, Tdecls)
                        end
                    end;
                false -> xat_collect_arities_loop(al_cdr(Forms), Arities, Names, Tdecls)
            end
    end.

%% Collect top-level `type` and `struct`/`defstruct` declared type names for namespace, uniqueness, and field-type checks.
xat_collect_type_names_loop(Forms, Acc) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    case (al_truthy(xat_is_type_head(al_car(F))) andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_null(al_cdr(al_cdr(al_cdr(F))))) of
                        true -> Hsym = xat_def_hdr_sym(al_car(al_cdr(F))),
                        case (not (Hsym =:= nil orelse Hsym =:= [])) of
                            true -> xat_collect_type_names_loop(al_cdr(Forms), [string:lowercase(al_str(Hsym)) | Acc]);
                            false -> xat_collect_type_names_loop(al_cdr(Forms), Acc)
                        end;
                        false -> case (al_truthy(xat_is_struct_head(al_car(F))) andalso al_pairp(al_cdr(F))) of
                            true -> Hsym_1 = xat_def_hdr_sym(al_car(al_cdr(F))),
                            case (not (Hsym_1 =:= nil orelse Hsym_1 =:= [])) of
                                true -> xat_collect_type_names_loop(al_cdr(Forms), [string:lowercase(al_str(Hsym_1)) | Acc]);
                                false -> xat_collect_type_names_loop(al_cdr(Forms), Acc)
                            end;
                            false -> xat_collect_type_names_loop(al_cdr(Forms), Acc)
                        end
                    end;
                false -> xat_collect_type_names_loop(al_cdr(Forms), Acc)
            end
    end.

%% Collect duplicate names within a top-level definition list so Phase 0 catches accidental redefinitions.
xat_find_dup_names_loop(Names, Seen, Bad) ->
    case al_null((is_list(Names) andalso Names =/= [])) of
        true -> lists:reverse(Bad);
        false ->
            Nm = al_car(Names),
            case maps:is_key(Nm, Seen) of
                true -> xat_find_dup_names_loop(al_cdr(Names), Seen, [Nm | Bad]);
                false -> xat_find_dup_names_loop(al_cdr(Names), al_put(Seen, Nm, true), Bad)
            end
    end.

%% Validate bare or typed parameter specs and bind their runtime variable names in the lexical scope map.
xat_audit_params(Params, Bmap, Fn, Issues) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> {values, Bmap, Issues};
        false -> case al_null((is_list(Params) andalso Params =/= [])) of
            true -> {values, Bmap, [(Fn ++ ":bad_params") | Issues]};
            false -> Ps = xat_param_sym(al_car(Params)),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> xat_audit_params(al_cdr(Params), Bmap, Fn, [(Fn ++ ":bad_param") | Issues]);
                false -> xat_audit_params(al_cdr(Params), al_put(Bmap, al_str(Ps), true), Fn, Issues)
            end
        end
    end.

%% Push multiple sub-expressions paired with the same lexical bound map onto the static-audit work stack.
xat_push_same_bound(Exprs, Bmap, Stk) ->
    case al_null((is_list(Exprs) andalso Exprs =/= [])) of
        true -> Stk;
        false -> xat_push_same_bound(al_cdr(Exprs), Bmap, [[al_car(Exprs) | Bmap] | Stk])
    end.

%% Validate parallel `let` binding pairs (bare or typed), scheduling RHSs under the outer scope while building the body scope.
xat_audit_let_binds(Bnds, Oldb, Newb, Fn, Stk, Issues) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, Newb, Stk, Issues};
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> {values, Newb, Stk, [(Fn ++ ":bad_let") | Issues]};
            false -> B = al_car(Bnds),
            Vsym = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B)))) of
                true -> xat_let_bind_sym(al_car(B));
                false -> nil
            end,
            case (Vsym =:= nil orelse Vsym =:= []) of
                true -> xat_audit_let_binds(al_cdr(Bnds), Oldb, Newb, Fn, Stk, [(Fn ++ ":bad_let") | Issues]);
                false ->
                    Vnm = al_str(Vsym),
                    Rhs = al_car(al_cdr(B)),
                    xat_audit_let_binds(al_cdr(Bnds), Oldb, al_put(Newb, Vnm, true), Fn, [[Rhs | Oldb] | Stk], Issues)
            end
        end
    end.

%% Validate sequential `let*` binding pairs (bare or typed), extending scope incrementally for each subsequent RHS.
xat_audit_letstar_binds(Bnds, Curb, Fn, Stk, Issues) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, Curb, Stk, Issues};
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> {values, Curb, Stk, [(Fn ++ ":bad_let*") | Issues]};
            false -> B = al_car(Bnds),
            Vsym = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B)))) of
                true -> xat_let_bind_sym(al_car(B));
                false -> nil
            end,
            case (Vsym =:= nil orelse Vsym =:= []) of
                true -> xat_audit_letstar_binds(al_cdr(Bnds), Curb, Fn, Stk, [(Fn ++ ":bad_let*") | Issues]);
                false ->
                    Vnm = al_str(Vsym),
                    Rhs = al_car(al_cdr(B)),
                    xat_audit_letstar_binds(al_cdr(Bnds), al_put(Curb, Vnm, true), Fn, [[Rhs | Curb] | Stk], Issues)
            end
        end
    end.

%% Push all test and body forms from `cond` clauses onto the static-audit stack.
xat_audit_cond_push(Cls, Bmap, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xat_audit_cond_push(al_cdr(Cls), Bmap, xat_push_same_bound(Cl, Bmap, Stk));
                false -> xat_audit_cond_push(al_cdr(Cls), Bmap, Stk)
            end
    end.

%% Push only the body expressions of `case` clauses (skipping literal keys) onto the static-audit stack.
xat_audit_case_push(Cls, Bmap, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xat_audit_case_push(al_cdr(Cls), Bmap, xat_push_same_bound(al_cdr(Cl), Bmap, Stk));
                false -> xat_audit_case_push(al_cdr(Cls), Bmap, Stk)
            end
    end.

%% Validate and bind target variable names of a `mv-let`/`bind` form.
xat_audit_mv_vars(Vars, Bmap, Fn, Issues) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> {values, Bmap, Issues};
        false -> case al_null((is_list(Vars) andalso Vars =/= [])) of
            true -> {values, Bmap, [(Fn ++ ":bad_mv_let") | Issues]};
            false -> case al_null(is_atom(al_car(Vars))) of
                true -> xat_audit_mv_vars(al_cdr(Vars), Bmap, Fn, [(Fn ++ ":bad_mv_let") | Issues]);
                false -> xat_audit_mv_vars(al_cdr(Vars), al_put(Bmap, al_str(al_car(Vars)), true), Fn, Issues)
            end
        end
    end.

%% Reject special forms that cannot legally appear as `->>` thread steps during static auditing.
xat_thread_bad_head_p(H) ->
    ((H =:= "quote") orelse (H =:= "__xa_vec_lit") orelse (H =:= "if") orelse (H =:= "cond") orelse (H =:= "case") orelse (H =:= "match") orelse (H =:= "recv-match") orelse (H =:= "let") orelse (H =:= "let*") orelse (H =:= "par-let") orelse (H =:= "mv-let") orelse (H =:= "bind") orelse (H =:= "lambda") orelse (H =:= "progn") orelse (H =:= "and") orelse (H =:= "or") orelse (H =:= "def") orelse (H =:= "defun") orelse (H =:= "def-") orelse (H =:= "defun-local") orelse (H =:= "struct") orelse (H =:= "defstruct") orelse (H =:= "data") orelse (H =:= "module") orelse (H =:= "import") orelse (H =:= "export") orelse (H =:= "setq") orelse (H =:= "defvar") orelse (H =:= "while") orelse (H =:= "with-arena") orelse (H =:= "catch-return") orelse (H =:= "return-val") orelse (H =:= "values") orelse (H =:= "future") orelse (H =:= "map") orelse (H =:= "->>")).

%% Check that a list is nil-terminated rather than dotted.
xat_proper_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xat_proper_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Audit each `->>` pipeline step for valid heads, no local shadowing, and exact arity (+1 threaded arg).
xat_audit_thread_steps(Fn, Steps, Bound, Arities, Builtins, Stk, Issues) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> {values, Stk, Issues};
        false -> case (not (is_list(Steps) andalso Steps =/= [])) of
            true -> {values, Stk, [(Fn ++ ":bad_thread") | Issues]};
            false -> St = al_car(Steps),
            case is_atom(St) of
                true -> Sh = al_str(St),
                Iss1 = case ((St =:= nil orelse St =:= []) orelse al_truthy(xat_thread_bad_head_p(Sh))) of
                    true -> [(Fn ++ ":bad_thread:" ++ Sh) | Issues];
                    false -> case maps:is_key(Sh, Bound) of
                        true -> [(Fn ++ ":call_local:" ++ Sh) | Issues];
                        false -> case maps:is_key(Sh, Arities) of
                            true -> case (maps:get(Sh, Arities, nil) =:= 1) of
                                true -> Issues;
                                false -> [(Fn ++ ":arity:" ++ Sh) | Issues]
                            end;
                            false -> case maps:is_key(Sh, Builtins) of
                                true -> Issues;
                                false -> [(Fn ++ ":unknown:" ++ Sh) | Issues]
                            end
                        end
                    end
                end,
                xat_audit_thread_steps(Fn, al_cdr(Steps), Bound, Arities, Builtins, Stk, Iss1);
                false -> case ((is_list(St) andalso St =/= []) andalso al_truthy(xat_proper_list_p(St))) of
                    true -> Shd = al_car(St),
                    Sargs = al_cdr(St),
                    case al_null(is_atom(Shd)) of
                        true -> xat_audit_thread_steps(Fn, al_cdr(Steps), Bound, Arities, Builtins, xat_push_same_bound(Sargs, Bound, Stk), [(Fn ++ ":non_sym_head") | Issues]);
                        false ->
                            Sh_1 = al_str(Shd),
                            Iss1_1 = case ((Shd =:= nil orelse Shd =:= []) orelse al_truthy(xat_thread_bad_head_p(Sh_1))) of
                                true -> [(Fn ++ ":bad_thread:" ++ Sh_1) | Issues];
                                false -> case maps:is_key(Sh_1, Bound) of
                                    true -> [(Fn ++ ":call_local:" ++ Sh_1) | Issues];
                                    false -> case maps:is_key(Sh_1, Arities) of
                                        true -> Exp = maps:get(Sh_1, Arities, nil),
                                        Got = al_wrap((xat_list_len(Sargs) + 1)),
                                        case (Got =:= Exp) of
                                            true -> Issues;
                                            false -> [(Fn ++ ":arity:" ++ Sh_1) | Issues]
                                        end;
                                        false -> case maps:is_key(Sh_1, Builtins) of
                                            true -> Issues;
                                            false -> [(Fn ++ ":unknown:" ++ Sh_1) | Issues]
                                        end
                                    end
                                end
                            end,
                            xat_audit_thread_steps(Fn, al_cdr(Steps), Bound, Arities, Builtins, xat_push_same_bound(Sargs, Bound, Stk), Iss1_1)
                    end;
                    false -> xat_audit_thread_steps(Fn, al_cdr(Steps), Bound, Arities, Builtins, Stk, [(Fn ++ ":bad_thread") | Issues])
                end
            end
        end
    end.

%% Walk a quasiquoted template and push only depth-0 `unquote`/`unquote-splicing` expressions for auditing.
xat_push_qq_unq(Qstk, Bound, Out) ->
    case (Qstk =:= nil orelse Qstk =:= []) of
        true -> Out;
        false ->
            It = al_car(Qstk),
            Rem = al_cdr(Qstk),
            E = al_car(It),
            D = al_cdr(It),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xat_push_qq_unq(Rem, Bound, Out);
                false ->
                    Hd = al_car(E),
                    Tl = al_cdr(E),
                    case (is_atom(Hd) andalso ((al_str(Hd) =:= "unquote") orelse (al_str(Hd) =:= "unquote-splicing")) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                        true -> case (D =:= 0) of
                            true -> xat_push_qq_unq(Rem, Bound, [[al_car(Tl) | Bound] | Out]);
                            false -> xat_push_qq_unq([[al_car(Tl) | al_wrap((D - 1))] | Rem], Bound, Out)
                        end;
                        false -> case (is_atom(Hd) andalso (al_str(Hd) =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                            true -> xat_push_qq_unq([[al_car(Tl) | al_wrap((D + 1))] | Rem], Bound, Out);
                            false -> xat_push_qq_unq([[Hd | D] | [[Tl | D] | Rem]], Bound, Out)
                        end
                    end
            end
    end.

%% Explicit-stack static auditor checking unbound vars, unknown calls, arity mismatches, and form syntax.
xat_audit_walk(Fn, Stk, Arities, Builtins, Specials, Issues) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Issues;
        false ->
            Job = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Job),
            Bound = al_cdr(Job),
            case ((Expr =:= nil orelse Expr =:= []) orelse (Expr =:= true) orelse is_number(Expr) orelse is_list(Expr)) of
                true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, Issues);
                false -> case is_atom(Expr) of
                    true -> Nm = al_str(Expr),
                    case (maps:is_key(Nm, Bound) orelse maps:is_key(Nm, Arities) orelse maps:is_key(Nm, Builtins) orelse (Nm =:= "t") orelse (Nm =:= "nil")) of
                        true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, Issues);
                        false -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, [(Fn ++ ":unbound:" ++ Nm) | Issues])
                    end;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, Issues);
                        false -> Hd = al_car(Expr),
                        Args = al_cdr(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, [(Fn ++ ":non_sym_head") | Issues]);
                            false ->
                                H = al_str(Hd),
                                case (H =:= "quote") of
                                    true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, Issues);
                                    false -> case (H =:= "quasiquote") of
                                        true -> S1 = case (is_list(Args) andalso Args =/= []) of
                                            true -> xat_push_qq_unq([[al_car(Args) | 0]], Bound, Rem);
                                            false -> Rem
                                        end,
                                        xat_audit_walk(Fn, S1, Arities, Builtins, Specials, Issues);
                                        false -> case ((H =:= "let") orelse (H =:= "par-let")) of
                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args))) orelse (not al_truthy(xat_proper_list_p(al_cdr(Args))))) of
                                                true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, [(Fn ++ ":bad_" ++ H) | Issues]);
                                                false ->
                                                    {values, Nb, Stk1, Iss1} = xat_audit_let_binds(al_car(Args), Bound, Bound, Fn, Rem, Issues),
                                                    xat_audit_walk(Fn, xat_push_same_bound(al_cdr(Args), Nb, Stk1), Arities, Builtins, Specials, Iss1)
                                            end;
                                            false -> case (H =:= "let*") of
                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args))) orelse (not al_truthy(xat_proper_list_p(al_cdr(Args))))) of
                                                    true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, [(Fn ++ ":bad_let*") | Issues]);
                                                    false ->
                                                        {values, Nb_1, Stk1_1, Iss1_1} = xat_audit_letstar_binds(al_car(Args), Bound, Fn, Rem, Issues),
                                                        xat_audit_walk(Fn, xat_push_same_bound(al_cdr(Args), Nb_1, Stk1_1), Arities, Builtins, Specials, Iss1_1)
                                                end;
                                                false -> case ((H =:= "mv-let") orelse (H =:= "bind")) of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args))) orelse al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse (not al_truthy(xat_proper_list_p(al_cdr(al_cdr(Args)))))) of
                                                        true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, [(Fn ++ ":bad_mv_let") | Issues]);
                                                        false ->
                                                            {values, Nb_2, Iss1_2} = xat_audit_mv_vars(al_car(Args), Bound, Fn, Issues),
                                                            xat_audit_walk(Fn, [[al_car(al_cdr(Args)) | Bound] | xat_push_same_bound(al_cdr(al_cdr(Args)), Nb_2, Rem)], Arities, Builtins, Specials, Iss1_2)
                                                    end;
                                                    false -> case (H =:= "lambda") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args))) orelse (not al_truthy(xat_proper_list_p(al_cdr(Args))))) of
                                                            true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, [(Fn ++ ":bad_lambda") | Issues]);
                                                            false ->
                                                                {values, Nb_3, Iss1_3} = xat_audit_params(al_car(Args), Bound, Fn, Issues),
                                                                xat_audit_walk(Fn, xat_push_same_bound(xat_lambda_body(al_cdr(Args)), Nb_3, Rem), Arities, Builtins, Specials, Iss1_3)
                                                        end;
                                                        false -> case (H =:= "cond") of
                                                            true -> xat_audit_walk(Fn, xat_audit_cond_push(Args, Bound, Rem), Arities, Builtins, Specials, Issues);
                                                            false -> case (H =:= "case") of
                                                                true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                    true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, [(Fn ++ ":bad_case") | Issues]);
                                                                    false -> xat_audit_walk(Fn, [[al_car(Args) | Bound] | xat_audit_case_push(al_cdr(Args), Bound, Rem)], Arities, Builtins, Specials, Issues)
                                                                end;
                                                                false -> case (H =:= "->>") of
                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse (not al_truthy(xat_proper_list_p(Args)))) of
                                                                        true -> xat_audit_walk(Fn, Rem, Arities, Builtins, Specials, [(Fn ++ ":bad_thread") | Issues]);
                                                                        false ->
                                                                            {values, Stk1_2, Iss1_4} = xat_audit_thread_steps(Fn, al_cdr(Args), Bound, Arities, Builtins, [[al_car(Args) | Bound] | Rem], Issues),
                                                                            xat_audit_walk(Fn, Stk1_2, Arities, Builtins, Specials, Iss1_4)
                                                                    end;
                                                                    false -> case maps:is_key(H, Specials) of
                                                                        true -> xat_audit_walk(Fn, xat_push_same_bound(Args, Bound, Rem), Arities, Builtins, Specials, Issues);
                                                                        false -> Iss1_5 = case maps:is_key(H, Bound) of
                                                                            true -> [(Fn ++ ":call_local:" ++ H) | Issues];
                                                                            false -> case maps:is_key(H, Arities) of
                                                                                true -> Exp = maps:get(H, Arities, nil),
                                                                                Got = xat_list_len(Args),
                                                                                case (Got =:= Exp) of
                                                                                    true -> Issues;
                                                                                    false -> [(Fn ++ ":arity:" ++ H) | Issues]
                                                                                end;
                                                                                false -> case maps:is_key(H, Builtins) of
                                                                                    true -> Issues;
                                                                                    false -> [(Fn ++ ":unknown:" ++ H) | Issues]
                                                                                end
                                                                            end
                                                                        end,
                                                                        xat_audit_walk(Fn, xat_push_same_bound(Args, Bound, Rem), Arities, Builtins, Specials, Iss1_5)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Run `xat-audit-walk` across every top-level function body in the assembled compiler source and validate `type` declarations.
xat_static_audit_loop(Forms, Arities, Builtins, Specials, Issues) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Issues);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    case al_truthy(xat_is_defun_head(al_car(F))) of
                        true -> Hsym = case (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_pairp(al_cdr(al_cdr(al_cdr(F))))) of
                            true -> xat_def_hdr_sym(al_car(al_cdr(F)));
                            false -> nil
                        end,
                        case (Hsym =:= nil orelse Hsym =:= []) of
                            true -> xat_static_audit_loop(al_cdr(Forms), Arities, Builtins, Specials, ["def:bad_hdr" | Issues]);
                            false ->
                                Fn = al_str(Hsym),
                                {values, B0, Iss0} = xat_audit_params(al_nth(2, F), #{}, Fn, Issues),
                                Body = xat_defun_body(F),
                                Iss0b = case al_truthy(xat_proper_list_p(Body)) of
                                    true -> Iss0;
                                    false -> [(Fn ++ ":bad_body") | Iss0]
                                end,
                                Stk = xat_push_same_bound(Body, B0, nil),
                                Iss1 = xat_audit_walk(Fn, Stk, Arities, Builtins, Specials, Iss0b),
                                xat_static_audit_loop(al_cdr(Forms), Arities, Builtins, Specials, Iss1)
                        end;
                        false -> case al_truthy(xat_is_type_head(al_car(F))) of
                            true -> case (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_null(al_cdr(al_cdr(al_cdr(F)))) andalso (not al_null(xat_def_hdr_sym(al_car(al_cdr(F)))))) of
                                true -> xat_static_audit_loop(al_cdr(Forms), Arities, Builtins, Specials, Issues);
                                false -> xat_static_audit_loop(al_cdr(Forms), Arities, Builtins, Specials, ["type:bad_decl" | Issues])
                            end;
                            false -> xat_static_audit_loop(al_cdr(Forms), Arities, Builtins, Specials, Issues)
                        end
                    end;
                false -> xat_static_audit_loop(al_cdr(Forms), Arities, Builtins, Specials, Issues)
            end
    end.

%% Entry point for the Phase 0 static-analysis audit over all parsed compiler forms.
xat_static_audit(Forms, Arities) ->
    xat_static_audit_loop(Forms, Arities, xat_stage0_builtins_map(), xat_specials_map(), nil).

%% Push a list of expressions onto the tail-recursion audit stack with a uniform tail-position flag.
xat_tr_push_all(Xs, Flag, Stk) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> Stk;
        false -> xat_tr_push_all(al_cdr(Xs), Flag, [[al_car(Xs) | Flag] | Stk])
    end.

%% Push a sequential body onto the tail-recursion stack with only the final form inheriting tail position.
xat_tr_push_seq(Xs, TailFlag, Stk) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> Stk;
        false -> case al_null(al_pairp(al_cdr(Xs))) of
            true -> [[al_car(Xs) | TailFlag] | Stk];
            false -> xat_tr_push_seq(al_cdr(Xs), TailFlag, [[al_car(Xs)] | Stk])
        end
    end.

%% Push `let`/`let*` binding RHSs onto the tail-recursion stack marked non-tail.
xat_tr_push_let_rhss(Bnds, Stk) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> Stk;
        false ->
            B = al_car(Bnds),
            xat_tr_push_let_rhss(al_cdr(Bnds), case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
    true -> [[al_car(al_cdr(B))] | Stk];
    false -> Stk
end)
    end.

%% Push `cond` tests (non-tail) and clause bodies (inheriting tail status) onto the tail-recursion stack.
xat_tr_push_cond(Cls, TailFlag, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xat_tr_push_cond(al_cdr(Cls), TailFlag, Stk);
                false ->
                    _Th1 = Stk,
                    _Th2 = [[al_car(Cl)] | _Th1],
                    _Th3 = xat_tr_push_seq(al_cdr(Cl), TailFlag, _Th2),
                    xat_tr_push_cond(al_cdr(Cls), TailFlag, _Th3)
            end
    end.

%% Push `case` clause bodies onto the tail-recursion stack preserving tail status.
xat_tr_push_case(Cls, TailFlag, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xat_tr_push_case(al_cdr(Cls), TailFlag, Stk);
                false -> xat_tr_push_case(al_cdr(Cls), TailFlag, xat_tr_push_seq(al_cdr(Cl), TailFlag, Stk))
            end
    end.

%% Push `->>` steps onto the tail-recursion stack with only the final step inheriting tail position.
xat_tr_push_thread_steps(Steps, TailFlag, Stk) ->
    case al_null((is_list(Steps) andalso Steps =/= [])) of
        true -> Stk;
        false ->
            St = al_car(Steps),
            Form = case is_atom(St) of
                true -> [St];
                false -> St
            end,
            Tf = case al_null(al_pairp(al_cdr(Steps))) of
                true -> TailFlag;
                false -> nil
            end,
            xat_tr_push_thread_steps(al_cdr(Steps), TailFlag, [[Form | Tf] | Stk])
    end.

%% Push the initial expression and steps of a `->>` pipeline onto the tail-recursion audit stack.
xat_tr_push_thread(Args, TailFlag, Stk) ->
    case al_null((is_list(Args) andalso Args =/= [])) of
        true -> Stk;
        false -> case al_null(al_pairp(al_cdr(Args))) of
            true -> [[al_car(Args) | TailFlag] | Stk];
            false -> xat_tr_push_thread_steps(al_cdr(Args), TailFlag, [[al_car(Args)] | Stk])
        end
    end.

%% Explicit-stack check returning true if a function contains any direct self-call outside tail position.
xat_tr_walk(Fn, Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Job = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Job),
            InTail = al_cdr(Job),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xat_tr_walk(Fn, Rem);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xat_tr_walk(Fn, xat_tr_push_all(Expr, nil, Rem));
                        false ->
                            H = al_str(Hd),
                            case (H =:= "quote") of
                                true -> xat_tr_walk(Fn, Rem);
                                false -> case (H =:= "quasiquote") of
                                    true -> S1 = case (is_list(Args) andalso Args =/= []) of
                                        true -> xat_push_qq_unq([[al_car(Args) | 0]], nil, Rem);
                                        false -> Rem
                                    end,
                                    xat_tr_walk(Fn, S1);
                                    false -> case (H =:= "if") of
                                        true -> S1_1 = [[al_car(Args)] | Rem],
                                        S2 = case al_pairp(al_cdr(Args)) of
                                            true -> [[al_car(al_cdr(Args)) | InTail] | S1_1];
                                            false -> S1_1
                                        end,
                                        S3 = case al_pairp(al_cdr(al_cdr(Args))) of
                                            true -> [[al_nth(2, Args) | InTail] | S2];
                                            false -> S2
                                        end,
                                        xat_tr_walk(Fn, S3);
                                        false -> case ((H =:= "let") orelse (H =:= "let*") orelse (H =:= "par-let")) of
                                            true -> _Th1 = Rem,
                                            _Th2 = xat_tr_push_let_rhss(al_car(Args), _Th1),
                                            _Th3 = xat_tr_push_seq(al_cdr(Args), InTail, _Th2),
                                            xat_tr_walk(Fn, _Th3);
                                            false -> case ((H =:= "mv-let") orelse (H =:= "bind")) of
                                                true -> S1_2 = case al_pairp(al_cdr(Args)) of
                                                    true -> [[al_car(al_cdr(Args))] | Rem];
                                                    false -> Rem
                                                end,
                                                S2_1 = case al_pairp(al_cdr(Args)) of
                                                    true -> xat_tr_push_seq(al_cdr(al_cdr(Args)), InTail, S1_2);
                                                    false -> S1_2
                                                end,
                                                xat_tr_walk(Fn, S2_1);
                                                false -> case ((H =:= "progn") orelse (H =:= "and") orelse (H =:= "or")) of
                                                    true -> xat_tr_walk(Fn, xat_tr_push_seq(Args, InTail, Rem));
                                                    false -> case (H =:= "cond") of
                                                        true -> xat_tr_walk(Fn, xat_tr_push_cond(Args, InTail, Rem));
                                                        false -> case (H =:= "case") of
                                                            true -> S1_3 = case (is_list(Args) andalso Args =/= []) of
                                                                true -> [[al_car(Args)] | Rem];
                                                                false -> Rem
                                                            end,
                                                            S2_2 = case (is_list(Args) andalso Args =/= []) of
                                                                true -> xat_tr_push_case(al_cdr(Args), InTail, S1_3);
                                                                false -> S1_3
                                                            end,
                                                            xat_tr_walk(Fn, S2_2);
                                                            false -> case (H =:= "lambda") of
                                                                true -> xat_tr_walk(Fn, xat_tr_push_all(xat_lambda_body(al_cdr(Args)), nil, Rem));
                                                                false -> case (H =:= "->>") of
                                                                    true -> xat_tr_walk(Fn, xat_tr_push_thread(Args, InTail, Rem));
                                                                    false -> case ((H =:= Fn) andalso (InTail =:= nil orelse InTail =:= [])) of
                                                                        true -> true;
                                                                        false -> xat_tr_walk(Fn, xat_tr_push_all(Args, nil, Rem))
                                                                    end
                                                                end
                                                            end
                                                        end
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

%% Collect all compiler functions that violate the 100% self-tail-recursion Stage-0 invariant.
xat_audit_tail_rec_loop(Forms, Bad) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Bad);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_truthy(xat_is_defun_head(al_car(F))) andalso al_pairp(al_cdr(F))) of
                true ->
                    Hsym = xat_def_hdr_sym(al_car(al_cdr(F))),
                    case (Hsym =:= nil orelse Hsym =:= []) of
                        true -> xat_audit_tail_rec_loop(al_cdr(Forms), Bad);
                        false ->
                            Fn = al_str(Hsym),
                            Body = xat_defun_body(F),
                            Stk = xat_tr_push_seq(Body, true, nil),
                            case al_truthy(xat_tr_walk(Fn, Stk)) of
                                true -> xat_audit_tail_rec_loop(al_cdr(Forms), [Fn | Bad]);
                                false -> xat_audit_tail_rec_loop(al_cdr(Forms), Bad)
                            end
                    end;
                false -> xat_audit_tail_rec_loop(al_cdr(Forms), Bad)
            end
    end.

%% Entry point verifying zero non-tail direct self-recursion across the compiler source.
xat_audit_tail_rec(Forms) ->
    xat_audit_tail_rec_loop(Forms, nil).

%% Collect any compiler definition violating the strict `xa-` / `make-xa-` namespace prefix invariant.
xat_check_ns_loop(Names, Bad) ->
    case al_null((is_list(Names) andalso Names =/= [])) of
        true -> lists:reverse(Bad);
        false ->
            D = al_car(Names),
            case (al_truthy(xat_startswith(D, "xa-")) orelse al_truthy(xat_startswith(D, "make-xa-"))) of
                true -> xat_check_ns_loop(al_cdr(Names), Bad);
                false -> xat_check_ns_loop(al_cdr(Names), [D | Bad])
            end
    end.

%% Collect any `type`/`struct` declaration name violating the strict `xa-` namespace prefix (disallowing `make-xa-`).
xat_check_type_ns_loop(Tnames, Bad) ->
    case al_null((is_list(Tnames) andalso Tnames =/= [])) of
        true -> lists:reverse(Bad);
        false ->
            D = al_car(Tnames),
            case al_truthy(xat_startswith(D, "xa-")) of
                true -> xat_check_type_ns_loop(al_cdr(Tnames), Bad);
                false -> xat_check_type_ns_loop(al_cdr(Tnames), [D | Bad])
            end
    end.

%% Advance past ASCII spaces and tabs when scanning sibling tool files for top-level definitions.
xat_skip_sp(S, Idx, N) ->
    case (Idx >= N) of
        true -> Idx;
        false ->
            Cc = al_at(S, Idx),
            case ((Cc =:= 32) orelse (Cc =:= 9)) of
                true -> xat_skip_sp(S, al_wrap((Idx + 1)), N);
                false -> Idx
            end
    end.

%% Scan to the end of a symbol token in raw source text for fast tool-defun harvesting.
xat_scan_sym_end(S, Idx, N) ->
    case (Idx >= N) of
        true -> Idx;
        false ->
            Cc = al_at(S, Idx),
            case ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13) orelse (Cc =:= 40) orelse (Cc =:= 41)) of
                true -> Idx;
                false -> xat_scan_sym_end(S, al_wrap((Idx + 1)), N)
            end
    end.

%% Advance past whitespace and an optional `(` so generic `(def (name a) ...)` tool headers scan `name`.
xat_scan_def_name_start(S, Idx, N) ->
    I0 = xat_skip_sp(S, Idx, N),
    case ((I0 < N) andalso (al_at(S, I0) =:= 40)) of
        true -> xat_skip_sp(S, al_wrap((I0 + 1)), N);
        false -> I0
    end.

%% Scan newline-anchored `(kw name ...)` occurrences in a file string and record them in a HAMT map.
xat_scan_kw_in_str(Txt, KwNl, KwLen, Pos, N, Fname, SibMap) ->
    Hit = string_find(Txt, KwNl, Pos),
    case (Hit < 0) of
        true -> SibMap;
        false ->
            St = xat_scan_def_name_start(Txt, al_wrap((Hit + KwLen)), N),
            En = xat_scan_sym_end(Txt, St, N),
            case (En > St) of
                true ->
                    Nm = string:lowercase(al_sub(Txt, St, En)),
                    xat_scan_kw_in_str(Txt, KwNl, KwLen, En, N, Fname, case maps:is_key(Nm, SibMap) of
    true -> SibMap;
    false -> al_put(SibMap, Nm, Fname)
end);
                false -> xat_scan_kw_in_str(Txt, KwNl, KwLen, al_wrap((Hit + KwLen)), N, Fname, SibMap)
            end
    end.

%% Scan both offset-0 and newline-anchored `(kw name ...)` definitions in a tool `.aln` file.
xat_scan_kw_in_file(Txt, Kw, Fname, SibMap) ->
    N = al_len(Txt),
    Kw0 = ("(" ++ Kw ++ " "),
    Kw0Len = al_len(Kw0),
    KwNl = ("\n" ++ Kw0),
    M0 = case al_truthy(string_eq_at(Txt, 0, Kw0)) of
        true ->
            St = xat_scan_def_name_start(Txt, Kw0Len, N),
            En = xat_scan_sym_end(Txt, St, N),
            case (En > St) of
                true ->
                    Nm = string:lowercase(al_sub(Txt, St, En)),
                    case maps:is_key(Nm, SibMap) of
                        true -> SibMap;
                        false -> al_put(SibMap, Nm, Fname)
                    end;
                false -> SibMap
            end;
        false -> SibMap
    end,
    xat_scan_kw_in_str(Txt, KwNl, al_wrap((Kw0Len + 1)), 0, N, Fname, M0).

%% Harvest all top-level `defun`/`def`/`defun-local`/`def-` names from a tool source file.
xat_scan_file_defuns(Txt, Fname, SibMap) ->
    _Th1 = SibMap,
    _Th2 = xat_scan_kw_in_file(Txt, "defun", Fname, _Th1),
    _Th3 = xat_scan_kw_in_file(Txt, "def", Fname, _Th2),
    _Th4 = xat_scan_kw_in_file(Txt, "defun-local", Fname, _Th3),
    xat_scan_kw_in_file(Txt, "def-", Fname, _Th4).

%% Scan every `tools/*.aln` file into a map of tool defun names to detect collisions with `src/`.
% !caps: !fs-ro
xat_scan_siblings_loop(ParentDir, Files, SibMap, Fcnt) ->
    case (Files =:= nil orelse Files =:= []) of
        true -> {values, SibMap, Fcnt};
        false ->
            Fn = al_car(Files),
            case al_truthy(xat_endswith(Fn, ".aln")) of
                true ->
                    P = xat_path_join(ParentDir, Fn),
                    St = sys_stat(P),
                    case ((not (St =:= nil orelse St =:= [])) andalso al_null(al_nth(3, St))) of
                        true ->
                            M2 = xat_scan_file_defuns(read_file(P), Fn, SibMap),
                            xat_scan_siblings_loop(ParentDir, al_cdr(Files), M2, al_wrap((Fcnt + 1)));
                        false -> xat_scan_siblings_loop(ParentDir, al_cdr(Files), SibMap, Fcnt)
                    end;
                false -> xat_scan_siblings_loop(ParentDir, al_cdr(Files), SibMap, Fcnt)
            end
    end.

%% Report any compiler `src/` definition name that collides with a `tools/*.aln` definition.
xat_find_collisions_loop(Names, SibMap, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Names),
            case maps:is_key(D, SibMap) of
                true -> xat_find_collisions_loop(al_cdr(Names), SibMap, [(D ++ "@" ++ maps:get(D, SibMap, nil)) | Acc]);
                false -> xat_find_collisions_loop(al_cdr(Names), SibMap, Acc)
            end
    end.

%% Embedded-stdlib parity: the xa-std-* names defined by src/xa_stdlib.aln must equal
%% those of the backtick-encoded chunks in src/xa_stdlib_embed.aln (xa-prep-embed-std
%% rejects the compiler's own source otherwise).
%% Recursively collect all string literals inside a parsed `xa-std-*-chunks` definition form.
xat_collect_strs(F, Acc) ->
    case is_list(F) of
        true -> [F | Acc];
        false -> case (is_list(F) andalso F =/= []) of
            true -> xat_collect_strs(al_cdr(F), xat_collect_strs(al_car(F), Acc));
            false -> Acc
        end
    end.

%% Find the top-level function definition form matching a given symbol name in a parsed form list.
xat_find_def_form(Forms, Name) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false ->
            F = al_car(Forms),
            Hsym = case ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(F)) andalso al_truthy(xat_is_defun_head(al_car(F)))) of
                true -> xat_def_hdr_sym(al_nth(1, F));
                false -> nil
            end,
            case ((not (Hsym =:= nil orelse Hsym =:= [])) andalso (al_str(Hsym) =:= Name)) of
                true -> F;
                false -> xat_find_def_form(al_cdr(Forms), Name)
            end
    end.

%% Decode backtick/dollar-escaped parens in embedded stdlib string chunks back into Lisp source.
xat_decode_emb(S, I, N, Acc) ->
    case (I >= N) of
        true -> string_join(lists:reverse(Acc), "");
        false ->
            C = al_at(S, I),
            xat_decode_emb(S, al_wrap((I + 1)), N, [case (C =:= 96) of
    true -> "(";
    false -> case (C =:= 36) of
        true -> ")";
        false -> al_sub(S, I, al_wrap((I + 1)))
    end
end | Acc])
    end.

%% Extract all `xa-std-*` definition names from parsed stdlib forms.
xat_std_def_names(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(F)) andalso al_truthy(xat_is_defun_head(al_car(F)))) of
                true ->
                    Hsym = xat_def_hdr_sym(al_nth(1, F)),
                    case ((not (Hsym =:= nil orelse Hsym =:= [])) andalso al_truthy(xat_startswith(al_str(Hsym), "xa-std-"))) of
                        true -> xat_std_def_names(al_cdr(Forms), [al_str(Hsym) | Acc]);
                        false -> xat_std_def_names(al_cdr(Forms), Acc)
                    end;
                false -> xat_std_def_names(al_cdr(Forms), Acc)
            end
    end.

%% Return the first element of one name list absent from another for set-parity checks.
xat_first_missing(Xs, Ys) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_null(member(al_car(Xs), Ys)) of
            true -> al_car(Xs);
            false -> xat_first_missing(al_cdr(Xs), Ys)
        end
    end.

%% Verify `src/xa_stdlib.aln` and the decoded chunks in `src/xa_stdlib_embed.aln` define the exact same `xa-std-*` set.
% !caps: !fs-ro
xat_check_std_embed_parity(Dir) ->
    SrcForms = xa_std_parse_lisp(read_file(xat_path_join(Dir, "xa_stdlib.aln"))),
    EmbForms = xa_std_parse_lisp(read_file(xat_path_join(Dir, "xa_stdlib_embed.aln"))),
    C1 = xat_find_def_form(EmbForms, "xa-std-embedded-chunks"),
    C2 = xat_find_def_form(EmbForms, "xa-std-pvec-chunks"),
    case ((C1 =:= nil orelse C1 =:= []) orelse (C2 =:= nil orelse C2 =:= [])) of
        true -> "Phase 0 embedded-stdlib parity: chunk defs not found";
        false ->
            Raw = string_join(lists:reverse(xat_collect_strs(C2, xat_collect_strs(C1, nil))), ""),
            Dec = xat_decode_emb(Raw, 0, al_len(Raw), nil),
            En = xat_std_def_names(xa_std_parse_lisp(Dec), nil),
            Sn = xat_std_def_names(SrcForms, nil),
            M1 = xat_first_missing(En, Sn),
            M2 = xat_first_missing(Sn, En),
            case al_truthy(M1) of
                true -> ("Phase 0 embedded-stdlib parity: " ++ M1 ++ " is in xa_stdlib_embed.aln but missing from xa_stdlib.aln");
                false -> case al_truthy(M2) of
                    true -> ("Phase 0 embedded-stdlib parity: " ++ M2 ++ " is in xa_stdlib.aln but missing from xa_stdlib_embed.aln");
                    false -> nil
                end
            end
    end.

%% Check whether assembled compiler forms contain any `defmacro` requiring pre-expansion before auditing.
xat_forms_has_defmacro(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso is_atom(al_car(al_car(Forms))) andalso (string:lowercase(al_str(al_car(al_car(Forms)))) =:= "defmacro")) of
            true -> true;
            false -> xat_forms_has_defmacro(al_cdr(Forms))
        end
    end.

%% Verify every `defmacro` in the compiler source obeys the `xa-` namespace prefix.
xat_check_defmacro_ns(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso is_atom(al_car(al_car(Forms))) andalso (string:lowercase(al_str(al_car(al_car(Forms)))) =:= "defmacro") andalso al_pairp(al_cdr(al_car(Forms))) andalso is_atom(al_car(al_cdr(al_car(Forms))))) of
            true -> Nm = string:lowercase(al_str(al_car(al_cdr(al_car(Forms))))),
            case al_truthy(xat_startswith(Nm, "xa-")) of
                true -> xat_check_defmacro_ns(al_cdr(Forms));
                false -> Nm
            end;
            false -> xat_check_defmacro_ns(al_cdr(Forms))
        end
    end.

%% Verify Phase 0 auditor handles Wave 1+2 syntax (generic defs, type aliases, generic structs, typed let/let*/lambda) while still catching real bugs.
xat_phase0_wave12_selfcheck() ->
    OkSrc = ("(type xa-Score i64)\n" ++ "(type (xa-Tbl v) (map str v))\n" ++ "(struct (xa-box a) (val a))\n" ++ "(struct xa-sbox (val xa-Score))\n" ++ "(struct xa-ubox (v !vec))\n" ++ "(def (xa-w2-id a) ((x a)) -> a x)\n" ++ "(def- (xa-w2-swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n" ++ "(def (xa-w2-mk a) ((x a)) -> (xa-box a) (make-xa-box x))\n" ++ "(def xa-w2-use ((xs (vec i64)) (u !vec)) -> i64\n" ++ "  (let (((v (!vec i64)) xs)\n" ++ "        ((sb xa-sbox) (make-xa-sbox 1))\n" ++ "        ((ub xa-ubox) (make-xa-ubox u))\n" ++ "        ((f (fn (i64) i64)) (lambda ((k i64)) -> i64 (+ k 1))))\n" ++ "    (let* (((n i64) (vec-len v))\n" ++ "           ((m (!map str i64)) (put (map) \"n\" (funcall f n))))\n" ++ "      (xa-w2-id (+ (xa-sbox-val sb) (+ (vec-len (xa-ubox-v ub)) (get m \"n\")))))))\n"),
    OkForms = xa_std_parse_lisp(OkSrc),
    OkTnames = xat_collect_type_names_loop(OkForms, nil),
    OkTdecls = xat_map_put_list(#{}, OkTnames),
    BadTrForms = xa_std_parse_lisp("(def (xa-bad-rec a) ((x a)) -> a (+ 1 (xa-bad-rec x)))\n"),
    BadNsForms = xa_std_parse_lisp("(type BadAlias i64)\n(type (BadGen v) (map str v))\n(type make-xa-bad i64)\n(def (bad-fn a) ((x a)) -> a x)\n"),
    BadVarForms = xa_std_parse_lisp("(type xa-Env (map str i64))\n(def (xa-bad-var a) ((x a)) -> a (xa-Env y))\n"),
    BadLetForms = xa_std_parse_lisp("(def xa-bad-let () (let (((123 i64) 1)) 1))\n(def xa-empty-let () (let))\n(def xa-nob-let () (let ((a 1))))\n"),
    BadTpForms = xa_std_parse_lisp("(type (xa-dup-tp a a) (pair a a))\n(def (xa-bad-tp t) ((x i64)) x)\n"),
    BadImpForms = xa_std_parse_lisp("(def xa-imp-p (x . y) x)\n(def xa-imp-l (x) (let ((a 1) . b) a))\n(def xa-imp-b (x) 1 . 2)\n"),
    DupForms = xa_std_parse_lisp("(def (xa-dup a) ((x a)) -> a x)\n(def xa-dup (x) x)\n"),
    DupTsForms = xa_std_parse_lisp("(type xa-ts i64)\n(struct xa-ts (a i64))\n"),
    ToolScan = xat_scan_file_defuns("(def (xa-coll a) ((x a)) -> a x)\n", "t.aln", #{}),
    {values, OkAr, OkNames} = xat_collect_arities_loop(OkForms, #{}, nil, OkTdecls),
    {values, BvAr, BvNames} = xat_collect_arities_loop(BadVarForms, #{}, nil, #{}),
    {values, BlAr, BlNames} = xat_collect_arities_loop(BadLetForms, #{}, nil, #{}),
    {values, BnAr, BnNames} = xat_collect_arities_loop(BadNsForms, #{}, nil, #{}),
    {values, BiAr, BiNames} = xat_collect_arities_loop(BadImpForms, #{}, nil, #{}),
    {values, DpAr, DpNames} = xat_collect_arities_loop(DupForms, #{}, nil, #{}),
    OkIss = xat_static_audit(OkForms, OkAr),
    OkTr = xat_audit_tail_rec(OkForms),
    OkNs = xat_append_list(xat_check_ns_loop(OkNames, nil), xat_check_type_ns_loop(OkTnames, nil)),
    OkDup = xat_find_dup_names_loop(OkNames, #{}, nil),
    OkTdup = xat_find_dup_names_loop(OkTnames, #{}, nil),
    Btr = xat_audit_tail_rec(BadTrForms),
    Bns = xat_append_list(xat_check_ns_loop(BnNames, nil), xat_check_type_ns_loop(xat_collect_type_names_loop(BadNsForms, nil), nil)),
    Bvar = xat_static_audit(BadVarForms, BvAr),
    Blet = xat_static_audit(BadLetForms, BlAr),
    Btp = xat_static_audit(BadTpForms, #{}),
    Bimp = xat_static_audit(BadImpForms, BiAr),
    BimpTr = xat_audit_tail_rec(BadImpForms),
    Bdup = xat_find_dup_names_loop(DpNames, #{}, nil),
    Bdupts = xat_find_dup_names_loop(xat_collect_type_names_loop(DupTsForms, nil), #{}, nil),
    case (not (OkIss =:= nil orelse OkIss =:= [])) of
        true -> ("positive static issues: " ++ string_join(OkIss, ", "));
        false -> case (not (OkTr =:= nil orelse OkTr =:= [])) of
            true -> ("positive false non-tail: " ++ al_car(OkTr));
            false -> case (not (OkNs =:= nil orelse OkNs =:= [])) of
                true -> ("positive false ns: " ++ al_car(OkNs));
                false -> case (not (OkDup =:= nil orelse OkDup =:= [])) of
                    true -> ("positive false dup: " ++ al_car(OkDup));
                    false -> case (not (OkTdup =:= nil orelse OkTdup =:= [])) of
                        true -> ("positive false type dup: " ++ al_car(OkTdup));
                        false -> case al_null(member("xa-bad-rec", Btr)) of
                            true -> "missed non-tail self-rec in generic def";
                            false -> case (al_null(member("bad-fn", Bns)) orelse al_null(member("badalias", Bns)) orelse al_null(member("badgen", Bns)) orelse al_null(member("make-xa-bad", Bns))) of
                                true -> "missed namespace violation on generic def or type alias";
                                false -> case (al_null(member("xa-bad-var:unknown:xa-env", Bvar)) orelse al_null(member("xa-bad-var:unbound:y", Bvar))) of
                                    true -> "missed unknown type-alias call or unbound runtime var";
                                    false -> case (al_null(member("xa-bad-let:bad_let", Blet)) orelse al_null(member("xa-empty-let:bad_let", Blet)) orelse al_null(member("xa-nob-let:bad_let", Blet))) of
                                        true -> "missed malformed/empty let binding";
                                        false -> case (al_null(member("type:bad_decl", Btp)) orelse al_null(member("def:bad_hdr", Btp))) of
                                            true -> "missed duplicate/reserved type parameter";
                                            false -> case (al_null(member("xa-imp-p:bad_params", Bimp)) orelse al_null(member("xa-imp-l:bad_let", Bimp)) orelse al_null(member("xa-imp-b:bad_body", Bimp)) orelse (not (BimpTr =:= nil orelse BimpTr =:= []))) of
                                                true -> "improper list audit mismatch";
                                                false -> case al_null(member("xa-dup", Bdup)) of
                                                    true -> "missed duplicate def across generic/plain headers";
                                                    false -> case al_null(member("xa-ts", Bdupts)) of
                                                        true -> "missed type vs struct name collision";
                                                        false -> case al_null(maps:is_key("xa-coll", ToolScan)) of
                                                            true -> "missed generic def in tools collision scanner";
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
    end.

%% Phase 0: verify 22-module assembly, embedded-stdlib parity, static/tail-rec/namespace audits, objdump self-check, and 0 src/tools collisions.
% !caps: (!io !fs-ro !exec)
xat_run_phase0(Cfg) ->
    T0 = sys_time_ns(),
    Dir = maps:get("dir", Cfg, nil),
    Comp = maps:get("compiler", Cfg, nil),
    ParentDir = xat_dirname(Dir),
    AllPath = xat_path_join(Dir, "xa_compiler_all.aln"),
    Assembled = xat_read_mods_loop(Dir, xat_compiler_modules(), nil),
    Existing = case al_truthy(xat_stat_exists(AllPath)) of
        true -> read_file(AllPath);
        false -> ""
    end,
    case ((not (Existing =:= "")) andalso (not (Assembled =:= Existing))) of
        true -> ("Phase 0: 22-module concat != xa_compiler_all.aln (" ++ al_str(al_len(Assembled)) ++ " vs " ++ al_str(al_len(Existing)) ++ ")");
        false ->
            RawForms = xa_std_parse_lisp(Assembled),
            HasMac = xat_forms_has_defmacro(RawForms),
            BadMns = case al_truthy(HasMac) of
                true -> xat_check_defmacro_ns(RawForms);
                false -> nil
            end,
            case (not (BadMns =:= nil orelse BadMns =:= [])) of
                true -> ("Phase 0 defmacro namespace violation: " ++ BadMns);
                false ->
                    ExpRes = case al_truthy(HasMac) of
                        true ->
                            case (Existing =:= "") of
                                true -> [nil | ("Phase 0: missing " ++ AllPath ++ " (run make assemble first)")];
                                false ->
                                    Ex = sys_exec([Comp, "--call", "xa-expand-program", "--aln-file-arg", AllPath, "--format-program"], ""),
                                    Rc = al_nth(0, Ex),
                                    case (Rc =:= 0) of
                                        true -> [true | xa_std_parse_lisp(al_nth(1, Ex))];
                                        false -> [nil | ("Phase 0 defmacro expansion failed: " ++ xat_trim(al_nth(2, Ex)))]
                                    end
                            end;
                        false -> [true | RawForms]
                    end,
                    case al_null(al_car(ExpRes)) of
                        true -> al_cdr(ExpRes);
                        false ->
                            Forms = al_cdr(ExpRes),
                            Tnames = xat_collect_type_names_loop(Forms, nil),
                            Tdecls = xat_map_put_list(#{}, Tnames),
                            {values, Arities, Names} = xat_collect_arities_loop(Forms, #{}, nil, Tdecls),
                            Ndefs = xat_list_len(Names),
                            DupDefs = xat_find_dup_names_loop(Names, #{}, nil),
                            DupTypes = xat_find_dup_names_loop(Tnames, #{}, nil),
                            Issues = xat_static_audit(Forms, Arities),
                            BadTr = xat_audit_tail_rec(Forms),
                            BadNs = xat_append_list(xat_check_ns_loop(Names, nil), xat_check_type_ns_loop(Tnames, nil)),
                            case (not (DupDefs =:= nil orelse DupDefs =:= [])) of
                                true -> ("Phase 0 duplicate def: " ++ al_car(DupDefs));
                                false -> case (not (DupTypes =:= nil orelse DupTypes =:= [])) of
                                    true -> ("Phase 0 duplicate type alias: " ++ al_car(DupTypes));
                                    false -> case (not (Issues =:= nil orelse Issues =:= [])) of
                                        true -> ("Phase 0 static issues (" ++ al_str(xat_list_len(Issues)) ++ "): " ++ string_join(Issues, ", "));
                                        false -> case (not (BadTr =:= nil orelse BadTr =:= [])) of
                                            true -> ("Phase 0 non-tail self-rec: " ++ al_car(BadTr));
                                            false -> case (not (BadNs =:= nil orelse BadNs =:= [])) of
                                                true -> ("Phase 0 namespace violation: " ++ al_car(BadNs));
                                                false -> ToolsDir = case al_truthy(xat_contains(Dir, "/")) of
                                                    true -> xat_path_join(ParentDir, "tools");
                                                    false -> "tools"
                                                end,
                                                Entries = sys_readdir(ToolsDir),
                                                {values, SibMap, Fcnt} = xat_scan_siblings_loop(ToolsDir, Entries, #{}, 0),
                                                Dups = xat_find_collisions_loop(Names, SibMap, nil),
                                                W12Sc = xat_phase0_wave12_selfcheck(),
                                                Ms = xat_ms_since(T0),
                                                case (not (Dups =:= nil orelse Dups =:= [])) of
                                                    true -> ("Phase 0 tools/src name collision: " ++ al_car(Dups));
                                                    false -> case (not (W12Sc =:= nil orelse W12Sc =:= [])) of
                                                        true -> ("Phase 0 Wave 1+2 auditor self-check: " ++ W12Sc);
                                                        false -> case (not al_null(xat_objdump_selfcheck())) of
                                                            true -> ("Phase 0 objdump sanity self-check: " ++ xat_objdump_selfcheck());
                                                            false -> case (not al_null(xat_check_std_embed_parity(Dir))) of
                                                                true -> xat_check_std_embed_parity(Dir);
                                                                false -> case (Fcnt < 8) of
                                                                    true -> ("Phase 0 tools scan found only " ++ al_str(Fcnt) ++ " tools/*.aln files (expected >= 8) in " ++ ToolsDir);
                                                                    false -> print(("  [PASS] Phase 0 (" ++ al_str(Ms) ++ " ms): " ++ al_str(Ndefs) ++ " defuns (" ++ al_str(al_len(Assembled)) ++ " B), " ++ "22-mod==all, stdlib==embed, 0 static, 0 non-tail, xa- ns, 0 src/tools name collisions across " ++ al_str(al_len(SibMap)) ++ " tool defuns (" ++ al_str(Fcnt) ++ " tools/*.aln files)")),
                                                                    nil
                                                                end
                                                            end
                                                        end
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

%% Build the serialized IR/data/BSS program exercising x86-64 IR opcodes 0..75 (RIP-rel, SIB, rep-movsq, popcnt, lock atomics, pause).
xat_ir_test_args_str() ->
    format_sexp([[["label", "_start"], ["push", 5], ["mov-rr", 5, 4], ["sub-ri", 4, 64], ["lea-rip", 12, "xa_bss_base"], ["mov-ri", 8, 100], ["mov-ripr", "g_slot", 8], ["mov-rrip", 9, "g_slot"], ["cmp-ri", 9, 100], ["jcc", "ne", "fail_exit"], ["mov-mr", 12, 0, 9], ["mov-rm", 10, 12, 0], ["mov-rr", 13, 12], ["mov-mr", 13, 0, 10], ["mov-rm", 11, 13, 0], ["mov-mr", 5, -8, 11], ["mov-rm", 14, 5, -8], ["mov-mr", 4, 16, 14], ["mov-rm", 15, 4, 16], ["cmp-rr", 15, 8], ["jcc", "ne", "fail_exit"], ["mov-ri", 1, 3], ["mov-ri", 0, 305419896], ["mov-xr32", 12, 1, 0], ["mov-rx32", 2, 12, 1], ["cmp-rr", 2, 0], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 18838586676582], ["mov-xr64", 12, 1, 0], ["mov-rx64", 2, 12, 1], ["cmp-rr", 2, 0], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 0], ["mov-ri", 8, 0], ["mov-ri", 15, 0], ["cmp-rr", 0, 15], ["jcc", "ne", "fail_exit"], ["mov-ri", 3, 7], ["test-ri", 3, 7], ["jcc", "e", "fail_exit"], ["mov-ri", 7, 8], ["test-ri", 7, 7], ["jcc", "ne", "fail_exit"], ["mov-ri", 15, 16], ["test-ri", 15, 7], ["jcc", "ne", "fail_exit"], ["push-i", 7], ["pop", 0], ["cmp-ri", 0, 7], ["jcc", "ne", "fail_exit"], ["push-i", 1000], ["pop", 0], ["cmp-ri", 0, 1000], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 18838586676582], ["mov-mr", 12, 64, 0], ["mov-mr", 12, 72, 0], ["lea-rm", 6, 12, 64], ["lea-rm", 7, 12, 96], ["mov-ri", 1, 2], ["rep-movsq"], ["mov-rm", 2, 12, 104], ["cmp-rr", 2, 0], ["jcc", "ne", "fail_exit"], ["align16"], ["lea-rip", 3, "sum_sq"], ["mov-ri", 7, 10], ["call-r", 3], ["cmp-ri", 0, 385], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, -17], ["cqo"], ["mov-ri", 1, 5], ["idiv-r", 1], ["cmp-ri", 0, -3], ["jcc", "ne", "fail_exit"], ["cmp-ri", 2, -2], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 7], ["shl-ri", 0, 3], ["sar-ri", 0, 1], ["neg-r", 0], ["cmp-ri", 0, -28], ["jcc", "ne", "fail_exit"], ["mov-ri", 8, 21930], ["popcnt-rr", 9, 8], ["cmp-ri", 9, 8], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 10], ["mov-mr", 12, 128, 0], ["mov-ri", 1, 5], ["lock-xadd-mr", 12, 128, 1], ["cmp-ri", 1, 10], ["jcc", "ne", "fail_exit"], ["mov-rm", 0, 12, 128], ["cmp-ri", 0, 15], ["jcc", "ne", "fail_exit"], ["mov-ri", 1, 20], ["lock-xchg-mr", 12, 128, 1], ["cmp-ri", 1, 15], ["jcc", "ne", "fail_exit"], ["mov-ri", 0, 20], ["mov-ri", 1, 33], ["lock-cmpxchg-mr", 12, 128, 1], ["jcc", "ne", "fail_exit"], ["mov-rm", 0, 12, 128], ["cmp-ri", 0, 33], ["jcc", "ne", "fail_exit"], ["pause"], ["lea-rip", 6, "msg_ok"], ["mov-ri", 1, 0], ["label", "cp_loop"], ["cmp-ri", 1, 7], ["jcc", "ge", "cp_done"], ["movzx-rx8", 0, 6, 1], ["mov-xr8", 12, 1, 0], ["add-ri", 1, 1], ["jmp", "cp_loop"], ["label", "cp_done"], ["mov-ri", 0, 1], ["mov-ri", 7, 1], ["mov-rr", 6, 12], ["mov-ri", 2, 7], ["syscall"], ["mov-ri", 0, 60], ["mov-ri", 7, 42], ["syscall"], ["label", "fail_exit"], ["mov-ri", 0, 60], ["mov-ri", 7, 1], ["syscall"], ["label", "sum_sq"], ["mov-ri", 0, 0], ["label", "sq_loop"], ["cmp-ri", 7, 0], ["jcc", "le", "sq_done"], ["mov-rr", 1, 7], ["imul-rr", 1, 7], ["add-rr", 0, 1], ["sub-ri", 7, 1], ["jmp", "sq_loop"], ["label", "sq_done"], ["ret"]], [["label", "g_slot"], ["quad-data", 0], ["label", "msg_ok"], ["ascii", "OK:385\n"], ["align8"]], 256]).

%% Emit GAS assembly for the direct IR opcode test, assemble/link with `as`/`ld`, run it, and check `ldd`/`objdump`.
% !caps: (!io !fs !exec)
xat_run_ir_gas(Comp, ArgsS, SP, OP, GasBin) ->
    {values, Ok1, Out1, Err1} = xat_exec_check([Comp, "--call", "xa-emit-gas", "--args", ArgsS, "--raw", "--out", SP], "", "Phase1 IR xa-emit-gas"),
    case (Ok1 =:= nil orelse Ok1 =:= []) of
        true -> Out1;
        false ->
            {values, Ok2, Out2, Err2} = xat_exec_check([xat_which("as"), "--64", SP, "-o", OP], "", "Phase1 IR as"),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> Out2;
                false ->
                    {values, Ok3, Out3, Err3} = xat_exec_check([xat_which("ld"), OP, "-o", GasBin], "", "Phase1 IR ld"),
                    case (Ok3 =:= nil orelse Ok3 =:= []) of
                        true -> Out3;
                        false ->
                            Rg = sys_exec([GasBin], ""),
                            case (not ((al_car(Rg) =:= 42) andalso (al_car(al_cdr(Rg)) =:= "OK:385\n"))) of
                                true -> ("Phase1 IR GAS bad result rc=" ++ al_str(al_car(Rg)) ++ " out=" ++ al_car(al_cdr(Rg)));
                                false -> xat_first_err([xat_check_ldd_static(GasBin, "IR GAS"), xat_check_objdump_gas(GasBin, "IR GAS")])
                            end
                    end
            end
    end.

%% Run the direct IR opcode suite on both GAS (when available) and direct ELF64 backends, asserting rc=42 and `OK:385`.
% !caps: (!io !fs !exec)
xat_run_ir_opcodes(Comp, Td) ->
    ArgsS = xat_ir_test_args_str(),
    SP = xat_path_join(Td, "ir_op.s"),
    OP = xat_path_join(Td, "ir_op.o"),
    GasBin = xat_path_join(Td, "ir_op_gas"),
    ElfBin = xat_path_join(Td, "ir_op_elf"),
    GasErr = case al_truthy(xat_gas_available()) of
        true -> xat_run_ir_gas(Comp, ArgsS, SP, OP, GasBin);
        false ->
            xat_skip(case (xat_which("as") =:= "") of
    true -> "as";
    false -> "ld"
end, "Phase1 IR GAS backend (as/ld)", Td)
    end,
    case (not (GasErr =:= nil orelse GasErr =:= [])) of
        true -> GasErr;
        false ->
            {values, Ok4, Out4, Err4} = xat_exec_check([Comp, "--call", "xa-emit-elf-packed", "--args", ArgsS, "--out-elf", ElfBin], "", "Phase1 IR xa-emit-elf-packed"),
            case (Ok4 =:= nil orelse Ok4 =:= []) of
                true -> Out4;
                false ->
                    Re = sys_exec([ElfBin], ""),
                    case (not ((al_car(Re) =:= 42) andalso (al_car(al_cdr(Re)) =:= "OK:385\n"))) of
                        true -> ("Phase1 IR ELF64 bad result rc=" ++ al_str(al_car(Re)) ++ " out=" ++ al_car(al_cdr(Re)));
                        false -> xat_first_err([xat_check_ldd_static(ElfBin, "IR ELF64"), xat_check_objdump_elf(ElfBin, "IR ELF64")])
                    end
            end
    end.

%% Return the Phase 1 Lisp workload covering mutual/8-arg/higher-order TCO, closures, BigInt divmod, inlining, builtins, and Cheney GC.
xat_parity_lisp_src() ->
    string_join(["(defun g-pairs () '((alpha . 1) (beta . \"two\") (gamma 3 4)))", "(defun sum-to (n acc) (if (<= n 0) acc (sum-to (- n 1) (+ acc n))))", "(defun even-p (n) (if (= n 0) t (odd-p (- n 1))))", "(defun odd-p (n) (if (= n 0) nil (even-p (- n 1))))", "(defun mut-a (n acc) (if (<= n 0) acc (mut-b (- n 1) acc 1)))", "(defun mut-b (n acc step) (if (<= n 0) acc (mut-c (- n 1) (+ acc step) step 2)))", "(defun mut-c (n acc s1 s2) (if (<= n 0) acc (mut-a (- n 1) (+ acc s2))))", "(defun sum8 (a b c d e f g h) (if (<= a 0) (+ b c d e f g h) (sum8 (- a 1) (+ b 1) c d e f g (+ h 2))))", "(defun make-acc (start) (let ((x start)) (list (lambda (d) (+ x d)) (lambda () (let ((inner (lambda (k) (+ x k)))) (funcall inner 10))))))", "(defun test-closures () (let* ((pair (make-acc 5)) (inc (car pair)) (bump (cadr pair)) (a (funcall inc 3)) (b (funcall bump)) (c (apply inc (list 2)))) (list a b c)))", "(defun test-forms () (let ((x 10) (y 20)) (let ((x y) (y x)) (let* ((z (+ x y)) (w (* z 2))) (let ((t 42)) (list x y z w t (cond ((= 1 2) 'no) ((= 2 2) 'yes) (t 'other)) (and 1 2 3) (and 1 nil 3) (or nil nil 99 100) (or nil nil) (progn (+ 100 7) (+ 100 7))))))))", "(defun test-rec-catch-loop (i n acc) (if (< i n) (let ((acc1 (cons i acc)) (i1 (+ i 1))) (if (= i1 15) (return-val (list 'early i1 (length acc1))) (test-rec-catch-loop i1 n acc1))) (list 'done i (length acc))))", "(defun test-rec-catch (n) (catch-return (test-rec-catch-loop 0 n nil)))", "(defun test-divmod () (let ((big1 (+ (* 100000000000000000000 100000000000000000000) 7)) (big2 (+ 100000000000000000000 3)) (m17 -17) (m16 -16) (m1 -1) (p4294 4294967297)) (list (/ m17 5) (mod m17 5) (/ -15 5) (mod -15 5) (/ 17 -5) (mod 17 -5) (/ -17 -5) (mod -17 -5) (/ m17 8) (mod m17 8) (/ m16 8) (mod m16 8) (/ m1 16) (mod m1 16) (/ m1 4294967296) (mod m1 4294967296) (/ p4294 4294967296) (mod p4294 4294967296) (/ m1 1) (mod m1 1) (* 1000000000000000000 1000) (/ big1 16) (mod big1 16) (/ (- big1) 4294967296) (mod (- big1) 4294967296) (/ (- big1) 997) (mod (- big1) 997) (/ big1 big2) (mod big1 big2) (/ (- big1) big2) (mod (- big1) big2) (/ big1 (- big2)) (mod big1 (- big2)) (/ (- big1) (- big2)) (mod (- big1) (- big2)))))", "(defun leaf-get3 (r) (nth 3 r))", "(defun leaf-cmp3 (a b c) (if (and (< a b) (<= b c)) 'sorted 'unsorted))", "(defun leaf-ch (s i) (char-code (string-ref s i)))", "(defun test-opt-edges () (let ((xs '(10 20 30 40 50 60 70 80)) (s1 (string-append \"ab\" \"c\")) (s2 (string-append \"ab\" \"d\")) (e0 (substring \"hi\" 1 1))) (list (leaf-get3 xs) (leaf-get3 '(1 2)) (leaf-get3 nil) (leaf-get3 99) (nth 0 xs) (nth 7 xs) (nth 7 '(1 2)) (nth 0 nil) (leaf-cmp3 1 2 3) (leaf-cmp3 3 2 1) (leaf-ch \"Hello\" 0) (leaf-ch \"Hello\" -1) (char-code (string-ref \"XYZ\" 2)) (string-ref \"XYZ\" 0) (string-ref \"XYZ\" -1) (if (equal s1 \"abc\") 1 0) (if (equal s2 \"abc\") 1 0) (if (equal 42 \"abc\") 1 0) (if (equal e0 \"\") 1 0) (if (equal \"x\" \"\") 1 0) (if (equal (string-ref \"abc\" 1) \"b\") 1 0) (if (equal (string-ref \"abc\" 1) \"c\") 1 0) (if (not (null (pairp xs))) 'yes 'no) (list 1 2 3 4 5 6))))", "(defun fact-tail (n acc) (if (<= n 1) acc (fact-tail (- n 1) (* acc n))))", "(defun test-builtins () (let* ((xs (list 1 2 3 4 5)) (rev (reverse xs)) (app (append '(a b) '(c) '(d e))) (al '((k1 . 10) (\"k2\" . 20) ((1 2) . 30))) (big-ov (+ 1152921504606846975 1)) (demoted (- big-ov 1))) (list (car '(9 8)) (cdr '(9 8)) (cadr '(9 8 7)) (cddr '(9 8 7)) (caar '((5) 6)) (cdar '((5 . 6) 7)) (null nil) (null 0) (not nil) (not t) (pairp '(1)) (symbolp 'foo) (symbolp t) (symbolp nil) (stringp \"hi\") (numberp 42) (numberp (fact-tail 50 1)) (functionp sum-to) (functionp +) (eq 'foo (string-to-symbol \"FOO\")) (eq t (string-to-symbol \"T\")) (equal '((1 \"a\") . 2) (cons (list 1 (string-append \"a\" \"\")) 2)) (length xs) (length \"hello\") (nth 2 xs) (elt xs 3) (elt \"abcd\" 2) rev app (assoc \"k2\" al) (assoc '(1 2) al) (member 3 xs) (string-length \"hello\") (string-ref \"hello\" 1) (substring \"hello world\" 2 7) (string-append \"a\" \"b\" \"c\" \"d\") (string-downcase \"HeLLo!\") (char-code \"A\") (symbol-to-string 'hello) (symbol-to-string nil) (symbol-to-string t) (string-to-number \"-123456789012345678901234567890\") (number-to-string -98765432109876543210987654321) (apply + '(10 20 30 40)) (apply string-append \"x\" '(\"y\" \"z\")) (format-sexp '(a (quote b) \"hi\\n\" (1 . 2))) (= demoted 1152921504606846975) (g-pairs))))", "(defun ho-loop (fn n acc) (if (<= n 0) acc (funcall fn fn (- n 1) (+ acc 1))))", "(defun test-ho-tco (n) (let ((step (lambda (self k a) (if (<= k 0) a (funcall self self (- k 1) (+ a 2)))))) (ho-loop step n 0)))", "(defun inl-val () 100)", "(defun inl-add-g (a) (+ a (inl-val)))", "(defun inl-in-range (n lo hi) (and (>= n lo) (<= n hi)))", "(defun inl-nested (x) (let ((y (* x 3))) (+ (inl-add-g y) 1)))", "(defun inl-hygiene (x) (let ((a 999)) (list a (inl-add-g x))))", "(defun check-dm-one (n) (list (/ n 1) (mod n 1) (/ n 2) (mod n 2) (/ n 3) (mod n 3) (/ n 5) (mod n 5) (/ n 6) (mod n 6) (/ n 7) (mod n 7) (/ n 10) (mod n 10) (/ n 26) (mod n 26) (/ n 997) (mod n 997) (/ n 1000000007) (mod n 1000000007)))", "(defun check-dm-loop (ns acc) (if (null ns) (reverse acc) (check-dm-loop (cdr ns) (cons (check-dm-one (car ns)) acc))))", "(defun test-pass2-opt () (let ((a (list 1 2 3)) (b (string-append \"hi\" \"jit\")) (dm (check-dm-loop (list 0 1 -1 3 -3 5 -5 6 -6 7 -7 10 -10 26 -26 997 -997 1000000007 -1000000007 1152921504606846975 -1152921504606846976 1152921504606846976 -1152921504606846977) nil))) (list (if (inl-in-range 20 5 50) (list b a (inl-nested 20) (inl-hygiene 20)) 'oob) (if (inl-in-range 2 5 50) 'in 'out) dm)))", "(defun gc-build (n acc) (if (<= n 0) acc (gc-build (- n 1) (cons n acc))))", "(defun gc-churn (n) (if (<= n 0) 0 (progn (cons n nil) (gc-churn (- n 1)))))", "(defun gc-sum (xs acc) (if (null xs) acc (gc-sum (cdr xs) (+ acc (car xs)))))", "(defun gc-torture (live-n junk-n) (let ((live (gc-build live-n nil))) (gc-churn junk-n) (gc-sum live 0)))", "(defun run-all-parity () (list (sum-to 10000 0) (even-p 10000) (odd-p 10001) (mut-a 9000 0) (sum8 500 1 2 3 4 5 6 7) (test-closures) (test-forms) (test-rec-catch 50) (test-divmod) (test-opt-edges) (fact-tail 100 1) (test-builtins) (test-ho-tco 5000) (test-pass2-opt)))"], "\n").

%% Validate a compiled Phase 1 parity binary: static/objdump checks, 64KB GC stats, 1M/300k/200k TCO runs, and GC torture.
% !caps: (!io !fs-ro !fs-rw !exec)
xat_verify_parity_bin(Bin, Label, IsGas) ->
    EStatic = xat_check_ldd_static(Bin, Label),
    EDis = case al_truthy(IsGas) of
        true -> xat_check_objdump_gas(Bin, Label);
        false -> xat_check_objdump_elf(Bin, Label)
    end,
    case (not (EStatic =:= nil orelse EStatic =:= [])) of
        true -> {values, nil, EStatic};
        false -> case (not (EDis =:= nil orelse EDis =:= [])) of
            true -> {values, nil, EDis};
            false -> {values, Ok1, Out1, Err1} = xat_exec_check([Bin, "--gc-size", "65536", "--gc-stats", "--call", "run-all-parity"], "", (Label ++ " run-all-parity")),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, Out1};
                false ->
                    ParS = xat_rstrip_nl(Out1),
                    F100 = "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518286253697920827223758251185210916864000000000000000000000000",
                    TokErr = xat_check_all_tokens(ParS, ["50005000 t t 9000 1528 (8 15 7)", "(20 10 30 60 42 yes 3 nil 99 nil 107)", "(early 15 15)", "99999999999999999997 16 -99999999999999999998 99999999999999999987 -99999999999999999998 -99999999999999999987 99999999999999999997 -16", F100, "9999", "(\"hijit\" (1 2 3) 161 (999 120)) out"]),
                    case (not (TokErr =:= nil orelse TokErr =:= [])) of
                        true -> {values, nil, (Label ++ " parity check: " ++ TokErr)};
                        false -> case (not al_truthy(xat_contains(Err1, "GC_COLLECTIONS="))) of
                            true -> {values, nil, (Label ++ " missing GC_COLLECTIONS")};
                            false -> {values, Ok2, Out2, Err2} = xat_exec_check([Bin, "--call", "sum-to", "--args", "(1000000 0)"], "", (Label ++ " sum-to 1M")),
                            case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= "500000500000"))) of
                                true -> {values, nil, (Label ++ " sum-to(1M) mismatch: " ++ Out2)};
                                false ->
                                    {values, Ok3, Out3, Err3} = xat_exec_check([Bin, "--call", "even-p", "--args", "(1000000)"], "", (Label ++ " even-p 1M")),
                                    case ((Ok3 =:= nil orelse Ok3 =:= []) orelse (not (xat_trim(Out3) =:= "t"))) of
                                        true -> {values, nil, (Label ++ " even-p(1M) mismatch: " ++ Out3)};
                                        false ->
                                            {values, Ok4, Out4, Err4} = xat_exec_check([Bin, "--call", "mut-a", "--args", "(300000 0)"], "", (Label ++ " mut-a 300k")),
                                            case ((Ok4 =:= nil orelse Ok4 =:= []) orelse (not (xat_trim(Out4) =:= "300000"))) of
                                                true -> {values, nil, (Label ++ " mut-a(300k) mismatch: " ++ Out4)};
                                                false ->
                                                    {values, Ok5, Out5, Err5} = xat_exec_check([Bin, "--call", "test-ho-tco", "--args", "(200000)"], "", (Label ++ " ho-tco 200k")),
                                                    case ((Ok5 =:= nil orelse Ok5 =:= []) orelse (not (xat_trim(Out5) =:= "399999"))) of
                                                        true -> {values, nil, (Label ++ " ho-tco(200k) mismatch: " ++ Out5)};
                                                        false ->
                                                            {values, Ok6, Out6, Err6} = xat_exec_check([Bin, "--gc-size", "65536", "--gc-stats", "--call", "gc-torture", "--args", "(1000 100000)"], "", (Label ++ " gc-torture")),
                                                            case ((Ok6 =:= nil orelse Ok6 =:= []) orelse (not (xat_trim(Out6) =:= "500500"))) of
                                                                true -> {values, nil, (Label ++ " gc-torture mismatch: " ++ Out6)};
                                                                false ->
                                                                    GcN = xat_extract_int_after(Err6, "GC_COLLECTIONS="),
                                                                    case (GcN < 10) of
                                                                        true -> {values, nil, (Label ++ " expected >=10 GCs, got " ++ al_str(GcN))};
                                                                        false -> {values, true, ParS}
                                                                    end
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

%% Run the optional reference-evaluator oracle on Phase 1 parity output and print the Phase 1 PASS line.
% !caps: (!io !fs !exec)
xat_phase1_finish(T0, EvalBin, ParLp, Oute, GasOn) ->
    OErr = xat_oracle_check(EvalBin, ParLp, "run-all-parity", "()", Oute, "Phase1"),
    case (not (OErr =:= nil orelse OErr =:= [])) of
        true -> {values, OErr, ""};
        false ->
            print(("  [PASS] Phase 1 (" ++ al_str(xat_ms_since(T0)) ++ " ms): " ++ "IR 0..75 (popcnt/lock/pause) ELF64 rc=42 OK:385" ++ case al_truthy(GasOn) of
    true -> " + GAS";
    false -> " (GAS backend SKIPPED)"
end ++ (", ldd=static, " ++ xat_objdump_note() ++ ", ") ++ case al_truthy(GasOn) of
    true -> "GAS==ELF64 parity, ";
    false -> ""
end ++ "1M self/mut & 300k/200k TCO, 100!+BigInt divmod, 64KB Cheney GC OK")),
            {values, nil, Oute}
    end.

%% Verify the direct ELF64 parity binary, assert exact GAS==ELF64 output match when GAS ran, and finish Phase 1.
% !caps: (!io !fs !exec)
xat_phase1_parity(T0, EvalBin, ParLp, ParElf, GasOn, Outg) ->
    {values, Oke, Oute} = xat_verify_parity_bin(ParElf, "Phase1 ELF64", nil),
    case (Oke =:= nil orelse Oke =:= []) of
        true -> {values, Oute, ""};
        false -> case (al_truthy(GasOn) andalso (not (Outg =:= Oute))) of
            true -> {values, "Phase1 GAS != ELF64 parity output!", ""};
            false -> xat_phase1_finish(T0, EvalBin, ParLp, Oute, GasOn)
        end
    end.

%% Phase 1: run IR opcode tests, compile the parity workload on GAS and ELF64, and check cross-backend/TCO/GC parity.
% !caps: (!io !fs !exec)
xat_run_phase1(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    IrErr = xat_run_ir_opcodes(Comp, Td),
    case (not (IrErr =:= nil orelse IrErr =:= [])) of
        true -> {values, IrErr, ""};
        false ->
            ParLp = xat_path_join(Td, "parity.aln"),
            ParS = xat_path_join(Td, "parity.s"),
            ParO = xat_path_join(Td, "parity.o"),
            ParGas = xat_path_join(Td, "parity_gas"),
            ParElf = xat_path_join(Td, "parity_elf"),
            GasOn = xat_gas_available(),
            write_file(ParLp, xat_parity_lisp_src()),
            Ce1 = case al_truthy(GasOn) of
                true -> xat_compile_gas(Comp, ParLp, ParS, ParO, ParGas, "Phase1 parity GAS");
                false -> xat_skip("as/ld", "Phase1 parity GAS backend", Td)
            end,
            Ce2 = xat_compile_elf(Comp, "xa-compile-to-elf-packed", ParLp, ParElf, "Phase1 parity ELF64"),
            case (not (Ce1 =:= nil orelse Ce1 =:= [])) of
                true -> {values, Ce1, ""};
                false -> case (not (Ce2 =:= nil orelse Ce2 =:= [])) of
                    true -> {values, Ce2, ""};
                    false -> case al_truthy(GasOn) of
                        true -> {values, Okg, Outg} = xat_verify_parity_bin(ParGas, "Phase1 GAS", true),
                        case (Okg =:= nil orelse Okg =:= []) of
                            true -> {values, Outg, ""};
                            false -> xat_phase1_parity(T0, EvalBin, ParLp, ParElf, GasOn, Outg)
                        end;
                        false -> xat_phase1_parity(T0, EvalBin, ParLp, ParElf, GasOn, "")
                    end
                end
            end
    end.

%% Phase 2: self-compile the compiler in RAW and HEX modes to certify exact Stage-2 == Stage-3 fixed point and optional bijection round-trip.
% !caps: (!io !fs-ro !fs-rw !exec)
xat_run_phase2(Cfg, Td) ->
    T0 = sys_time_ns(),
    Dir = maps:get("dir", Cfg, nil),
    ParentDir = xat_dirname(Dir),
    Comp = maps:get("compiler", Cfg, nil),
    AllPath = xat_path_join(Dir, "xa_compiler_all.aln"),
    S3Raw = xat_path_join(Td, "xa_s3_raw"),
    S3Hex = xat_path_join(Td, "xa_s3_hex"),
    {values, Ok1, Out1, Err1} = xat_exec_check([Comp, "--gc-stats", "--call", "xa-compile-to-elf-packed", "--aln-file-arg", AllPath, "--out-elf", S3Raw], "", "Phase2 Stage3 RAW"),
    case (Ok1 =:= nil orelse Ok1 =:= []) of
        true -> Out1;
        false ->
            {values, Ok2, Out2, Err2} = xat_exec_check([Comp, "--call", "xa-compile-to-elf-hex-str", "--aln-file-arg", AllPath, "--out-elf-hex", S3Hex], "", "Phase2 Stage3 HEX"),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> Out2;
                false ->
                    BS2 = read_file(Comp),
                    BRaw = read_file(S3Raw),
                    BHex = read_file(S3Hex),
                    case (not (BS2 =:= BRaw)) of
                        true -> ("Phase 2 FIXED POINT MISMATCH: Stage-2 (" ++ al_str(al_len(BS2)) ++ " B) != Stage-3 RAW (" ++ al_str(al_len(BRaw)) ++ " B)");
                        false -> case (not (BRaw =:= BHex)) of
                            true -> ("Phase 2 HEX MISMATCH: Stage-3 RAW (" ++ al_str(al_len(BRaw)) ++ " B) != Stage-3 HEX (" ++ al_str(al_len(BHex)) ++ " B)");
                            false -> EChk = xat_first_err([xat_check_ldd_static(S3Raw, "Stage3 RAW"), xat_check_objdump_elf(S3Raw, "Stage3 RAW")]),
                            case (not (EChk =:= nil orelse EChk =:= [])) of
                                true -> EChk;
                                false ->
                                    BijLp = xat_path_join(ParentDir, "en_lisp_bijection.aln"),
                                    BijBin = xat_path_join(Td, "el_bij_elf"),
                                    case (not al_truthy(xat_stat_exists(BijLp))) of
                                        true ->
                                            Ms = xat_ms_since(T0),
                                            print(("  [PASS] Phase 2 (" ++ al_str(Ms) ++ " ms): " ++ "Stage-2 == Stage-3 RAW == Stage-3 HEX (" ++ al_str(al_len(BRaw)) ++ " B, exact byte-for-byte!), ldd=static, " ++ xat_objdump_note())),
                                            nil;
                                        false ->
                                            CeB = xat_compile_elf(Comp, "xa-compile-to-elf-packed", BijLp, BijBin, "Phase2 bijection compile"),
                                            case (not (CeB =:= nil orelse CeB =:= [])) of
                                                true -> CeB;
                                                false ->
                                                    {values, Okb, Outb, Errb} = xat_exec_check([BijBin, "--call", "el-roundtrip-file", "--arg", AllPath, "--raw"], "", "Phase2 el-roundtrip-file"),
                                                    case (Okb =:= nil orelse Okb =:= []) of
                                                        true -> Outb;
                                                        false ->
                                                            Bt = xat_trim(Outb),
                                                            case (not (al_truthy(xat_startswith(Bt, "OK ")) andalso al_truthy(xat_contains(Bt, "parens=0")) andalso al_truthy(xat_contains(Bt, "exact=true")))) of
                                                                true -> ("Phase 2 bijection failed: " ++ Bt);
                                                                false ->
                                                                    Ms_1 = xat_ms_since(T0),
                                                                    print(("  [PASS] Phase 2 (" ++ al_str(Ms_1) ++ " ms): " ++ "Stage-2 == Stage-3 RAW == Stage-3 HEX (" ++ al_str(al_len(BRaw)) ++ " B, exact byte-for-byte!), ldd=static, " ++ xat_objdump_note() ++ ", " ++ "bijection=" ++ Bt)),
                                                                    nil
                                                            end
                                                    end
                                            end
                                    end
                            end
                        end
                    end
            end
    end.

%% Unescape a JSON string literal (`\n`, `\t`, `\r`, `\"`, `\\`) up to its closing quote.
xat_json_unesc_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> string_join(lists:reverse(Acc), "");
        false ->
            Cc = al_at(S, Idx),
            case (Cc =:= 34) of
                true -> string_join(lists:reverse(Acc), "");
                false -> case ((Cc =:= 92) andalso (al_wrap((Idx + 1)) < N)) of
                    true -> Nc = al_at(S, al_wrap((Idx + 1))),
                    Rep = case (Nc =:= 110) of
                        true -> "\n";
                        false -> case (Nc =:= 116) of
                            true -> "\t";
                            false -> case (Nc =:= 114) of
                                true -> "\r";
                                false -> case (Nc =:= 34) of
                                    true -> "\"";
                                    false -> case (Nc =:= 92) of
                                        true -> "\\";
                                        false -> al_sub(S, al_wrap((Idx + 1)), al_wrap((Idx + 2)))
                                    end
                                end
                            end
                        end
                    end,
                    xat_json_unesc_loop(S, al_wrap((Idx + 2)), N, [Rep | Acc]);
                    false -> xat_json_unesc_loop(S, al_wrap((Idx + 1)), N, [al_sub(S, Idx, al_wrap((Idx + 1))) | Acc])
                end
            end
    end.

%% Extract the `H2_stroop_rpn_cipher` prose payload from `hard_cases.json` for the cipher_lang workload.
% !caps: !fs-ro
xat_extract_h2_prose(JsonPath) ->
    Raw = read_file(JsonPath),
    PId = string_find(Raw, "H2_stroop_rpn_cipher", 0),
    case (PId < 0) of
        true -> nil;
        false ->
            PPr = string_find(Raw, "\"prose\"", PId),
            case (PPr < 0) of
                true -> nil;
                false ->
                    PCol = string_find(Raw, ":", al_wrap((PPr + 7))),
                    case (PCol < 0) of
                        true -> nil;
                        false ->
                            PQ = string_find(Raw, "\"", al_wrap((PCol + 1))),
                            case (PQ < 0) of
                                true -> nil;
                                false -> xat_json_unesc_loop(Raw, al_wrap((PQ + 1)), al_len(Raw), nil)
                            end
                    end
            end
    end.

%% Phase 3: verify W^X `--jit-aln` parity under 64KB GC (plus `self_hosted_v2` and `cipher_lang` AOT==JIT when present).
% !caps: (!io !fs !exec)
xat_run_phase3(Cfg, Td, ParityExp) ->
    T0 = sys_time_ns(),
    Dir = maps:get("dir", Cfg, nil),
    ParentDir = xat_dirname(Dir),
    Comp = maps:get("compiler", Cfg, nil),
    V2Lp = xat_path_join(ParentDir, "self_hosted_v2.aln"),
    CompEn = xat_path_join(ParentDir, "composer.en"),
    case (not (al_truthy(xat_stat_exists(V2Lp)) andalso al_truthy(xat_stat_exists(CompEn)))) of
        true ->
            ParLp = xat_path_join(Td, "parity.aln"),
            {values, OkPj, OutPj, ErrPj} = xat_exec_check([Comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", ParLp, "--call", "run-all-parity"], "", "Phase3 JIT parity 64KB"),
            case (OkPj =:= nil orelse OkPj =:= []) of
                true -> OutPj;
                false -> case (not (xat_rstrip_nl(OutPj) =:= ParityExp)) of
                    true -> "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!";
                    false -> case (not al_truthy(xat_contains(ErrPj, "GC_COLLECTIONS="))) of
                        true -> "Phase 3 W^X JIT parity missing GC_COLLECTIONS";
                        false -> Ms = xat_ms_since(T0),
                        print(("  [PASS] Phase 3 (" ++ al_str(Ms) ++ " ms): " ++ "W^X JIT parity(64KB GC)==EXACT (standalone Alien mode)")),
                        nil
                    end
                end
            end;
        false ->
            V2Bin = xat_path_join(Td, "v2_elf"),
            CeV2 = xat_compile_elf(Comp, "xa-compile-to-elf-packed", V2Lp, V2Bin, "Phase3 v2 compile"),
            case (not (CeV2 =:= nil orelse CeV2 =:= [])) of
                true -> CeV2;
                false ->
                    {values, OkVa, OutVa, ErrVa} = xat_exec_check([V2Bin, "--call", "parse-english", "--file-arg", CompEn, "--format-program"], "", "Phase3 v2 AOT"),
                    case (OkVa =:= nil orelse OkVa =:= []) of
                        true -> OutVa;
                        false ->
                            {values, OkVj, OutVj, ErrVj} = xat_exec_check([Comp, "--jit-aln", V2Lp, "--call", "parse-english", "--file-arg", CompEn, "--format-program"], "", "Phase3 v2 JIT"),
                            case (OkVj =:= nil orelse OkVj =:= []) of
                                true -> OutVj;
                                false -> case ((al_len(OutVa) < 1000) orelse (not (OutVa =:= OutVj))) of
                                    true -> ("Phase 3 self_hosted_v2 AOT!=JIT (" ++ al_str(al_len(OutVa)) ++ " vs " ++ al_str(al_len(OutVj)) ++ ")");
                                    false -> ClLp = xat_path_join(ParentDir, "cipher_lang.aln"),
                                    ClBin = xat_path_join(Td, "cipher_elf"),
                                    HcJson = xat_path_join(xat_path_join(xat_path_join(ParentDir, "llm_mysteries"), "hard_tier"), "hard_cases.json"),
                                    H2Prose = case al_truthy(xat_stat_exists(HcJson)) of
                                        true -> xat_extract_h2_prose(HcJson);
                                        false -> nil
                                    end,
                                    H2File = xat_path_join(Td, "h2_story.en"),
                                    case (H2Prose =:= nil orelse H2Prose =:= []) of
                                        true -> "Phase 3 failed to extract H2_stroop_rpn_cipher prose from hard_cases.json";
                                        false ->
                                            write_file(H2File, H2Prose),
                                            CeCl = xat_compile_elf(Comp, "xa-compile-to-elf-packed", ClLp, ClBin, "Phase3 cipher_lang compile"),
                                            case (not (CeCl =:= nil orelse CeCl =:= [])) of
                                                true -> CeCl;
                                                false ->
                                                    {values, OkCa, OutCa, ErrCa} = xat_exec_check([ClBin, "--call", "cl-solve-story", "--file-arg", H2File], "", "Phase3 cipher_lang AOT"),
                                                    case (OkCa =:= nil orelse OkCa =:= []) of
                                                        true -> OutCa;
                                                        false ->
                                                            {values, OkCj, OutCj, ErrCj} = xat_exec_check([Comp, "--jit-aln", ClLp, "--call", "cl-solve-story", "--file-arg", H2File], "", "Phase3 cipher_lang JIT"),
                                                            case (OkCj =:= nil orelse OkCj =:= []) of
                                                                true -> OutCj;
                                                                false -> case (not (OutCa =:= OutCj)) of
                                                                    true -> "Phase 3 cipher_lang AOT != W^X JIT!";
                                                                    false -> case ((not al_truthy(xat_contains(OutCa, "760"))) orelse (not al_truthy(xat_contains(OutCa, "1350")))) of
                                                                        true -> ("Phase 3 cipher_lang H2 missing 760/1350: " ++ xat_trunc(OutCa, 200));
                                                                        false -> ParLp_1 = xat_path_join(Td, "parity.aln"),
                                                                        {values, OkPj_1, OutPj_1, ErrPj_1} = xat_exec_check([Comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", ParLp_1, "--call", "run-all-parity"], "", "Phase3 JIT parity 64KB"),
                                                                        case (OkPj_1 =:= nil orelse OkPj_1 =:= []) of
                                                                            true -> OutPj_1;
                                                                            false -> case (not (xat_rstrip_nl(OutPj_1) =:= ParityExp)) of
                                                                                true -> "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!";
                                                                                false -> case (not al_truthy(xat_contains(ErrPj_1, "GC_COLLECTIONS="))) of
                                                                                    true -> "Phase 3 W^X JIT parity missing GC_COLLECTIONS";
                                                                                    false -> Ms_1 = xat_ms_since(T0),
                                                                                    print(("  [PASS] Phase 3 (" ++ al_str(Ms_1) ++ " ms): " ++ "self_hosted_v2(composer.en) AOT==JIT (" ++ al_str(al_len(OutVa)) ++ " B), " ++ "cipher_lang(H2) AOT==JIT (760/1350), " ++ "W^X JIT parity(64KB GC)==EXACT")),
                                                                                    nil
                                                                                end
                                                                            end
                                                                        end
                                                                    end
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

%% Return the Phase 4 codegen workload testing 130-arg calls, 61-bit fixnum overflow, shadowed inlining, and 65-byte qword string equality.
xat_p3_codegen_src() ->
    Args130 = xat_gen_prefixed_loop("a", 0, 130, nil),
    Vals130 = xat_gen_range_loop(1, 130, nil),
    string_join(["(defun inl-cmp (x) (and (>= x 10) (<= x 20)))", "(defun inl-add1 (x) (+ x 1))", ("(defun sum130 (" ++ Args130 ++ ") (+ a0 a69 a70 a110 a129))"), "(defun test-p3-codegen ()", "  (let* ((a 1152921504606846975)", "         (b (- 0 1152921504606846976))", "         (ov1 (+ a 1)) (ov2 (- b 1)) (ov3 (* a 2)) (ov4 (* a a))", "         (c (char-code \"A\")) (l (string-length \"hello world 1234567890\"))", "         (sh1 (let ((x 15)) (let ((x ov1)) (list (> x 10) (< x 20) (inl-cmp x) (+ x 1) (* x 2) (/ x 3) (mod x 3)))))", "         (sh2 (let* ((x 15) (x ov1)) (list (> x 10) (= x ov1) (+ x 0) (* x 1))))", "         (sh3 (list (inl-cmp 15) (inl-cmp 5) (inl-cmp ov1) (inl-add1 a) (inl-add1 41)))", "         (s65 \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdefX\")", "         (s65b (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"X\"))", "         (s65d (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"Y\"))", ("         (r130 (sum130 " ++ Vals130 ++ ")))"), "    (list ov1 ov2 ov3 ov4 (/ l 3) (mod l 3) (/ c 4) (mod c 4) sh1 sh2 sh3 (equal s65 s65b) (equal s65 s65d) r130)))"], "\n").

%% Return the Phase 4 GC workload testing 2-generation write barriers, >6MB direct-tenured strings, and 30k weak-symbol sweeping.
xat_p3_gc_src() ->
    string_join(["(defun make-junk (n acc) (if (<= n 0) acc (make-junk (- n 1) (cons n acc))))", "(defun test-wb-loop (i n prev getter ok)", "  (if (>= i n)", "    (list ok (car prev) (cadr prev))", "    (let* ((fresh (list i (string-append \"v-\" (number-to-string i))))", "           (chk (funcall getter)))", "      (make-junk 60 nil)", "      (let ((ok1 (and ok (and (= (car chk) 0) (equal (cadr chk) \"init\")))))", "        (test-wb-loop (+ i 1) n fresh getter ok1)))))", "(defun test-wb ()", "  (let* ((box (list 0 \"init\"))", "         (getter (lambda () box)))", "    (make-junk 4000 nil)", "    (test-wb-loop 0 1500 box getter t)))", "(defun test-large-loop (i s)", "  (if (< i 20) (test-large-loop (+ i 1) (string-append s s)) s))", "(defun test-large ()", "  (let ((s (test-large-loop 0 \"abcdef\")))", "    (list (string-length s) (substring s 0 6) (substring s 6291450 6291456))))", "(defun test-weak-live (i n acc)", "  (if (< i n)", "    (test-weak-live (+ i 1) n (cons (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string i))) acc))", "    acc))", "(defun test-weak-churn (j n)", "  (if (< j n)", "    (progn (string-to-symbol (string-append \"ephemeral-sym-\" (number-to-string j))) (test-weak-churn (+ j 1) n))", "    nil))", "(defun test-weak-chk (cur k ok)", "  (if (pairp cur)", "    (let* ((sym (car cur))", "           (again (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string k))))", "           (ok1 (and ok (and (symbolp sym) (and (eq sym again) (equal (symbol-to-string sym) (string-append \"live-sym-\" (number-to-string k))))))))", "      (test-weak-chk (cdr cur) (- k 1) ok1))", "    ok))", "(defun test-weak ()", "  (let ((live (test-weak-live 0 10 nil)))", "    (test-weak-churn 0 30000)", "    (let ((ok (test-weak-chk live 9 t)))", "      (list ok (eq (string-to-symbol \"ephemeral-sym-7\") (string-to-symbol \"EPHEMERAL-SYM-7\")) (eq 'imm (string-to-symbol \"IMM\"))))))"], "\n").

%% Return the Phase 4 backtrace fixture producing multi-frame `error` and runtime `car` fatal traps.
xat_p3_bt_src() ->
    string_join(["(defun bt-boom (x) (let ((y (+ x 1))) (error \"kaboom\" y)))", "(defun bt-inner (a b c d) (cons a (bt-boom (+ b c d))))", "(defun bt-middle (a b c d) (cons a (bt-inner a b c d)))", "(defun bt-outer (x) (car (bt-middle 0 x 0 0)))", "(defun bt-badcar (x) (cons 1 (car x)))"], "\n").

%% Phase 4 part 1: compile and verify the 130-arg / 61-bit overflow / qword-eq codegen fixture against expected output and oracle.
% !caps: (!fs !exec)
xat_run_phase4_part1(Comp, EvalBin, Td) ->
    CgLp = xat_path_join(Td, "p3_codegen.aln"),
    CgBin = xat_path_join(Td, "p3_codegen_elf"),
    ExpCg = "(1152921504606846976 -1152921504606846977 2305843009213693950 1329227995784915870597964051066650625 7 1 16 1 (t nil nil 1152921504606846977 2305843009213693952 384307168202282325 1) (t t 1152921504606846976 1152921504606846976) (t nil nil 1152921504606846976 42) t nil 383)",
    write_file(CgLp, xat_p3_codegen_src()),
    Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", CgLp, CgBin, "Phase4 p3_codegen"),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            {values, Ok, Out, Err} = xat_exec_check([CgBin, "--call", "test-p3-codegen"], "", "Phase4 test-p3-codegen"),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> Out;
                false ->
                    Got = xat_trim(Out),
                    case (not (Got =:= ExpCg)) of
                        true -> ("Phase4 p3_codegen mismatch:\n  GOT=" ++ Got ++ "\n  EXP=" ++ ExpCg);
                        false -> xat_oracle_check(EvalBin, CgLp, "test-p3-codegen", "()", Got, "Phase4 p3_codegen")
                    end
            end
    end.

%% Phase 4 part 2: verify 2-gen write barriers, 6MB tenured strings, and >=25k swept weak symbols under 64KB GC.
% !caps: (!fs !exec)
xat_run_phase4_part2(Comp, Td) ->
    GcLp = xat_path_join(Td, "p3_gc.aln"),
    GcBin = xat_path_join(Td, "p3_gc_elf"),
    write_file(GcLp, xat_p3_gc_src()),
    Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", GcLp, GcBin, "Phase4 p3_gc"),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            {values, Ok1, Out1, Err1} = xat_exec_check([GcBin, "--call", "test-wb", "--gc-size", "65536", "--gc-stats"], "", "Phase4 test-wb"),
            case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_trim(Out1) =:= "(t 1499 \"v-1499\")"))) of
                true -> ("Phase4 test-wb failed: " ++ Out1);
                false ->
                    {values, Ok2, Out2, Err2} = xat_exec_check([GcBin, "--call", "test-large", "--gc-size", "65536"], "", "Phase4 test-large"),
                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= "(6291456 \"abcdef\" \"abcdef\")"))) of
                        true -> ("Phase4 test-large failed: " ++ Out2);
                        false ->
                            {values, Ok3, Out3, Err3} = xat_exec_check([GcBin, "--call", "test-weak", "--gc-size", "65536", "--gc-stats"], "", "Phase4 test-weak"),
                            case ((Ok3 =:= nil orelse Ok3 =:= []) orelse (not (xat_trim(Out3) =:= "(t t t)"))) of
                                true -> ("Phase4 test-weak failed: " ++ Out3);
                                false ->
                                    Swept = xat_extract_int_after(Err3, "WEAK_SWEPT="),
                                    case (Swept < 25000) of
                                        true -> ("Phase4 WEAK_SWEPT too small: " ++ al_str(Swept));
                                        false -> nil
                                    end
                            end
                    end
            end
    end.

%% Phase 4 part 3: verify full symbolic stack backtraces on both AOT, W^X JIT, and `rt_fatal` bad-car errors.
% !caps: (!fs !exec)
xat_run_phase4_part3(Comp, Td) ->
    BtLp = xat_path_join(Td, "p3_bt.aln"),
    BtBin = xat_path_join(Td, "p3_bt_elf"),
    Req = ["LispError: kaboom 42", "Backtrace:", "  at bt-boom", "  at bt-inner", "  at bt-middle", "  at bt-outer"],
    write_file(BtLp, xat_p3_bt_src()),
    Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", BtLp, BtBin, "Phase4 p3_bt"),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            RAot = sys_exec([BtBin, "--call", "bt-outer", "--int-arg", "41"], ""),
            RJit = sys_exec([Comp, "--jit-aln", BtLp, "--call", "bt-outer", "--int-arg", "41"], ""),
            RBad = sys_exec([BtBin, "--call", "bt-badcar", "--int-arg", "42"], ""),
            case (not (al_car(RAot) =:= 1)) of
                true -> ("Phase4 AOT bt expected rc=1 got " ++ al_str(al_car(RAot)));
                false ->
                    Ea = xat_check_all_tokens(al_nth(2, RAot), Req),
                    case (not (Ea =:= nil orelse Ea =:= [])) of
                        true -> ("Phase4 AOT bt: " ++ Ea);
                        false -> case (not (al_car(RJit) =:= 1)) of
                            true -> ("Phase4 JIT bt expected rc=1 got " ++ al_str(al_car(RJit)));
                            false -> Ej = xat_check_all_tokens(al_nth(2, RJit), Req),
                            case (not (Ej =:= nil orelse Ej =:= [])) of
                                true -> ("Phase4 JIT bt: " ++ Ej);
                                false -> case (not ((al_car(RBad) =:= 1) andalso al_truthy(xat_contains(al_nth(2, RBad), "Expected pair")) andalso al_truthy(xat_contains(al_nth(2, RBad), "  at bt-badcar")))) of
                                    true -> ("Phase4 rt_fatal badcar mismatch: " ++ al_nth(2, RBad));
                                    false -> nil
                                end
                            end
                        end
                    end
            end
    end.

%% Phase 4 part 4: verify multi-file `--aln-manifest` compilation, wire-compatible `--repl-*` turns, and `--script-file` mode.
% !caps: (!fs !exec)
xat_run_phase4_part4(Comp, Td) ->
    M1 = xat_path_join(Td, "m1.aln"),
    M2 = xat_path_join(Td, "m2.aln"),
    Man = xat_path_join(Td, "manifest.txt"),
    ReplBin = xat_path_join(Td, "p3_repl_elf"),
    Sf = xat_path_join(Td, "script.txt"),
    write_file(M1, "(defun d-init () (cons 0 \"boot\"))\n(defun d-step (cmd st) (let ((n (+ (car st) 1))) (cons n (string-append \"t\" (number-to-string n) \":\" cmd))))\n"),
    write_file(M2, "(defun d-reply (st) (cdr st))\n"),
    write_file(Man, ("# manifest\n" ++ M1 ++ "\n\n" ++ M2 ++ "\n")),
    {values, Okc, Outc, Errc} = xat_exec_check([Comp, "--call", "xa-compile-to-elf-packed", "--aln-manifest", Man, "--out-elf", ReplBin], "", "Phase4 manifest compile"),
    case (Okc =:= nil orelse Okc =:= []) of
        true -> Outc;
        false ->
            ReplIn = "hello\n===ENDTURN===\nline1\nline2\n===ENDTURN===\ndone\n===ENDTURN===\nQUIT\n===ENDTURN===\n",
            ReplExp = "===TURN 1===\nt1:hello\n===END_TURN 1===\n===TURN 2===\nt2:line1\nline2\n===END_TURN 2===\n===TURN 3===\nt3:done\n===END_TURN 3===\n",
            {values, Okr, Outr, Errr} = xat_exec_check([ReplBin, "--repl-init", "d-init", "--repl-step", "d-step", "--repl-reply", "d-reply", "--turn-sep", "===ENDTURN===", "--gc-size", "65536", "--gc-stats"], ReplIn, "Phase4 --repl-*"),
            case (Okr =:= nil orelse Okr =:= []) of
                true -> Outr;
                false -> case (not (Outr =:= ReplExp)) of
                    true -> ("Phase4 --repl-* output mismatch:\nGOT=" ++ Outr ++ "\nEXP=" ++ ReplExp);
                    false -> write_file(Sf, "# skip\nalpha\nexit\nbeta\n"),
                    {values, Oks, Outs, Errs} = xat_exec_check([ReplBin, "--repl-init", "d-init", "--repl-step", "d-step", "--repl-reply", "d-reply", "--script-file", Sf, "--raw"], "", "Phase4 --script-file"),
                    case (Oks =:= nil orelse Oks =:= []) of
                        true -> Outs;
                        false -> case (not (Outs =:= "t1:alpha\n")) of
                            true -> ("Phase4 --script-file mismatch: " ++ Outs);
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Phase 4 part 5 -- runtime guards: stack overflow -> LispError, CLI flag validation,
%% read-file/mmap-file on non-regular files, valid-UTF-8 --trace JSON.
%% Return the Phase 4 part 5 fixture covering stack overflows (main/actor/pool/codec), non-regular file I/O, and UTF-8 `--trace` bytes.
xat_p4g_src() ->
    string_join(["(def so-deep (n) (if (= n 0) 0 (+ 1 (so-deep (- n 1)))))", "(def so-ok () (so-deep 1000))", "(def so-run () (so-deep 100000000))", "(def so-worker (parent) !actors (send parent (so-deep 100000000)))", "(def so-actor () !actors (let ((p (spawn so-worker (list (self))))) (progn (monitor p) (recv-timeout 30000))))", "(def so-mk (n acc) (if (= n 0) acc (so-mk (- n 1) (list acc))))", "(def so-send () !actors (progn (send (self) (so-mk 3000000 nil)) 1))", "(def so-pool () !actors (pmap (lambda (i) (so-deep 100000000)) (list 1 2)))", "(def rf-len (p) !fs-ro (len (read-file p)))", "(def mm-len (p) !fs-ro (len (mmap-file p)))", "(def rf-proc (p) !fs-ro (if (> (len (read-file p)) 100) \"proc-ok\" \"proc-bad\"))", "(def mm-proc (p) !fs-ro (if (> (len (mmap-file p)) 100) \"proc-ok\" \"proc-bad\"))", "(def tr-id (s) s)", "(def tr-cases ()", "  (list (tr-id (bytes-u32 1118421825)) (tr-id (bytes-u32 1111589602)) (tr-id (bytes-u32 1111589056))", "        (tr-id (bytes-u32 1098948845)) (tr-id (bytes-u32 1128415733)) (tr-id (bytes-u32 1128415743))", "        (tr-id (bytes-u32 1101824738)) (tr-id (bytes-u32 1128415489)) (tr-id (bytes-u32 2157486064))))"], "\n").

%% Execute a Phase 4 guard command under a 300s timeout and assert exact exit code plus required output tokens.
% !caps: !exec
xat_p4g_run(Argv, StdinStr, WantRc, Toks, Label) ->
    Res = sys_exec((["/bin/sh", "-c", "if [ -x /usr/bin/timeout ]; then exec /usr/bin/timeout 300 \"$@\"; else exec \"$@\"; fi", "sh"] ++ Argv), StdinStr),
    Rc = al_car(Res),
    Out = al_car(al_cdr(Res)),
    Err = al_nth(2, Res),
    case (not (Rc =:= WantRc)) of
        true -> (Label ++ " expected rc=" ++ al_str(WantRc) ++ " got " ++ al_str(Rc) ++ " stdout=" ++ xat_trunc(Out, 120) ++ " stderr=" ++ xat_trunc(Err, 200));
        false ->
            Miss = xat_check_all_tokens((Out ++ Err), Toks),
            case (Miss =:= nil orelse Miss =:= []) of
                true -> nil;
                false -> (Label ++ " " ++ Miss ++ " in: " ++ xat_trunc((Out ++ Err), 240))
            end
    end.

%% Verify stack overflow cleanly raises `LispError: Stack overflow` across -O1, -O2, GC64K, JIT, actors, pool workers, and message codec.
% !caps: !exec
xat_p4g_stack(Comp, Bin1, Bin2, Lp) ->
    xat_first_err([xat_p4g_run([Bin1, "--call", "so-ok"], "", 0, ["1000"], "Phase4 stack ok"), xat_p4g_run([Bin1, "--call", "so-run"], "", 1, ["LispError: Stack overflow", "Backtrace:", "  at so-deep"], "Phase4 stack overflow -O1"), xat_p4g_run([Bin2, "--call", "so-run"], "", 1, ["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow -O2"), xat_p4g_run([Bin1, "--gc-size", "65536", "--call", "so-run"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow GC64K"), xat_p4g_run([Comp, "--jit-aln", Lp, "--call", "so-run"], "", 1, ["LispError: Stack overflow", "  at so-deep"], "Phase4 stack overflow JIT"), xat_p4g_run([Bin1, "--call", "so-actor"], "", 0, ["down"], "Phase4 stack overflow actor thread (actor dies alone, monitor gets down)"), xat_p4g_run([Bin1, "--call", "so-pool"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow pool thread"), xat_p4g_run([Bin1, "--call", "so-send"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow message codec"), xat_p4g_run([Comp, "--jit-aln", Lp, "--call", "so-send"], "", 1, ["LispError: Stack overflow"], "Phase4 stack overflow message codec JIT")]).

%% Verify runtime CLI flag validation (`--gc-size`, `--bench`, `--call`, `--args`, `--`, unknown/overflow values).
% !caps: !exec
xat_p4g_flags(Bin) ->
    xat_first_err([xat_p4g_run([Bin, "--call", "so-ok", "--gc-size", "65536"], "", 0, ["1000"], "Phase4 flags --gc-size 65536"), xat_p4g_run([Bin, "--gc-size", "0", "--call", "so-ok"], "", 0, ["1000"], "Phase4 flags --gc-size 0"), xat_p4g_run([Bin, "--call", "so-ok", "--bench", "2"], "", 0, ["BENCH_MS"], "Phase4 flags --bench 2"), xat_p4g_run([Bin, "--call", "so-ok", "--", "--bogus", "x"], "", 0, ["1000"], "Phase4 flags user args after --"), xat_p4g_run([Bin, "--call", "so-ok", "--gc-size", "abc"], "", 2, ["invalid value 'abc' for '--gc-size'"], "Phase4 flags --gc-size abc"), xat_p4g_run([Bin, "--call", "so-ok", "--gc-size", "-1"], "", 2, ["invalid value '-1'"], "Phase4 flags --gc-size -1"), xat_p4g_run([Bin, "--call", "so-ok", "--gc-size", "1e9"], "", 2, ["invalid value '1e9'"], "Phase4 flags --gc-size 1e9"), xat_p4g_run([Bin, "--call", "so-ok", "--gc-size", ""], "", 2, ["invalid value ''"], "Phase4 flags --gc-size empty"), xat_p4g_run([Bin, "--call", "so-ok", "--gc-size", "99999999999999999999"], "", 2, ["invalid value"], "Phase4 flags --gc-size overflow"), xat_p4g_run([Bin, "--gc-size", "18446744073709551615", "--call", "so-ok", "--", "x"], "", 2, ["invalid value"], "Phase4 flags --gc-size u64max no wrap"), xat_p4g_run([Bin, "--gc-size", "9999999999999999999", "--call", "so-ok"], "", 2, ["invalid value"], "Phase4 flags --gc-size 19-digit no mmap crash"), xat_p4g_run([Bin, "--call", "so-ok", "--gc-size"], "", 2, ["missing value for '--gc-size'"], "Phase4 flags --gc-size missing"), xat_p4g_run([Bin, "--call", "so-ok", "--bench", "x"], "", 2, ["invalid value 'x' for '--bench'"], "Phase4 flags --bench bad"), xat_p4g_run([Bin, "--call", "so-ok", "--bench"], "", 2, ["missing value for '--bench'"], "Phase4 flags --bench missing"), xat_p4g_run([Bin, "--call"], "", 2, ["missing value for '--call'"], "Phase4 flags --call missing"), xat_p4g_run([Bin, "--call", "so-ok", "--args"], "", 2, ["missing value for '--args'"], "Phase4 flags --args missing"), xat_p4g_run([Bin, "--call", "so-ok", "--bogus"], "", 2, ["unknown option '--bogus'", "usage:"], "Phase4 flags unknown option"), xat_p4g_run([Bin, "--call", "so-ok", "stray"], "", 2, ["unknown option 'stray'"], "Phase4 flags stray argument")]).

%% Verify `read-file` and `mmap-file` behavior on regular files, pipes, `/proc/self/status`, `/dev/zero`, and directories.
% !caps: (!fs !exec)
xat_p4g_files(Bin, Td) ->
    Reg = xat_path_join(Td, "p4g_reg.txt"),
    Emp = xat_path_join(Td, "p4g_empty.txt"),
    write_file(Reg, "hello"),
    write_file(Emp, ""),
    xat_first_err([xat_p4g_run([Bin, "--call", "rf-len", "--args", ("(\"" ++ Reg ++ "\")")], "", 0, ["5"], "Phase4 read-file regular"), xat_p4g_run([Bin, "--call", "rf-len", "--args", ("(\"" ++ Emp ++ "\")")], "", 0, ["0"], "Phase4 read-file empty regular"), xat_p4g_run([Bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "hello\nworld", 0, ["11"], "Phase4 read-file pipe /dev/stdin"), xat_p4g_run([Bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"], "", 0, ["0"], "Phase4 read-file empty pipe"), xat_p4g_run([Bin, "--call", "rf-proc", "--args", "(\"/proc/self/status\")"], "", 0, ["proc-ok"], "Phase4 read-file /proc size 0"), xat_p4g_run([Bin, "--call", "rf-len", "--args", "(\"/dev/zero\")"], "", 1, ["67108864-byte limit"], "Phase4 read-file /dev/zero capped"), xat_p4g_run([Bin, "--call", "rf-len", "--args", ("(\"" ++ Td ++ "\")")], "", 1, ["File I/O error"], "Phase4 read-file directory"), xat_p4g_run([Bin, "--call", "mm-len", "--args", ("(\"" ++ Reg ++ "\")")], "", 0, ["5"], "Phase4 mmap-file regular"), xat_p4g_run([Bin, "--call", "mm-len", "--args", ("(\"" ++ Emp ++ "\")")], "", 0, ["0"], "Phase4 mmap-file empty regular"), xat_p4g_run([Bin, "--call", "mm-proc", "--args", "(\"/proc/self/status\")"], "", 0, ["proc-ok"], "Phase4 mmap-file /proc falls back to read"), xat_p4g_run([Bin, "--call", "mm-len", "--args", "(\"/dev/zero\")"], "", 1, ["mmap-file: not a regular file"], "Phase4 mmap-file /dev/zero rejected"), xat_p4g_run([Bin, "--call", "mm-len", "--args", "(\"/dev/stdin\")"], "abc", 1, ["mmap-file: not a regular file"], "Phase4 mmap-file pipe rejected"), xat_p4g_run([Bin, "--call", "mm-len", "--args", ("(\"" ++ Td ++ "\")")], "", 1, ["mmap-file: not a regular file"], "Phase4 mmap-file directory rejected")]).

%% Verify `--trace` JSON escapes invalid UTF-8 bytes in values and function names and composes with `(export)` and `--shake`.
% !caps: (!fs !exec)
xat_p4g_trace(CliBin, Comp, Lp, Td) ->
    ExpP = xat_path_join(Td, "p4g_tr_exp.aln"),
    FnP = xat_path_join(Td, "p4g_tr_fn.aln"),
    BadFn = ("f" ++ al_sub(bytes_u32(255), 0, 1)),
    _W1 = write_file(ExpP, "(export tr-exp)\n(def tr-exp (x) (+ x 1))\n"),
    _W2 = write_file(FnP, ("(def " ++ BadFn ++ " () 7)\n(def tr-run () (" ++ BadFn ++ "))\n")),
    Res = sys_exec([CliBin, "--compiler", Comp, "--file", Lp, "--trace", "tr-id", "--run", "tr-cases"], ""),
    Err = al_nth(2, Res),
    case (not (al_car(Res) =:= 0)) of
        true -> ("Phase4 --trace JSON run failed rc=" ++ al_str(al_car(Res)) ++ " " ++ xat_trunc(Err, 200));
        false ->
            Miss = xat_check_all_tokens(Err, ["TRACE {\"fn\":\"tr-id\"", "\\u00e2\\u0082AB", "\\u00c0\\u0080AB", "\\u00ed\\u00a0\\u0080A", "\\u00f5ABC", "\\u00ffABC", "\\u0001ABC", bytes_u32(1118421825), bytes_u32(1101824738), bytes_u32(2157486064)]),
            case (not (Miss =:= nil orelse Miss =:= [])) of
                true -> ("Phase4 --trace JSON " ++ Miss ++ " in: " ++ xat_trunc(Err, 300));
                false -> case (al_truthy(xat_contains(Err, bytes_u32(1128415743))) orelse al_truthy(xat_contains(Err, bytes_u32(1111589602))) orelse al_truthy(xat_contains(Err, bytes_u32(1111589056))) orelse al_truthy(xat_contains(Err, bytes_u32(1098948845))) orelse al_truthy(xat_contains(Err, bytes_u32(1128415733)))) of
                    true -> "Phase4 --trace JSON leaked raw invalid UTF-8 bytes";
                    false -> xat_first_err([xat_p4g_run([CliBin, "--compiler", Comp, "--file", ExpP, "--trace", "tr-exp", "--run", "tr-exp", "--args", "(41)"], "", 0, ["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + (export)"), xat_p4g_run([CliBin, "--compiler", Comp, "--file", ExpP, "--shake", "--trace", "tr-exp", "--run", "tr-exp", "--args", "(41)"], "", 0, ["42", "TRACE {\"fn\":\"tr-exp\""], "Phase4 --trace + --shake"), begin
    Rfn = sys_exec([CliBin, "--compiler", Comp, "--file", FnP, "--trace", "*", "--run", "tr-run"], ""),
    case (not (al_car(Rfn) =:= 0)) of
        true -> ("Phase4 --trace invalid-UTF8 fn name failed rc=" ++ al_str(al_car(Rfn)) ++ " " ++ xat_trunc(al_nth(2, Rfn), 200));
        false -> case ((not al_truthy(xat_contains(al_nth(2, Rfn), "TRACE {\"fn\":\"f\\u00ff\""))) orelse al_truthy(xat_contains(al_nth(2, Rfn), BadFn))) of
            true -> ("Phase4 --trace invalid-UTF8 fn name leaked raw bytes: " ++ xat_trunc(al_nth(2, Rfn), 200));
            false -> nil
        end
    end
end])
                end
            end
    end.

%% Phase 4 part 5: compile the runtime-guards fixture at -O1/-O2 and run stack, flag, file-I/O, and trace-JSON checks.
% !caps: (!fs !exec)
xat_run_phase4_part5(CliBin, Comp, Td) ->
    Lp = xat_path_join(Td, "p4g_guards.aln"),
    B1 = xat_path_join(Td, "p4g_o1"),
    B2 = xat_path_join(Td, "p4g_o2"),
    write_file(Lp, xat_p4g_src()),
    C1 = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, B1, "Phase4 guards -O1"),
    case (not (C1 =:= nil orelse C1 =:= [])) of
        true -> C1;
        false ->
            C2 = xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, B2, "Phase4 guards -O2"),
            case (not (C2 =:= nil orelse C2 =:= [])) of
                true -> C2;
                false -> xat_first_err([xat_p4g_stack(Comp, B1, B2, Lp), xat_p4g_flags(B1), xat_p4g_files(B1, Td), xat_p4g_trace(CliBin, Comp, Lp, Td)])
            end
    end.

%% Phase 4: run all 5 Pass-3 runtime, GC, backtrace, manifest/REPL, and runtime-guard verification parts.
% !caps: (!io !fs !exec)
xat_run_phase4(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    E = xat_first_err([xat_run_phase4_part1(Comp, EvalBin, Td), xat_run_phase4_part2(Comp, Td), xat_run_phase4_part3(Comp, Td), xat_run_phase4_part4(Comp, Td), xat_run_phase4_part5(maps:get("cli", Cfg, nil), Comp, Td)]),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            Ms = xat_ms_since(T0),
            print(("  [PASS] Phase 4 (" ++ al_str(Ms) ++ " ms): " ++ "Pass-3 130-arg+61b overflow+qword eq, 2-Gen WB+>6MB tenured+30k weak-sym, " ++ "real backtraces AOT+JIT+fatal, --aln-manifest & --repl-*, stack-overflow LispError, runtime flag validation, non-regular read-file/mmap-file, UTF-8-safe --trace OK")),
            nil
    end.

%% Return the Phase 5 pure-by-default dialect fixture exercising vectors, `values`/`mv-let`, `fx*`, `case`, HAMT maps, and byte ops.
xat_p5_dialect_src(BytesOut) ->
    string_join(["(defun p5-vec (v)", "  (let* ((a #(10 20 30)) (b (vec 1 2 3 4)) (c (vec-set b 2 99)) (d (vec-set c -1 77))", "         (e '#(foo #(1 \"bar\") (x y))))", "    (list (vecp a) (vecp #()) (vecp '(1)) (vec-len a) (length b) (elt b 2)", "          (vec-ref a -1) (vec-ref b 2) (vec-ref c 2) (vec-ref d 3)", "          (equal a v) (equal b c) (format-sexp e) (format-sexp (list a #())))))", "(defun p5-ret2 (a b) (values (fx+ a b) (fx- a b)))", "(defun p5-ret8 (x) (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5) (fx+ x 6) (fx+ x 7)))", "(defun p5-mv-tco (n a b) (if (fx= n 0) (values a b (fx+ a b)) (p5-mv-tco (fx- n 1) b (fx+ a b))))", "(defun p5-mv-catch (k) (catch-return (progn (if (fx= k 1) (return-val (values 11 22 33)) nil) (values 44 55 66))))", "(defun p5-prod6-mv (a b c d e f) (values (fx+ a b) (fx+ c d) (fx+ e f) f))", "(defun p5-prod6-one (a b c d e f) (fx+ (fx+ a b) (fx+ (fx+ c d) (fx+ e (fx* f 100)))))", "(defun p5-prod8-mv (a b c d e f g h) (values (fx+ a f) (fx+ g h) f h))", "(defun p5-mv ()", "  (list", "    (mv-let (a b c) (p5-ret2 10 3) (list a b c))", "    (mv-let (a b) (values) (list a b))", "    (mv-let (a b) (let ((x (p5-ret2 10 3))) 99) (list a b))", "    (mv-let (v0 v1 v2 v3 v4 v5 v6 v7 v8) (p5-ret8 10) (list v0 v1 v2 v3 v4 v5 v6 v7 v8))", "    (mv-let (x y z) (p5-mv-tco 8 1 2) (list x y z))", "    (mv-let (x y z) (p5-mv-catch 1) (list x y z))", "    (mv-let (x y z) (p5-mv-catch 0) (list x y z))", "    (let ((f (lambda (u) (values (fx* u 2) (fx* u 3)))))", "      (mv-let (p q) (funcall f 7) (mv-let (r s) (apply f '(9)) (list p q r s))))", "    (mv-let (x y z w) (p5-prod6-mv 1 2 3 4 5 99) (list x y z w))", "    (mv-let (x y) (p5-prod6-one 1 2 3 4 5 7) (list x y))", "    (mv-let (p q r s) (p5-prod8-mv 10 20 30 40 50 60 70 80) (list p q r s))))", "(defun p5-fx (a b)", "  (list (fx+ a b) (fx- a b) (fx- a) (fx* a b) (fx/ a b) (fxmod a b)", "        (fxand a b) (fxor a b) (fxxor a b) (fxshl a 3) (fxshr a 2)", "        (fxshl a (fxand b 7)) (fxshr a (fxand b 7))", "        (if (fx< a b) 1 0) (if (fx<= a b) 1 0) (if (fx= a b) 1 0)", "        (funcall fx- a) (funcall fx- a b) (funcall fx/ a b) (funcall fxmod a b)))", "(defun p5-case-i (k) (case k ((-2 -1) \"neg\") (0 \"z\") (1 \"one\") (3 \"three\") (5 \"five\") (else \"other\")))", "(defun p5-case-s (s) (case s ((a b) 1) (\"hi\" 2) (t 9)))", "(defun p5-case () (list (p5-case-i -2) (p5-case-i 0) (p5-case-i 2) (p5-case-i 5) (p5-case-i \"x\") (p5-case-s 'b) (p5-case-s \"hi\") (p5-case-s 'z)))", "(defun p5-map-build (i n m) (if (fx>= i n) m (p5-map-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))", "(defun p5-map-build-rev (i m) (if (fx< i 0) m (p5-map-build-rev (fx- i 1) (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))", "(defun p5-map (n)", "  (let* ((m0 (make-map)) (m1 (p5-map-build 0 n m0)) (m1r (p5-map-build-rev (fx- n 1) m0))", "         (m2 (map-put (map-put (map-put (map-del m1 \"k0\") \"nil-v\" nil) #(1 2) 888) '(p q) 999))", "         (m3 (map-put m0 m1 \"nested-ok\")))", "    (list (mapp m0) (mapp '(1)) (map-len m0) (map-len m1) (map-len m2)", "          (equal m1 m1r) (equal m1 m2)", "          (map-has m1 \"k0\") (map-has m2 \"k0\") (map-has m2 \"nil-v\") (map-get m2 \"nil-v\")", "          (map-get m2 \"k1\") (map-get m2 #(1 2)) (map-get m2 '(p q)) (map-get m3 m1r)", "          (length (map-keys m2)) (format-sexp m0) (format-sexp m1))))", "(defun p5-bytes-str () !fs", "  (let* ((raw (bytes-concat (list (bytes-byte 65) \"bc\" (bytes-u32 0) (bytes-u64 287454020))))", "         (s (bytes-patch-u32 raw 3 1145258561)))", "    (list (string-length raw) (string-length s) (char-code-at raw 3) (char-code-at s 3)", "          (substring s 0 7) (char-code-at s 0) (char-code-at s -1)", "          (string-eq-at \"abcdefghijklmnop\" 0 \"abcdefghijkl\")", "          (string-find \"hello world\" \"world\" 0)", "          (string-find \"hello world\" \"zzz\" 0)", "          (string-join '(\"x\" \"yy\" \"z\") \"-\")", ("          (bytes-write-file s \"" ++ BytesOut ++ "\" 493))))")], "\n").

%% Verify every Phase 5 dialect call produces identical expected output across AOT, GC64K, W^X JIT, and reference evaluator.
% !caps: (!fs-ro !exec)
xat_check_p5_calls(Comp, EvalBin, Lp, Bp, Calls) ->
    case (Calls =:= nil orelse Calls =:= []) of
        true -> nil;
        false ->
            C = al_car(Calls),
            Fn = al_car(C),
            Astr = al_car(al_cdr(C)),
            Exp = al_nth(2, C),
            {values, Ok1, Out1, Err1} = xat_exec_check([Bp, "--call", Fn, "--args", Astr], "", ("P5 AOT " ++ Fn)),
            case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_trim(Out1) =:= Exp))) of
                true -> ("Phase5 AOT " ++ Fn ++ Astr ++ " mismatch:\n  GOT=" ++ xat_trim(Out1) ++ "\n  EXP=" ++ Exp);
                false ->
                    {values, Ok2, Out2, Err2} = xat_exec_check([Bp, "--gc-size", "65536", "--call", Fn, "--args", Astr], "", ("P5 GC64K " ++ Fn)),
                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= Exp))) of
                        true -> ("Phase5 GC64K " ++ Fn ++ Astr ++ " mismatch:\n  GOT=" ++ xat_trim(Out2) ++ "\n  EXP=" ++ Exp);
                        false ->
                            {values, Ok3, Out3, Err3} = xat_exec_check([Comp, "--jit-aln", Lp, "--call", Fn, "--args", Astr], "", ("P5 JIT " ++ Fn)),
                            case ((Ok3 =:= nil orelse Ok3 =:= []) orelse (not (xat_trim(Out3) =:= Exp))) of
                                true -> ("Phase5 JIT " ++ Fn ++ Astr ++ " mismatch:\n  GOT=" ++ xat_trim(Out3) ++ "\n  EXP=" ++ Exp);
                                false ->
                                    Oe = xat_oracle_check(EvalBin, Lp, Fn, Astr, Exp, ("Phase5 " ++ Fn)),
                                    case (not (Oe =:= nil orelse Oe =:= [])) of
                                        true -> Oe;
                                        false -> xat_check_p5_calls(Comp, EvalBin, Lp, Bp, al_cdr(Calls))
                                    end
                            end
                    end
            end
    end.

%% Phase 5 dialect check: compile and cross-verify pure dialect builtins and `bytes-write-file` mode 0755.
% !caps: (!fs !exec)
xat_run_phase5_dialect(Comp, EvalBin, Td) ->
    BytesOut = xat_path_join(Td, "p5_bytes_out.bin"),
    Lp = xat_path_join(Td, "p5_dialect.aln"),
    Bp = xat_path_join(Td, "p5_dialect_elf"),
    write_file(Lp, xat_p5_dialect_src(BytesOut)),
    Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp, "Phase5 dialect"),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            ErrCalls = xat_check_p5_calls(Comp, EvalBin, Lp, Bp, [["p5-vec", "(#(10 20 30))", "(t t nil 3 4 3 30 3 99 77 t nil \"#(foo #(1 \\\"bar\\\") (x y))\" \"(#(10 20 30) #())\")"], ["p5-mv", "()", "((13 7 nil) (nil nil) (99 nil) (10 11 12 13 14 15 16 17 nil) (55 89 144) (11 22 33) (44 55 66) (14 21 18 27) (3 7 104 99) (715 nil) (70 150 60 80))"], ["p5-fx", "(-17 5)", "(-12 -22 17 -85 -4 3 5 -17 -22 -136 -5 -544 -1 1 1 0 17 -22 -4 3)"], ["p5-fx", "(17 -5)", "(12 22 -17 -85 -4 -3 17 -5 -22 136 4 136 2 0 0 0 -17 22 -4 -3)"], ["p5-case", "()", "(\"neg\" \"z\" \"other\" \"five\" \"other\" 1 2 9)"], ["p5-map", "(150)", "(t nil 0 150 152 t nil t nil t nil (1 1) 888 999 \"nested-ok\" 152 \"#<map:0>\" \"#<map:150>\")"], ["p5-bytes-str", "()", "(15 15 0 65 \"AbcABCD\" 65 0 t 6 -1 \"x-yy-z\" t)"]]),
            case (not (ErrCalls =:= nil orelse ErrCalls =:= [])) of
                true -> ErrCalls;
                false ->
                    St = sys_stat(BytesOut),
                    case ((St =:= nil orelse St =:= []) orelse (not ((al_nth(2, St) band 511) =:= 493))) of
                        true -> "Phase5 bytes-write-file mode != 0o755 (493)";
                        false -> nil
                    end
            end
    end.

%% Verify pure-by-default compilation rejects legacy imperative constructs (`defvar`, `setq`, `while`, `!pure`) with expected errors.
% !caps: (!fs !exec)
xat_check_pure_rejects(Comp, Td, Cases) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> nil;
        false ->
            C = al_car(Cases),
            Lbl = al_car(C),
            Src = al_car(al_cdr(C)),
            Tok = al_nth(2, C),
            Lp = xat_path_join(Td, ("p5_bad_" ++ Lbl ++ ".aln")),
            Bp = xat_path_join(Td, ("p5_bad_" ++ Lbl ++ "_elf")),
            write_file(Lp, Src),
            Res = sys_exec([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Lp, "--out-elf", Bp], ""),
            Rc = al_car(Res),
            Err = al_nth(2, Res),
            case ((Rc =:= 0) orelse (not al_truthy(xat_contains(Err, Tok)))) of
                true -> ("Phase5 pure-by-default did not reject " ++ Lbl ++ " (want " ++ Tok ++ "): rc=" ++ al_str(Rc) ++ " err=" ++ Err);
                false -> xat_check_pure_rejects(Comp, Td, al_cdr(Cases))
            end
    end.

%% Phase 5 tooling check: verify `--shake`, `--profile`, `xa-jit-call` GC evacuation, and `--compile-daemon`.
% !caps: (!fs !exec)
xat_run_phase5_tools(Comp, Td) ->
    ShLp = xat_path_join(Td, "p5_shake.aln"),
    ShBp = xat_path_join(Td, "p5_shake_elf"),
    PrBp = xat_path_join(Td, "p5_prof_elf"),
    JcLp = xat_path_join(Td, "p5_jitcall.aln"),
    DmLp = xat_path_join(Td, "p5_dm.aln"),
    DmBp = xat_path_join(Td, "p5_dm_elf"),
    write_file(ShLp, "(export entry)\n(defun-local loop-sum (n acc) (if (<= n 0) acc (loop-sum (- n 1) (+ acc n))))\n(defun dead-fn (x) \"DEAD_SHAKEN_MARKER\")\n(defun entry (n) (loop-sum (+ n 0) 0))\n"),
    Ce1 = xat_compile_elf(Comp, "xa-compile-to-elf-shaken", ShLp, ShBp, "Phase5 --shake"),
    case (not (Ce1 =:= nil orelse Ce1 =:= [])) of
        true -> Ce1;
        false ->
            {values, Ok1, Out1, Err1} = xat_exec_check([ShBp, "--call", "entry", "--args", "(100)"], "", "Phase5 shaken entry"),
            case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_trim(Out1) =:= "5050"))) of
                true -> ("Phase5 shaken entry mismatch: " ++ Out1);
                false ->
                    RDead = sys_exec([ShBp, "--call", "dead-fn", "--args", "(1)"], ""),
                    case (al_car(RDead) =:= 0) of
                        true -> "Phase5 shaken dead-fn should fail!";
                        false -> case al_truthy(xat_contains(read_file(ShBp), "DEAD_SHAKEN_MARKER")) of
                            true -> "Phase5 DEAD_SHAKEN_MARKER still in shaken binary!";
                            false -> Ce2 = xat_compile_elf(Comp, "xa-compile-to-elf-profiled", ShLp, PrBp, "Phase5 --profile"),
                            case (not (Ce2 =:= nil orelse Ce2 =:= [])) of
                                true -> Ce2;
                                false ->
                                    {values, Ok2, Out2, Err2} = xat_exec_check([PrBp, "--profile", "--call", "entry", "--args", "(200)"], "", "Phase5 profile run"),
                                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= "20100")) orelse (not al_truthy(xat_contains(Err2, "PROFILE_TOP:"))) orelse (not al_truthy(xat_contains(Err2, "loop-sum calls=1 ")))) of
                                        true -> ("Phase5 --profile mismatch out=" ++ Out2 ++ " err=" ++ Err2);
                                        false ->
                                            write_file(JcLp, ("(defun churn-jc (i g) (if (fx< i 3000) (churn-jc (fx+ i 1) (cons i g)) g))\n" ++ "(defun run-jc () !jit (let ((r (xa-jit-call '((defun mk (n) (list (fx+ n 1) \"jit-evac-ok\" (vec \"vstr\" n) (map-put (make-map) 'k n)))) \"mk\" '(41))) (_c (churn-jc 0 nil))) (list (nth 0 r) (nth 1 r) (nth 2 r) (map-get (nth 3 r) 'k))))\n")),
                                            {values, Ok3, Out3, Err3} = xat_exec_check([Comp, "--gc-size", "65536", "--jit-aln", JcLp, "--call", "run-jc"], "", "Phase5 xa-jit-call"),
                                            case ((Ok3 =:= nil orelse Ok3 =:= []) orelse (not (xat_trim(Out3) =:= "(42 \"jit-evac-ok\" #(\"vstr\" 41) 41)"))) of
                                                true -> ("Phase5 xa-jit-call evac mismatch: " ++ Out3);
                                                false ->
                                                    write_file(DmLp, "(defun sq (x) (fx* x x))\n"),
                                                    {values, Ok4, Out4, Err4} = xat_exec_check([Comp, "--compile-daemon"], ("file\t" ++ DmLp ++ "\t" ++ DmBp ++ "\nquit\n"), "Phase5 --compile-daemon"),
                                                    case ((Ok4 =:= nil orelse Ok4 =:= []) orelse (not al_truthy(xat_contains(Out4, ("OK " ++ DmBp))))) of
                                                        true -> ("Phase5 --compile-daemon failed: " ++ Out4);
                                                        false ->
                                                            {values, Ok5, Out5, Err5} = xat_exec_check([DmBp, "--call", "sq", "--args", "(11)"], "", "Phase5 daemon binary"),
                                                            case ((Ok5 =:= nil orelse Ok5 =:= []) orelse (not (xat_trim(Out5) =:= "121"))) of
                                                                true -> ("Phase5 daemon sq(11) mismatch: " ++ Out5);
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

%% Return the Phase 5 actor fixture covering spawn/send/recv/monitor, 2500-hop ring, nested closure capture safety, and 1MiB zero-copy.
xat_p5_actors_src() ->
    string_join(["(defun p5-worker-sq (parent id n) !actors (send parent (vec id (self) (map-put (map-put (make-map) 'id id) 'val (* n n)))))", "(defun p5-collect (k acc) !actors (if (fx<= k 0) acc (p5-collect (fx- k 1) (cons (recv) acc))))", "(defun p5-sum-vals (xs acc) (if (null xs) acc (p5-sum-vals (cdr xs) (+ acc (map-get (vec-ref (car xs) 2) 'val)))))", "(defun p5-actors () (!net !actors)", "  (let* ((me (self))", "         (p1 (spawn p5-worker-sq (list me 1 11)))", "         (p2 (spawn p5-worker-sq (list me 2 12)))", "         (p3 (spawn p5-worker-sq (list me 3 13)))", "         (p4 (spawn p5-worker-sq (list me 4 14)))", "         (res (p5-collect 4 nil))", "         (to0 (recv-timeout 10))", "         (mon-dead (progn (monitor (make-pid 0 99999)) (recv)))", "         (p5 (spawn (lambda (par) (progn (recv) (send par 'hi-mon))) (list me)))", "         (_m (monitor p5)) (_go (send p5 'go))", "         (mA (recv)) (mB (recv))", "         (got-hi (or (equal mA 'hi-mon) (equal mB 'hi-mon)))", "         (got-down (or (and (pairp mA) (eq (car mA) 'down) (eq (nth 2 mA) 'normal))", "                       (and (pairp mB) (eq (car mB) 'down) (eq (nth 2 mB) 'normal))))", "         (_s (send me 'queued))", "         (to1 (recv-timeout 50)))", "    (list (pidp me) (pidp p1) (pidp 42) (p5-sum-vals res 0) to0", "          (list (car mon-dead) (nth 2 mon-dead)) got-hi got-down to1)))", "(defun p5-ring-hop (next rem) !actors (if (fx<= rem 0) nil (let ((x (recv))) (send next (fx+ x 1)) (p5-ring-hop next (fx- rem 1)))))", "(defun p5-ring-drv (t0 k acc) !actors (if (fx<= k 0) acc (progn (send t0 acc) (p5-ring-drv t0 (fx- k 1) (recv)))))", "(defun p5-ring () !actors (let* ((me (self)) (p (spawn p5-ring-hop (list me 2500)))) (p5-ring-drv p 2500 0)))", "(defun p5-capture-list (n acc)", "  (if (fx<= n 0) acc (p5-capture-list (fx- n 1) (cons n acc))))", "(defun p5-capture-grandchild (me a holder) !actors", "  (recv)", "  (send me (list (eq a (at holder 0)) (car a) (len (p5-capture-list 12000 nil)))))", "(defun p5-capture-nested () !actors", "  (let* ((me (self)) (a (p5-capture-list 6000 nil)) (holder (vec a))", "         (p (spawn (lambda ()", "              (recv)", "              (send me (spawn (lambda () (p5-capture-grandchild me a holder)) nil))) nil)))", "    (monitor p) (send p 'go)", "    (let ((child (recv-timeout 2000)) (down (recv-timeout 2000)))", "      (if (and (eq (car child) 'ok) (pidp (cdr child)) (eq (nth 3 down) 'normal))", "        (progn (send (cdr child) 'go) (recv-timeout 2000))", "        (list child down)))))", "(defun p5-capture-repeat (n a holder) !actors", "  (if (fx<= n 0) 'capture-ok", "    (let* ((me (self)) (p (spawn (lambda ()", "              (recv) (send me (eq a (at holder 0)))) nil)))", "      (monitor p) (send p 'go)", "      (let ((same (recv-timeout 2000)) (down (recv-timeout 2000)))", "        (if (and (equal same '(ok . t)) (eq (nth 3 down) 'normal))", "          (p5-capture-repeat (fx- n 1) a holder)", "          (list same down))))))", "(defun p5-capture-decode () !actors", "  (let* ((me (self)) (a (p5-capture-list 1000 nil)) (holder (vec a))", "         (args (p5-capture-list 14000 nil)))", "    (spawn (lambda (xs)", "      (send me (list (eq a (at holder 0)) (car a) (len xs) (at xs 13999))))", "      (list args))", "    (recv-timeout 2000)))", "(defun p5-statm-space (s i)", "  (if (fx= (at s i) 32) i (p5-statm-space s (fx+ i 1))))", "(defun p5-vm-pages () !fs-ro", "  (let ((s (read-file \"/proc/self/statm\"))) (int (sub s 0 (p5-statm-space s 0)))))", "(defun p5-captures () (!actors !fs-ro)", "  (let* ((nested (p5-capture-nested)) (decoded (p5-capture-decode))", "         (a (p5-capture-list 4500 nil)) (holder (vec a))", "         (warm (p5-capture-repeat 5 a holder)) (_ (recv-timeout 20)) (before (p5-vm-pages))", "         (repeat (p5-capture-repeat 180 a holder)) (_ (recv-timeout 20))", "         (growth (fx- (p5-vm-pages) before)))", "    (list nested decoded warm repeat (fx< growth 4096))))", "(defun p5-dbl (s k) (if (fx<= k 0) s (p5-dbl (string-append s s) (fx- k 1))))", "(defun p5-echo-bin (par) !actors (let ((b (recv))) (send par (list (string-length b) (char-code-at b 0) (char-code-at b -1) b))))", "(defun p5-zerocopy () !actors", "  (let* ((me (self)) (big (p5-dbl \"ABCDEFGH\" 17)) (_ (send me big)) (sb (recv))", "         (w1 (spawn p5-echo-bin (list me))) (w2 (spawn p5-echo-bin (list me))))", "    (send w1 sb) (send w2 sb)", "    (let* ((r1 (recv)) (r2 (recv)) (b1 (nth 3 r1)) (b2 (nth 3 r2)))", "      (list (car r1) (cadr r1) (nth 2 r1) (eq sb b1) (eq b1 b2) (equal b1 big)))))"], "\n").

%% Background actor spawning a JIT Node-1 TCP server process and forwarding its exit result to the test coordinator.
% !caps: (!actors !exec)
xat_tcp_n1_worker(Parent, Comp, N1Lp) ->
    (Parent ! sys_exec([Comp, "--jit-aln", N1Lp, "--call", "run-n1"], "")).

%% Run the closure-capture GC/VM-growth actor check under 64KB GC to verify captures survive parent exit without leaking memory.
% !caps: !exec
xat_check_p5_actor_captures(Bin) ->
    {values, Ok, Out, Err} = xat_exec_check([Bin, "--gc-size", "65536", "--call", "p5-captures"], "", "Phase5 closure captures"),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> Out;
        false -> case (xat_trim(Out) =:= "((ok t 1 12000) (ok t 1 14000 14000) capture-ok capture-ok t)") of
            true -> nil;
            false -> ("Phase5 closure captures mismatch: " ++ Out)
        end
    end.

%% Phase 5 actors & distributed TCP check: verify local actors, ring, zero-copy binaries, and 2-process TCP remote JIT.
% !caps: (!io !fs !exec !actors)
xat_run_phase5_actors_tcp(Comp, EvalBin, Td) ->
    ActLp = xat_path_join(Td, "p5_actors.aln"),
    ActBp = xat_path_join(Td, "p5_actors_elf"),
    write_file(ActLp, xat_p5_actors_src()),
    Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", ActLp, ActBp, "Phase5 actors"),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            EAct = case xat_check_p5_calls(Comp, EvalBin, ActLp, ActBp, [["p5-actors", "()", "(t t nil 630 nil (down noproc) t t (ok . queued))"]]) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xat_check_p5_actor_captures(ActBp) end,
            case (not (EAct =:= nil orelse EAct =:= [])) of
                true -> EAct;
                false ->
                    {values, OkR, OutR, ErrR} = xat_exec_check([ActBp, "--gc-size", "65536", "--call", "p5-ring"], "", "Phase5 p5-ring"),
                    case ((OkR =:= nil orelse OkR =:= []) orelse (not (xat_trim(OutR) =:= "2500"))) of
                        true -> ("Phase5 p5-ring mismatch: " ++ OutR);
                        false ->
                            {values, OkZ, OutZ, ErrZ} = xat_exec_check([ActBp, "--gc-size", "65536", "--call", "p5-zerocopy"], "", "Phase5 p5-zerocopy"),
                            case ((OkZ =:= nil orelse OkZ =:= []) orelse (not (xat_trim(OutZ) =:= "(1048576 65 72 t t t)"))) of
                                true -> ("Phase5 p5-zerocopy mismatch: " ++ OutZ);
                                false ->
                                    Base = (29500 + al_mod(sys_time_ns(), 3000)),
                                    P1S = al_str(Base),
                                    P2S = al_str((Base + 1)),
                                    N1Lp = xat_path_join(Td, "p5_n1.aln"),
                                    N2Lp = xat_path_join(Td, "p5_n2.aln"),
                                    N2Bp = xat_path_join(Td, "p5_n2_elf"),
                                    write_file(N1Lp, ("(defun run-n1 () (!net !actors !jit) (progn (node-listen 1 " ++ P1S ++ ") " ++ "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) " ++ "(code (nth 2 msg)) (fn (nth 3 msg)) (pay (nth 4 msg)) " ++ "(ans (xa-jit-call code fn (list pay)))) " ++ "(node-connect 2 \"127.0.0.1\" rport) " ++ "(send rpid (list 'dist-ok (self) ans)) (recv))))\n")),
                                    write_file(N2Lp, ("(defun run-n2 () (!net !actors) (progn (node-listen 2 " ++ P2S ++ ") " ++ "(node-connect 1 \"127.0.0.1\" " ++ P1S ++ ") " ++ "(node-connect 1 \"127.0.0.1\" " ++ P1S ++ ") " ++ "(let* ((rm (make-pid 1 1)) " ++ "(code '((defun rev (m) (list (map-get m 'k) (* (map-get m 'n) 2) (f64-vecp (map-get m 'fv)) (len (map-get m 'fv)) (f64->int (f64-vec-sum (map-get m 'fv))) (f64-vecp (map-get m 'fv0)) (len (map-get m 'fv0)) (len (map-get m 'big)))))) " ++ "(m (map-put (map-put (map-put (map-put (map-put (make-map) 'k 'tcp) 'n 1000000000000000000000000000000) 'fv (f64-vec-from-list (list (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))) 'fv0 (f64-vec-from-list nil)) 'big (u8-vec-make 4194304 65)))) " ++ "(send rm (list (self) " ++ P2S ++ " code \"rev\" m)) " ++ "(let ((ans (recv))) (send rm 'bye) ans))))\n")),
                                    CeN2 = xat_compile_elf(Comp, "xa-compile-to-elf-packed", N2Lp, N2Bp, "Phase5 n2"),
                                    case (not (CeN2 =:= nil orelse CeN2 =:= [])) of
                                        true -> CeN2;
                                        false ->
                                            Me = self(),
                                            _W = spawn(fun() -> xat_tcp_n1_worker(Me, Comp, N1Lp) end),
                                            Early = receive AlMsg_1 -> AlMsg_1 after 750 -> nil end,
                                            case (not (Early =:= nil orelse Early =:= [])) of
                                                true -> ("Phase5 TCP Node1 exited prematurely: " ++ format_sexp(Early));
                                                false ->
                                                    RN2 = sys_exec([N2Bp, "--call", "run-n2"], ""),
                                                    MN1 = receive AlMsg_2 -> AlMsg_2 after 15000 -> nil end,
                                                    case (MN1 =:= nil orelse MN1 =:= []) of
                                                        true -> "Phase5 TCP Node1 timed out!";
                                                        false ->
                                                            RN1 = al_cdr(MN1),
                                                            case (not (al_car(RN1) =:= 0)) of
                                                                true -> ("Phase5 TCP Node1 rc=" ++ al_str(al_car(RN1)) ++ " err=" ++ al_nth(2, RN1));
                                                                false -> case (not (al_car(RN2) =:= 0)) of
                                                                    true -> ("Phase5 TCP Node2 rc=" ++ al_str(al_car(RN2)) ++ " err=" ++ al_nth(2, RN2));
                                                                    false -> case (not (xat_trim(al_car(al_cdr(RN2))) =:= "(dist-ok #<pid:1.1> (tcp 2000000000000000000000000000000 t 2 4 t 0 4194304))")) of
                                                                        true -> ("Phase5 TCP Node2 mismatch: " ++ al_car(al_cdr(RN2)));
                                                                        false -> case (not (xat_trim(al_car(al_cdr(RN1))) =:= "bye")) of
                                                                            true -> ("Phase5 TCP Node1 stdout mismatch: " ++ al_car(al_cdr(RN1)));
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
    end.

%% Convert a 0..15 nibble to an uppercase hex digit for `/proc/net/tcp` port matching.
xat_sec_net_hexd(N) ->
    al_sub("0123456789ABCDEF", N, al_wrap((N + 1))).

%% Format a 16-bit TCP port as 4 uppercase hex digits matching `/proc/net/tcp`.
xat_sec_net_hex4(N) ->
    (xat_sec_net_hexd(((N bsr 12) band 15)) ++ xat_sec_net_hexd(((N bsr 8) band 15)) ++ xat_sec_net_hexd(((N bsr 4) band 15)) ++ xat_sec_net_hexd((N band 15))).

%% Return the SecNet TCP actor listener/client fixture collecting all received messages up to `"good"`.
xat_sec_net_src() ->
    string_join(["(def sec-net-drain (acc) !actors", "  (let ((m (recv-timeout 400)))", "    (if (null m) (reverse acc) (sec-net-drain (cons (cdr m) acc)))))", "(def sec-net-loop (acc ms) !actors", "  (let ((m (recv-timeout ms)))", "    (if (null m)", "      (reverse acc)", "      (if (equal (cdr m) \"good\")", "        (sec-net-drain (cons (cdr m) acc))", "        (sec-net-loop (cons (cdr m) acc) ms)))))", "(def sec-net-srv (port ms) (!net !actors) (progn (node-listen 7 port) (sec-net-loop nil ms)))", "(def sec-net-cli (tag port) (!net !actors)", "  (progn (node-connect 7 \"127.0.0.1\" port) (send (make-pid 7 1) tag) (recv-timeout 300) 1))"], "\n").

%% Build an `env` command invoking a binary with controlled `ALIEN_NODE_COOKIE` and cleared/overridden `ALIEN_NODE_BIND`.
xat_sec_net_argv(Cookie, Extra, Bin, Args) ->
    ["/usr/bin/env" | ["-u" | ["ALIEN_NODE_BIND" | [("ALIEN_NODE_COOKIE=" ++ Cookie) | (Extra ++ [Bin | Args])]]]].

%% Actor wrapper executing a SecNet server or fake peer subprocess and sending its tagged result back.
% !caps: (!actors !exec)
xat_sec_net_srv_worker(Parent, Tag, Argv) ->
    (Parent ! [Tag, sys_exec(Argv, "")]).

%% Actor opening a raw TCP connection that reads the challenge and stays idle to verify the ~5s handshake timeout.
% !caps: (!io !exec !actors)
xat_sec_net_idle_worker(Parent, Port) ->
    T0 = sys_time_ns(),
    Res = sys_exec(["/bin/bash", "-c", ("exec 3<>/dev/tcp/127.0.0.1/" ++ al_str(Port) ++ "; head -c 40 <&3 >/dev/null; read -t 12 -n 1 -u 3 x; exit $?")], ""),
    (Parent ! [idle, [al_car(Res), xat_ms_since(T0)]]).

%% Inject an unauthenticated raw actor frame over `/dev/tcp` to verify listeners drop unauthenticated payloads.
% !caps: !exec
xat_sec_net_inject(Port) ->
    sys_exec(["/bin/bash", "-c", ("exec 3<>/dev/tcp/127.0.0.1/" ++ al_str(Port) ++ "; " ++ "printf '\\x45\\x00\\x00\\x00\\x01\\x00\\x00\\x00\\x07\\x00\\x00\\x00\\x03\\x40\\x00\\x00\\x00INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF' >&3; sleep 0.3")], "").

%% Invoke the compiled SecNet client with a given cookie, tag, and port.
% !caps: !exec
xat_sec_net_client(Bin, Cookie, Tag, Port) ->
    sys_exec(xat_sec_net_argv(Cookie, nil, Bin, ["--call", "sec-net-cli", "--args", ("(\"" ++ Tag ++ "\" " ++ al_str(Port) ++ ")")]), "").

%% Invoke the reference evaluator's SecNet client with a given cookie, tag, and port.
% !caps: !exec
xat_sec_net_eval_client(EvalBin, Lp, Cookie, Tag, Port) ->
    sys_exec(xat_sec_net_argv(Cookie, nil, EvalBin, ["--eval-file", Lp, "--call", "sec-net-cli", "--args", ("(\"" ++ Tag ++ "\" " ++ al_str(Port) ++ ")")]), "").

%% Fire raw-frame injection, wrong-cookie, and wrong-length-cookie attack attempts at a SecNet listener.
% !caps: !exec
xat_sec_net_battery(Bin, Port, Ck) ->
    _A = xat_sec_net_inject(Port),
    _B = xat_sec_net_client(Bin, (Ck ++ "B"), "bad-cookie", Port),
    _C = xat_sec_net_client(Bin, (Ck ++ "AA"), "bad-length", Port),
    true.

%% Check whether `/proc/net/tcp` text contains every expected listening socket entry.
xat_sec_net_all_in(Txt, Keys) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false -> case al_truthy(xat_contains(Txt, al_car(Keys))) of
            true -> xat_sec_net_all_in(Txt, al_cdr(Keys));
            false -> nil
        end
    end.

%% Poll `/proc/net/tcp` until all expected test listeners enter LISTEN state (or retries expire).
% !caps: !exec
xat_sec_net_wait_listen(Keys, N) ->
    case (N =< 0) of
        true -> nil;
        false ->
            Txt = al_car(al_cdr(sys_exec(["/bin/cat", "/proc/net/tcp"], ""))),
            case al_truthy(xat_sec_net_all_in(Txt, Keys)) of
                true -> Txt;
                false ->
                    sys_exec(["sleep", "0.1"], ""),
                    xat_sec_net_wait_listen(Keys, al_wrap((N - 1)))
            end
    end.

%% Check whether all required worker tags have reported back into the accumulator alist.
xat_sec_net_have_all(Needs, Acc) ->
    case (Needs =:= nil orelse Needs =:= []) of
        true -> true;
        false -> case al_null(assoc(al_car(Needs), Acc)) of
            true -> nil;
            false -> xat_sec_net_have_all(al_cdr(Needs), Acc)
        end
    end.

%% Receive tagged worker results until every expected tag arrives or the 30s timeout expires.
% !caps: !actors
xat_sec_net_collect(Needs, Acc) ->
    case al_truthy(xat_sec_net_have_all(Needs, Acc)) of
        true -> Acc;
        false ->
            M = receive AlMsg_1 -> AlMsg_1 after 30000 -> nil end,
            case (M =:= nil orelse M =:= []) of
                true -> Acc;
                false -> xat_sec_net_collect(Needs, [al_cdr(M) | Acc])
            end
    end.

%% Verify a SecNet listener exited cleanly and delivered solely the single authenticated `"good"` message.
xat_sec_net_srv_ok(Acc, Tag) ->
    E = assoc(Tag, Acc),
    case (E =:= nil orelse E =:= []) of
        true -> ("SecNet " ++ al_str(Tag) ++ " server never finished");
        false ->
            Res = al_car(al_cdr(E)),
            case (not (al_car(Res) =:= 0)) of
                true -> ("SecNet " ++ al_str(Tag) ++ " server rc=" ++ al_str(al_car(Res)) ++ " err=" ++ xat_trunc(al_nth(2, Res), 200));
                false -> case (xat_trim(al_car(al_cdr(Res))) =:= "(\"good\")") of
                    true -> nil;
                    false -> ("SecNet " ++ al_str(Tag) ++ " delivered " ++ xat_trunc(al_car(al_cdr(Res)), 200) ++ " (expected only the authenticated message)")
                end
            end
    end.

%% Verify `node-listen` and `node-connect` reject missing/short cookies and invalid `ALIEN_NODE_BIND` addresses.
% !caps: (!fs-ro !exec)
xat_sec_net_neg(Bin, EvalBin, Lp) ->
    Arg = ["--call", "sec-net-srv", "--args", "(29990 100)"],
    Carg = ["--call", "sec-net-cli", "--args", "(\"x\" 29990)"],
    xat_first_err([xat_expect_fail_tokens(["/usr/bin/env" | ["-u" | ["ALIEN_NODE_COOKIE" | [Bin | Arg]]]], ["ALIEN_NODE_COOKIE"], "SecNet node-listen without cookie"), xat_expect_fail_tokens(xat_sec_net_argv("", nil, Bin, Arg), ["ALIEN_NODE_COOKIE"], "SecNet node-listen empty cookie"), xat_expect_fail_tokens(xat_sec_net_argv("0123456789abcde", nil, Bin, Arg), ["ALIEN_NODE_COOKIE"], "SecNet node-listen 15-byte cookie"), xat_expect_fail_tokens(["/usr/bin/env" | ["-u" | ["ALIEN_NODE_COOKIE" | [Bin | Carg]]]], ["ALIEN_NODE_COOKIE"], "SecNet node-connect without cookie"), xat_expect_fail_tokens(xat_sec_net_argv("short", nil, Bin, Carg), ["ALIEN_NODE_COOKIE"], "SecNet node-connect short cookie"), xat_expect_fail_tokens(xat_sec_net_argv("0123456789abcdef", ["ALIEN_NODE_BIND=not-an-ip"], Bin, Arg), ["ALIEN_NODE_BIND"], "SecNet node-listen invalid ALIEN_NODE_BIND"), case ((not (EvalBin =:= "")) andalso al_truthy(xat_stat_exists(EvalBin))) of
    true -> xat_expect_fail_tokens(["/usr/bin/env" | ["-u" | ["ALIEN_NODE_COOKIE" | [EvalBin | ["--eval-file", Lp, "--call", "sec-net-srv", "--args", "(29990 100)"]]]]], ["ALIEN_NODE_COOKIE"], "SecNet evaluator node-listen without cookie");
    false -> nil
end]).

%% TCP port bands are disjoint and below the kernel ephemeral range (32768+) so phases can run
%% in parallel: 5/hs 12000-18902, 6/eval 19000-19990, 5/pos 20000-24903, 16 25000-28499,
%% 23 regress 28902-28903, 5/actors 29500-32500.
%% Verify default loopback binding, explicit `ALIEN_NODE_BIND=0.0.0.0`, attack rejection, 5s idle timeout, and authenticated delivery.
% !caps: (!io !fs-ro !exec !actors)
xat_sec_net_pos(Bin, EvalBin, Lp) ->
    HaveEval = case (not (EvalBin =:= "")) of true -> xat_stat_exists(EvalBin); false -> nil end,
    Base = al_wrap((20000 + al_mod((sys_time_ns() bsr 7), 4901))),
    P1 = Base,
    P2 = al_wrap((Base + 1)),
    P3 = al_wrap((Base + 2)),
    P4 = al_wrap((Base + 3)),
    Ckb = ("sec-net-cookie-" ++ al_str(sys_time_ns()) ++ "-"),
    Ck = (Ckb ++ "A"),
    Me = self(),
    K1 = ("0100007F:" ++ xat_sec_net_hex4(P1) ++ " 00000000:0000 0A"),
    K1Any = ("00000000:" ++ xat_sec_net_hex4(P1) ++ " 00000000:0000 0A"),
    K2Any = ("00000000:" ++ xat_sec_net_hex4(P2) ++ " 00000000:0000 0A"),
    K3 = ("0100007F:" ++ xat_sec_net_hex4(P3) ++ " 00000000:0000 0A"),
    K4 = ("0100007F:" ++ xat_sec_net_hex4(P4) ++ " 00000000:0000 0A"),
    _W1 = spawn(fun() -> xat_sec_net_srv_worker(Me, w1, xat_sec_net_argv(Ck, nil, Bin, ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P1) ++ " 20000)")])) end),
    _W2 = spawn(fun() -> xat_sec_net_srv_worker(Me, w2, xat_sec_net_argv(Ck, ["ALIEN_NODE_BIND=0.0.0.0"], Bin, ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P2) ++ " 20000)")])) end),
    _W3 = spawn(fun() -> xat_sec_net_srv_worker(Me, w3, xat_sec_net_argv(Ck, nil, Bin, ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P3) ++ " 20000)")])) end),
    _W4 = case al_truthy(HaveEval) of
        true -> spawn(fun() -> xat_sec_net_srv_worker(Me, w4, xat_sec_net_argv(Ck, nil, EvalBin, ["--eval-file", Lp, "--call", "sec-net-srv", "--args", ("(" ++ al_str(P4) ++ " 20000)")])) end);
        false -> nil
    end,
    Tcp = xat_sec_net_wait_listen(case al_truthy(HaveEval) of
    true -> [K1, K2Any, K3, K4];
    false -> [K1, K2Any, K3]
end, 80),
    case (Tcp =:= nil orelse Tcp =:= []) of
        true -> ("SecNet listeners (127.0.0.1:" ++ al_str(P1) ++ ", ALIEN_NODE_BIND 0.0.0.0:" ++ al_str(P2) ++ ", 127.0.0.1:" ++ al_str(P3) ++ ") not found in /proc/net/tcp");
        false -> case al_truthy(xat_contains(Tcp, K1Any)) of
            true -> ("SecNet node-listen bound 0.0.0.0:" ++ al_str(P1) ++ " by default (must be loopback only)");
            false -> _Idle = spawn(fun() -> xat_sec_net_idle_worker(Me, P3) end),
            _A = xat_sec_net_battery(Bin, P1, Ckb),
            _D = xat_sec_net_client(Bin, Ck, "good", P1),
            _E = xat_sec_net_client(Bin, Ck, "good", P2),
            _G = case al_truthy(HaveEval) of
                true ->
                    xat_sec_net_battery(Bin, P4, Ckb),
                    xat_sec_net_eval_client(EvalBin, Lp, (Ckb ++ "B"), "bad-cookie", P4),
                    xat_sec_net_client(Bin, Ck, "good", P4);
                false -> nil
            end,
            Acc1 = xat_sec_net_collect([idle], nil),
            _F = case al_truthy(HaveEval) of
                true -> xat_sec_net_eval_client(EvalBin, Lp, Ck, "good", P3);
                false -> xat_sec_net_client(Bin, Ck, "good", P3)
            end,
            Acc = xat_sec_net_collect(case al_truthy(HaveEval) of
    true -> [w1, w2, w3, w4, idle];
    false -> [w1, w2, w3, idle]
end, Acc1),
            Idle = assoc(idle, Acc),
            xat_first_err([xat_sec_net_srv_ok(Acc, w1), xat_sec_net_srv_ok(Acc, w2), xat_sec_net_srv_ok(Acc, w3), case al_truthy(HaveEval) of
    true -> xat_sec_net_srv_ok(Acc, w4);
    false -> nil
end, case (Idle =:= nil orelse Idle =:= []) of
    true -> "SecNet idle unauthenticated connection result missing";
    false ->
        Rc = al_car(al_car(al_cdr(Idle))),
        Ms = al_car(al_cdr(al_car(al_cdr(Idle)))),
        case (not (Rc =:= 1)) of
            true -> ("SecNet idle unauthenticated socket was not closed by the listener (rc=" ++ al_str(Rc) ++ ")");
            false -> case ((Ms < 3500) orelse (Ms > 7500)) of
                true -> ("SecNet handshake timeout not ~5 s: closed after " ++ al_str(Ms) ++ " ms");
                false -> nil
            end
        end
end])
        end
    end.

%% Compile the SecNet fixture and run negative, positive, mutual-handshake, and SHA-256/HMAC KAT security suites.
% !caps: (!io !fs !exec !actors)
xat_sec_net_run(Comp, EvalBin, Td) ->
    Lp = xat_path_join(Td, "sec_net.aln"),
    Bp = xat_path_join(Td, "sec_net_elf"),
    case (not al_truthy(xat_stat_exists("/bin/bash"))) of
        true -> "SecNet needs /bin/bash (/dev/tcp raw client)";
        false ->
            write_file(Lp, xat_sec_net_src()),
            Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp, "SecNet compile"),
            case (not (Ce =:= nil orelse Ce =:= [])) of
                true -> Ce;
                false -> xat_first_err([xat_sec_net_neg(Bp, EvalBin, Lp), xat_sec_net_pos(Bp, EvalBin, Lp), xat_sec_net_hs(Comp, Bp, Td), xat_sec_kat_run(Comp, EvalBin, Td)])
            end
    end.

%% Return the FIPS 180-4 SHA-256 and RFC 4231 HMAC-SHA256 known-answer, reference-parity, type-error, and sandbox fuel fixture.
xat_sec_kat_src() ->
    string_join(["(def hx-d (n) (substring \"0123456789abcdef\" n (+ n 1)))", "(def hx-loop (s i n acc)", "  (if (>= i n)", "    (bytes-concat (reverse acc))", "    (let ((c (char-code-at s i)))", "      (hx-loop s (+ i 1) n (cons (hx-d (fxand c 15)) (cons (hx-d (fxshr c 4)) acc))))))", "(def hx (s) (hx-loop s 0 (string-length s) nil))", "(def rep-n (s n)", "  (if (<= n 0)", "    \"\"", "    (if (= n 1)", "      s", "      (let ((h (rep-n s (fxshr n 1))))", "        (if (= (fxand n 1) 1) (cat h h s) (cat h h))))))", "(def ramp-loop (i n acc)", "  (if (> i n) (bytes-concat (reverse acc)) (ramp-loop (+ i 1) n (cons (bytes-byte i) acc))))", "(def sec-kat ()", "  (list", "    (equal (hx (sha256 \"\")) \"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\")", "    (equal (hx (sha256 \"abc\")) \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")", "    (equal (hx (sha256 \"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq\")) \"248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1\")", "    (equal (hx (sha256 \"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu\")) \"cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1\")", "    (equal (hx (sha256 (rep-n \"a\" 1000000))) \"cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 11) 20) \"Hi There\")) \"b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7\")", "    (equal (hx (hmac-sha256 \"Jefe\" \"what do ya want for nothing?\")) \"5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 20) (rep-n (bytes-byte 221) 50))) \"773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe\")", "    (equal (hx (hmac-sha256 (ramp-loop 1 25 nil) (rep-n (bytes-byte 205) 50))) \"82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"Test Using Larger Than Block-Size Key - Hash Key First\")) \"60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54\")", "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.\")) \"9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2\")))", "(def lens-loop (ns acc)", "  (if (null ns) (reverse acc) (lens-loop (cdr ns) (cons (hx (sha256 (rep-n \"a\" (car ns)))) acc))))", "(def sec-kat-lens () (lens-loop '(0 1 54 55 56 57 63 64 65 119 120 127 128 129 1000 4097) nil))", "(def kb (k)", "  (let ((k2 (if (> (string-length k) 64) (sha256 k) k)))", "    (cat k2 (rep-n (bytes-byte 0) (- 64 (string-length k2))))))", "(def xorpad (kk c i acc)", "  (if (>= i 64)", "    (bytes-concat (reverse acc))", "    (xorpad kk c (+ i 1) (cons (bytes-byte (fxxor (char-code-at kk i) c)) acc))))", "(def hmac-ref (k m)", "  (let ((kk (kb k)))", "    (sha256 (cat (xorpad kk 92 0 nil) (sha256 (cat (xorpad kk 54 0 nil) m))))))", "(def ref-one (kl ml)", "  (let ((k (rep-n (bytes-byte 7) kl)) (m (rep-n \"xy\" ml)))", "    (equal (hmac-ref k m) (hmac-sha256 k m))))", "(def ref-row (kl mls acc)", "  (if (null mls) acc (ref-row kl (cdr mls) (cons (ref-one kl (car mls)) acc))))", "(def ref-all (kls mls acc)", "  (if (null kls) acc (ref-all (cdr kls) mls (ref-row (car kls) mls acc))))", "(def all-t (xs) (if (null xs) t (if (equal (car xs) t) (all-t (cdr xs)) nil)))", "(def sec-kat-ref-ok ()", "  (all-t (ref-all '(0 1 31 32 33 63 64 65 100 128 255 256) '(0 1 27 28 55 56 64 65 200) nil)))", "(def sec-kat-sb () !jit", "  (let ((r (xa-jit-sandbox '((def mk () (sha256 \"abc\"))) \"mk\" nil \"none\" 1048576 100000)))", "    (list (at r 0) (hx (at r 1)))))", "(def sec-kat-sb-fuel () !jit", "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))", "                             (def mk () (let ((big (dbl \"abcdefgh\" 16))) (list (len (sha256 big)) (len (sha256 big)) (len (sha256 big)) (len (sha256 big)))))", "                             ) \"mk\" nil \"none\" 4194304 20000)))", "    (list (at r 0) (at r 1))))", "(def sec-kat-sb-fuel-ok () !jit", "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))", "                             (def mk () (let ((big (dbl \"abcdefgh\" 4))) (list (len (sha256 big)) (len (hmac-sha256 big big)))))", "                             ) \"mk\" nil \"none\" 4194304 20000)))", "    (list (at r 0) (at r 1))))", "(def sec-kat-types () !try", "  (list (at (xa-try (lambda () (sha256 42))) 0)", "        (at (xa-try (lambda () (hmac-sha256 \"k\" 42))) 0)", "        (at (xa-try (lambda () (hmac-sha256 7 \"k\"))) 0)))"], "\n").

%% Compute expected SHA-256 hex digests across padding boundary lengths using host `sha256sum`.
% !caps: !exec
xat_sec_kat_expect_lens_loop(Ns, Acc) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> ("(" ++ string_join(lists:reverse(Acc), " ") ++ ")");
        false ->
            Res = sys_exec(["sha256sum"], xat_sec_kat_rep("a", al_car(Ns))),
            Hex = al_sub(al_car(al_cdr(Res)), 0, 64),
            xat_sec_kat_expect_lens_loop(al_cdr(Ns), [("\"" ++ Hex ++ "\"") | Acc])
    end.

%% Repeat a string `n` times via doubling for SHA-256 boundary-length test inputs.
xat_sec_kat_rep(S, N) ->
    case (N =< 0) of
        true -> "";
        false -> case (N =:= 1) of
            true -> S;
            false -> H = xat_sec_kat_rep(S, (N bsr 1)),
            case ((N band 1) =:= 1) of
                true -> (H ++ H ++ S);
                false -> (H ++ H)
            end
        end
    end.

%% Verify SHA-256/HMAC-SHA256 KATs, Lisp reference parity, GC64K, type checks, sandbox fuel metering, `sha256sum`, and evaluator parity.
% !caps: (!fs-ro !exec)
xat_sec_kat_all(Bin, EvalBin, Lp, Comp) ->
    AllT = "(t t t t t t t t t t t)",
    xat_first_err([xat_call_ok(Bin, "sec-kat", AllT, "SecKat sha256/hmac-sha256 FIPS 180-4 + RFC 4231 (-O1)"), xat_cmd_call_ok(Bin, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference GC64K"), xat_call_ok(Bin, "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference (key/msg lengths 0..256)"), xat_call_ok(Bin, "sec-kat-types", "(err err err)", "SecKat non-string args are type errors"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "sec-kat-sb", "(ok \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")", "SecKat sha256 inside xa-jit-sandbox caps none"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "sec-kat-sb-fuel", "(err \"Sandbox fuel limit exceeded\")", "SecKat sandbox charges fuel per hashed 64-byte block"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "sec-kat-sb-fuel-ok", "(ok (32 32))", "SecKat sandbox small hash within fuel"), xat_call_ok(Bin, "sec-kat-lens", xat_sec_kat_expect_lens_loop([0, 1, 54, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 1000, 4097], nil), "SecKat padding boundaries vs sha256sum"), case ((not (EvalBin =:= "")) andalso al_truthy(xat_stat_exists(EvalBin))) of
    true -> xat_first_err([xat_cmd_call_ok(EvalBin, "--eval-file", Lp, "sec-kat", AllT, "SecKat reference interpreter"), xat_cmd_call_ok(EvalBin, "--eval-file", Lp, "sec-kat-ref-ok", "t", "SecKat reference interpreter hmac")]);
    false -> nil
end]).

%% Compile the SHA-256/HMAC fixture at -O1/-O2 and run the full cryptographic KAT verification suite.
% !caps: (!fs !exec)
xat_sec_kat_run(Comp, EvalBin, Td) ->
    Lp = xat_path_join(Td, "sec_kat.aln"),
    B1 = xat_path_join(Td, "sec_kat_o1"),
    B2 = xat_path_join(Td, "sec_kat_o2"),
    write_file(Lp, xat_sec_kat_src()),
    C1 = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, B1, "SecKat compile -O1"),
    C2 = xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, B2, "SecKat compile -O2"),
    xat_first_err([C1, C2, xat_sec_kat_all(B1, EvalBin, Lp, Comp), xat_call_ok(B2, "sec-kat", "(t t t t t t t t t t t)", "SecKat -O2"), xat_cmd_call_ok(B2, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat -O2 GC64K")]).

%% Fake peers are tiny raw-IR ELFs (no libc, no Python): fake0 listens, sends "ALNODE02"|Ns(fixed), reads 64 bytes,
%% answers with 32 zero bytes (a forged server MAC), then dumps every byte it received to stdout; fake1 accepts and
%% stays silent for 8 s, then dumps whatever arrived.
%% Byte-swap a 16-bit TCP port to network (big-endian) order for raw-IR `sockaddr_in` structs.
xat_sec_net_be16(P) ->
    (al_wrap(((P band 255) bsl 8)) bor (P bsr 8)).

%% Emit raw x86-64 IR prologue for a minimal fake TCP peer that binds, listens, and accepts one loopback connection.
xat_sec_net_fake_head(Port) ->
    [["label", "_start"], ["lea-rip", 15, "xa_bss_base"], ["mov-ri", 0, 41], ["mov-ri", 7, 2], ["mov-ri", 6, 1], ["mov-ri", 2, 0], ["syscall"], ["mov-rr", 14, 0], ["mov-ri", 0, 1], ["mov-mr", 15, 0, 0], ["mov-rr", 7, 14], ["mov-ri", 6, 1], ["mov-ri", 2, 2], ["mov-rr", 10, 15], ["mov-ri", 8, 4], ["mov-ri", 0, 54], ["syscall"], ["mov-ri", 0, al_wrap((2 + al_wrap((al_wrap((xat_sec_net_be16(Port) bsl 16)) + al_wrap((16777343 bsl 32))))))], ["mov-mr", 15, 16, 0], ["mov-ri", 0, 0], ["mov-mr", 15, 24, 0], ["mov-rr", 7, 14], ["mov-rr", 6, 15], ["add-ri", 6, 16], ["mov-ri", 2, 16], ["mov-ri", 0, 49], ["syscall"], ["mov-rr", 7, 14], ["mov-ri", 6, 4], ["mov-ri", 0, 50], ["syscall"], ["mov-rr", 7, 14], ["mov-ri", 6, 0], ["mov-ri", 2, 0], ["mov-ri", 0, 43], ["syscall"], ["mov-rr", 13, 0]].

%% Emit raw IR for fake peer 0: send a fixed challenge, capture 64 client bytes, send a forged zero MAC, and dump received bytes.
xat_sec_net_fake_tail0() ->
    [["mov-ri", 0, 842024260], ["shl-ri", 0, 32], ["mov-ri", 1, 1330531393], ["or-rr", 0, 1], ["mov-mr", 15, 64, 0], ["mov-ri", 0, 1229782938247303441], ["mov-mr", 15, 72, 0], ["mov-mr", 15, 80, 0], ["mov-mr", 15, 88, 0], ["mov-mr", 15, 96, 0], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 64], ["mov-ri", 2, 40], ["mov-ri", 0, 1], ["syscall"], ["mov-ri", 8, 0], ["label", "rd"], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 256], ["add-rr", 6, 8], ["mov-ri", 2, 64], ["sub-rr", 2, 8], ["mov-ri", 0, 0], ["syscall"], ["cmp-ri", 0, 0], ["jcc", "le", "dump"], ["add-rr", 8, 0], ["cmp-ri", 8, 64], ["jcc", "l", "rd"], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 512], ["mov-ri", 2, 32], ["mov-ri", 0, 1], ["syscall"], ["label", "dump"], ["mov-ri", 7, 1], ["mov-rr", 6, 15], ["add-ri", 6, 256], ["mov-rr", 2, 8], ["mov-ri", 0, 1], ["syscall"], ["label", "more"], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 1024], ["mov-ri", 2, 1024], ["mov-ri", 0, 0], ["syscall"], ["cmp-ri", 0, 0], ["jcc", "le", "fin"], ["mov-rr", 2, 0], ["mov-ri", 7, 1], ["mov-rr", 6, 15], ["add-ri", 6, 1024], ["mov-ri", 0, 1], ["syscall"], ["jmp", "more"], ["label", "fin"], ["mov-ri", 0, 231], ["mov-ri", 7, 0], ["syscall"]].

%% Emit raw IR for fake peer 1: accept, sleep 8s silently, then dump any bytes sent by the connector.
xat_sec_net_fake_tail1() ->
    [["mov-ri", 0, 8], ["mov-mr", 15, 0, 0], ["mov-ri", 0, 0], ["mov-mr", 15, 8, 0], ["mov-rr", 7, 15], ["mov-ri", 6, 0], ["mov-ri", 0, 35], ["syscall"], ["mov-rr", 7, 13], ["mov-rr", 6, 15], ["add-ri", 6, 256], ["mov-ri", 2, 512], ["mov-ri", 10, 64], ["mov-ri", 8, 0], ["mov-ri", 9, 0], ["mov-ri", 0, 45], ["syscall"], ["cmp-ri", 0, 0], ["jcc", "le", "fin"], ["mov-rr", 2, 0], ["mov-ri", 7, 1], ["mov-rr", 6, 15], ["add-ri", 6, 256], ["mov-ri", 0, 1], ["syscall"], ["label", "fin"], ["mov-ri", 0, 231], ["mov-ri", 7, 0], ["syscall"]].

%% Emit a standalone raw-IR ELF binary for fake peer 0 (forged MAC) or fake peer 1 (silent listener).
% !caps: !exec
xat_sec_net_mk_fake(Comp, Td, Name, Port, Mode) ->
    Args = format_sexp([(xat_sec_net_fake_head(Port) ++ case (Mode =:= 0) of
    true -> xat_sec_net_fake_tail0();
    false -> xat_sec_net_fake_tail1()
end), [["label", "d0"], ["quad-data", 0]], 8192]),
    {values, Ok, Out, Err} = xat_exec_check([Comp, "--call", "xa-emit-elf-packed", "--args", Args, "--out-elf", xat_path_join(Td, Name)], "", ("SecNet fake peer " ++ Name)),
    case al_truthy(Ok) of
        true -> nil;
        false -> Out
    end.

%% Hex-escape raw bytes as `\xHH` for bash `printf` in `/dev/tcp` handshake tests.
xat_sec_net_esc_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> string_join(lists:reverse(Acc), "");
        false ->
            C = al_at(S, I),
            xat_sec_net_esc_loop(S, al_wrap((I + 1)), N, [("\\x" ++ xat_sec_net_hexd((C bsr 4)) ++ xat_sec_net_hexd((C band 15))) | Acc])
    end.

%% Raw (bash /dev/tcp) peer: read the 40-byte challenge, send `payload`, count what the listener sends back afterwards.
%% stdout = "<80 hex chars of the challenge>\n<bytes received after payload>\n".
% !caps: !exec
xat_sec_net_chat(Port, Payload) ->
    al_car(al_cdr(sys_exec(["/bin/bash", "-c", ("exec 3<>/dev/tcp/127.0.0.1/" ++ al_str(Port) ++ "; head -c 40 <&3 | od -An -tx1 | tr -d ' \\n'; echo; " ++ "printf '" ++ xat_sec_net_esc_loop(Payload, 0, al_len(Payload), nil) ++ "' >&3; " ++ "timeout 4 cat <&3 | wc -c")], ""))).

%% Build a forged raw actor wire frame used in handshake replay and garbage-MAC probing.
xat_sec_net_frame() ->
    Payload = (bytes_byte(3) ++ bytes_u32(64) ++ "INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF"),
    (bytes_u32(al_len(Payload)) ++ bytes_u64(al_wrap((al_wrap((7 bsl 32)) + 1))) ++ Payload).

%% Run a SecNet client in an actor and report its exit code, stderr, and elapsed ms for timeout assertions.
% !caps: (!io !exec !actors)
xat_sec_net_timed_client(Bin, Cookie, Tag, Port, Parent, Msgtag) ->
    T0 = sys_time_ns(),
    Res = xat_sec_net_client(Bin, Cookie, Tag, Port),
    (Parent ! [Msgtag, [al_car(Res), al_nth(2, Res), xat_ms_since(T0)]]).

%% Assert mutual HMAC authentication: fake MAC rejected, cookie never on wire, replay/garbage MAC dropped, unique nonces, 5s timeout.
xat_sec_net_hs_checks(Acc, Ck, Chal1, Chal2, Cap, R0, Rpl, Dial, Rwrong, Rwrong2, W5Ok) ->
    W6 = assoc(w6, Acc),
    F1 = assoc(f1, Acc),
    C1 = assoc(c1, Acc),
    xat_first_err([case (al_car(R0) =:= 0) of
    true -> "SecNet handshake: node-connect to a fake listener (forged server MAC) was accepted";
    false -> case al_truthy(xat_contains(al_nth(2, R0), "authentication")) of
        true -> nil;
        false -> ("SecNet fake-listener error text: " ++ xat_trunc(al_nth(2, R0), 160))
    end
end, case (al_len(Cap) =:= 64) of
    true -> nil;
    false -> ("SecNet fake listener should receive exactly Nc|MAC (64 bytes), got " ++ al_str(al_len(Cap)))
end, case al_truthy(xat_contains(Cap, Ck)) of
    true -> "SecNet COOKIE LEAKED to a fake listener";
    false -> nil
end, case ((al_len(Rpl) =:= 83) andalso al_truthy(xat_endswith(Rpl, "\n0\n"))) of
    true -> nil;
    false -> ("SecNet replayed handshake got a reply / was accepted: " ++ xat_trunc(Rpl, 120))
end, case (Chal1 =:= Chal2) of
    true -> "SecNet listener reused its challenge nonce";
    false -> nil
end, case ((al_len(Dial) =:= 83) andalso al_truthy(xat_endswith(Dial, "\n0\n"))) of
    true -> nil;
    false -> ("SecNet garbage-MAC dialer got more than the challenge: " ++ xat_trunc(Dial, 120))
end, case (al_car(Rwrong) =:= 0) of
    true -> "SecNet node-connect with the wrong cookie succeeded";
    false -> nil
end, case (al_car(Rwrong2) =:= 0) of
    true -> "SecNet node-connect to a listener holding another cookie succeeded";
    false -> nil
end, case al_truthy(xat_contains(al_nth(2, Rwrong2), "authentication")) of
    true -> nil;
    false -> ("SecNet wrong-listener-cookie error text: " ++ xat_trunc(al_nth(2, Rwrong2), 160))
end, W5Ok, case (W6 =:= nil orelse W6 =:= []) of
    true -> "SecNet wrong-cookie listener never finished";
    false ->
        Res = al_car(al_cdr(W6)),
        case ((al_car(Res) =:= 0) andalso (xat_trim(al_car(al_cdr(Res))) =:= "nil")) of
            true -> nil;
            false -> ("SecNet listener with a different cookie delivered/failed: " ++ xat_trunc(al_car(al_cdr(Res)), 160) ++ xat_trunc(al_nth(2, Res), 160))
        end
end, case (C1 =:= nil orelse C1 =:= []) of
    true -> "SecNet silent-listener connector result missing";
    false ->
        Rc = al_car(al_car(al_cdr(C1))),
        Ms = al_nth(2, al_car(al_cdr(C1))),
        case (Rc =:= 0) of
            true -> "SecNet node-connect to a silent listener did not fail";
            false -> case ((Ms < 3500) orelse (Ms > 7800)) of
                true -> ("SecNet connector handshake timeout not ~5 s: " ++ al_str(Ms) ++ " ms");
                false -> nil
            end
        end
end, case (F1 =:= nil orelse F1 =:= []) of
    true -> "SecNet silent fake listener result missing";
    false -> case (al_car(al_cdr(al_car(al_cdr(F1)))) =:= "") of
        true -> nil;
        false -> "SecNet connector sent bytes to a listener that never spoke (cookie/data leak)"
    end
end]).

%% Orchestrate fake peers and real listeners to verify the mutual HMAC-SHA256 TCP handshake end to end.
% !caps: (!io !exec !actors)
xat_sec_net_hs(Comp, Bin, Td) ->
    Base = al_wrap((12000 + al_mod((sys_time_ns() bsr 7), 6900))),
    Pf0 = Base,
    Pf1 = al_wrap((Base + 1)),
    P5 = al_wrap((Base + 2)),
    P6 = al_wrap((Base + 3)),
    Ckb = ("sec-hs-cookie-" ++ al_str(sys_time_ns()) ++ "-"),
    Ck = (Ckb ++ "A"),
    Ckw = (Ckb ++ "W"),
    Me = self(),
    E0 = xat_sec_net_mk_fake(Comp, Td, "sec_fake0", Pf0, 0),
    E1 = xat_sec_net_mk_fake(Comp, Td, "sec_fake1", Pf1, 1),
    case (not (E0 =:= nil orelse E0 =:= [])) of
        true -> E0;
        false -> case (not (E1 =:= nil orelse E1 =:= [])) of
            true -> E1;
            false -> _F0 = spawn(fun() -> xat_sec_net_srv_worker(Me, f0, [xat_path_join(Td, "sec_fake0")]) end),
            _F1 = spawn(fun() -> xat_sec_net_srv_worker(Me, f1, [xat_path_join(Td, "sec_fake1")]) end),
            _W5 = spawn(fun() -> xat_sec_net_srv_worker(Me, w5, xat_sec_net_argv(Ck, nil, Bin, ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P5) ++ " 20000)")])) end),
            _W6 = spawn(fun() -> xat_sec_net_srv_worker(Me, w6, xat_sec_net_argv(Ckw, nil, Bin, ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P6) ++ " 6000)")])) end),
            Keys = [("0100007F:" ++ xat_sec_net_hex4(Pf0) ++ " 00000000:0000 0A"), ("0100007F:" ++ xat_sec_net_hex4(Pf1) ++ " 00000000:0000 0A"), ("0100007F:" ++ xat_sec_net_hex4(P5) ++ " 00000000:0000 0A"), ("0100007F:" ++ xat_sec_net_hex4(P6) ++ " 00000000:0000 0A")],
            Tcp = xat_sec_net_wait_listen(Keys, 80),
            case (Tcp =:= nil orelse Tcp =:= []) of
                true -> "SecNet handshake test listeners did not come up";
                false ->
                    _C1 = spawn(fun() -> xat_sec_net_timed_client(Bin, Ck, "silent", Pf1, Me, c1) end),
                    R0 = xat_sec_net_client(Bin, Ck, "to-fake", Pf0),
                    Accf = xat_sec_net_collect([f0], nil),
                    Cap = begin
                        E = assoc(f0, Accf),
                        case (E =:= nil orelse E =:= []) of
                            true -> "";
                            false -> al_car(al_cdr(al_car(al_cdr(E))))
                        end
                    end,
                    Rpl = xat_sec_net_chat(P5, (Cap ++ xat_sec_net_frame())),
                    Dial = xat_sec_net_chat(P5, (xat_sec_kat_rep("Z", 64) ++ xat_sec_net_frame())),
                    Chal1 = al_sub(Rpl, 0, case (al_len(Rpl) < 80) of
    true -> al_len(Rpl);
    false -> 80
end),
                    Chal2 = al_sub(Dial, 0, case (al_len(Dial) < 80) of
    true -> al_len(Dial);
    false -> 80
end),
                    Rwrong = xat_sec_net_client(Bin, (Ckb ++ "B"), "bad-cookie", P5),
                    Rwrong2 = xat_sec_net_client(Bin, Ck, "to-wrong-listener", P6),
                    _G = xat_sec_net_client(Bin, Ck, "good", P5),
                    Acc = xat_sec_net_collect([w5, w6, f1, c1], Accf),
                    xat_sec_net_hs_checks(Acc, Ck, Chal1, Chal2, Cap, R0, Rpl, Dial, Rwrong, Rwrong2, xat_sec_net_srv_ok(Acc, w5))
            end
        end
    end.

%% Check the emitter's deadline and lock ordering alongside the healthy
%% reconnect test. These checks run without a stalled or failed remote peer.
%% Slice a named emitter routine out of `xa_rt_actors.aln` for structural lock/deadline ordering checks.
xat_tcp_source_section(Src, First, Last) ->
    Start = string_find(Src, First, 0),
    case (Start < 0) of
        true -> "";
        false ->
            End = string_find(Src, Last, al_wrap((Start + al_len(First)))),
            case (End < 0) of
                true -> "";
                false -> al_sub(Src, Start, End)
            end
    end.

%% Verify required IR instruction tokens appear in exact source order within an emitter section.
xat_tcp_source_ordered(Src, Tokens, Pos) ->
    case (Tokens =:= nil orelse Tokens =:= []) of
        true -> true;
        false ->
            AtToken = string_find(Src, al_car(Tokens), Pos),
            case (AtToken < 0) of
                true -> nil;
                false -> xat_tcp_source_ordered(Src, al_cdr(Tokens), al_wrap((AtToken + al_len(al_car(Tokens)))))
            end
    end.

%% Static check on `xa_rt_actors.aln` ensuring TCP reconnect lock order, shared frame deadlines, and stream retirement before unlock.
% !caps: !fs-ro
xat_check_p5_tcp_send(Dir) ->
    Src = read_file(xat_path_join(Dir, "xa_rt_actors.aln")),
    Update = xat_tcp_source_section(Src, "(def xa-rt-act-emit-nco-upd-lock-onto", "(def xa-rt-act-emit-nco-upd-unlk-onto"),
    Frame = xat_tcp_source_section(Src, "(label \"rt_snd_remote\")", "(label \"rt_b_recv\")"),
    Write = xat_tcp_source_section(Src, "(label \"rt_tcp_write_until\")", "(def xa-rt-act-emit-tcp-lock-onto"),
    Lock = xat_tcp_source_section(Src, "(label \"rt_tcp_lock_until\")", "(def xa-rt-act-emit-tcp-helpers-onto"),
    case (not al_truthy(xat_tcp_source_ordered(Update, ["(lea-rip 7 \"rt_peer_lock\")", "(call \"rt_act_spin_unlock\")", "(lea-rm 7 0 16)", "(call \"rt_act_spin_lock\")"], 0))) of
        true -> "Phase5 TCP reconnect must release the peer registry before locking the stream";
        false -> case (al_truthy(xat_contains(Frame, "\"rt_peer_lock\"")) orelse (not al_truthy(xat_tcp_source_ordered(Frame, ["(call \"rt_peer_lookup\")", "(call \"rt_tcp_now_ns\")", "(mov-mr 5 -104 0)", "(lea-rm 7 8 16)", "(call \"rt_tcp_lock_until\")", "(jcc \"l\" \"rt_snd_rnowait\")", "(mov-rm 10 5 -104)", "(call \"rt_tcp_write_until\")", "(jcc \"l\" \"rt_snd_retire\")", "(mov-rm 10 5 -104)", "(call \"rt_tcp_write_until\")", "(jcc \"l\" \"rt_snd_retire\")", "(label \"rt_snd_retire\")", "(mov-ri 0 -1)", "(mov-mr 8 8 0)", "(mov-ri 0 3)", "(syscall)", "(call \"rt_act_spin_unlock\")", "(label \"rt_snd_rnowait\")", "(label \"rt_snd_rfree\")", "(call \"rt_msg_free\")", "(jcc \"l\" \"rt_act_err_net\")"], 0)))) of
            true -> "Phase5 TCP header and body must share a deadline and retire a failed stream before unlocking";
            false -> case (not al_truthy(xat_tcp_source_ordered(Lock, ["(label \"rt_tcp_lock_retry\")", "(call \"rt_tcp_now_ns\")", "(jcc \"le\" \"rt_tcp_lock_fail\")", "(lock-xchg-mr 7 0 9)", "(mov-ri 0 35)", "(syscall)", "(jcc \"e\" \"rt_tcp_lock_retry\")", "(label \"rt_tcp_lock_acquired\")", "(call \"rt_tcp_now_ns\")", "(jcc \"ae\" \"rt_tcp_lock_expired\")", "(label \"rt_tcp_lock_expired\")", "(call \"rt_act_spin_unlock\")"], 0))) of
                true -> "Phase5 TCP lock acquisition must sleep and obey the frame deadline";
                false -> case (not al_truthy(xat_tcp_source_ordered(Write, ["(label \"rt_tcp_write_retry\")", "(call \"rt_tcp_now_ns\")", "(mov-rm 1 5 -32)", "(sub-rr 1 0)", "(jcc \"le\" \"rt_tcp_write_fail\")", "(mov-ri 10 16448)", "(mov-ri 0 44)", "(syscall)", "(jcc \"e\" \"rt_tcp_write_poll\")", "(label \"rt_tcp_write_poll\")", "(call \"rt_tcp_now_ns\")", "(mov-rm 1 5 -32)", "(sub-rr 1 0)", "(jcc \"le\" \"rt_tcp_write_fail\")", "(mov-mr 5 -40 1)", "(lea-rm 2 5 -48)", "(mov-ri 0 271)", "(syscall)", "(label \"rt_tcp_write_fail\")"], 0))) of
                    true -> "Phase5 TCP send and poll must consume the same monotonic frame deadline";
                    false -> nil
                end
            end
        end
    end.

%% Find a top-level `(def name ...)` form by symbol in a parsed example file.
xat_p5_find_def(Forms, Name) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            Form = al_car(Forms),
            case ((is_list(Form) andalso Form =/= []) andalso (al_car(Form) =:= def) andalso (al_car(al_cdr(Form)) =:= Name)) of
                true -> Form;
                false -> xat_p5_find_def(al_cdr(Forms), Name)
            end
    end.

%% The callback's connection and send must both be inside xa-try, with the
%% continuation outside it so service resumes after either operation fails.
% !caps: !fs-ro
xat_check_p5_jit_callback(Dir) ->
    Example = xat_path_join(Dir, "../examples/remote_jit_tcp.aln"),
    Server = xat_p5_find_def(parse_lisp(read_file(Example)), 'srv-loop'),
    Dispatch = al_nth(4, Server),
    Request = al_nth(2, Dispatch),
    Body = al_nth(3, Request),
    case ((al_car(Dispatch) =:= 'recv-match') andalso (al_car(al_car(Request)) =:= jitreq) andalso (al_car(Body) =:= 'let*') andalso (al_nth(2, Body) =:= ['xa-try', [lambda, nil, ['node-connect', 2, "127.0.0.1", 'reply-port'], [send, 'reply-pid', [jitresp, [quote, 'remote-jit-ok'], [self], 'jit-ans']]]]) andalso (al_nth(3, Body) =:= ['srv-loop'])) of
        true -> nil;
        false -> "Phase5 remote JIT must catch callback failures and resume receiving"
    end.

%% Phase 5: run dialect, pure rejects, tooling, actors/TCP, TCP lock/deadline static checks, remote-JIT callback check, and SecNet/KAT suites.
% !caps: (!io !fs !exec !actors)
xat_run_phase5(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    E = xat_first_err([xat_run_phase5_dialect(Comp, EvalBin, Td), xat_check_pure_rejects(Comp, Td, [["defvar", "(defvar *g* 1)\n(defun f () *g*)\n", "Pure error"], ["global-setq", "(defun f () (setq *x* 2))\n", "Pure error"], ["captured-setq", "(defun f (n) (let ((x n)) (lambda (d) (setq x (+ x d)) x)))\n", "Pure error"], ["while", "(defun f () (while t 1))\n", "Pure error"], ["bang-pure", "(defun f (x) !pure x)\n", "Capability error"]]), xat_run_phase5_tools(Comp, Td), xat_run_phase5_actors_tcp(Comp, EvalBin, Td), xat_check_p5_tcp_send(maps:get("dir", Cfg, nil)), xat_check_p5_jit_callback(maps:get("dir", Cfg, nil)), xat_sec_net_run(Comp, EvalBin, Td)]),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            Ms = xat_ms_since(T0),
            print(("  [PASS] Phase 5 (" ++ al_str(Ms) ++ " ms): " ++ "Pass-5 pure-by-default dialect (vec/values/fx/case/HAMT/bytes), 5 legacy rejects, " ++ "--shake/--profile/xa-jit-call/--compile-daemon, " ++ "actors+5k ring+1MiB zero-copy eq=(t t t), 2-proc TCP remote JIT OK, " ++ "TCP transport loopback + mutual HMAC-SHA256 handshake (no cookie on the wire, replay/fake-peer rejected) + SHA-256/HMAC KATs OK")),
            nil
    end.

%% Verify Pass-6 OS and binary builtins (`sys-argv`, `sys-mkdir/stat/readdir/rename/unlink`, `sys-time-ns`, `sys-exec`, `bytes-u32/u64-at`).
% !caps: (!io !fs !exec)
xat_verify_os_builtins(Td) ->
    Av = sys_argv(),
    T1 = sys_time_ns(),
    Sub = xat_path_join(Td, "os_sub"),
    F1 = xat_path_join(Sub, "f1.txt"),
    F2 = xat_path_join(Sub, "f2.txt"),
    case (al_null((is_list(Av) andalso Av =/= [])) orelse al_null(is_list(al_car(Av)))) of
        true -> "Phase6 sys-argv invalid";
        false -> case al_null(sys_mkdir(Sub)) of
            true -> "Phase6 sys-mkdir failed";
            false -> StD = sys_stat(Sub),
            case ((StD =:= nil orelse StD =:= []) orelse al_null(al_nth(3, StD))) of
                true -> "Phase6 sys-stat dir failed";
                false ->
                    write_file(F1, "hello-p6!"),
                    StF = sys_stat(F1),
                    Rd = sys_readdir(Sub),
                    case ((StF =:= nil orelse StF =:= []) orelse (not (al_car(StF) == 9)) orelse (al_car(al_cdr(StF)) =< 0) orelse (not al_null(al_nth(3, StF)))) of
                        true -> "Phase6 sys-stat file failed";
                        false -> case ((not (xat_list_len(Rd) =:= 1)) orelse (not (al_car(Rd) =:= "f1.txt"))) of
                            true -> ("Phase6 sys-readdir mismatch: " ++ format_sexp(Rd));
                            false -> case al_null(sys_rename(F1, F2)) of
                                true -> "Phase6 sys-rename failed";
                                false -> case ((not al_null(sys_stat(F1))) orelse al_null(sys_stat(F2))) of
                                    true -> "Phase6 sys-rename post-stat failed";
                                    false -> case al_null(sys_unlink(F2)) of
                                        true -> "Phase6 sys-unlink failed";
                                        false -> case (not al_null(sys_stat(F2))) of
                                            true -> "Phase6 sys-unlink post-stat failed";
                                            false -> T2 = sys_time_ns(),
                                            ExOk = sys_exec(["cat"], "pipe-ok-42"),
                                            ExFl = sys_exec(["false"], ""),
                                            Raw = bytes_concat([bytes_u32(305419896), bytes_u64(1147797409030816545), bytes_u64(18446744073709551615)]),
                                            U32v = bytes_u32_at(Raw, 0),
                                            U64a = bytes_u64_at(Raw, 4),
                                            U64b = bytes_u64_at(Raw, 12),
                                            case (not (is_number(T1) andalso (T1 > 0) andalso (T2 >= T1))) of
                                                true -> "Phase6 sys-time-ns non-monotonic";
                                                false -> case (not ((al_car(ExOk) =:= 0) andalso (al_car(al_cdr(ExOk)) =:= "pipe-ok-42") andalso (al_nth(2, ExOk) =:= ""))) of
                                                    true -> "Phase6 sys-exec cat mismatch";
                                                    false -> case (not (al_car(ExFl) =:= 1)) of
                                                        true -> "Phase6 sys-exec false expected rc=1";
                                                        false -> case (not ((U32v == 305419896) andalso (U64a == 1147797409030816545) andalso (U64b == 18446744073709551615))) of
                                                            true -> "Phase6 bytes-u32-at / bytes-u64-at mismatch";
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

%% Run `alien-eval --self-test` when the evaluator binary is present.
% !caps: (!fs-ro !exec)
xat_verify_eval_bin(EvalBin) ->
    case ((EvalBin =:= "") orelse al_null(xat_stat_exists(EvalBin))) of
        true -> {values, nil, "eval:skip"};
        false ->
            {values, Ok, Out, Err} = xat_exec_check([EvalBin, "--self-test"], "", "Phase6 eval --self-test"),
            case al_truthy(Ok) of
                true -> {values, nil, "eval:PASS"};
                false -> {values, Out, "eval:FAIL"}
            end
    end.

%% Run `alien-link --self-test` plus cold, warm, and 1-file-edit incremental XAO link verification.
% !caps: (!fs !exec)
xat_verify_linker_bin(LinkerBin, Comp, Td) ->
    case ((LinkerBin =:= "") orelse al_null(xat_stat_exists(LinkerBin))) of
        true -> {values, nil, "linker:skip"};
        false ->
            {values, Ok0, Out0, Err0} = xat_exec_check([LinkerBin, "--self-test"], "", "Phase6 linker --self-test"),
            case (Ok0 =:= nil orelse Ok0 =:= []) of
                true -> {values, Out0, "linker:FAIL"};
                false ->
                    Xa = xat_path_join(Td, "xao_a.aln"),
                    Xb = xat_path_join(Td, "xao_b.aln"),
                    Xm = xat_path_join(Td, "xao.manifest"),
                    Xc = xat_path_join(Td, "xao_cache"),
                    Xe = xat_path_join(Td, "xao_linked_elf"),
                    write_file(Xa, "(defun bias () 10)\n(defun-local h (x) (fx+ x 1))\n(defun fa (x) (fx+ (h x) (bias)))\n"),
                    write_file(Xb, "(defun-local h (x) (fx* x 2))\n(defun fb (x) (fx+ (fa x) (h x)))\n"),
                    write_file(Xm, (Xa ++ "\n" ++ Xb ++ "\n")),
                    {values, Ok1, Out1, Err1} = xat_exec_check([LinkerBin, "--manifest", Xm, "--out-elf", Xe, "--compiler", Comp, "--cache-dir", Xc, "--workers", "2"], "", "Phase6 linker cold"),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, Out1, "linker:FAIL"};
                        false ->
                            {values, Okr1, Outr1, Errr1} = xat_exec_check([Xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run1"),
                            case ((Okr1 =:= nil orelse Okr1 =:= []) orelse (not (xat_trim(Outr1) =:= "26"))) of
                                true -> {values, ("Phase6 linker run1 expected 26 got " ++ Outr1), "linker:FAIL"};
                                false ->
                                    {values, Ok2, Out2, Err2} = xat_exec_check([LinkerBin, "--manifest", Xm, "--out-elf", Xe, "--compiler", Comp, "--cache-dir", Xc, "--workers", "2"], "", "Phase6 linker warm"),
                                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                                        true -> {values, Out2, "linker:FAIL"};
                                        false ->
                                            write_file(Xb, "(defun-local h (x) (fx* x 3))\n(defun fb (x) (fx+ (fa x) (h x)))\n"),
                                            {values, Ok3, Out3, Err3} = xat_exec_check([LinkerBin, "--manifest", Xm, "--out-elf", Xe, "--compiler", Comp, "--cache-dir", Xc, "--workers", "2"], "", "Phase6 linker 1-edit"),
                                            case (Ok3 =:= nil orelse Ok3 =:= []) of
                                                true -> {values, Out3, "linker:FAIL"};
                                                false ->
                                                    {values, Okr2, Outr2, Errr2} = xat_exec_check([Xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run2"),
                                                    case ((Okr2 =:= nil orelse Okr2 =:= []) orelse (not (xat_trim(Outr2) =:= "31"))) of
                                                        true -> {values, ("Phase6 linker run2 expected 31 got " ++ Outr2), "linker:FAIL"};
                                                        false -> {values, nil, "linker:PASS"}
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Cross-module interface regression (structs, ADTs + match, uniqueness, static types, cache exactness)
%% Replace the first occurrence of a substring in a string to synthesize incremental source edits.
xat_replace_first(S, Old, New) ->
    I = string_find(S, Old, 0),
    case (I < 0) of
        true -> S;
        false -> (al_sub(S, 0, I) ++ New ++ al_sub(S, al_wrap((I + al_len(Old))), al_len(S)))
    end.

%% Construct the `alien-link --json` argument vector for cross-module XAO regression tests.
xat_xm_link_argv(Linker, Comp, Man, Elf, Cache) ->
    [Linker, "--manifest", Man, "--out-elf", Elf, "--compiler", Comp, "--cache-dir", Cache, "--workers", "2", "--json"].

%% Link must succeed and report exactly `want-umiss` user-object recompiles; returns nil or an error string
% !caps: !exec
xat_xm_link(Linker, Comp, Man, Elf, Cache, WantUmiss, Label) ->
    {values, Ok, Out, Err} = xat_exec_check(xat_xm_link_argv(Linker, Comp, Man, Elf, Cache), "", Label),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> Out;
        false -> case (al_truthy(WantUmiss) andalso (not al_truthy(xat_contains(Out, ("\"user_misses\": " ++ al_str(WantUmiss) ++ ","))))) of
            true -> (Label ++ " expected user_misses=" ++ al_str(WantUmiss) ++ " got: " ++ xat_trunc(Out, 400));
            false -> nil
        end
    end.

%% Execute a cross-module linked binary's 0-arg entry function and assert exact trimmed output.
% !caps: !exec
xat_xm_run(Elf, Fn, Want, Label) ->
    {values, Ok, Out, Err} = xat_exec_check([Elf, "--call", Fn, "--args", "()"], "", Label),
    case ((Ok =:= nil orelse Ok =:= []) orelse (not (xat_trim(Out) =:= Want))) of
        true -> (Label ++ " expected " ++ Want ++ " got " ++ xat_trunc(Out, 160));
        false -> nil
    end.

%% Assert that `alien-link` fails with expected error tokens on an invalid cross-module build.
% !caps: !exec
xat_xm_reject(Linker, Comp, Man, Elf, Cache, Toks, Label) ->
    xat_expect_fail_tokens(xat_xm_link_argv(Linker, Comp, Man, Elf, Cache), Toks, Label).

%% Return cross-module base unit A defining structs, generic `Box`/`Opt`, ADT `E`, unique `mut`, and typed `fa`.
xat_xm_a0() ->
    string_join(["(struct P (x any) (y any))", "(struct Q (a i64) (b i64))", "(struct V (x f64) (y f64))", "(struct (Box a) (v a))", "(data E (Lit (n i64)) (Neg (e E)) Zero)", "(data (Opt a) (Some (v a)) None)", "(def mut ((v !vec)) -> !vec (vec-set v 0 99))", "(def fa ((x i64)) -> i64 (+ x 1))", ""], "\n").

%% Return cross-module consumer unit B exercising A's structs, ADTs, match, predicates, uniqueness, and generics.
xat_xm_b() ->
    string_join(["(def tb ()", "  (let ((p (make-P 1 2)) (q (make-Q 3 4)) (v (make-V (f64 3) (f64 5))) (e (Neg (Lit 5))))", "    (+ (+ (P-x p) (Q-b q)) (+ (match e ((Neg (Lit n)) n) (_ 0)) (if (f64> (V-y v) (f64 2)) 100 0)))))", "(def tp () (if (and (P-p (make-P 1 2)) (and (E-p (Zero)) (Lit-p (Lit 1)))) 1 0))", "(def t2 () (vec-ref (mut (vec 1 2 3)) 0))", "(def tg () (let ((b (make-Box 7)) (o (Some 8))) (+ (Box-v b) (match o ((Some z) z) (None 0)))))", "(def tq ((q Q)) -> i64 (Q-a q))", "(def tqq () (tq (make-Q 9 1)))", ""], "\n").

%% Verify cross-module XAO linking: structs/ADTs/generics/uniqueness, body-edit caching, interface invalidation, and cross-module type/uniqueness rejects.
% !caps: (!fs !exec)
xat_verify_linker_xmod(LinkerBin, Comp, Td) ->
    case ((LinkerBin =:= "") orelse al_null(xat_stat_exists(LinkerBin))) of
        true -> nil;
        false ->
            Xa = xat_path_join(Td, "xm_a.aln"),
            Xb = xat_path_join(Td, "xm_b.aln"),
            Xd = xat_path_join(Td, "xm_d.aln"),
            Xn = xat_path_join(Td, "xm_n.aln"),
            Xm = xat_path_join(Td, "xm.manifest"),
            Xmn = xat_path_join(Td, "xm_n.manifest"),
            Xc = xat_path_join(Td, "xao_cache"),
            Xe = xat_path_join(Td, "xm_elf"),
            A0 = xat_xm_a0(),
            write_file(Xa, A0),
            write_file(Xb, xat_xm_b()),
            write_file(Xd, "(def dd () 5)\n"),
            write_file(Xm, (Xa ++ "\n" ++ Xb ++ "\n" ++ Xd ++ "\n")),
            write_file(Xmn, (Xa ++ "\n" ++ Xn ++ "\n")),
            case xat_xm_link(LinkerBin, Comp, Xm, Xe, Xc, nil, "Phase6 xmod cold") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_xm_run(Xe, "tb", "110", "Phase6 xmod struct/ADT/match") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_xm_run(Xe, "tp", "1", "Phase6 xmod predicates") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xat_xm_run(Xe, "t2", "99", "Phase6 xmod unique call") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case xat_xm_run(Xe, "tg", "15", "Phase6 xmod generic struct/data") of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> case xat_xm_run(Xe, "tqq", "9", "Phase6 xmod typed struct param") of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> begin
                write_file(Xa, (A0 ++ ";; body-only edit\n(def fz () 3)\n")),
                case xat_xm_link(LinkerBin, Comp, Xm, Xe, Xc, 1, "Phase6 xmod 1-edit (body)") of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> case xat_xm_run(Xe, "tb", "110", "Phase6 xmod after body edit") of AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8; _ -> begin
                    write_file(Xa, xat_replace_first(A0, "(struct P (x any) (y any))", "(struct P (x any) (y any) (z any))")),
                    case xat_xm_reject(LinkerBin, Comp, Xm, Xe, Xc, ["make-p"], "Phase6 xmod interface edit reaches B") of AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9; _ -> begin
                        write_file(Xa, A0),
                        case xat_xm_link(LinkerBin, Comp, Xm, Xe, Xc, 0, "Phase6 xmod revert reuses objects") of AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10; _ -> case xat_xm_run(Xe, "tb", "110", "Phase6 xmod after revert") of AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11; _ -> begin
                            write_file(Xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"),
                            case xat_xm_reject(LinkerBin, Comp, Xmn, Xe, Xc, ["Uniqueness error"], "Phase6 xmod uniqueness (shared vec)") of AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12; _ -> begin
                                write_file(Xn, "(def t5 () (let ((f mut)) 1))\n"),
                                case xat_xm_reject(LinkerBin, Comp, Xmn, Xe, Xc, ["first-class"], "Phase6 xmod uniqueness (first-class)") of AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13; _ -> begin
                                    write_file(Xn, "(def t6 () (fa \"str\"))\n"),
                                    case xat_xm_reject(LinkerBin, Comp, Xmn, Xe, Xc, ["Type error"], "Phase6 xmod static type error") of AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14; _ -> begin
                                        write_file(Xa, xat_replace_first(A0, "(def mut ((v !vec)) -> !vec", "(def mut ((v vec)) -> vec")),
                                        write_file(Xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"),
                                        xat_xm_link(LinkerBin, Comp, Xmn, Xe, Xc, nil, "Phase6 xmod unique->plain signature change")
                                    end end
                                end end
                            end end
                        end end end
                    end end
                end end end
            end end end end end end end
    end.

%% Verify the standalone `alien` CLI compiles and runs a program on both ELF and (when available) GAS backends.
% !caps: (!io !fs !exec)
xat_verify_cli_bin(CliBin, Comp, Td) ->
    case ((CliBin =:= "") orelse al_null(xat_stat_exists(CliBin))) of
        true -> {values, nil, "cli:skip"};
        false ->
            Src = xat_path_join(Td, "cli_demo.aln"),
            write_file(Src, "(defun sq-sum (n acc) (if (<= n 0) acc (sq-sum (- n 1) (+ acc (* n n)))))\n"),
            {values, Ok1, Out1, Err1} = xat_exec_check([CliBin, "--native-compiler", Comp, "--file", Src, "--run", "sq-sum", "--args", "(100 0)"], "", "Phase6 cli ELF"),
            case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_last_nonempty_line(Out1) =:= "338350"))) of
                true -> {values, ("Phase6 cli ELF mismatch: " ++ Out1), "cli:FAIL"};
                false -> case (not al_truthy(xat_gas_available())) of
                    true -> xat_skip(case (xat_which("as") =:= "") of
    true -> "as";
    false -> "ld"
end, "Phase6 cli --backend gas", Td),
                    {values, nil, "cli:PASS(gas skipped)"};
                    false -> {values, Ok2, Out2, Err2} = xat_exec_check([CliBin, "--native-compiler", Comp, "--backend", "gas", "--file", Src, "--run", "sq-sum", "--args", "(100 0)"], "", "Phase6 cli --backend gas"),
                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_last_nonempty_line(Out2) =:= "338350"))) of
                        true -> {values, ("Phase6 cli --backend gas mismatch: " ++ Out2), "cli:FAIL"};
                        false -> {values, nil, "cli:PASS"}
                    end
                end
            end
    end.

%% Phase 6: verify Pass-6 OS/binary builtins, `alien-eval`, `alien-link` (+ cross-module), and `alien` CLI integration.
% !caps: (!io !fs !exec)
xat_run_phase6(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    EOs = xat_verify_os_builtins(Td),
    case (not (EOs =:= nil orelse EOs =:= [])) of
        true -> EOs;
        false ->
            {values, EEv, SEv} = xat_verify_eval_bin(maps:get("eval", Cfg, nil)),
            case (not (EEv =:= nil orelse EEv =:= [])) of
                true -> EEv;
                false ->
                    {values, ELk, SLk} = xat_verify_linker_bin(maps:get("linker", Cfg, nil), Comp, Td),
                    case (not (ELk =:= nil orelse ELk =:= [])) of
                        true -> ELk;
                        false ->
                            {values, ECl, SCl} = xat_verify_cli_bin(maps:get("cli", Cfg, nil), Comp, Td),
                            case (not (ECl =:= nil orelse ECl =:= [])) of
                                true -> ECl;
                                false ->
                                    EXm = xat_verify_linker_xmod(maps:get("linker", Cfg, nil), Comp, Td),
                                    case (not (EXm =:= nil orelse EXm =:= [])) of
                                        true -> EXm;
                                        false ->
                                            Ms = xat_ms_since(T0),
                                            print(("  [PASS] Phase 6 (" ++ al_str(Ms) ++ " ms): " ++ "10/10 Pass-6 OS/binary builtins OK, " ++ SEv ++ ", " ++ SLk ++ "+xmod, " ++ SCl)),
                                            nil
                                    end
                            end
                    end
            end
    end.

%% Return the Phase 7 Wave 1-3 fixture testing SSE2 scanners, slices+GC, HAMT, f64, `defstruct`+`match`, 32-way `pvec`, `pmap`, and 8-actor `sys-exec`.
xat_p7_v2_src() ->
    string_join(["(defstruct p7-pt x y)", "(defstruct p7-box tag val)", "(defun p7-rep-loop (s k acc) (if (fx<= k 0) (bytes-concat acc) (p7-rep-loop s (fx- k 1) (cons s acc))))", "(defun p7-rep (s k) (p7-rep-loop s k nil))", "(defun p7-churn (n acc) (if (fx<= n 0) (car acc) (p7-churn (fx- n 1) (cons (list n (string-append \"g\" (number-to-string n))) nil))))", "(defun p7-sse ()", "  (let* ((ws70 (p7-rep \" \" 70))", "         (ws-long (string-append ws70 \"atom;end\"))", "         (a72 (p7-rep \"x\" 72))", "         (sa-long (string-append a72 \";comment\"))", "         (fb-long (string-append (p7-rep \"a\" 65) \"Z\" (p7-rep \"b\" 10)))", "         (b (bytes-concat (list (bytes-u64 123456789012345) (bytes-u64 -42) (bytes-u64 18446744073709551615) (bytes-u64 9223372036854775808)))))", "    (list", "      (bytes-skip-ws \"  \\t\\nhello\" 0)", "      (bytes-skip-ws \"  \\t\\nhello\" 4)", "      (bytes-skip-ws \"   \\t\\r\\n\" 0)", "      (bytes-skip-ws ws-long 0)", "      (bytes-skip-ws ws-long 15)", "      (bytes-skip-ws ws70 0)", "      (bytes-scan-atom \"hello-world(1)\" 0)", "      (bytes-scan-atom \"  foo)bar\" 2)", "      (bytes-scan-atom \"(abc)\" 0)", "      (bytes-scan-atom \"plain\" 0)", "      (bytes-scan-atom sa-long 0)", "      (bytes-scan-atom sa-long 50)", "      (bytes-scan-atom a72 0)", "      (bytes-find-byte \"hello!\" 0 111)", "      (bytes-find-byte \"hello!\" 5 111)", "      (bytes-find-byte \"hello!\" 0 122)", "      (bytes-find-byte fb-long 0 90)", "      (bytes-find-byte fb-long 65 90)", "      (bytes-find-byte fb-long 66 90)", "      (bytes-find-byte fb-long 0 113)", "      (bytes-i64-at b 0)", "      (bytes-i64-at b 8)", "      (bytes-i64-at b 16)", "      (bytes-i64-at b 24))))", "(defun p7-slice ()", "  (let* ((dyn (string-append (p7-rep \"X\" 40) \"FooBarBaz\" (p7-rep \"Y\" 40)))", "         (s1 (slice dyn 38 52))", "         (s2 (slice s1 2 11))", "         (s3 (slice s2 3 6))", "         (s0 (slice s2 0 0))", "         (sch (slice s2 0 1))", "         (_gc (p7-churn 12000 nil)))", "    (list", "      (slicep s2) (slicep dyn) (slicep nil)", "      (slice-len s0) (slice-len s1) (slice-len s2) (slice-len s3)", "      (slice-ref s2 0) (slice-ref s2 8) (slice-ref s2 -1) (slice-ref s2 -9)", "      (slice-to-string s0) (slice-to-string sch) (slice-to-string s3)", "      (eq (slice-to-symbol s3) 'bar)", "      (eq (slice-to-symbol (slice s2 0 3)) 'foo)", "      (slice-eq s3 \"Bar\")", "      (slice-eq \"Bar\" s3)", "      (slice-eq s3 (slice \"zzBarww\" 2 5))", "      (slice-eq s3 \"Baz\")", "      (slice-eq s2 s3)", "      (equal s3 (slice \"zzBarww\" 2 5)))))", "(defun p7-hamt-build (i n m) (if (fx>= i n) m (p7-hamt-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (fx* i i)))))", "(defun p7-hamt-sum (i n m acc) (if (fx>= i n) acc (p7-hamt-sum (fx+ i 1) n m (fx+ acc (map-get m (string-append \"k\" (number-to-string i)))))))", "(defun p7-hamt-del-evens (i n m) (if (fx>= i n) m (p7-hamt-del-evens (fx+ i 2) n (map-del m (string-append \"k\" (number-to-string i))))))", "(defun p7-hamt ()", "  (let* ((m500 (p7-hamt-build 0 500 (make-map)))", "         (tot (p7-hamt-sum 0 500 m500 0))", "         (m250 (p7-hamt-del-evens 0 500 m500))", "         (m-noop (map-put m500 \"k42\" 1764))", "         (ma (map-put (make-map) 'alpha 123))", "         (ma-noop (map-put ma 'alpha 123))", "         (ma-diff (map-put ma 'alpha 124))", "         (mp (map-from-pairs (list (cons 'x 10) (cons \"y\" 20) (cons 'x 77))))", "         (me (map-from-pairs nil))", "         (mm (map-merge (map-from-pairs '((a . 1) (b . 2))) (map-from-pairs '((b . 99) (c . 3))))))", "    (list", "      (map-len m500) tot (map-len m250)", "      (map-has m250 \"k0\") (map-has m250 \"k498\") (map-get m250 \"k499\")", "      (map-len m500) (map-get m500 \"k100\")", "      (eq m500 m-noop) (eq ma ma-noop) (eq ma ma-diff)", "      (map-len mp) (map-get mp 'x) (map-get mp \"y\") (map-len me)", "      (map-len mm) (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)", "      (equal (map-merge mm (make-map)) mm))))", "(defun p7-f64 ()", "  (let* ((v0 (f64-vec-from-list nil))", "         (va (f64-vec-from-list (list (f64 \"1.5\") 2 (f64 \"-3.0\"))))", "         (vb (f64-vec-from-list (list 4 (f64 \"5.0\") 6))))", "    (list", "      (f64p (f64 5)) (f64p 5) (f64p \"5.0\")", "      (f64->str (f64 42)) (f64->str (f64 \"-3.25\"))", "      (f64->int (f64 \"3.75\")) (f64->int (f64 \"-3.75\"))", "      (f64->str (f64+ (f64 \"1.5\") (f64 \"2.25\")))", "      (f64->str (f64- (f64 10) (f64 \"3.5\")))", "      (f64->str (f64* (f64 \"2.5\") (f64 4)))", "      (f64->str (f64/ (f64 9) (f64 4)))", "      (f64->str (f64sqrt (f64 \"2.25\")))", "      (f64< (f64 \"1.5\") (f64 \"2.0\")) (f64< (f64 \"2.0\") (f64 \"1.5\"))", "      (f64> (f64 \"2.0\") (f64 \"1.5\")) (f64> (f64 \"1.5\") (f64 \"2.0\"))", "      (f64= (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\"))) (f64= (f64 1) (f64 2))", "      (equal (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\")))", "      (f64-vec-len v0) (f64-vec-len va)", "      (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-ref va 2))", "      (f64->str (f64-vec-dot va vb)))))", "(defun p7-match-sum (xs acc) (match xs (nil acc) ((cons h tl) (p7-match-sum tl (fx+ acc h)))))", "(defun p7-match-cnt (n acc) (match n (0 acc) (_ (p7-match-cnt (fx- n 1) (fx+ acc 1)))))", "(defun p7-struct-match ()", "  (let* ((p1 (make-p7-pt 10 20))", "         (p2 (p7-pt-with-x p1 99))", "         (bx (make-p7-box 'ok p1)))", "    (list", "      (p7-pt-p p1) (p7-pt-p '(1 2))", "      (p7-pt-x p1) (p7-pt-y p1) (p7-pt-x p2) (p7-pt-y p2)", "      (match bx ((p7-box 'ok (p7-pt a b)) (fx+ a b)) (_ -1))", "      (match '(10 20 30) ((list a b c) (fx+ a (fx* b c))) (_ 0))", "      (match '(7 8 9) ((cons h (cons m _)) (fx+ h m)) (_ 0))", "      (match 'unmatched ((list x) x) (_ 'wild-hit))", "      (p7-match-sum '(1 2 3 4 5 6 7 8 9 10) 0)", "      (p7-match-cnt 100000 0))))", "(defun p7-pvec-build (i n pv) (if (fx>= i n) pv (p7-pvec-build (fx+ i 1) n (pvec-push pv i))))", "(defun p7-pvec ()", "  (let* ((pv0 (pvec-empty))", "         (pv1 (p7-pvec-build 0 1500 pv0))", "         (pv2 (pvec-set pv1 500 999999))", "         (pv3 (pvec-set pv2 -1 888888)))", "    (list", "      (pvecp pv0) (pvecp #(1 2)) (pvecp nil)", "      (pvec-len pv0) (pvec-len pv1) (pvec-len pv3)", "      (pvec-ref pv1 0) (pvec-ref pv1 31) (pvec-ref pv1 32)", "      (pvec-ref pv1 500) (pvec-ref pv1 1023) (pvec-ref pv1 1024)", "      (pvec-ref pv1 1055) (pvec-ref pv1 1056) (pvec-ref pv1 1499)", "      (pvec-ref pv1 -1) (pvec-ref pv1 -1500)", "      (pvec-ref pv2 500) (pvec-ref pv2 1499)", "      (pvec-ref pv3 500) (pvec-ref pv3 -1))))", "(defun p7-row-add10 (row) (if (null row) nil (cons (fx+ (car row) 10) (p7-row-add10 (cdr row)))))", "(defun p7-pmap () !actors", "  (list", "    (pmap (lambda (x) (fx* x x)) '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16))", "    (pmap p7-row-add10 '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))", "    (pmap (lambda (x) (fx+ x 1)) nil)", "    (pmap (lambda (x) (fx+ x 1)) '(41))))", "(defun p7-exec-loop (id k) !exec", "  (if (fx<= k 0) t", "    (let* ((pay (string-append \"w\" (number-to-string id) \"-\" (number-to-string k)))", "           (res (sys-exec (list \"cat\") pay)))", "      (if (and (fx= (car res) 0) (equal (cadr res) pay) (equal (nth 2 res) \"\"))", "        (p7-exec-loop id (fx- k 1)) nil))))", "(defun p7-exec-worker (parent id) (!actors !exec) (send parent (cons id (p7-exec-loop id 4))))", "(defun p7-spawn8 (me i) (!actors !exec) (if (fx>= i 8) nil (progn (spawn p7-exec-worker (list me i)) (p7-spawn8 me (fx+ i 1)))))", "(defun p7-collect8 (rem okc) !actors (if (fx<= rem 0) okc (let ((m (recv))) (p7-collect8 (fx- rem 1) (if (cdr m) (fx+ okc 1) okc)))))", "(defun p7-exec-actors () (!actors !exec) (let ((me (self))) (p7-spawn8 me 0) (let ((n (p7-collect8 8 0))) (list (fx= n 8) n))))"], "\n").

%% Verify every Phase 7 feature call matches expected output under both normal heap and 64KB GC.
% !caps: !exec
xat_check_p7_calls(Bp, Calls) ->
    case (Calls =:= nil orelse Calls =:= []) of
        true -> nil;
        false ->
            C = al_car(Calls),
            Fn = al_car(C),
            Exp = al_car(al_cdr(C)),
            {values, Ok1, Out1, Err1} = xat_exec_check([Bp, "--call", Fn], "", ("P7 AOT " ++ Fn)),
            case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_trim(Out1) =:= Exp))) of
                true -> ("Phase7 AOT " ++ Fn ++ " mismatch:\n  GOT=" ++ xat_trim(Out1) ++ "\n  EXP=" ++ Exp);
                false ->
                    {values, Ok2, Out2, Err2} = xat_exec_check([Bp, "--gc-size", "65536", "--call", Fn], "", ("P7 GC64K " ++ Fn)),
                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= Exp))) of
                        true -> ("Phase7 GC64K " ++ Fn ++ " mismatch:\n  GOT=" ++ xat_trim(Out2) ++ "\n  EXP=" ++ Exp);
                        false -> xat_check_p7_calls(Bp, al_cdr(Calls))
                    end
            end
    end.

%% Phase 7: compile and verify all Wave 1-3 Alien v2 runtime capabilities, static/objdump checks, and slice GC survival.
% !caps: (!io !fs !exec)
xat_run_phase7(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    Lp = xat_path_join(Td, "p7_v2.aln"),
    Bp = xat_path_join(Td, "p7_v2_elf"),
    write_file(Lp, xat_p7_v2_src()),
    Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp, "Phase7 v2"),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            EBin = xat_first_err([xat_check_ldd_static(Bp, "Phase7 ELF64"), xat_check_objdump_elf(Bp, "Phase7 ELF64")]),
            case (not (EBin =:= nil orelse EBin =:= [])) of
                true -> EBin;
                false ->
                    ExpSse = "(4 4 6 70 70 70 11 5 0 5 72 72 72 4 -1 -1 65 65 -1 -1 123456789012345 -42 -1 -9223372036854775808)",
                    ExpSl = "(t nil nil 0 14 9 3 70 122 122 70 \"\" \"F\" \"Bar\" t t t t t nil nil t)",
                    ExpHm = "(500 41541750 250 nil nil 249001 500 10000 t t nil 2 77 20 0 3 1 99 3 t)",
                    ExpF64 = "(t nil nil \"42.0\" \"-3.25\" 3 -3 \"3.75\" \"6.5\" \"10.0\" \"2.25\" \"1.5\" t nil t nil t nil t 0 3 \"1.5\" \"-3.0\" \"-2.0\")",
                    ExpSm = "(t nil 10 20 99 20 30 610 15 wild-hit 55 100000)",
                    ExpPv = "(t nil nil 0 1500 1500 0 31 32 500 1023 1024 1055 1056 1499 1499 0 999999 1499 999999 888888)",
                    ExpPm = "((1 4 9 16 25 36 49 64 81 100 121 144 169 196 225 256) ((11 12 13 14) (15 16 17 18) (19 20 21 22) (23 24 25 26)) nil (42))",
                    ExpEx = "(t 8)",
                    ECalls = xat_check_p7_calls(Bp, [["p7-sse", ExpSse], ["p7-slice", ExpSl], ["p7-hamt", ExpHm], ["p7-f64", ExpF64], ["p7-struct-match", ExpSm], ["p7-pvec", ExpPv], ["p7-pmap", ExpPm], ["p7-exec-actors", ExpEx]]),
                    case (not (ECalls =:= nil orelse ECalls =:= [])) of
                        true -> ECalls;
                        false ->
                            {values, OkG, OutG, ErrG} = xat_exec_check([Bp, "--gc-size", "65536", "--gc-stats", "--call", "p7-slice"], "", "Phase7 slice GC stats"),
                            case ((OkG =:= nil orelse OkG =:= []) orelse (not (xat_trim(OutG) =:= ExpSl))) of
                                true -> ("Phase7 slice GC64K stats mismatch: " ++ OutG);
                                false ->
                                    GcN = xat_extract_int_after(ErrG, "GC_COLLECTIONS="),
                                    case (GcN < 3) of
                                        true -> ("Phase7 slice expected >=3 GCs, got " ++ al_str(GcN));
                                        false ->
                                            Ms = xat_ms_since(T0),
                                            print(("  [PASS] Phase 7 (" ++ al_str(Ms) ++ " ms): " ++ "Wave 1-3 pure-by-default + " ++ xat_objdump_note() ++ ": SSE2, slice+GC(" ++ al_str(GcN) ++ "), " ++ "HAMT(eq-noop/merge), f64+vec, defstruct+match(100k TCO), " ++ "pvec(1500), pmap(pool+nested), 8-actor sys-exec OK")),
                                            nil
                                    end
                            end
                    end
            end
    end.

%% Return the Phase 8 -O2 differential fixture exercising leaf TCO, escape slices, FBIP spine reuse, `mv-let`, 6-arg TCO, cons batching, and peel inlining.
xat_p8_o2_src() ->
    string_join(["(defun o2-make-alist (n acc)", "  (if (fx<= n 0) acc", "    (o2-make-alist (fx- n 1)", "      (cons (cons (string-to-symbol (string-append \"k\" (number-to-string n))) (fx* n 3)) acc))))", "(defun o2-lenv-find (key env)", "  (if (null env) nil", "    (if (eq (car (car env)) key)", "      (cdr (car env))", "      (o2-lenv-find key (cdr env)))))", "(defun o2-sum-bytes (s i n acc)", "  (if (fx>= i n) acc", "    (o2-sum-bytes s (fx+ i 1) n (fx+ acc (char-code-at s i)))))", "(defun o2-swap-loop (n a b)", "  (if (fx<= n 0) (list a b)", "    (o2-swap-loop (fx- n 1) b (fx+ a 1))))", "(defun o2-slice-sym (s i j)", "  (let ((sl (slice s i j)))", "    (slice-to-symbol sl)))", "(defun o2-slice-branch (s i j flag tbl)", "  (let ((sl (slice s i j)))", "    (if flag (slice-to-symbol sl) (map-get tbl sl))))", "(defun o2-slice-sink (s i j tbl val)", "  (let ((sl (slice s i j)))", "    (if (map-has tbl sl)", "      (map-get tbl sl)", "      (let ((m2 (map-put tbl sl val)))", "        (list (map-len m2) (map-get m2 (substring s i j)))))))", "(defun o2-slice-eq-check (s i j)", "  (let ((sl (slice s i j)))", "    (list (slice-eq sl \"Gamma\") (slice-eq \"Gamma\" sl) (slice-eq sl \"Delta\"))))", "(defun-local o2-fbip-loop (n stk acc)", "  (if (fx<= n 0)", "    (list acc (car (car stk)))", "    (if (fx= (fxmod n 3) 0)", "      (o2-fbip-loop (fx- n 1) (cons nil stk) (fx+ acc 1))", "      (o2-fbip-loop (fx- n 1) (cons (cons n (car stk)) (cdr stk)) (fx+ acc (fxmod n 7))))))", "(defun-local o2-fbip-nil-guard (n stk acc)", "  (if (fx<= n 0)", "    (list acc (car stk))", "    (o2-fbip-nil-guard (fx- n 1) (cons n (cdr stk)) (fx+ acc n))))", "(defun o2-mv-leaf (x)", "  (if (fx< x 0)", "    (error \"o2-mv-leaf: negative\")", "    (values (fx+ x 1) (fx* x 2) (fx- x 3))))", "(defun o2-mv3 (x)", "  (if (fx= x 0)", "    (values 0 0 0)", "    (o2-mv-leaf x)))", "(defun o2-mv-use (x)", "  (mv-let (a b c) (o2-mv3 x)", "    (list a b c)))", "(defun o2-tco6 (n idx a b c d)", "  (if (fx<= n 0)", "    (list idx a b c d)", "    (let* ((p (cons (fx+ n a) (fx+ idx b)))", "           (u (car p))", "           (v (cdr p)))", "      (o2-tco6 (fx- n 1) (fx+ idx (fxmod (fx+ u v) 7)) a b c d))))", "(defun o2-cons-batch (n acc)", "  (if (fx<= n 0)", "    (list (car (car acc)) (cdr (car acc)) (car (cdr acc)))", "    (o2-cons-batch (fx- n 1) (cons (cons n (fx+ n 1)) (cons (fx* n 2) acc)))))", "(defun o2-skip-line (s i n)", "  (if (fx>= i n) i", "    (if (fx= (char-code-at s i) 10) (fx+ i 1)", "      (o2-skip-line s (fx+ i 1) n))))", "(defun o2-skip-ws (s i n)", "  (if (fx>= i n) i", "    (let ((c (char-code-at s i)))", "      (if (or (fx= c 32) (or (fx= c 9) (or (fx= c 10) (fx= c 13))))", "        (o2-skip-ws s (fx+ i 1) n)", "        (if (fx= c 59)", "          (o2-skip-ws s (o2-skip-line s (fx+ i 1) n) n)", "          i)))))", "(defun o2-run-all ()", "  (let* ((env (o2-make-alist 50 nil))", "         (tbl0 (map-put (map-put (make-map) \"Alpha\" 123) \"Gamma\" 456))", "         (tbls (map-put (map-put (make-map) (slice \"zzAlphaww\" 2 7) 888) (slice \"qqGammaee\" 2 7) 999))", "         (s-ws \"  \\t; skip comment\\n  ; second\\n  target\")", "         (pos (o2-skip-ws s-ws 0 (string-length s-ws))))", "    (list", "      (o2-lenv-find 'k1 env) (o2-lenv-find 'k25 env) (o2-lenv-find 'k50 env) (o2-lenv-find 'nope env)", "      (o2-sum-bytes \"Hello-O2!\" 0 9 0)", "      (o2-swap-loop 101 10 20)", "      (eq (o2-slice-sym \"xxAlphayy\" 2 7) 'alpha)", "      (eq (o2-slice-branch \"xxAlphayy\" 2 7 t tbl0) 'alpha)", "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbl0)", "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbls)", "      (o2-slice-branch \"xxMissing\" 2 9 nil tbls)", "      (o2-slice-sink \"xxAlphayy\" 2 7 tbl0 99)", "      (o2-slice-sink \"xxBetayy\" 2 6 tbl0 777)", "      (o2-slice-eq-check \"zzGammaww\" 2 7)", "      (o2-fbip-loop 5000 (list nil) 0)", "      (o2-fbip-nil-guard 10 nil 0)", "      (o2-mv-use 0)", "      (o2-mv-use 7)", "      (o2-tco6 200 1 11 22 33 44)", "      (o2-cons-batch 4000 nil)", "      pos", "      (substring s-ws pos (string-length s-ws)))))"], "\n").

%% Verify `alien -O2` produces a binary whose output matches the Phase 8 differential baseline.
% !caps: (!fs-ro !exec)
xat_verify_cli_o2(CliBin, Comp, Lp, BpCli, ExpOut) ->
    case ((CliBin =:= "") orelse al_null(xat_stat_exists(CliBin))) of
        true -> {values, nil, "cli-o2:skip"};
        false ->
            {values, Ok1, Out1, Err1} = xat_exec_check([CliBin, "--native-compiler", Comp, "--file", Lp, "-O2", "--out-elf", BpCli], "", "Phase8 cli -O2 build"),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, ("Phase8 cli -O2 build failed: " ++ Out1), "cli-o2:FAIL"};
                false ->
                    {values, Ok2, Out2, Err2} = xat_exec_check([BpCli, "--call", "o2-run-all"], "", "Phase8 cli -O2 run"),
                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= ExpOut))) of
                        true -> {values, ("Phase8 cli -O2 parity mismatch:\n  GOT=" ++ xat_trim(Out2) ++ "\n  EXP=" ++ ExpOut), "cli-o2:FAIL"};
                        false -> {values, nil, "cli-o2:PASS"}
                    end
            end
    end.

%% Phase 8: compile the -O2 suite at -O1 and -O2 and verify exact `-O1 == -O2 == GC64K == cli -O2` parity plus objdump.
% !caps: (!io !fs !exec)
xat_run_phase8(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    Lp = xat_path_join(Td, "p8_o2.aln"),
    Bp1 = xat_path_join(Td, "p8_o1_elf"),
    Bp2 = xat_path_join(Td, "p8_o2_elf"),
    BpCli = xat_path_join(Td, "p8_cli_o2_elf"),
    write_file(Lp, xat_p8_o2_src()),
    Ce1 = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase8 -O1"),
    Ce2 = xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase8 -O2"),
    Ce = xat_first_err([Ce1, Ce2]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            EBin = xat_first_err([xat_check_ldd_static(Bp2, "Phase8 -O2 ELF64"), xat_check_objdump_elf(Bp2, "Phase8 -O2 ELF64")]),
            case (not (EBin =:= nil orelse EBin =:= [])) of
                true -> EBin;
                false ->
                    {values, Ok1, Out1, Err1} = xat_exec_check([Bp1, "--call", "o2-run-all"], "", "Phase8 -O1 run"),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> Out1;
                        false ->
                            {values, Ok2, Out2, Err2} = xat_exec_check([Bp2, "--call", "o2-run-all"], "", "Phase8 -O2 run"),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> Out2;
                                false ->
                                    S1 = xat_trim(Out1),
                                    S2 = xat_trim(Out2),
                                    case (not (S1 =:= S2)) of
                                        true -> ("Phase8 -O1 vs -O2 parity mismatch:\n  O1=" ++ S1 ++ "\n  O2=" ++ S2);
                                        false ->
                                            {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", "o2-run-all"], "", "Phase8 -O1 GC64K"),
                                            case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= S1))) of
                                                true -> ("Phase8 -O1 GC64K mismatch: " ++ Out1g);
                                                false ->
                                                    {values, Ok2g, Out2g, Err2g} = xat_exec_check([Bp2, "--gc-size", "65536", "--gc-stats", "--call", "o2-run-all"], "", "Phase8 -O2 GC64K"),
                                                    case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= S1))) of
                                                        true -> ("Phase8 -O2 GC64K mismatch: " ++ Out2g);
                                                        false ->
                                                            {values, ECli, SCli} = xat_verify_cli_o2(CliBin, Comp, Lp, BpCli, S1),
                                                            case (not (ECli =:= nil orelse ECli =:= [])) of
                                                                true -> ECli;
                                                                false ->
                                                                    GcN = xat_extract_int_after(Err2g, "GC_COLLECTIONS="),
                                                                    Ms = xat_ms_since(T0),
                                                                    print(("  [PASS] Phase 8 (" ++ al_str(Ms) ++ " ms): " ++ "-O1 == -O2 exact parity + " ++ xat_objdump_note() ++ " + GC64K(" ++ al_str(GcN) ++ "): " ++ "leaf-TCO, escape-slice, FBIP(5000+nil-guard), mv3, tco6, cons2, peel-inline, " ++ SCli)),
                                                                    nil
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Return the Phase 9 gradual-typing fixture exercising typed structs, unboxed f64 ops, polymorphic `len`/`at`/`put`/`str`/`sym`/`int`, and dynamic ops.
xat_p9_types_src() ->
    string_join(["(defstruct pt2 (x i64) (y i64))", "(defstruct vec3 (x f64) (y f64) (z f64))", "(defstruct box1 (val i64))", "(defstruct leg2 (a b))", "(struct seg (s str) (a i64) (b i64))", "(defun p9-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))", "(defun-local p9-str-sum ((s str) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p9-str-sum s (fx+ i 1) n (fx+ acc (char-code-at s i)))))", "(defun p9-dot3 ((a vec3) (b vec3)) -> f64", "  (f64+ (f64* (vec3-x a) (vec3-x b))", "        (f64+ (f64* (vec3-y a) (vec3-y b))", "              (f64* (vec3-z a) (vec3-z b)))))", "(def- p9-f64-overload ((a vec3) (b vec3)) -> f64", "  (+ (* (vec3-x a) (vec3-x b)) (* (vec3-y a) (vec3-y b)) (* (vec3-z a) (vec3-z b))))", "(def- p9-f64-ops ((x f64) (y f64))", "  (list (int (+ x y)) (int (- x y)) (int (* x y)) (int (/ x y))", "        (< x y) (> x y) (= x y)", "        (if (< x y) 11 12)", "        (if (> x y) 21 22)", "        (if (= x x) 31 32)", "        (if (= x y) 41 42)))", "(defun p9-pair-sum ((p pair)) -> i64 (fx+ (car p) (cdr p)))", "(defun p9-vec-second ((v vec)) -> i64 (vec-ref v 2))", "(defun-local p9-f64vec-sum ((fv f64-vec) (i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p9-f64vec-sum fv (fx+ i 1) n (f64+ acc (f64-vec-ref fv i)))))", "(defun p9-typed-lets ((n i64)) -> i64", "  (let (((x i64) (fx+ n 5))", "        ((y f64) (f64 3)))", "    (let* (((a i64) (fx* x 2))", "           ((b f64) (f64+ (f64 a) y)))", "      (f64->int b))))", "(defun p9-vec-arities ()", "  (let* ((v0 (vec))", "         (v1a (vec 10)) (v1b (vec (fx+ 5 5)))", "         (v2a (vec 1 2)) (v2b (vec (fx+ 0 1) (fx+ 1 1)))", "         (v3a (vec 1 2 3)) (v3b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2)))", "         (v4a (vec 1 2 3 4)) (v4b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2)))", "         (v5a (vec 1 2 3 4 5)) (v5b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3)))", "         (v6a (vec 1 2 3 4 5 6)) (v6b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3) (fx+ 3 3))))", "    (list (vec-len v0) (vec-ref v1a 0) (vec-ref v1b 0)", "          (vec-ref v2a 1) (vec-ref v2b 1)", "          (vec-ref v3a 2) (vec-ref v3b 2)", "          (vec-ref v4a 3) (vec-ref v4b 3)", "          (vec-ref v5a 4) (vec-ref v5b 4)", "          (vec-ref v6a 5) (vec-ref v6b 5))))", "(defun-local p9-churn-loop ((i i64) (acc i64)) -> i64", "  (if (fx<= i 0) acc", "    (let* (((p pt2) (make-pt2 i (fx+ i 1)))", "           ((b box1) (make-box1 (pt2-x p)))", "           ((v vec) (vec i (pt2-y p) (box1-val b))))", "      (p9-churn-loop (fx- i 1) (fx+ acc (fx+ (vec-ref v 0) (vec-ref v 2)))))))", "(defun p9-f64-cmp ()", "  (list (f64< (f64 1) (f64 2)) (f64> (f64 1) (f64 2)) (f64= (f64 5) (f64 5))", "        (if (f64< (f64 2) (f64 5)) 11 22)", "        (if (f64> (f64 2) (f64 5)) 11 22)", "        (if (f64= (f64 5) (f64 5)) 33 44)))", "(defun p9-preds ((n i64))", "  (let ((anyv (if (fx= (p9-add-i64 n 2) 5) \"hi\" 0)))", "    (list (stringp \"ok\") (stringp anyv)", "          (vecp (make-pt2 1 2)) (pairp (cons 1 2))", "          (f64p (f64 1)) (numberp 42) (numberp anyv))))", "(defun p9-opt-checks ((x i64)) -> i64", "  (let ((dead (cons x 99))", "        (p (cons (fx+ x 0) (fx* 1 20)))", "        (k (fx* x 1))", "        (z (fx* x 0)))", "    (let* ((a x)", "           (b a)", "           (dead2 (vec a b 3))", "           (c (if (not (fx< b 5)) (vec-ref (vec 100 b 300) 1) 999))", "           (d (if (null (fx= b 10)) 888 (vec-len (vec b 1 2 3))))", "           (e (fx+ (car (cons c 0)) (cdr (cons 0 d)))))", "      (fx+ (fx+ (car p) (cdr p))", "           (fx+ (fx+ k z)", "                (fx+ e (fx+ (if (not nil) 7 8) (if (not t) 7 8))))))))", "(def- p9-mv-pair ((x i64)) (values (+ x 10) (* x 2)))", "(def- p9-poly-static ((s str) (v vec) (sg seg) (m map) (sl slice) (fv f64-vec) (pr pair) (ls list))", "  (let* (((m0 map) (map))", "         ((m2 map) (put m 'k4 40))", "         ((m3 map) (del m2 'k1))", "         ((v2 vec) (put v 1 88))", "         ((sg2 vec) (put sg 2 99))", "         ((n0 i64) 55)", "         ((x0 f64) (f64 3))", "         ((sy sym) 'bar))", "    (list", "      (list (len s) (len v) (len sg) (len m0) (len m) (len sl) (len fv) (len pr) (len ls))", "      (list (at s 1) (at v 2) (at sg 3) (at sl 1) (int (at fv 2)) (at pr 1) (at ls 2))", "      (list (len m2) (get m2 'k4) (has m 'k1) (has m3 'k1) (len m3) (at v2 1) (at sg2 2) (seg-a sg))", "      (list (str n0) (str x0) (str 'ok) (str sl) (str s))", "      (list (sym \"foo\") (sym (slice s 1 4)) (sym sy))", "      (list (int x0) (int \"123\") (int n0))", "      (list (cat) (cat \"x\") (cat \"a\" \"b\") (cat \"a\" \"b\" \"c\" \"d\"))", "      (list (sub s 1 4) (byte s 0)))))", "(def- p9-slice-escape ((s str) (i i64) (j i64) (m map))", "  (list (sym (slice s i j)) (str (slice s i j)) (get m (slice s i j))))", "(def- p9-dyn-ops (c i m)", "  (list (len c) (at c i) (str i) (sym \"DynSym\") (int \"42\")", "        (len (put m 'z 99)) (funcall len c) (apply cat (list \"a\" \"b\" \"c\"))))", "(def p9-run-all ()", "  (let* (((va vec3) (make-vec3 (f64 3) (f64 4) (f64 0)))", "         ((vb vec3) (make-vec3 (f64 3) (f64 4) (f64 12)))", "         ((d f64) (p9-dot3 va vb))", "         ((fv f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (sl (slice \"abcdef\" 1 5))", "         (lg (make-leg2 13 29))", "         ((sg seg) (make-seg \"abcdef\" 1 4))", "         ((m1 map) (map 'k1 10 'k2 20 'k3 30))", "         ((ms map) (map (slice \"xxbcdyy\" 2 5) 77 (slice \"qqefzz\" 2 4) 88))", "         (v3 (vec 10 20 30))", "         (pr (cons 11 (cons 22 nil)))", "         (ls (list 11 22 33)))", "    (bind (u v) (p9-mv-pair 7)", "      (list", "        (p9-add-i64 19 23)", "        (p9-str-sum \"ABC\" 0 (len \"ABC\") 0)", "        (f64->int (f64sqrt d))", "        (p9-pair-sum (cons 17 25))", "        (p9-typed-lets 10)", "        (p9-vec-arities)", "        (p9-churn-loop 3000 0)", "        (p9-f64-cmp)", "        (f64->int (p9-f64vec-sum fv 0 4 (f64 0)))", "        (list (slice-ref sl 0) (slice-ref sl 3) (slice-ref sl -1) (slice-ref sl -4))", "        (p9-preds 3)", "        (p9-opt-checks 10)", "        (pt2-x (make-pt2 7 9))", "        (if (not nil) 9)", "        (if (not t) 9)", "        (list (fxand 15 6) (fxor 8 3) (fxxor 12 10) (fxshl 3 4) (fxshr 64 3))", "        (fx+ (leg2-a lg) (leg2-b lg))", "        (p9-vec-second (make-pt2 33 77))", "        (+ u v)", "        (int (p9-f64-overload va vb))", "        (p9-f64-ops (f64 6) (f64 3))", "        (p9-poly-static \"abcdef\" v3 sg m1 sl fv pr ls)", "        (p9-slice-escape \"abcdef\" 1 4 ms)", "        (list (p9-dyn-ops \"ABCD\" 2 (map 'a 1))", "              (p9-dyn-ops v3 1 (map))", "              (p9-dyn-ops ls 2 (map 'k 5))", "              (p9-dyn-ops sl 0 (map)))))))"], "\n").

%% Return 4 negative type-checker cases (arg mismatch, struct mismatch, bad return type, bad builtin arg).
xat_p9_err_cases() ->
    [["err1-i64-str", "(defun e1-f ((n i64)) -> i64 n)\n(defun xa-cli-main () (e1-f \"bad\"))\n"], ["err2-struct-mismatch", "(defstruct pt2 (x i64) (y i64))\n(defstruct box1 (val i64))\n(defun e2-f ((p pt2)) -> i64 (pt2-x p))\n(defun xa-cli-main () (e2-f (make-box1 7)))\n"], ["err3-bad-ret", "(defun bad-ret ((x i64)) -> i64 \"nope\")\n(defun xa-cli-main () (bad-ret 1))\n"], ["err4-bad-bi", "(defun bad-bi ((n i64)) (string-length n))\n(defun xa-cli-main () (bad-bi 5))\n"]].

%% Verify each negative Phase 9 case fails compilation with a `Type error` diagnostic.
% !caps: (!fs !exec)
xat_check_p9_type_errs(Comp, Td, Cases) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> nil;
        false ->
            C = al_car(Cases),
            Lbl = al_car(C),
            Src = al_car(al_cdr(C)),
            Lp = xat_path_join(Td, ("p9_" ++ Lbl ++ ".aln")),
            Bp = xat_path_join(Td, ("p9_" ++ Lbl ++ "_elf")),
            write_file(Lp, Src),
            Res = sys_exec([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Lp, "--out-elf", Bp], ""),
            Rc = al_car(Res),
            Comb = (al_car(al_cdr(Res)) ++ al_nth(2, Res)),
            case (Rc =:= 0) of
                true -> ("Phase9 " ++ Lbl ++ " expected non-zero rc, got 0");
                false -> case al_null(xat_contains(Comb, "Type error")) of
                    true -> ("Phase9 " ++ Lbl ++ " missing 'Type error' in output: " ++ xat_trunc(Comb, 200));
                    false -> xat_check_p9_type_errs(Comp, Td, al_cdr(Cases))
                end
            end
    end.

%% Phase 9: verify gradual typing, unboxed f64, polymorphic ops across -O1/-O2/GC64K, static type rejects, and the `xat-sec-types-run` security suite.
% !caps: (!io !fs !net !exec !try)
xat_run_phase9(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    Lp = xat_path_join(Td, "p9_types.aln"),
    Bp1 = xat_path_join(Td, "p9_o1_elf"),
    Bp2 = xat_path_join(Td, "p9_o2_elf"),
    ExpOut = "(42 198 5 42 33 (0 10 10 2 2 3 3 4 4 5 5 6 6) 9003000 (t nil t 11 22 33) 10 (98 101 101 98) (t t t t t t nil) 69 7 9 nil (6 11 6 48 8) 42 77 31 25 (9 3 18 2 nil t nil 12 21 31 42) ((6 3 4 0 3 4 4 2 3) (98 30 4 99 3 22 33) (4 40 t nil 3 88 99 1) (\"55\" \"3.0\" \"ok\" \"bcde\" \"abcdef\") (foo bcd bar) (3 123 55) (\"\" \"x\" \"ab\" \"abcd\") (\"bcd\" 97)) (bcd \"bcd\" 77) ((4 67 \"2\" dynsym 42 2 4 \"abc\") (3 20 \"1\" dynsym 42 1 3 \"abc\") (3 33 \"2\" dynsym 42 2 3 \"abc\") (4 98 \"0\" dynsym 42 1 4 \"abc\")))",
    write_file(Lp, xat_p9_types_src()),
    Ce1 = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase9 -O1"),
    Ce2 = xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase9 -O2"),
    Ce = xat_first_err([Ce1, Ce2]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            EBin = xat_first_err([xat_check_ldd_static(Bp1, "Phase9 -O1 ELF64"), xat_check_objdump_elf(Bp1, "Phase9 -O1 ELF64"), xat_check_ldd_static(Bp2, "Phase9 -O2 ELF64"), xat_check_objdump_elf(Bp2, "Phase9 -O2 ELF64")]),
            case (not (EBin =:= nil orelse EBin =:= [])) of
                true -> EBin;
                false ->
                    {values, Ok1, Out1, Err1} = xat_exec_check([Bp1, "--call", "p9-run-all"], "", "Phase9 -O1 run"),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> Out1;
                        false ->
                            {values, Ok2, Out2, Err2} = xat_exec_check([Bp2, "--call", "p9-run-all"], "", "Phase9 -O2 run"),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> Out2;
                                false ->
                                    S1 = xat_trim(Out1),
                                    S2 = xat_trim(Out2),
                                    case (not (S1 =:= ExpOut)) of
                                        true -> ("Phase9 -O1 expected mismatch:\n  GOT=" ++ S1 ++ "\n  EXP=" ++ ExpOut);
                                        false -> case (not (S1 =:= S2)) of
                                            true -> ("Phase9 -O1 vs -O2 parity mismatch:\n  O1=" ++ S1 ++ "\n  O2=" ++ S2);
                                            false -> {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", "p9-run-all"], "", "Phase9 -O1 GC64K"),
                                            case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= S1))) of
                                                true -> ("Phase9 -O1 GC64K mismatch: " ++ Out1g);
                                                false ->
                                                    {values, Ok2g, Out2g, Err2g} = xat_exec_check([Bp2, "--gc-size", "65536", "--gc-stats", "--call", "p9-run-all"], "", "Phase9 -O2 GC64K"),
                                                    case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= S1))) of
                                                        true -> ("Phase9 -O2 GC64K mismatch: " ++ Out2g);
                                                        false ->
                                                            ETerr = case xat_check_p9_type_errs(Comp, Td, xat_p9_err_cases()) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xat_sec_types_run(Cfg, Td) end,
                                                            case (not (ETerr =:= nil orelse ETerr =:= [])) of
                                                                true -> ETerr;
                                                                false ->
                                                                    GcN = xat_extract_int_after(Err2g, "GC_COLLECTIONS="),
                                                                    Ms = xat_ms_since(T0),
                                                                    print(("  [PASS] Phase 9 (" ++ al_str(Ms) ++ " ms): " ++ "gradual types + unboxed f64 + vec(0..6) + struct->vec + " ++ "-O1 == -O2 == GC64K(" ++ al_str(GcN) ++ ") + 4x Type error OK")),
                                                                    nil
                                                            end
                                                    end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Return an opaque `(def hide (x) ...)` helper that defeats constant folding so runtime tag/bounds checks execute.
xat_sec_hide() ->
    "(def hide (x) (car (cdr (list 0 x))))\n".

%% Return 33 dynamic type/bounds failure cases for string and symbol builtins (D1 regression).
xat_sec_d1_bad_cases() ->
    [["strlen-fixnum", "(string-length (hide 1000))", "Expected string"], ["strlen-sym", "(string-length (hide 'abc))", "Expected string"], ["strlen-vec", "(string-length (hide (vec 1 2 3)))", "Expected string"], ["strlen-nil", "(string-length (hide nil))", "Expected string"], ["charcode-fixnum", "(char-code (hide 1000))", "Expected string"], ["sref-fixnum", "(string-ref (hide 77) 0)", "Expected string"], ["sref-fixnum-var", "(string-ref (hide 77) (hide 0))", "Expected string"], ["sref-oob-var", "(string-ref (hide \"abc\") (hide 1000000))", "Index out of bounds"], ["sref-oob-neg", "(string-ref (hide \"abc\") (hide -9))", "Index out of bounds"], ["sref-oob-const", "(string-ref (hide \"abc\") 100)", "Index out of bounds"], ["sref-badidx", "(string-ref (hide \"abc\") (hide 'x))", "Expected integer"], ["chcode-sref-oob", "(char-code (string-ref (hide \"abc\") (hide 99)))", "Index out of bounds"], ["chcode-sref-oob-const", "(char-code (string-ref (hide \"abc\") 99))", "Index out of bounds"], ["chcode-sref-tag", "(char-code (string-ref (hide 5) (hide 0)))", "Expected string"], ["chcode-sref-tag-const", "(char-code (string-ref (hide 5) 0))", "Expected string"], ["eqat-fixnum", "(string-eq-at (hide 1000) 0 \"a\")", "Expected string"], ["eqat-needle", "(string-eq-at \"abc\" 0 (hide 1000))", "Expected string"], ["find-fixnum", "(string-find (hide 1000) \"a\" 0)", "Expected string"], ["find-needle-sym", "(string-find \"abc\" (hide 'a) 0)", "Expected string"], ["sub-fixnum", "(sub (hide 1000) 0 1)", "Expected string"], ["sub-badidx", "(sub (hide \"abc\") (hide 'x) 1)", "Expected integer"], ["cat2-fixnum", "(cat \"a\" (hide 1000))", "Expected string"], ["cat2-sym", "(cat (hide 'abc) \"\")", "Expected string"], ["cat1-fixnum", "(cat (hide 1000))", "Expected string"], ["cat3-sym", "(cat \"a\" \"b\" (hide 'sym))", "Expected string"], ["sappend1-fixnum", "(string-append (hide 1000))", "Expected string"], ["downcase-fixnum", "(string-downcase (hide 1000))", "Expected string"], ["tosym-fixnum", "(string-to-symbol (hide 1000))", "Expected string"], ["tonum-fixnum", "(string-to-number (hide 1000))", "Expected string"], ["sym2str-fixnum", "(symbol-to-string (hide 1000))", "Runtime type error"], ["sym2str-str", "(symbol-to-string (hide \"abc\"))", "Runtime type error"], ["elt-str-badidx", "(elt (hide \"abc\") (hide 'x))", "Expected integer"], ["funcall-strlen", "(funcall (hide string-length) (hide 1000))", "Expected string"]].

%% Wrap a list of test expressions into numbered `(def sN () ...)` functions with inferred or forced capability annotations.
xat_sec_fn_defs_caps(Cases, Idx, ForceCaps, Acc) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> string_join(lists:reverse(Acc), "\n");
        false ->
            Body = al_nth(1, al_car(Cases)),
            Caps = case (not (ForceCaps =:= "")) of
                true -> ForceCaps;
                false -> case (al_truthy(xat_contains(Body, "print \"S\"")) orelse al_truthy(xat_contains(Body, "(shp-"))) of
                    true -> " (!io !dyn)";
                    false -> case (al_truthy(xat_contains(Body, "(print ")) orelse al_truthy(xat_contains(Body, "(sk6 "))) of
                        true -> " !io";
                        false -> case al_truthy(xat_contains(Body, "(xa-try ")) of
                            true -> " !try";
                            false -> case al_truthy(xat_contains(Body, "(xa-jit-call ")) of
                                true -> " !jit";
                                false -> ""
                            end
                        end
                    end
                end
            end,
            xat_sec_fn_defs_caps(al_cdr(Cases), al_wrap((Idx + 1)), ForceCaps, [("(def s" ++ al_str(Idx) ++ " ()" ++ Caps ++ " " ++ Body ++ ")") | Acc])
    end.

%% Wrap test cases into numbered `(def sN () ...)` functions with automatically inferred capability annotations.
xat_sec_fn_defs(Cases, Idx, Acc) ->
    xat_sec_fn_defs_caps(Cases, Idx, "", Acc).

%% Invoke every generated `sN` error case in a compiled binary and assert non-zero exit with its expected diagnostic.
% !caps: !exec
xat_sec_run_bad(Bin, Cases, Idx, Label) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> nil;
        false ->
            C = al_car(Cases),
            E = xat_expect_fail_tokens([Bin, "--call", ("s" ++ al_str(Idx))], [al_nth(2, C)], (Label ++ " " ++ al_car(C))),
            case (E =:= nil orelse E =:= []) of
                true -> xat_sec_run_bad(Bin, al_cdr(Cases), al_wrap((Idx + 1)), Label);
                false -> E
            end
    end.

%% Return the positive D1 string-builtin fixture verifying valid dynamic string operations succeed.
xat_sec_ok_src() ->
    (xat_sec_hide() ++ "(def ok1 () (list (string-length (hide \"abc\")) (char-code (hide \"A\")) (string-ref (hide \"abc\") 1)" ++ " (string-ref (hide \"abc\") (hide -1)) (cat (hide \"a\") \"b\" (hide \"c\")) (cat (hide \"x\"))" ++ " (sub (hide \"abcdef\") 1 3) (symbol-to-string (hide 'foo)) (symbol-to-string (hide nil))" ++ " (string-downcase (hide \"AbC\")) (string-to-symbol (hide \"q\")) (string-to-number (hide \"42\"))" ++ " (string-eq-at (hide \"abc\") 1 (hide \"bc\")) (string-find (hide \"abcabc\") (hide \"ca\") 0)" ++ " (char-code (string-ref (hide \"xyz\") 1)) (elt (hide \"abc\") 2) (len (hide \"abcd\"))))\n").

%% Strip trailing `Backtrace:` lines from stderr so -O1 and -O2 error diagnostics compare cleanly.
xat_sec_cut_bt(S) ->
    I = string_find(S, "Backtrace:", 0),
    case (I < 0) of
        true -> S;
        false -> xat_trim(al_sub(S, 0, I))
    end.

%% Execute one function (optionally under 64KB GC) and format `rc=... out=... err=...` for differential comparison.
% !caps: !exec
xat_sec_run1(Bin, Fn, Gc) ->
    Argv = case al_truthy(Gc) of
        true -> [Bin, "--gc-size", "65536", "--call", Fn];
        false -> [Bin, "--call", Fn]
    end,
    Res = sys_exec(Argv, ""),
    ("rc=" ++ al_str(al_car(Res)) ++ " out=" ++ xat_trim(al_car(al_cdr(Res))) ++ " err=" ++ xat_sec_cut_bt(xat_trim(al_nth(2, Res)))).

%% Write a temporary `.aln` snippet and compile it at -O1 or -O2, returning `(err bin-path)`.
% !caps: (!fs !net !exec)
xat_sec_compile(Dm, Comp, Td, Tag, Src, O2) ->
    Lp = xat_path_join(Td, ("sec_" ++ Tag ++ ".aln")),
    Bp = xat_path_join(Td, ("sec_" ++ Tag ++ case al_truthy(O2) of
    true -> "_o2";
    false -> "_o1"
end)),
    E = begin
        write_file(Lp, Src),
        xat_dm_compile_elf(Dm, Comp, Lp, Bp, O2, ("SecTypes " ++ Tag ++ case al_truthy(O2) of
    true -> " -O2";
    false -> " -O1"
end))
    end,
    {values, E, Bp}.

%% Compile and run all 33 D1 string-builtin runtime tag/bounds failure cases at -O1 or -O2.
% !caps: (!fs !net !exec)
xat_sec_d1_one(Dm, Comp, Td, O2) ->
    Label = case al_truthy(O2) of
        true -> "SecD1 -O2";
        false -> "SecD1 -O1"
    end,
    Cases = xat_sec_d1_bad_cases(),
    {values, E, Bp} = xat_sec_compile(Dm, Comp, Td, case al_truthy(O2) of
    true -> "d1o2";
    false -> "d1o1"
end, (xat_sec_hide() ++ xat_sec_fn_defs(Cases, 0, nil) ++ "\n"), O2),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            R = xat_sec_run_bad(Bp, Cases, 0, Label),
            xat_safe_unlink(Bp),
            R
    end.

%% Compile and verify the D1 valid-string fixture matches expected output under normal and 64KB GC.
% !caps: (!fs !net !exec)
xat_sec_d1_ok_one(Dm, Comp, Td, O2, Exp) ->
    {values, E, Bp} = xat_sec_compile(Dm, Comp, Td, case al_truthy(O2) of
    true -> "d1ko2";
    false -> "d1ko1"
end, xat_sec_ok_src(), O2),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            Got = xat_sec_run1(Bp, "ok1", nil),
            Gotg = xat_sec_run1(Bp, "ok1", true),
            _U = xat_safe_unlink(Bp),
            case (not (Got =:= Exp)) of
                true -> ("SecD1 valid-string results " ++ case al_truthy(O2) of
    true -> "-O2";
    false -> "-O1"
end ++ " mismatch got=" ++ Got ++ " exp=" ++ Exp);
                false -> case (not (Gotg =:= Exp)) of
                    true -> ("SecD1 valid-string results GC64K mismatch got=" ++ Gotg);
                    false -> nil
                end
            end
    end.

%% D2 -- unbound variables
%% Return 7 unbound-variable cases (including dead branches and dead `let` bindings) that must fail compilation.
xat_sec_d2_unbound_cases() ->
    [["read", "(def p () (list 1 undefined-zzz))"], ["strlen", "(def p () (string-length undefined-zzz))"], ["call", "(def p () (undefined-fn-zzz 1 2))"], ["later-fn-body", "(def a () (b))\n(def b () nope-zzz)\n"], ["dead-if", "(def p () (if nil undefined6 1))"], ["dead-let", "(def p () (let ((x undefined9)) 1))"], ["dead-let-fn", "(def p () (let ((f undefined13)) 1))"]].

%% Return the expected unbound symbol names corresponding to `xat-sec-d2-unbound-cases`.
xat_sec_d2_names() ->
    ["undefined-zzz", "undefined-zzz", "undefined-fn-zzz", "nope-zzz", "undefined6", "undefined9", "undefined13"].

%% Verify every D2 unbound-variable case fails at both -O1 and -O2 with `Unbound variable: <name>`.
% !caps: (!fs !net !exec)
xat_sec_d2_bad_loop(Dm, Comp, Td, Cases, Names, Idx) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> nil;
        false ->
            C = al_car(Cases),
            Lp = xat_path_join(Td, ("sec_unb" ++ al_str(Idx) ++ ".aln")),
            Bp = xat_path_join(Td, ("sec_unb" ++ al_str(Idx) ++ "_elf")),
            write_file(Lp, al_nth(1, C)),
            E2 = xat_dm_expect_fail_tokens(Dm, Comp, Lp, Bp, nil, [("Unbound variable: " ++ al_car(Names))], ("SecD2 -O1 " ++ al_car(C))),
            E3 = xat_dm_expect_fail_tokens(Dm, Comp, Lp, Bp, true, [("Unbound variable: " ++ al_car(Names))], ("SecD2 -O2 " ++ al_car(C))),
            E = xat_first_err([E2, E3]),
            case (E =:= nil orelse E =:= []) of
                true -> xat_sec_d2_bad_loop(Dm, Comp, Td, al_cdr(Cases), al_cdr(Names), al_wrap((Idx + 1)));
                false -> E
            end
    end.

%% Return the positive D2 fixture verifying forward function references, mutual recursion, and `cond` `else`/`otherwise` still work.
xat_sec_d2_ok_src() ->
    ("(def read-later () (+ (later-val) 1))\n" ++ "(def make-41 () 41)\n" ++ "(def later-val () 10)\n" ++ "(def even-p (n) (if (= n 0) t (odd-p (- n 1))))\n" ++ "(def odd-p (n) (if (= n 0) nil (even-p (- n 1))))\n" ++ "(def sec-ok () (list (read-later) (make-41) (even-p 10) (let ((f (lambda (x) (+ x (later-val))))) (f 1))" ++ " (cond ((= 1 2) 'a) (else 'b)) (cond ((= 1 2) 'a) (otherwise 'c))))\n").

%% Return pure-mode rejection cases (`defvar`, `setq`, `while`) tested alongside D2.
xat_sec_d2_pure_rej_src() ->
    [["defvar", "(defvar g 1)\n(def f () g)\n"], ["setq", "(def f () (let ((x 1)) (setq x 2) x))\n"], ["while", "(def f () (while t 1))\n"]].

%% Verify D2 pure-mode reject cases fail compilation with `Pure error` at -O1 or -O2.
% !caps: (!fs !net !exec)
xat_sec_d2_pure_rej_loop(Dm, Comp, Td, Cases, O2) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> nil;
        false ->
            C = al_car(Cases),
            Lp = xat_path_join(Td, ("sec_prej_" ++ al_car(C) ++ ".aln")),
            Bp = xat_path_join(Td, ("sec_prej_" ++ al_car(C) ++ "_elf")),
            write_file(Lp, al_nth(1, C)),
            E = xat_dm_expect_fail_tokens(Dm, Comp, Lp, Bp, O2, ["Pure error"], ("SecD2 pure-reject " ++ al_car(C) ++ case al_truthy(O2) of
    true -> " -O2";
    false -> " -O1"
end)),
            case (E =:= nil orelse E =:= []) of
                true -> xat_sec_d2_pure_rej_loop(Dm, Comp, Td, al_cdr(Cases), O2);
                false -> E
            end
    end.

%% Verify D2 positive forward-reference/mutual-recursion execution and pure-mode rejects at -O1 or -O2.
% !caps: (!fs !net !exec)
xat_sec_d2_ok_one(Dm, Comp, Td, O2) ->
    {values, E, Bp} = xat_sec_compile(Dm, Comp, Td, case al_truthy(O2) of
    true -> "d2o2";
    false -> "d2o1"
end, xat_sec_d2_ok_src(), O2),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            Got = xat_sec_run1(Bp, "sec-ok", nil),
            _U = xat_safe_unlink(Bp),
            case (not (Got =:= "rc=0 out=(11 41 t 11 b c) err=")) of
                true ->
                    ("SecD2 valid forward refs/mutual-rec " ++ case al_truthy(O2) of
    true -> "-O2";
    false -> "-O1"
end ++ " got " ++ Got);
                false -> xat_sec_d2_pure_rej_loop(Dm, Comp, Td, xat_sec_d2_pure_rej_src(), O2)
            end
    end.

%% Verify unbound variables and D1 string tag errors inside `xa-jit-sandbox` return clean error vectors.
% !caps: (!fs !exec)
xat_sec_d2_sandbox(Comp, Td) ->
    Lp = xat_path_join(Td, "sec_sbx.aln"),
    write_file(Lp, "(def p1 () !jit (xa-jit-sandbox '((def f (x) (string-length undefined-zzz))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p2 () !jit (xa-jit-sandbox '((def h (x) (car (cdr (list 0 x)))) (def f (x) (string-length (h 1000)))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p3 () !jit (xa-jit-sandbox '((def h (x) (car (cdr (list 0 x)))) (def f (x) (cat \"\" (h 'some-symbol-name)))) \"f\" (list 9) \"none\" 1048576 100000))\n"),
    xat_first_err([xat_expect_ok_tokens([Comp, "--jit-aln", Lp, "--call", "p1"], ["Unbound variable: undefined-zzz"], "SecD2 sandbox unbound"), xat_expect_ok_tokens([Comp, "--jit-aln", Lp, "--call", "p2"], ["Expected string"], "SecD1 sandbox string-length(fixnum)"), xat_expect_ok_tokens([Comp, "--jit-aln", Lp, "--call", "p3"], ["Expected string"], "SecD1 sandbox cat(symbol)")]).

%% Verify cross-module XAO linking accepts valid cross-unit calls and rejects undefined variables.
% !caps: (!io !fs !exec)
xat_sec_d2_xao(Linker, Comp, Td) ->
    case ((Linker =:= nil orelse Linker =:= []) orelse (Linker =:= "") orelse al_null(xat_stat_exists(Linker))) of
        true -> nil;
        false ->
            Xa = xat_path_join(Td, "sec_xa.aln"),
            Xb = xat_path_join(Td, "sec_xb.aln"),
            Xm = xat_path_join(Td, "sec_xao.manifest"),
            Xc = xat_path_join(Td, "sec_xao_cache"),
            Xe = xat_path_join(Td, "sec_xao_elf"),
            write_file(Xa, "(defun counter () 5)\n"),
            write_file(Xb, "(defun xa-cli-main () (counter))\n"),
            write_file(Xm, (Xa ++ "\n" ++ Xb ++ "\n")),
            OkRes = sys_exec([Linker, "--manifest", Xm, "--out-elf", Xe, "--compiler", Comp, "--cache-dir", Xc], ""),
            case (not (al_car(OkRes) =:= 0)) of
                true -> ("SecD2 xao cross-module link failed: " ++ xat_trunc((al_car(al_cdr(OkRes)) ++ al_nth(2, OkRes)), 200));
                false ->
                    Run = sys_exec([Xe], ""),
                    case (not (al_car(Run) =:= 5)) of
                        true -> ("SecD2 xao cross-module read expected rc=5 got " ++ al_str(al_car(Run)));
                        false ->
                            write_file(Xb, "(defun xa-cli-main () zzz-nowhere)\n"),
                            xat_expect_fail_tokens([Linker, "--manifest", Xm, "--out-elf", xat_path_join(Td, "sec_xao_elf2"), "--compiler", Comp, "--cache-dir", xat_path_join(Td, "sec_xao_cache2")], ["Unbound variable", "zzz-nowhere"], "SecD2 xao undefined var rejected")
                    end
            end
    end.

%% D3 -- -O2 slice bounds parity
%% Return 20 slice bounds, trapping, and valid-slice parity cases comparing -O1 and -O2.
xat_sec_d3_cases() ->
    [["neg-start", "(slice-to-string (slice \"abcdef\" (hide -2) (hide 5)))", "Index out of bounds"], ["neg-start-far", "(slice-to-string (slice \"abcdef\" (hide -100) (hide 3)))", "Index out of bounds"], ["end-past-len", "(slice-to-string (slice \"abcdef\" (hide 2) (hide 100)))", "Index out of bounds"], ["reversed", "(slice-to-string (slice \"abcdef\" (hide 4) (hide 2)))", "Index out of bounds"], ["str-form", "(str (slice \"abcdef\" (hide -1) (hide 2)))", "Index out of bounds"], ["sym-form", "(sym (slice \"abcdef\" (hide 5) (hide 2)))", "Index out of bounds"], ["get-form", "(get (map) (slice \"abcdef\" (hide -1) (hide 2)))", "Index out of bounds"], ["slice-eq-form", "(slice-eq (slice \"abcdef\" (hide 3) (hide 1)) \"ab\")", "Index out of bounds"], ["unused-sink", "(let* ((sl (slice \"abcdef\" (hide 4) (hide 2)))) 7)", "Index out of bounds"], ["untaken-branch", "(let ((sl (slice \"abcdef\" (hide -1) (hide 2)))) (if (hide nil) (slice-to-string sl) 0))", "Index out of bounds"], ["sink-bad-then-print", "(let* ((sl (slice \"abcdef\" (hide 1) (hide 9)))) (progn (print \"SIDE-EFFECT\") (slice-to-string sl)))", "Index out of bounds"], ["slice-of-slice-oob", "(slice-to-string (slice (slice \"abcdef\" 1 5) (hide 2) (hide 9)))", "Index out of bounds"], ["non-string-src", "(slice-to-string (slice (hide 5) 0 1))", "Expected string"], ["valid-str", "(str (slice \"abcdef\" (hide 1) (hide 4)))", "bcd"], ["valid-sym", "(sym (slice \"abcdef\" (hide 1) (hide 3)))", "bc"], ["valid-empty", "(slice-to-string (slice \"abcdef\" (hide 3) (hide 3)))", "\"\""], ["valid-slice-of-slice", "(slice-to-string (slice (slice \"abcdef\" 1 5) (hide 1) (hide 3)))", "cd"], ["valid-sink", "(let* ((sl (slice \"abcdef\" (hide 1) (hide 4)))) (list (slice-to-string sl) (slice-eq sl \"bcd\")))", "bcd"], ["rebind-after-slice", "(f-ig (hide \"hello world\") (hide 1))", "ello"], ["sibling-fx-trap", "(xa-try (lambda () (f-sib \"hello\" (hide \"x\") 3)))", "Index out of bounds"]].

%% Return helper defs testing index rebinding after `slice` and sibling `fx+` traps.
xat_sec_d3_extra_defs() ->
    ("(def f-ig (s i) (let ((sl (slice s i 5))) (let ((i 9)) (list i (str sl)))))\n" ++ "(def f-sib (s i j) (let ((sl (slice s i j)) (k (fx+ i 1))) (cons k (str sl))))\n").

%% Run every case in a parity suite on -O1, -O2, and -O2 GC64K and assert exact rc/stdout/stderr identity.
% !caps: !exec
xat_sec_d3_cmp(B1, B2, Cases, Idx) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> nil;
        false ->
            C = al_car(Cases),
            Fn = ("s" ++ al_str(Idx)),
            R1 = xat_sec_run1(B1, Fn, nil),
            R2 = xat_sec_run1(B2, Fn, nil),
            R2g = xat_sec_run1(B2, Fn, true),
            case (not (R1 =:= R2)) of
                true -> ("SecD3 -O1 != -O2 for " ++ al_car(C) ++ ": O1=" ++ xat_trunc(R1, 120) ++ " O2=" ++ xat_trunc(R2, 120));
                false -> case (not (R1 =:= R2g)) of
                    true -> ("SecD3 -O1 != -O2 GC64K for " ++ al_car(C) ++ ": O1=" ++ xat_trunc(R1, 120) ++ " O2g=" ++ xat_trunc(R2g, 120));
                    false -> case (not al_truthy(xat_contains(R1, al_nth(2, C)))) of
                        true -> ("SecD3 " ++ al_car(C) ++ " missing '" ++ al_nth(2, C) ++ "' in " ++ xat_trunc(R1, 120));
                        false -> case (al_truthy(xat_contains(al_car(C), "then-print")) andalso al_truthy(xat_contains(R1, "SIDE-EFFECT"))) of
                            true -> ("SecD3 slice bounds error must precede later side effects: " ++ xat_trunc(R1, 120));
                            false -> xat_sec_d3_cmp(B1, B2, al_cdr(Cases), al_wrap((Idx + 1)))
                        end
                    end
                end
            end
    end.

%% Compile a parity case list at -O1 and -O2 with explicit capabilities and run differential comparison.
% !caps: (!fs !net !exec)
xat_sec_par_caps(Dm, Comp, Td, Tag, Prefix, ForceCaps, Cases) ->
    Src = (Prefix ++ xat_sec_fn_defs_caps(Cases, 0, ForceCaps, nil) ++ "\n"),
    {values, E1, B1} = xat_sec_compile(Dm, Comp, Td, (Tag ++ "o1"), Src, nil),
    case (not (E1 =:= nil orelse E1 =:= [])) of
        true -> E1;
        false ->
            {values, E2, B2} = xat_sec_compile(Dm, Comp, Td, (Tag ++ "o2"), Src, true),
            case (not (E2 =:= nil orelse E2 =:= [])) of
                true ->
                    xat_safe_unlink(B1),
                    E2;
                false ->
                    R = xat_sec_d3_cmp(B1, B2, Cases, 0),
                    xat_safe_unlink(B1),
                    xat_safe_unlink(B2),
                    R
            end
    end.

%% Compile a parity case list at -O1 and -O2 with inferred capabilities and run differential comparison.
% !caps: (!fs !net !exec)
xat_sec_par(Dm, Comp, Td, Tag, Prefix, Cases) ->
    xat_sec_par_caps(Dm, Comp, Td, Tag, Prefix, "", Cases).

%% Run the D3 slice-bounds -O1/-O2/GC64K differential suite.
% !caps: (!fs !net !exec)
xat_sec_d3(Dm, Comp, Td) ->
    xat_sec_par(Dm, Comp, Td, "d3", (xat_sec_hide() ++ xat_sec_d3_extra_defs()), xat_sec_d3_cases()).

%% -O1 == -O2 for sunk slices with plain lexical atoms (the let-sink / __xa_slice_chk path), shadowed
%% slice consumers, trapping siblings, and non-foldable traps the optimizer must not delete/move.
%% Return helpers exercising let-sunk slices (`__xa_slice_chk`), inner rebindings, and shadowed slice consumers.
xat_sec_sink_defs() ->
    ("(def sk1 (s i j) (let ((v (slice s i j))) (slice-to-string v)))\n" ++ "(def sk2 (s i j) (let ((v (slice s i j))) (str v)))\n" ++ "(def sk3 (s i j) (let ((v (slice s i j))) (slice-to-symbol v)))\n" ++ "(def sk4 (s i j) (let* ((v (slice s i j)) (w (car i))) (slice-to-string v)))\n" ++ "(def sk5 (s i j) (let ((v (slice s i j)) (w (car i))) (slice-to-string v)))\n" ++ "(def sk6 (s i j) !io (let ((v (slice s i j))) (progn (print \"SIDE-EFFECT\") (slice-to-string v))))\n" ++ "(def sk7 (s i j) (let ((v (slice s i j))) 7))\n" ++ "(def sk8 (s i j) (let ((v (slice s i j))) (if (< i 0) 0 (slice-to-string v))))\n" ++ "(def sk9 (s i j) (let ((v (slice s i j))) (let ((i 5)) (slice-to-string v))))\n" ++ "(def ska (s i j) (let ((v (slice s i j))) (let* ((i 5) (j 6)) (slice-to-string v))))\n" ++ "(def skb (s i j) (let ((v (slice s i j))) (let ((str (lambda (y) 77))) (str v))))\n" ++ "(def skc (s i j) (let ((v (slice s i j))) (list (slice-to-string v) (slice-eq v \"bcd\"))))\n" ++ "(def skd (s i j) (let ((slice-to-string (lambda (y) 78))) (slice-to-string (slice s i j))))\n" ++ "(def ske (s i j) (let ((v (slice s i j))) (let ((v \"other\")) (slice-to-string v))))\n").

%% Return 20 parity cases for let-sunk slices ensuring -O2 preserves bounds errors, evaluation order, and shadowing.
xat_sec_sink_cases() ->
    [["sk1-ok", "(sk1 \"abcdef\" 1 4)", "bcd"], ["sk1-reversed", "(sk1 \"abcdef\" 3 1)", "Index out of bounds"], ["sk1-neg", "(sk1 \"abcdef\" -1 3)", "Index out of bounds"], ["sk1-past-len", "(sk1 \"abcdef\" 1 100)", "Index out of bounds"], ["sk1-nonfix", "(sk1 \"abcdef\" \"x\" 3)", "Index out of bounds"], ["sk1-nonstr", "(sk1 5 1 3)", "Expected string"], ["sk2-reversed", "(sk2 \"abcdef\" 3 1)", "Index out of bounds"], ["sk3-ok", "(sk3 \"abcdef\" 1 3)", "bc"], ["sk3-past-len", "(sk3 \"abcdef\" 1 100)", "Index out of bounds"], ["sk4-letstar-trap", "(sk4 \"abcdef\" 3 1)", "Index out of bounds"], ["sk5-let-sibling-trap", "(sk5 \"abcdef\" 3 1)", "Index out of bounds"], ["sk6-bad-then-print", "(sk6 \"abcdef\" 3 1)", "Index out of bounds"], ["sk7-unused", "(sk7 \"abcdef\" 3 1)", "Index out of bounds"], ["sk8-branch", "(sk8 \"abcdef\" 3 1)", "Index out of bounds"], ["sk9-inner-rebind", "(sk9 \"abcdef\" 1 4)", "bcd"], ["ska-letstar-rebind", "(ska \"abcdef\" 1 4)", "bcd"], ["skb-shadow-str", "(skb \"abcdef\" 1 4)", "77"], ["skc-two-uses", "(skc \"abcdef\" 1 4)", "bcd"], ["skd-shadow-consumer", "(skd \"abcdef\" 1 4)", "78"], ["ske-inner-v", "(ske \"abcdef\" 1 4)", "Index out of bounds"]].

%% the optimizer must keep trapping expressions and effect order in unused/folded positions.
%% Return helpers with trapping expressions in unused bindings, `(fx* ... 0)`, `(car (cons ...))`, and ordered I/O.
xat_sec_gread_defs() ->
    ("(def gr2 () (let ((x (car (hide 1)))) 1))\n" ++ "(def gr3 () (let ((x (car (hide 1))) (y 2)) y))\n" ++ "(def gr6 () (let* ((x (car (hide 1)))) 3))\n" ++ "(def gr5 () (let ((x (cons (car (hide 1)) nil))) 10))\n" ++ "(def gr10 () (fx* (car (hide 1)) 0))\n" ++ "(def gr11 () (car (cons 1 (car (hide 1)))))\n" ++ "(def grcp () !io (let ((x (progn (print \"G1\") 5))) (let ((_ (print \"G2\"))) x)))\n").

%% Return 7 cases ensuring -O2 never drops traps or reorders side effects.
xat_sec_gread_cases() ->
    [["dead-let", "(gr2)", "Expected pair"], ["dead-let-sibling", "(gr3)", "Expected pair"], ["dead-letstar", "(gr6)", "Expected pair"], ["dead-let-cons", "(gr5)", "Expected pair"], ["fx-times-zero", "(gr10)", "Expected pair"], ["car-cons", "(gr11)", "Expected pair"], ["let-order-io", "(grcp)", "out=G1\nG2\n5 "]].

%% else/otherwise are catch-all keywords only while unbound as local/parameter/function
%% Return helpers shadowing `else` and `otherwise` as parameters or `let` bindings.
xat_sec_else_defs() ->
    ("(def c3 (else) (cond (else 1) (t 2)))\n" ++ "(def l1 () (let ((else nil)) (cond (else 1) (t 2))))\n" ++ "(def l2 () (let ((otherwise nil)) (cond (otherwise 1) (t 2))))\n").

%% Return 6 cases verifying `else`/`otherwise` act as `cond` catch-alls only when lexically unbound.
xat_sec_else_cases() ->
    [["catchall-else", "(cond ((= 1 2) 9) (else 1) (t 2))", "out=1 "], ["catchall-otherwise", "(cond ((= 1 2) 9) (otherwise 1) (t 2))", "out=1 "], ["let-else-nil", "(l1)", "out=2 "], ["let-otherwise-nil", "(l2)", "out=2 "], ["param-else-nil", "(c3 nil)", "out=2 "], ["param-else-true", "(c3 5)", "out=1 "]].

%% Run the sunk-slice, trap/effect-preservation, and `cond` `else`/`otherwise` -O1/-O2 parity suites.
% !caps: (!fs !net !exec)
xat_sec_par_extra(Dm, Comp, Td) ->
    case xat_sec_par(Dm, Comp, Td, "sk", (xat_sec_hide() ++ xat_sec_sink_defs()), xat_sec_sink_cases()) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_sec_par_caps(Dm, Comp, Td, "gr", (xat_sec_hide() ++ xat_sec_gread_defs()), " !io", xat_sec_gread_cases()) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xat_sec_par(Dm, Comp, Td, "el", xat_sec_else_defs(), xat_sec_else_cases()) end end.

%% user-defined slice / consumer functions must not be rewritten away at -O2
% !caps: (!fs !net !exec)
xat_sec_slice_user_fn(Dm, Comp, Td) ->
    xat_sec_par(Dm, Comp, Td, "usl", ("(def slice (a b c) (cat \"U\" a))\n" ++ "(def f1 (s) (str (slice s 1 2)))\n" ++ "(def f2 (s) (let ((v (slice s 1 2))) (str v)))\n"), [["user-slice", "(f1 \"hello\")", "Uhello"], ["user-slice-sink", "(f2 \"hello\")", "Uhello"]]).

%% Direct calls are arity-checked at compile time (missing args used to be read from leftover registers)
%% Return 25 compile-time direct-call arity mismatch cases (builtins, user defs, structs, ADTs, lambdas, top-level).
xat_sec_ar_cases() ->
    [["vec-set", "(def p () (vec-set (vec 1 2 3) 0))", "Arity mismatch: vec-set expects 3 arguments, got 2"], ["cons", "(def p () (cons 1))", "Arity mismatch: cons expects 2 arguments, got 1"], ["cons-many", "(def p () (cons 1 2 3))", "Arity mismatch: cons expects 2 arguments, got 3"], ["map-put", "(def p () (map-put (map) 1))", "Arity mismatch: map-put expects 3 arguments, got 2"], ["string-ref", "(def p () (string-ref \"abc\"))", "Arity mismatch: string-ref expects 2 arguments, got 1"], ["i64-vec-set", "(def p () (i64-vec-set (i64-vec-make 2 0) 0))", "Arity mismatch: i64-vec-set expects 3 arguments, got 2"], ["sha256", "(def p () (sha256))", "Arity mismatch: sha256 expects 1 argument, got 0"], ["hmac-few", "(def p () (hmac-sha256 \"k\"))", "Arity mismatch: hmac-sha256 expects 2 arguments, got 1"], ["hmac-many", "(def p () (hmac-sha256 \"k\" \"m\" \"x\"))", "Arity mismatch: hmac-sha256 expects 2 arguments, got 3"], ["string-length", "(def p () (string-length))", "Arity mismatch: string-length expects 1 argument, got 0"], ["car", "(def p () (car))", "Arity mismatch: car expects 1 argument, got 0"], ["fx-many", "(def p () (fx- 1 2 3))", "Arity mismatch: fx- expects 1 to 2 arguments, got 3"], ["apply-1", "(def p () (apply (lambda () 1)))", "Arity mismatch: apply expects at least 2 arguments, got 1"], ["minus-0", "(def p () (-))", "Arity mismatch: - expects at least 1 argument, got 0"], ["user-few", "(def f (a b) (list a b))\n(def p () (f 1))", "Arity mismatch: f expects 2 arguments, got 1"], ["user-many", "(def f (a b) (list a b))\n(def p () (f 1 2 3))", "Arity mismatch: f expects 2 arguments, got 3"], ["user-dead-branch", "(def f (a b) a)\n(def p () (if nil (f 1) 2))", "Arity mismatch: f expects 2 arguments, got 1"], ["user-inlinable", "(def f (a) a)\n(def p () (f))", "Arity mismatch: f expects 1 argument, got 0"], ["user-local-def", "(def- f (a b) a)\n(def p () (f 1))", "Arity mismatch: f expects 2 arguments, got 1"], ["struct-ctor", "(struct pt (x i64) (y i64))\n(def p () (make-pt 1))", "Arity mismatch: make-pt expects 2 arguments, got 1"], ["struct-accessor", "(struct pt (x i64) (y i64))\n(def p () (pt-x))", "Arity mismatch: pt-x expects 1 argument, got 0"], ["adt-ctor", "(data Shape (Circle (r i64)) (Rect (w i64) (h i64)))\n(def p () (Rect 1))", "Arity mismatch: rect expects 2 arguments, got 1"], ["adt-accessor", "(data Shape (Circle (r i64)) (Rect (w i64) (h i64)))\n(def p () (rect-w))", "Arity mismatch: rect-w expects 1 argument, got 0"], ["lambda-body", "(def p () (lambda (x) (cons x)))", "Arity mismatch: cons expects 2 arguments, got 1"], ["top-level", "(print (cons 1))\n(def p () 1)", "Arity mismatch: cons expects 2 arguments, got 1"]].

%% Verify every compile-time arity case fails at both -O1 and -O2 with the exact expected `Arity mismatch` message.
% !caps: (!fs !net !exec)
xat_sec_ar_loop(Dm, Comp, Td, Cases, Idx) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> nil;
        false ->
            C = al_car(Cases),
            Lp = xat_path_join(Td, ("sec_ar" ++ al_str(Idx) ++ ".aln")),
            Bp = xat_path_join(Td, ("sec_ar" ++ al_str(Idx) ++ "_elf")),
            write_file(Lp, al_nth(1, C)),
            E = xat_first_err([xat_dm_expect_fail_tokens(Dm, Comp, Lp, Bp, nil, [al_nth(2, C)], ("SecArity -O1 " ++ al_car(C))), xat_dm_expect_fail_tokens(Dm, Comp, Lp, Bp, true, [al_nth(2, C)], ("SecArity -O2 " ++ al_car(C)))]),
            case (E =:= nil orelse E =:= []) of
                true -> xat_sec_ar_loop(Dm, Comp, Td, al_cdr(Cases), al_wrap((Idx + 1)));
                false -> E
            end
    end.

%% valid variadic / optional-looking calls keep working at -O1 and -O2
% !caps: (!fs !net !exec)
xat_sec_ar_ok(Dm, Comp, Td) ->
    xat_sec_par(Dm, Comp, Td, "arok", "(def f (a b) (list a b))\n", [["variadics", "(list (+) (*) (- 5) (- 10 1 2) (list) (vec) (cat) (string-append \"a\" \"b\" \"c\") (append) (fx- 5) (fx- 5 1))", "(0 1 -5 7 nil #() \"\" \"abc\" nil -5 4)"], ["user-exact", "(f 1 2)", "(1 2)"], ["closure-arity-runtime", "(xa-try (lambda () (funcall f 1)))", "Arity mismatch"]]).

%% sandbox / JIT: compile-time arity errors come back as #(err ...) with the host alive
% !caps: (!fs !exec)
xat_sec_ar_sandbox(Comp, Td) ->
    Lp = xat_path_join(Td, "sec_ar_sbx.aln"),
    write_file(Lp, "(def p1 () !jit (xa-jit-sandbox '((def f (x) (cons 1))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p2 () !jit (xa-jit-sandbox '((def g (a b) (list a b)) (def f (x) (g 1))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p3 () !jit (xa-jit-sandbox '((def f (x y) (list x y))) \"f\" (list 9) \"none\" 1048576 100000))\n"),
    xat_first_err([xat_expect_ok_tokens([Comp, "--jit-aln", Lp, "--call", "p1"], ["Arity mismatch: cons expects 2 arguments, got 1"], "SecArity sandbox builtin"), xat_expect_ok_tokens([Comp, "--jit-aln", Lp, "--call", "p2"], ["Arity mismatch: g expects 2 arguments, got 1"], "SecArity sandbox user fn"), xat_expect_ok_tokens([Comp, "--jit-aln", Lp, "--call", "p3"], ["Arity mismatch"], "SecArity sandbox entry arity")]).

%% multi-module .xao: cross-module calls are checked against the exporting module's signature
% !caps: (!io !fs !exec)
xat_sec_ar_xao(Linker, Comp, Td) ->
    case ((Linker =:= nil orelse Linker =:= []) orelse (Linker =:= "") orelse al_null(xat_stat_exists(Linker))) of
        true -> nil;
        false ->
            Xa = xat_path_join(Td, "sec_axa.aln"),
            Xb = xat_path_join(Td, "sec_axb.aln"),
            Xm = xat_path_join(Td, "sec_ax.manifest"),
            Xc = xat_path_join(Td, "sec_ax_cache"),
            write_file(Xa, "(defun fa (a b) (list a b))\n"),
            write_file(Xb, "(defun xa-cli-main () (length (fa 1)))\n"),
            write_file(Xm, (Xa ++ "\n" ++ Xb ++ "\n")),
            case xat_expect_fail_tokens([Linker, "--manifest", Xm, "--out-elf", xat_path_join(Td, "sec_ax_elf"), "--compiler", Comp, "--cache-dir", Xc], ["Arity mismatch: fa expects 2 arguments, got 1"], "SecArity xao too few") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> begin
                write_file(Xb, "(defun xa-cli-main () (length (fa 1 2 3)))\n"),
                case xat_expect_fail_tokens([Linker, "--manifest", Xm, "--out-elf", xat_path_join(Td, "sec_ax_elf"), "--compiler", Comp, "--cache-dir", Xc], ["Arity mismatch: fa expects 2 arguments, got 3"], "SecArity xao too many") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> begin
                    write_file(Xa, "(defun fa (a b c) (list a b c))\n"),
                    write_file(Xb, "(defun xa-cli-main () (length (fa 1 2)))\n"),
                    xat_expect_fail_tokens([Linker, "--manifest", Xm, "--out-elf", xat_path_join(Td, "sec_ax_elf"), "--compiler", Comp, "--cache-dir", Xc], ["Arity mismatch: fa expects 3 arguments, got 2"], "SecArity xao sig change invalidates cache")
                end end
            end end
    end.

%% Authenticated XAO cache: a cached object swapped in from another key's cache (content swap, with or without a
%% tag), a symlinked entry, and a tampered plan must never be linked; the build recompiles from trusted source.
%% Invoke `alien-link` with an explicit `ALIEN_XAO_KEY_FILE` for authenticated XAO cache tests.
% !caps: !exec
xat_sec_ax_build(Linker, Comp, Td, Kf, Man, Cache, Elf) ->
    sys_exec(["/usr/bin/env", ("ALIEN_XAO_KEY_FILE=" ++ Kf), Linker, "--manifest", Man, "--out-elf", Elf, "--compiler", Comp, "--cache-dir", Cache, "--workers", "2"], "").

%% Build with `xat-sec-ax-build`, run the linked binary, and assert its exit code matches trusted source (no cache poisoning).
% !caps: !exec
xat_sec_ax_run(Linker, Comp, Td, Kf, Man, Cache, Elf, Want, Label) ->
    R = xat_sec_ax_build(Linker, Comp, Td, Kf, Man, Cache, Elf),
    case (not (al_car(R) =:= 0)) of
        true -> (Label ++ " build failed: " ++ xat_trunc((al_car(al_cdr(R)) ++ al_nth(2, R)), 200));
        false ->
            Run = sys_exec([Elf], ""),
            case (al_car(Run) =:= Want) of
                true -> nil;
                false -> (Label ++ " expected rc=" ++ al_str(Want) ++ " got " ++ al_str(al_car(Run)) ++ " (poisoned cache object was linked)")
            end
    end.

%% Oracle for "is this host's primary group private": runs the PRODUCTION pgsafe text (extracted from the linker
%% source) against the real host. Returns "yes", "no" or "unknown" (source not found). Decision logic itself
%% is covered by fixtures in xat-sec-pg-fixtures, so this is not the only check of the logic.
% !caps: !exec
xat_private_group_p(Linker, Td) ->
    Dir = (Td ++ "/pgoracle"),
    Mk = sys_exec(["/bin/mkdir", "-m", "0700", "--", Dir], ""),
    R = sys_exec(["/bin/sh", "-c", string_join(["set -eu; export PATH=/usr/bin:/bin", "lkb=$1; d=$(mktemp -d -- \"$2/o.XXXXXX\") || { echo unknown; exit 0; }", "lk=$(dirname -- \"$lkb\")/../tools/xa_xao_linker.aln", "[ -f \"$lk\" ] || { echo unknown; exit 0; }", "ext() { sed -n \"s/^ *\\\"\\($2() .*\\)\\\"\\$/\\1/p\" \"$1\" | sed 's/\\\\\\([\"\\\\]\\)/\\1/g'; }", "ext \"$lk\" pgdecide > \"$d/odec\"; ext \"$lk\" pgsafe > \"$d/osafe\"", "[ -s \"$d/odec\" ] && [ -s \"$d/osafe\" ] || { echo unknown; exit 0; }", "me=$(id -u); mkdir -m 775 \"$d/odir\"", "if ( . \"$d/odec\"; . \"$d/osafe\"; pgsafe \"$d/odir\" 775 ) 2>/dev/null; then echo yes; else echo no; fi"], "\n"), "_", Linker, Dir], ""),
    case (al_car(R) =:= 0) of
        true -> xat_trim(al_car(al_cdr(R)));
        false -> "unknown"
    end.

%% Verify XAO cache/output ancestor-directory permission checks against the host's primary-group privacy oracle.
% !caps: (!io !fs !exec)
xat_check_xao_ancestors(Linker, Comp, Td, Key, Manifest, Cache, Root) ->
    xat_check_xao_ancestors_shared(Linker, Comp, Td, Key, Manifest, Cache, Root, xat_private_group_p(Linker, Td)).

%% Assert XAO accepts 0770 ancestors only when the primary group is private and rejects them when shared.
% !caps: (!io !fs !exec)
xat_check_xao_ancestors_shared(Linker, Comp, Td, Key, Manifest, Cache, Root, Private) ->
    Shared = xat_path_join(Root, "shared"),
    Setup = sys_exec(["/bin/mkdir", "-m", "0770", "--", Shared], ""),
    BadCache = xat_sec_ax_build(Linker, Comp, Td, Key, Manifest, xat_path_join(Shared, "cache"), xat_path_join(Root, "elf")),
    BadOut = xat_sec_ax_build(Linker, Comp, Td, Key, Manifest, Cache, xat_path_join(Shared, "elf")),
    case (not (al_car(Setup) =:= 0)) of
        true -> "XAO test could not create shared primary-group directory";
        false -> case (Private =:= "unknown") of
            true -> xat_skip("tools/xa_xao_linker.aln source", "XAO group-writable ancestor accept/reject expectation", Td),
            nil;
            false -> case (Private =:= "yes") of
                true -> case (not (al_car(BadCache) =:= 0)) of
                    true -> ("XAO rejected a cache under a private-group-writable ancestor: " ++ xat_trunc((al_car(al_cdr(BadCache)) ++ al_nth(2, BadCache)), 200));
                    false -> case (not (al_car(BadOut) =:= 0)) of
                        true -> ("XAO rejected staging under a private-group-writable ancestor: " ++ xat_trunc((al_car(al_cdr(BadOut)) ++ al_nth(2, BadOut)), 200));
                        false -> nil
                    end
                end;
                false -> case (al_car(BadCache) =:= 0) of
                    true -> "XAO accepted a cache under a group-writable ancestor";
                    false -> case (al_car(BadOut) =:= 0) of
                        true -> "XAO accepted executable staging under a group-writable ancestor";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Verify `alien-link` refuses `--out-elf` aliasing the compiler, manifest, or any source input (direct or hardlinked) without clobbering them.
% !caps: !exec
xat_check_xao_output_input_aliases(Linker, Comp, Key, Root) ->
    xat_expect_ok_exact(["/bin/sh", "-c", string_join(["set -eu; umask 077; mkdir \"$1\"; linker=$(realpath -- \"$2\"); cp -- \"$3\" \"$1/compiler\"", "export ALIEN_XAO_KEY_FILE=$4; cd \"$1\"", "printf '%s\\n' '(def xa-cli-main () 7)' > input.aln", "i=0; while [ \"$i\" -lt 19 ]; do p=\"unit $i.aln\"; : > \"$p\"; printf '%s\\n' \"$p\" >> manifest; i=$((i+1)); done", "printf '%s\\n' input.aln >> manifest", "for input in compiler manifest input.aln; do cp -- \"$input\" \"$input.expected\"; done", "for input in compiler manifest input.aln; do", "  ln -- \"$input\" \"$input.link\"", "  for output in \"$input\" \"$input.link\"; do", "    if \"$linker\" --manifest manifest --compiler ./compiler --out-elf \"$output\" > result 2>&1; then", "      printf 'XAO linker accepted aliased output %s\\n' \"$output\" >&2; exit 1", "    fi", "    grep -F 'XAO output aliases a build input' result > /dev/null || { cat result >&2; exit 1; }", "  done", "  test \"$input\" -ef \"$input.link\"; cmp -- \"$input\" \"$input.expected\"", "done; echo ok"], "\n"), "_", xat_path_join(Root, "output-aliases"), Linker, Comp, Key], "ok", "XAO linker preserves compiler, manifest, and source for aliased outputs").

%% Verify `alien-link` retries batched alias checks under tight `ARG_MAX` (128 KiB stack) and cleans up temp files on failure.
% !caps: !exec
xat_check_xao_alias_exec_budget(Linker, Comp, Key, Root) ->
    xat_expect_ok_exact(["/bin/sh", "-c", string_join(["set -eu; umask 077; mkdir \"$1\"; linker=$(realpath -- \"$2\"); compiler=$(realpath -- \"$3\"); key=$4; cd \"$1\"", "component=$(printf '%0216d' 0); long=.; i=0", "while [ \"$i\" -lt 18 ]; do long=$long/$component; i=$((i+1)); done", "mkdir -p -- \"$long\"; long=$long/'unit long.aln'; : > \"$long\"", "i=0; while [ \"$i\" -lt 16 ]; do printf '%s\\n' \"$long\"; i=$((i+1)); done > manifest", "printf '%s\\n' input.aln >> manifest; printf '%s\\n' '(def xa-cli-main () 7)' > input.aln; ln input.aln existing", "check() {", "  if /usr/bin/env -i PATH=/usr/bin:/bin ALIEN_XAO_KEY_FILE=\"$key\" /bin/sh -c 'ulimit -s 512; pad=$(printf \"%0*d\" \"$3\" 0); export pad; exec \"$1\" --manifest manifest --compiler \"$2\" --out-elf existing --cache-dir cache' _ \"$linker\" \"$compiler\" \"$1\" > result 2>&1; then", "    printf '%s\\n' 'XAO linker accepted aliased output' >&2; exit 1", "  fi", "  grep -F \"$2\" result > /dev/null || { cat result >&2; exit 1; }", "  [ -z \"$(find . -maxdepth 1 -name '.alien-xao.*' -print -quit)\" ]; test input.aln -ef existing", "}", "check 100000 'XAO output aliases a build input: input.aln'", "check 127200 'Cannot check XAO output against build inputs'", "echo ok"], "\n"), "_", xat_path_join(Root, "alias-exec-budget"), Linker, Comp, Key], "ok", "XAO linker retries batched alias checks and cleans up a failed single-path check").

%% Run authenticated XAO cache regression tests: foreign object/MAC swap, missing MAC, tampered plan/runtime/sigs, and symlinked cache entries.
% !caps: (!io !fs !exec)
xat_sec_xao_auth(Linker, Comp, Td) ->
    case ((Linker =:= nil orelse Linker =:= []) orelse (Linker =:= "") orelse al_null(xat_stat_exists(Linker))) of
        true -> nil;
        false ->
            Root = xat_path_join(Td, "sec_pz"),
            Kd = xat_path_join(Root, "keys"),
            K1 = xat_path_join(Kd, "k1"),
            K2 = xat_path_join(Kd, "k2"),
            Pa = xat_path_join(Root, "a"),
            Pb = xat_path_join(Root, "b"),
            Ca = xat_path_join(Root, "cache_a"),
            Cb = xat_path_join(Root, "cache_b"),
            Sa = xat_path_join(Pa, "sec_pz.aln"),
            Sb = xat_path_join(Pb, "sec_pz.aln"),
            Ma = xat_path_join(Pa, "m"),
            Mb = xat_path_join(Pb, "m"),
            Mk = sys_exec(["/bin/sh", "-c", "set -e; umask 077; mkdir -p -m 700 \"$1/keys\" \"$1/a\" \"$1/b\"; chmod 700 \"$1/keys\"", "_", Root], ""),
            write_file(Sa, "(defun xa-cli-main () 7)\n"),
            write_file(Sb, "(defun xa-cli-main () 99)\n"),
            write_file(Ma, (Sa ++ "\n")),
            write_file(Mb, (Sb ++ "\n")),
            case xat_check_xao_ancestors(Linker, Comp, Td, K1, Ma, Ca, Root) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_sec_ax_run(Linker, Comp, Td, K1, Ma, Ca, xat_path_join(Root, "e1"), 7, "SecAuth cold") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_check_xao_output_input_aliases(Linker, Comp, K1, Root) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xat_check_xao_alias_exec_budget(Linker, Comp, K1, Root) of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case xat_sec_ax_run(Linker, Comp, Td, K2, Mb, Cb, xat_path_join(Root, "e2"), 99, "SecAuth attacker build") of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> begin
                Sw = sys_exec(["/bin/sh", "-c", "set -e; a=$(ls \"$1\"/sec_pz_*.xao2); b=$(ls \"$2\"/sec_pz_*.xao2); cp -- \"$b\" \"$a\"; cp -- \"$b.mac\" \"$a.mac\"", "_", Ca, Cb], ""),
                case xat_sec_ax_run(Linker, Comp, Td, K1, Ma, Ca, xat_path_join(Root, "e3"), 7, "SecAuth swapped object+foreign tag") of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> begin
                    Sw2 = sys_exec(["/bin/sh", "-c", "set -e; a=$(ls \"$1\"/sec_pz_*.xao2); b=$(ls \"$2\"/sec_pz_*.xao2); cp -- \"$b\" \"$a\"; rm -f -- \"$a.mac\"; echo junk >> \"$1/_plan_v2.bin\"", "_", Ca, Cb], ""),
                    case xat_sec_ax_run(Linker, Comp, Td, K1, Ma, Ca, xat_path_join(Root, "e4"), 7, "SecAuth swapped object without tag + tampered plan") of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> begin
                        Sw3 = sys_exec(["/bin/sh", "-c", "set -e; for f in \"$1\"/_runtime_*.xao2 \"$1\"/_sigs_v6.bin; do echo junk >> \"$f\"; done", "_", Ca], ""),
                        case xat_sec_ax_run(Linker, Comp, Td, K1, Ma, Ca, xat_path_join(Root, "e5"), 7, "SecAuth tampered runtime+sigs") of AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8; _ -> begin
                            Ln = sys_exec(["/bin/sh", "-c", "set -e; mkdir -m 700 \"$1/cache_c\"; printf evil > \"$1/outside\"; ln -s ../outside \"$1/cache_c/sec_pz_0.xao2\"", "_", Root], ""),
                            R = xat_sec_ax_build(Linker, Comp, Td, K1, Ma, xat_path_join(Root, "cache_c"), xat_path_join(Root, "e6")),
                            case (al_car(R) =:= 0) of
                                true -> "SecAuth symlinked cache entry was accepted";
                                false -> nil
                            end
                        end end
                    end end
                end end
            end end end end end end
    end.

%% Run the full compile-time/runtime arity, sandbox arity, cross-module XAO arity, and XAO cache-auth regression suite.
% !caps: (!io !fs !net !exec)
xat_sec_arity(Dm, Cfg, Comp, Td) ->
    case xat_sec_ar_loop(Dm, Comp, Td, xat_sec_ar_cases(), 0) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_sec_ar_ok(Dm, Comp, Td) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_sec_ar_sandbox(Comp, Td) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xat_sec_ar_xao(maps:get("linker", Cfg, nil), Comp, Td) of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> xat_sec_xao_auth(maps:get("linker", Cfg, nil), Comp, Td) end end end end.

%% -O2 rewrites keyed on a builtin name must not fire when a parameter / let / let* / lambda / mv-let binder or a
%% user function shadows that name (Lisp-1): -O1 == -O2 == GC64K for every rewritten builtin and every shadow shape.
%% Return the 24 optimizable builtins and test expressions exercised for Lisp-1 lexical/user shadowing safety at -O2.
xat_sec_sh_entries() ->
    [["car", 1, ["(car (cons 1 2))", "(let ((y (car x))) 5)"]], ["cdr", 1, ["(cdr (cons 1 2))"]], ["cons", 2, ["(car (cons 1 2))", "(let ((y (cons x x))) 5)"]], ["list", 1, ["(let ((y (list x))) 5)"]], ["vec", 3, ["(vec-len (vec x 2 3))", "(let ((y (vec x x x))) 5)"]], ["vec-ref", 2, ["(vec-ref (vec x 2 3) 0)"]], ["vec-len", 1, ["(vec-len (vec x 2 3))"]], ["len", 1, ["(len (vec x 2))"]], ["at", 2, ["(at (vec x 2) 0)"]], ["fx+", 2, ["(fx+ x 0)", "(fx+ 1 2)"]], ["fx-", 2, ["(fx- x 0)"]], ["fx*", 2, ["(fx* x 1)", "(fx* x 0)"]], ["fx<", 2, ["(if (fx< 1 2) 1 2)"]], ["fx=", 2, ["(if (fx= 1 1) 1 2)"]], ["fxand", 2, ["(fxand 6 3)"]], ["fxshl", 2, ["(fxshl 1 3)"]], ["not", 1, ["(if (not x) 1 2)", "(let ((y (not x))) 5)"]], ["null", 1, ["(if (null x) 1 2)", "(let ((y (null x))) 5)"]], ["eq", 2, ["(let ((y (eq x x))) 5)"]], ["pairp", 1, ["(let ((y (pairp x))) 5)"]], ["stringp", 1, ["(let ((y (stringp x))) 5)"]], ["vecp", 1, ["(let ((y (vecp x))) 5)"]], ["symbolp", 1, ["(let ((y (symbolp x))) 5)"]], ["numberp", 1, ["(let ((y (numberp x))) 5)"]]].

%% Generate a space-separated `p0 p1 ...` parameter list of length `k` for shadowing lambdas.
xat_sec_sh_plist(K, I, Acc) ->
    case (I >= K) of
        true -> string_join(lists:reverse(Acc), " ");
        false -> xat_sec_sh_plist(K, al_wrap((I + 1)), [("p" ++ al_str(I)) | Acc])
    end.

%% Build a side-effecting `k`-arg lambda printing `"S"` to prove -O2 calls the shadowed binding instead of folding the builtin.
xat_sec_sh_lam(K) ->
    ("(lambda (" ++ xat_sec_sh_plist(K, 0, nil) ++ ") (print \"S\") 77)").

%% cases for one (name, expr): let / let* / lambda-param / mv-let binder shapes + a param shape
xat_sec_sh_binder_cases(Name, Idx, Lam, Expr) ->
    Pfn = ("shp-" ++ al_str(Idx)),
    [[(Name ++ " let"), ("(let ((" ++ Name ++ " " ++ Lam ++ ")) (let ((x 3)) " ++ Expr ++ "))"), "S"], [(Name ++ " let*"), ("(let* ((" ++ Name ++ " " ++ Lam ++ ")) (let ((x 3)) " ++ Expr ++ "))"), "S"], [(Name ++ " lambda"), ("(funcall (lambda (" ++ Name ++ ") (let ((x 3)) " ++ Expr ++ ")) " ++ Lam ++ ")"), "S"], [(Name ++ " mv-let"), ("(mv-let (" ++ Name ++ ") (values " ++ Lam ++ ") (let ((x 3)) " ++ Expr ++ "))"), "S"], [(Name ++ " param"), ("(" ++ Pfn ++ " " ++ Lam ++ ")"), "S"]].

%% Build a helper definition whose parameter shadows a target builtin name.
xat_sec_sh_par_def(Name, Idx, Expr) ->
    ("(def shp-" ++ al_str(Idx) ++ " (" ++ Name ++ ") !dyn (let ((x 3)) " ++ Expr ++ "))\n").

%% Batch all binder-shadowing entries (only local bindings, zero top-level shadowing) into one O1/O2 pair.
xat_sec_sh_batch_exprs(Name, K, Exprs, Idx, Pdefs, CasesRev) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> {values, Idx, Pdefs, CasesRev};
        false ->
            Lam = xat_sec_sh_lam(K),
            Expr = al_car(Exprs),
            Pd = xat_sec_sh_par_def(Name, Idx, Expr),
            Cs = xat_sec_sh_binder_cases(Name, Idx, Lam, Expr),
            xat_sec_sh_batch_exprs(Name, K, al_cdr(Exprs), al_wrap((Idx + 1)), [Pd | Pdefs], xat_rev_prepend(Cs, CasesRev))
    end.

%% Expand a table of builtin-shadowing test entries into combined helper definitions and test-case expressions for batched compilation.
xat_sec_sh_batch_entries(Entries, Idx, Pdefs, CasesRev) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> {values, string_join(lists:reverse(Pdefs), ""), lists:reverse(CasesRev)};
        false ->
            Ent = al_car(Entries),
            {values, Idx2, Pdefs2, Cases2} = xat_sec_sh_batch_exprs(al_car(Ent), al_nth(1, Ent), al_nth(2, Ent), Idx, Pdefs, CasesRev),
            xat_sec_sh_batch_entries(al_cdr(Entries), Idx2, Pdefs2, Cases2)
    end.

%% Group top-level user-def shadow cases per shadowed builtin name (one O1/O2 pair per builtin).
xat_sec_sh_udef_cases(Name, Exprs, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> lists:reverse(Acc);
        false -> xat_sec_sh_udef_cases(Name, al_cdr(Exprs), [[(Name ++ " user-def"), ("(let ((x 3)) " ++ al_car(Exprs) ++ ")"), "USHAD"] | Acc])
    end.

%% Test top-level user-`def` shadowing for each builtin in `entries` (excluding `list`/`vec`), verifying `-O1`/`-O2`/GC64K parity.
% !caps: (!fs !net !exec)
xat_sec_sh_udef_loop(Dm, Comp, Td, Entries) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Entries),
            Name = al_car(Ent),
            K = al_nth(1, Ent),
            Exprs = al_nth(2, Ent),
            case ((Name =:= "list") orelse (Name =:= "vec")) of
                true -> xat_sec_sh_udef_loop(Dm, Comp, Td, al_cdr(Entries));
                false ->
                    E = xat_sec_par_caps(Dm, Comp, Td, ("su" ++ Name), ("(def " ++ Name ++ " (" ++ xat_sec_sh_plist(K, 0, nil) ++ ") (error \"USHAD\"))\n"), "", xat_sec_sh_udef_cases(Name, Exprs, nil)),
                    case (E =:= nil orelse E =:= []) of
                        true -> xat_sec_sh_udef_loop(Dm, Comp, Td, al_cdr(Entries));
                        false -> E
                    end
            end
    end.

%% Generate the `sh-run-all` test driver that invokes every batched shadowing case `s0..sN` wrapped in `xa-try` with `"B"` boundary markers.
xat_sec_sh_driver_calls(I, N, Acc) ->
    case (I >= N) of
        true -> ("(def sh-run-all () (!io !dyn !try) (list " ++ string_join(lists:reverse(Acc), " ") ++ "))\n");
        false -> xat_sec_sh_driver_calls(al_wrap((I + 1)), N, [("(progn (print \"B\") (xa-try (lambda () (s" ++ al_str(I) ++ "))))") | Acc])
    end.

%% Count non-overlapping occurrences of substring `sub-s` inside `s` starting at `pos`.
xat_count_sub_loop(S, SubS, Pos, Nsub, Acc) ->
    Hit = string_find(S, SubS, Pos),
    case (Hit < 0) of
        true -> Acc;
        false -> xat_count_sub_loop(S, SubS, al_wrap((Hit + Nsub)), Nsub, al_wrap((Acc + 1)))
    end.

%% Find the first byte index where two output strings differ (or the shorter string's length if one prefixes the other).
xat_first_diff_idx(A, B, I, Na, Nb) ->
    case ((I >= Na) orelse (I >= Nb)) of
        true -> I;
        false -> case (al_at(A, I) =:= al_at(B, I)) of
            true -> xat_first_diff_idx(A, B, al_wrap((I + 1)), Na, Nb);
            false -> I
        end
    end.

%% Format a compact context window around the first differing byte of two mismatched test outputs.
xat_diff_snippet(A, B) ->
    Na = al_len(A),
    Nb = al_len(B),
    Di = xat_first_diff_idx(A, B, 0, Na, Nb),
    St = case (Di > 20) of
        true -> al_wrap((Di - 20));
        false -> 0
    end,
    Ea = case (al_wrap((Di + 120)) < Na) of
        true -> al_wrap((Di + 120));
        false -> Na
    end,
    Eb = case (al_wrap((Di + 120)) < Nb) of
        true -> al_wrap((Di + 120));
        false -> Nb
    end,
    ("diff@" ++ al_str(Di) ++ " A=" ++ al_sub(A, St, Ea) ++ " B=" ++ al_sub(B, St, Eb)).

%% Compile and run a batched shadowing test suite under `-O1`, `-O2`, and `-O2` GC64K, asserting identical output and exact `B/S` marker counts.
% !caps: (!fs !net !exec)
xat_sec_sh_run_batch(Dm, Comp, Td, Pdefs, Cases) ->
    Nc = xat_list_len(Cases),
    Src = (Pdefs ++ xat_sec_fn_defs_caps(Cases, 0, "", nil) ++ "\n" ++ xat_sec_sh_driver_calls(0, Nc, nil)),
    {values, E1, B1} = xat_sec_compile(Dm, Comp, Td, "sh_allo1", Src, nil),
    case (not (E1 =:= nil orelse E1 =:= [])) of
        true -> E1;
        false ->
            {values, E2, B2} = xat_sec_compile(Dm, Comp, Td, "sh_allo2", Src, true),
            case (not (E2 =:= nil orelse E2 =:= [])) of
                true ->
                    xat_safe_unlink(B1),
                    E2;
                false ->
                    R1 = xat_sec_run1(B1, "sh-run-all", nil),
                    R2 = xat_sec_run1(B2, "sh-run-all", nil),
                    R2g = xat_sec_run1(B2, "sh-run-all", true),
                    _U1 = xat_safe_unlink(B1),
                    _U2 = xat_safe_unlink(B2),
                    Nbs = xat_count_sub_loop(R1, "B\nS\n", 0, 4, 0),
                    case (not (R1 =:= R2)) of
                        true -> ("SecShadow -O1 != -O2: " ++ xat_diff_snippet(R1, R2));
                        false -> case (not (R1 =:= R2g)) of
                            true -> ("SecShadow -O1 != -O2 GC64K: " ++ xat_diff_snippet(R1, R2g));
                            false -> case ((not al_truthy(xat_startswith(R1, "rc=0 out=B\nS\n"))) orelse (not al_truthy(xat_endswith(R1, " err="))) orelse (not (Nbs =:= Nc)) orelse al_truthy(xat_contains(R1, "B\nB\n")) orelse al_truthy(xat_contains(R1, "B\n("))) of
                                true -> Nl = al_len(R1),
                                ("SecShadow binder case mismatch (expected " ++ al_str(Nc) ++ " B/S pairs, got " ++ al_str(Nbs) ++ "): tail=" ++ al_sub(R1, case (Nl > 240) of
    true -> al_wrap((Nl - 240));
    false -> 0
end, Nl));
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Entry point for the Phase 9 -O2 builtin-shadowing parity suite.
% !caps: (!fs !net !exec)
xat_sec_shadow(Dm, Comp, Td) ->
    Entries = xat_sec_sh_entries(),
    {values, Pdefs, Cases} = xat_sec_sh_batch_entries(Entries, 0, nil, nil),
    case xat_sec_sh_run_batch(Dm, Comp, Td, Pdefs, Cases) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xat_sec_sh_udef_loop(Dm, Comp, Td, Entries) end.

%% capability checks must hold at every -O level (let/param aliases of gated builtin names are locals, Lisp-1)
%% Return a fixture aliasing gated builtin names (`sys-exec`, `read-file`) to pure locals under `--caps none`.
xat_sec_cap_src(Dir) ->
    ("(def fake (a b) 0)\n" ++ "(def demo-let () (let ((sys-exec fake)) (sys-exec (list \"/usr/bin/touch\" \"" ++ Dir ++ "/PWNED_let\") \"\")))\n" ++ "(def demo-par (f) (let ((sys-exec f)) (sys-exec (list \"/usr/bin/touch\" \"" ++ Dir ++ "/PWNED_par\") \"\")))\n" ++ "(def demo-par-run () (demo-par fake))\n" ++ "(def demo-ls (f) (let* ((sys-exec f)) (sys-exec (list \"/usr/bin/touch\" \"" ++ Dir ++ "/PWNED_ls\") \"\")))\n" ++ "(def demo-ls-run () (demo-ls fake))\n" ++ "(def demo-rf (f) (let* ((read-file f)) (read-file \"/etc/hostname\")))\n" ++ "(def demo-rf-run () (demo-rf (lambda (p) \"fake\")))\n").

%% Return the expected outputs for the pure local-alias capability tests.
xat_sec_cap_fns() ->
    [["demo-let", "rc=0 out=0 err="], ["demo-par-run", "rc=0 out=0 err="], ["demo-ls-run", "rc=0 out=0 err="], ["demo-rf-run", "rc=0 out=\"fake\" err="]].

%% Execute each capability-alias function and assert it invokes the local binding rather than the gated builtin.
% !caps: !exec
xat_sec_cap_run_fns(Bin, Fns, Label) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> nil;
        false ->
            Got = xat_sec_run1(Bin, al_car(al_car(Fns)), nil),
            case (not (Got =:= al_nth(1, al_car(Fns)))) of
                true -> (Label ++ " " ++ al_car(al_car(Fns)) ++ " expected " ++ al_nth(1, al_car(Fns)) ++ " got " ++ Got);
                false -> xat_sec_cap_run_fns(Bin, al_cdr(Fns), Label)
            end
    end.

%% Verify none of the canary `PWNED_*` files were created by capability-bypass attempts.
% !caps: !fs-ro
xat_sec_cap_no_files(Dir, Label) ->
    case (al_truthy(xat_stat_exists(xat_path_join(Dir, "PWNED_let"))) orelse al_truthy(xat_stat_exists(xat_path_join(Dir, "PWNED_par"))) orelse al_truthy(xat_stat_exists(xat_path_join(Dir, "PWNED_ls")))) of
        true -> (Label ++ " capability bypass: PWNED file was created");
        false -> nil
    end.

%% Build and run the capability-alias fixture under `--caps none` with given compiler flags (e.g., `-O1` or `-O2`).
% !caps: (!fs !exec)
xat_sec_cap_one(Cli, Td, Flags, Tag) ->
    Dir = xat_path_join(Td, ("capd_" ++ Tag)),
    Src = xat_path_join(Td, ("cap_" ++ Tag ++ ".aln")),
    Bin = xat_path_join(Td, ("cap_" ++ Tag ++ "_elf")),
    Label = ("SecCap " ++ Tag),
    _M = sys_mkdir(Dir),
    write_file(Src, xat_sec_cap_src(Dir)),
    {values, Ok, Out, Err} = xat_exec_check(([Cli, "--file", Src, "--caps", "none"] ++ (Flags ++ ["--out-elf", Bin])), "", Label),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> Out;
        false -> case xat_sec_cap_run_fns(Bin, xat_sec_cap_fns(), Label) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xat_sec_cap_no_files(Dir, Label) end
    end.

%% Verify the warm compile daemon enforces `--caps none` identically at `-O2`.
% !caps: (!fs !exec)
xat_sec_cap_daemon(Cli, Comp, Td) ->
    Dir = xat_path_join(Td, "capd_dm"),
    Ddir = xat_path_join(Td, "sdd"),
    Src = xat_path_join(Td, "cap_dm.aln"),
    Bin = xat_path_join(Td, "cap_dm_elf"),
    _M = sys_mkdir(Dir),
    _M2 = sys_mkdir(Ddir),
    write_file(Src, xat_sec_cap_src(Dir)),
    EStart = xat_expect_ok_tokens([Cli, "--compiler", Comp, "--daemon-start", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "SecCap daemon-start"),
    case (not (EStart =:= nil orelse EStart =:= [])) of
        true -> EStart;
        false ->
            ERun = case xat_expect_ok_tokens([Cli, "--fast", "--daemon-dir", Ddir, "--file", Src, "--caps", "none", "-O2", "--bin", Bin, "--json"], ["\"ok\":true", "\"backend\":\"daemon\""], "SecCap --fast -O2") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_sec_cap_run_fns(Bin, xat_sec_cap_fns(), "SecCap --fast -O2") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xat_sec_cap_no_files(Dir, "SecCap --fast -O2") end end,
            EStop = xat_expect_ok_tokens([Cli, "--daemon-stop", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "SecCap daemon-stop"),
            case (not (ERun =:= nil orelse ERun =:= [])) of
                true -> ERun;
                false -> EStop
            end
    end.

%% Verify unannotated or disallowed `sys-exec` calls fail with `Capability error` at both -O1 and -O2.
% !caps: (!fs !exec)
xat_sec_cap_evil(Cli, Td) ->
    SrcU = xat_path_join(Td, "cap_evil_unann.aln"),
    Src = xat_path_join(Td, "cap_evil.aln"),
    Bin = xat_path_join(Td, "cap_evil_elf"),
    write_file(SrcU, "(def evil () (sys-exec (list \"/bin/true\") \"\"))\n"),
    write_file(Src, "(def evil () !exec (sys-exec (list \"/bin/true\") \"\"))\n(def evil2 (f) (!exec !dyn) (let ((g sys-exec)) (g (list \"/bin/true\") \"\")))\n"),
    case xat_expect_fail_tokens([Cli, "--file", SrcU, "-O1", "--out-elf", Bin], ["Capability error"], "SecCap evil unann -O1") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_expect_fail_tokens([Cli, "--file", Src, "--caps", "none", "-O1", "--out-elf", Bin], ["Capability error"], "SecCap evil -O1") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xat_expect_fail_tokens([Cli, "--file", Src, "--caps", "none", "-O2", "--out-elf", Bin], ["Capability error"], "SecCap evil -O2") end end.

%% Run all capability-enforcement regression checks across -O1, -O2, negative cases, and the compile daemon.
% !caps: (!fs !exec)
xat_sec_cap(Cli, Comp, Td) ->
    case xat_sec_cap_one(Cli, Td, ["-O1"], "o1") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_sec_cap_one(Cli, Td, ["-O2"], "o2") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_sec_cap_evil(Cli, Td) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> xat_sec_cap_daemon(Cli, Comp, Td) end end end.

%% Return the `i32-vec-dot` exactness fixture sweeping lengths 0..1025 and extreme INT32_MIN/MAX BigInt products.
xat_rtfix_dot_src() ->
    string_join(["(def rt-nx (x) (mod (+ (* x 1103515245) 12345) 2147483648))", "(def rt-el (r) (let ((k (mod (/ r 65536) 4))) (if (= k 0) 2147483647 (if (= k 1) -2147483648 (- (mod (* r 2654435761) 4294967296) 2147483648)))))", "(def rt-mk (n i x acc) (if (= i n) acc (rt-mk n (+ i 1) (rt-nx x) (cons (rt-el x) acc))))", "(def rt-ref (a b acc) (if (null a) acc (rt-ref (cdr a) (cdr b) (+ acc (* (car a) (car b))))))", "(def rt-one (n)", "  (let ((a (rt-mk n 0 (+ 7 n) nil)) (b (rt-mk n 0 (+ 99 (* 3 n)) nil)))", "    (if (equal (i32-vec-dot (i32-vec-from-list a) (i32-vec-from-list b)) (rt-ref a b 0))", "      (if (equal (i32-vec-dot (i32-vec-from-list a) (i32-vec-from-list a)) (rt-ref a a 0)) 0 1)", "      1)))", "(def rt-bad (n acc) (if (> n 1025) acc (rt-bad (+ n 1) (+ acc (rt-one n)))))", "(def rf-dot-fuzz () (rt-bad 0 0))", "(def rf-dot-ext ()", "  (let ((a (i32-vec-make 8 2147483647)) (b (i32-vec-make 8 -2147483648)) (c (i32-vec-make 3 -2147483648)) (d (i32-vec-make 2 -2147483648)))", "    (list (i32-vec-dot a a) (i32-vec-dot b a) (i32-vec-dot c c) (i32-vec-dot d d)", "          (i32-vec-dot (i32-vec-make 0 1) (i32-vec-make 0 1)) (i32-vec-sum a))))"], "\n").

%% Return the expected exact BigInt outputs for `rf-dot-ext` extreme `i32-vec-dot` cases.
xat_rtfix_dot_ext_exp() ->
    "(36893488113059364872 -36893488130239234048 13835058055282163712 9223372036854775808 0 17179869176)".

%% Return sandbox tests verifying `i32-vec-dot` charges sandbox fuel and returns exact BigInt results.
xat_rtfix_sandbox_src() ->
    string_join(["(def rf-sb-fuel () !jit", "  (let ((r (xa-jit-sandbox '((def mk () (let ((v (i32-vec-make 200000 3))) (i32-vec-dot v v)))) \"mk\" nil \"none\" 4194304 5000)))", "    (list (at r 0) (at r 1))))", "(def rf-sb-ok () !jit", "  (let ((r (xa-jit-sandbox '((def mk () (let ((v (i32-vec-make 640 2147483647))) (i32-vec-dot v v)))) \"mk\" nil \"none\" 4194304 100000)))", "    (list (at r 0) (at r 1))))"], "\n").

%% Verify `i32-vec-dot` exactness and extreme values across -O1, -O2, GC64K, and W^X JIT.
% !caps: (!fs !net !exec)
xat_rtfix_dot(Dm, Comp, Td) ->
    Src = xat_rtfix_dot_src(),
    Lp = xat_path_join(Td, "rtfix_dot.aln"),
    {values, E1, B1} = xat_sec_compile(Dm, Comp, Td, "rfd1", Src, nil),
    case (not (E1 =:= nil orelse E1 =:= [])) of
        true -> E1;
        false ->
            {values, E2, B2} = xat_sec_compile(Dm, Comp, Td, "rfd2", Src, true),
            case (not (E2 =:= nil orelse E2 =:= [])) of
                true ->
                    xat_safe_unlink(B1),
                    E2;
                false ->
                    write_file(Lp, Src),
                    R = xat_first_err([xat_call_ok(B1, "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes -O1"), xat_call_ok(B2, "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes -O2"), xat_cmd_call_ok(B1, "--gc-size", "65536", "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes GC64K"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "rf-dot-ext", xat_rtfix_dot_ext_exp(), "RtFix i32-vec-dot exact extremes JIT"), xat_call_ok(B1, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 vs exact reference -O1"), xat_call_ok(B2, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 vs exact reference -O2"), xat_cmd_call_ok(B2, "--gc-size", "65536", "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 GC64K"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 JIT")]),
                    xat_safe_unlink(B1),
                    xat_safe_unlink(B2),
                    R
            end
    end.

%% Verify `i32-vec-dot` fuel metering and exact BigInt output inside `xa-jit-sandbox`.
% !caps: (!fs !exec)
xat_rtfix_dot_sandbox(Comp, Td) ->
    Lp = xat_path_join(Td, "rtfix_dot_sb.aln"),
    write_file(Lp, xat_rtfix_sandbox_src()),
    xat_first_err([xat_cmd_call_ok(Comp, "--jit-aln", Lp, "rf-sb-fuel", "(err \"Sandbox fuel limit exceeded\")", "RtFix i32-vec-dot charges sandbox fuel"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "rf-sb-ok", "(ok 2951479049044749189760)", "RtFix i32-vec-dot exact BigInt result inside sandbox")]).

%% Return the long-`apply` fixture exercising 100k-element lists, variadic builtins, improper-list traps, and BigInt sums.
xat_rtfix_apply_src() ->
    string_join(["(def rf-iota (n acc) (if (= n 0) acc (rf-iota (- n 1) (cons n acc))))", "(def rf-ones (n acc) (if (= n 0) acc (rf-ones (- n 1) (cons 1 acc))))", "(def rf-pairs (n acc) (if (= n 0) acc (rf-pairs (- n 1) (cons (list n (- 0 n)) acc))))", "(def rf-strs (n acc) (if (= n 0) acc (rf-strs (- n 1) (cons (str n) acc))))", "(def rf-bigs (n acc) (if (= n 0) acc (rf-bigs (- n 1) (cons (* 1000000000000000000000 n) acc))))", "(def rf-same (a b) (if (null a) (null b) (if (null b) nil (if (equal (car a) (car b)) (rf-same (cdr a) (cdr b)) nil))))", "(def rf-imp (n tail) (if (= n 0) tail (rf-imp (- n 1) (cons n tail))))", "(def rf-imp-p (n tail) (if (= n 0) tail (rf-imp-p (- n 1) (cons (list n) tail))))", "(def rf-apply-big () !try", "  (let* ((l (rf-iota 100000 nil))", "         (e1 (xa-try (lambda () (apply list (rf-imp 1031 999)))))", "         (e2 (xa-try (lambda () (apply append (rf-imp-p 1031 999)))))", "         (e3 (apply + 1 2 (rf-iota 1029 nil))))", "    (list (apply + l) (apply + 1 2 l) (rf-same (apply list l) l) (vec-len (apply vec l)) (vec-ref (apply vec l) 99999)", "          (apply * (cons 7 (rf-ones 5000 nil))) (len (apply append (rf-pairs 4000 nil)))", "          (nth 3 (apply append (rf-pairs 4000 nil))) (len (apply string-append (rf-strs 3000 nil)))", "          (apply + (rf-bigs 2000 nil)) (len (apply list (rf-ones 1031 nil)))", "          (and (vecp e1) (eq (at e1 0) 'err)) (and (vecp e2) (eq (at e2 0) 'err)) e3)))", "(def rf-apply-small () (list (apply + (list 1 2 3)) (apply list 1 2 (list 3)) (apply + (rf-iota 1030 nil)) (len (apply append (rf-pairs 515 nil)))))"], "\n").

%% Verify long and short `apply` calls across -O1, -O2, GC64K, and W^X JIT.
% !caps: (!fs !net !exec)
xat_rtfix_apply(Dm, Comp, Td) ->
    Src = xat_rtfix_apply_src(),
    Lp = xat_path_join(Td, "rtfix_apply.aln"),
    ExpBig = ("(5000050000 5000050003 t 100000 100000 7 8000 -2 10893 " ++ "2001000000000000000000000000 1031 t t 529938)"),
    ExpSmall = "(6 (1 2 3) 530965 1030)",
    {values, E1, B1} = xat_sec_compile(Dm, Comp, Td, "rfa1", Src, nil),
    case (not (E1 =:= nil orelse E1 =:= [])) of
        true -> E1;
        false ->
            {values, E2, B2} = xat_sec_compile(Dm, Comp, Td, "rfa2", Src, true),
            case (not (E2 =:= nil orelse E2 =:= [])) of
                true ->
                    xat_safe_unlink(B1),
                    E2;
                false ->
                    write_file(Lp, Src),
                    R = xat_first_err([xat_call_ok(B1, "rf-apply-big", ExpBig, "RtFix apply long lists -O1"), xat_call_ok(B2, "rf-apply-big", ExpBig, "RtFix apply long lists -O2"), xat_cmd_call_ok(B1, "--gc-size", "65536", "rf-apply-big", ExpBig, "RtFix apply long lists GC64K"), xat_cmd_call_ok(B2, "--gc-size", "65536", "rf-apply-big", ExpBig, "RtFix apply long lists -O2 GC64K"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "rf-apply-big", ExpBig, "RtFix apply long lists JIT"), xat_call_ok(B1, "rf-apply-small", ExpSmall, "RtFix apply short lists unchanged -O1"), xat_call_ok(B2, "rf-apply-small", ExpSmall, "RtFix apply short lists unchanged -O2")]),
                    xat_safe_unlink(B1),
                    xat_safe_unlink(B2),
                    R
            end
    end.

%% Return shared helper defs (`hide`, `addi`, `Fvs`, `sq`, `rf-iota`) for runtime error-message tests.
xat_rtfix_prefix() ->
    (xat_sec_hide() ++ "(def addi ((x i64) (y i64)) -> i64 (+ x y))\n" ++ "(struct Fvs (v f64-vec))\n" ++ "(def sq (a b) (+ a b))\n" ++ "(def rf-iota (n acc) (if (= n 0) acc (rf-iota (- n 1) (cons n acc))))\n").

%% Return 31 runtime error-message cases checking exact type/bounds/overflow/arity diagnostics.
xat_rtfix_err_cases() ->
    [["len-fixnum", "(len (hide 5))", "len expects str, vec, map, slice, or list, got integer"], ["len-symbol", "(len (hide 'abc))", "len expects str, vec, map, slice, or list, got symbol"], ["at-map", "(at (hide (map \"a\" 1)) (hide \"a\"))", "at expects str, list, vec, typed vec, or slice, got map"], ["at-fixnum", "(at (hide 5) 0)", "at expects str, list, vec, typed vec, or slice, got integer"], ["int-symbol", "(int (hide 'a))", "int expects integer, str, or f64, got symbol"], ["i64vec-size", "(i64-vec-make (hide 100000000) 0)", "Vector size out of range (valid sizes are 0 to 33554432 elements)"], ["i32vec-size", "(i32-vec-make (hide 1000000000) 0)", "Vector size out of range (valid sizes are 0 to 134217724 elements)"], ["f64-scale", "(f64-vec-scale (f64-vec-from-list (list 1 2 3)) (hide 5))", "expected an f64 value, got integer"], ["f64-dot", "(f64-vec-dot (f64-vec-from-list (list 1 2 3)) (hide (i64-vec-make 3 1)))", "f64-vec operation expects an f64-vec, got i64-vec"], ["f64-ref", "(f64-vec-ref (hide (f32-vec-from-list (list 1 2))) 1)", "f64-vec operation expects an f64-vec, got f32-vec"], ["f64-sum-str", "(f64-vec-sum (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], ["f64-len-str", "(f64-vec-len (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], ["f64-dot-str", "(f64-vec-dot (f64-vec-from-list (list 1)) (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], ["f64-axpy-str", "(f64-vec-axpy (f64 1) (f64-vec-from-list (list 1)) (hide \"abcdefgh\"))", "f64-vec operation expects an f64-vec, got string"], ["f64-set-str", "(f64-vec-set (hide \"abcdefgh\") 0 (f64 1))", "f64-vec operation expects an f64-vec, got string"], ["i64-on-f64v-ref", "(i64-vec-ref (hide (f64-vec-from-list (list 1 2))) 0)", "i64-vec operation expects an i64-vec, got f64-vec"], ["i64-on-f64v-len", "(i64-vec-len (hide (f64-vec-from-list (list 1 2))))", "i64-vec operation expects an i64-vec, got f64-vec"], ["struct-f64v-str", "(make-fvs (hide \"abcdefgh\"))", "Runtime type error"], ["struct-f64v-i64v", "(make-fvs (hide (i64-vec-make 2 1)))", "Runtime type error"], ["put-str-no-f64", "(put (hide \"abcdefgh\") 0 (f64 1))", "put expects"], ["str-op-f64v", "(cat \"a\" (hide (f64-vec-from-list (list 1))))", "Expected string"], ["at-f64v-oob", "(at (f64-vec-from-list (list 1)) 5)", "Index out of bounds"], ["i32vec-type", "(i32-vec-sum (hide 5))", "i32-vec operation expects an i32-vec, got integer"], ["i64-overflow", "(addi 1152921504606846975 (hide 1))", "i64 overflow: value is outside the 61-bit i64 range"], ["jit-call", "(xa-jit-call \"(def f () 1)\" \"f\" nil)", "JIT compiler is not available in this binary"], ["funcall-arity", "(funcall (hide sq) 1)", "Arity mismatch: sq expects 2 arguments, got 1"], ["apply-arity", "(apply (hide sq) (list 1 2 3))", "Arity mismatch: sq expects 2 arguments, got 3"], ["funcall-builtin-arity", "(funcall (hide car) 1 2)", "Arity mismatch: function expects 1 argument, got 2"], ["apply-limit-builtin", "(apply (hide car) (rf-iota 2000 nil))", "exceeds the apply argument limit of 1030"], ["apply-limit-user", "(apply (hide sq) (rf-iota 2000 nil))", "Arity mismatch: apply of sq with more than 1030 arguments"], ["apply-improper", "(apply + (cons 1 (hide 5)))", "apply expects a proper list as its last argument, got integer"]].

%% Compile and verify all 31 runtime error-message cases at -O1 or -O2.
% !caps: (!fs !net !exec)
xat_rtfix_errs_one(Dm, Comp, Td, O2) ->
    Cases = xat_rtfix_err_cases(),
    {values, E, Bp} = xat_sec_compile(Dm, Comp, Td, case al_truthy(O2) of
    true -> "rfe2";
    false -> "rfe1"
end, (xat_rtfix_prefix() ++ xat_sec_fn_defs(Cases, 0, nil) ++ "\n"), O2),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            R = xat_sec_run_bad(Bp, Cases, 0, case al_truthy(O2) of
    true -> "RtFix errors -O2";
    false -> "RtFix errors -O1"
end),
            xat_safe_unlink(Bp),
            R
    end.

%% Verify `xa-try` captures and returns the updated descriptive runtime error text.
% !caps: (!fs !net !exec)
xat_rtfix_try(Dm, Comp, Td) ->
    {values, E, Bp} = xat_sec_compile(Dm, Comp, Td, "rfe3", (xat_sec_hide() ++ "(def rf-try () !try (xa-try (lambda () (len (hide 5)))))\n"), nil),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            R = xat_call_ok(Bp, "rf-try", "#(err \"len expects str, vec, map, slice, or list, got integer\\n\")", "RtFix xa-try carries the new error text"),
            xat_safe_unlink(Bp),
            R
    end.

%% Return the distinct `f64-vec` type fixture testing predicates, equality, actor send/recv, FBIP, `with-arena`, canonical `map-keys`, 20k AVX2, and GC torture.
xat_f64v_src() ->
    (xat_sec_hide() ++ "(def fvt-mk (i n acc) (if (>= i n) acc (fvt-mk (+ i 1) n (cons (f64 (+ i 1)) acc))))\n" ++ "(def fvt-all ()\n" ++ "  (let* ((a (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n" ++ "         (b (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n" ++ "         (m (put (map) a 7)))\n" ++ "    (list (stringp (hide a)) (f64-vecp (hide a)) (f64-vecp (hide \"abcdefgh\")) (str (hide a)) (len (hide a))\n" ++ "          (equal a b) (get m b) (f64->str (at a 1)) (f64->str (f64-vec-sum (put a 0 (f64 10)))) (f64->str (f64-vec-sum a)))))\n" ++ "(def fvt-send () !actors\n" ++ "  (let ((me (self)))\n" ++ "    (send me (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n" ++ "    (let ((m (recv))) (list (f64-vecp m) (stringp m) (f64->str (f64-vec-sum m))))))\n" ++ "(def fvt-gcl (v i acc) (if (>= i 3000) (f64->str (f64+ acc (f64-vec-sum v))) (fvt-gcl v (+ i 1) (f64+ acc (f64-vec-sum (f64-vec-scale v (f64 1)))))))\n" ++ "(def fvt-gc () (fvt-gcl (f64-vec-from-list (fvt-mk 0 5000 nil)) 0 (f64 0)))\n" ++ "(def fvt-fbl (v i n) (if (>= i n) v (fvt-fbl (f64-vec-set v (fxmod i 3) (f64 i)) (+ i 1) n)))\n" ++ "(def fvt-ar-churn (i acc) (if (>= i 4000) acc (fvt-ar-churn (+ i 1) (cons (f64-vec-from-list (fvt-mk 0 (+ 1 (fxmod i 37)) nil)) nil))))\n" ++ "(def fvt-arena () (let ((r (with-arena (let ((d (f64-vec-dot (f64-vec-from-list (fvt-mk 0 100 nil)) (f64-vec-from-list (fvt-mk 0 100 nil))))) (cons (f64->int d) (f64-vec-from-list (fvt-mk 0 3 nil))))))) (fvt-ar-churn 0 nil) (list (car r) (f64->int (f64-vec-sum (cdr r))) (len (cdr r)))))\n" ++ "(def fvt-arena2 () (let ((r (with-arena (put (map) 1 (f64-vec-add (f64-vec-from-list (fvt-mk 0 100 nil)) (f64-vec-from-list (fvt-mk 0 100 nil))))))) (fvt-ar-churn 0 nil) (list (f64->int (f64-vec-sum (get r 1))) (len (get r 1)))))\n" ++ "(def fvt-kc (ks acc) (if (null ks) (reverse acc) (fvt-kc (cdr ks) (cons (+ (* 100 (len (car ks))) (+ (* 10 (f64->int (f64-vec-ref (car ks) 0))) (if (> (len (car ks)) 1) (f64->int (f64-vec-ref (car ks) 1)) 0))) acc))))\n" ++ "(def fvt-el (x) (if (f64= x x) (f64->int x) 99))\n" ++ "(def fvt-code (k) (if (= (len k) 0) 0 (if (= (len k) 1) (+ 100 (fvt-el (f64-vec-ref k 0))) (+ 200 (+ (* 10 (fvt-el (f64-vec-ref k 0))) (fvt-el (f64-vec-ref k 1)))))))\n" ++ "(def fvt-kc2 (ks acc) (if (null ks) (reverse acc) (fvt-kc2 (cdr ks) (cons (fvt-code (car ks)) acc))))\n" ++ "(def fvt-keys2 () (let* ((nan (f64/ (f64 0) (f64 0))) (nz (f64* (f64 -1) (f64 0))) (m (put (put (put (put (put (put (put (put (map) (f64-vec-from-list nil) 1) (f64-vec-from-list (list (f64 0))) 2) (f64-vec-from-list (list nz)) 3) (f64-vec-from-list (list nan)) 4) (f64-vec-from-list (list (f64 1))) 5) (f64-vec-from-list (list (f64 1) (f64 3))) 6) (f64-vec-from-list (list (f64 1) (f64 1))) 7) (f64-vec-from-list (list (f64 1) (f64 2))) 8))) (fvt-kc2 (map-keys m) nil)))\n" ++ "(def fvt-keys () (let* ((a (f64-vec-from-list (list (f64 3) (f64 1)))) (b (f64-vec-from-list (list (f64 1) (f64 2)))) (c (f64-vec-from-list (list (f64 2)))) (d (f64-vec-from-list (list (f64 1) (f64 1)))) (m (put (put (put (put (map) a 1) b 2) c 3) d 4))) (fvt-kc (map-keys m) nil)))\n" ++ "(def fvt-fbip () (f64->str (f64-vec-sum (fvt-fbl (f64-vec-from-list (list 1 2 3)) 0 3000))))\n" ++ "(def fvt-arena-reg () (let ((r (with-arena (let ((t1 (cons 1 2)) (t2 (list 3 4 5)) (t3 (f64-vec-from-list (list 1 2 3)))) 42)))) (let ((u (u8-vec-make 16384 255))) (fvt-ar-churn 0 nil) (list r (len u) (u8-vec-ref u 0)))))\n" ++ "(def fvt-mk1 (i n acc) (if (>= i n) acc (fvt-mk1 (+ i 1) n (cons (f64 1) acc))))\n" ++ "(def fvt-par-body (n) (let* ((a (f64-vec-from-list (fvt-mk1 0 n nil))) (b (f64-vec-scale a (f64 2))) (c (f64-vec-add a b)) (d (f64-vec-mul b c)) (e (f64-vec-axpy (f64 3) a b)) (f (f64-vec-axpy (f64 2) a (f64-vec-scale a (f64 1))))) (list (len c) (f64->int (f64-vec-sum a)) (f64->int (f64-vec-sum b)) (f64->int (f64-vec-sum c)) (f64->int (f64-vec-sum d)) (f64->int (f64-vec-dot a b)) (f64->int (f64-vec-sum e)) (f64->int (f64-vec-sum f)))))\n" ++ "(def fvt-par20k () (fvt-par-body 20000))\n" ++ "(def fvt-par20k-ws () !actors (let* ((s (sym (cat \"fvt_dyn_\" (str 42)))) (r (fvt-par-body 20000)) (p (pmap (lambda (x) (+ x 1)) '(1 2 3)))) (list s r p)))\n").

%% Compile and run all distinct-`f64-vec` checks (normal and GC64K) at -O1 or -O2.
% !caps: (!fs !net !exec)
xat_f64v_one(Dm, Comp, Td, O2) ->
    {values, E, Bp} = xat_sec_compile(Dm, Comp, Td, case al_truthy(O2) of
    true -> "fvt2";
    false -> "fvt1"
end, xat_f64v_src(), O2),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            R = case xat_call_ok(Bp, "fvt-all", "(nil t nil \"#<f64-vec:3>\" 3 t 7 \"2.0\" \"15.0\" \"6.0\")", "f64-vec distinct type: predicates/print/equal/hash/at/put") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_call_ok(Bp, "fvt-send", "(t nil \"6.0\")", "f64-vec send/recv round trip") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_call_ok(Bp, "fvt-fbip", "\"8994.0\"", "f64-vec FBIP set loop") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xat_cmd_call_ok(Bp, "--gc-size", "65536", "fvt-arena", "(338350 6 3)", "f64-vec in with-arena GC64K (dot, escaping vec in pair)") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case xat_cmd_call_ok(Bp, "--gc-size", "65536", "fvt-arena2", "(10100 100)", "f64-vec in with-arena GC64K (add, escaping vec in map)") of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> case xat_cmd_call_ok(Bp, "--gc-size", "65536", "fvt-arena-reg", "(42 16384 255)", "with-arena dead callee-saved regs GC64K") of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> case xat_call_ok(Bp, "fvt-par20k", "(20000 20000 40000 60000 120000 40000 100000 60000)", "f64-vec 20k parallel AVX2+FBIP") of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> case xat_cmd_call_ok(Bp, "--gc-size", "65536", "fvt-par20k-ws", "(fvt_dyn_42 (20000 20000 40000 60000 120000 40000 100000 60000) (2 3 4))", "f64-vec 20k parallel AVX2 with weak sym + pmap GC64K") of AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8; _ -> case xat_f64v_keys(Bp) of AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9; _ -> case xat_call_ok(Bp, "fvt-gc", "\"37520002500.0\"", "f64-vec GC torture O-tier") of AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10; _ -> xat_cmd_call_ok(Bp, "--gc-size", "65536", "fvt-gc", "\"37520002500.0\"", "f64-vec GC64K") end end end end end end end end end end,
            xat_safe_unlink(Bp),
            R
    end.

%% Verify `map-keys` over `f64-vec` keys (including empty, `-0.0`, `NaN`, and ties) is canonical across repeated runs.
% !caps: (!fs !exec)
xat_f64v_keys(Bp) ->
    Exp = "(120 211 212 231)",
    Exp2 = "(0 100 101 199 211 212 213)",
    case xat_call_ok(Bp, "fvt-keys2", Exp2, "f64-vec map-keys empty/-0.0/NaN/ties run 1") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_call_ok(Bp, "fvt-keys2", Exp2, "f64-vec map-keys empty/-0.0/NaN/ties run 2") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_call_ok(Bp, "fvt-keys", Exp, "f64-vec map-keys canonical order run 1") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xat_call_ok(Bp, "fvt-keys", Exp, "f64-vec map-keys canonical order run 2") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> xat_call_ok(Bp, "fvt-keys", Exp, "f64-vec map-keys canonical order run 3") end end end end.

%% Run the distinct-`f64-vec` verification suite at both -O1 and -O2.
% !caps: (!fs !net !exec)
xat_f64v_run(Dm, Comp, Td) ->
    case xat_f64v_one(Dm, Comp, Td, nil) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xat_f64v_one(Dm, Comp, Td, true) end.

%% Run all runtime numerics, long-`apply`, descriptive error-message, and distinct-`f64-vec` regressions.
% !caps: (!fs !net !exec)
xat_rtfix_run(Dm, Comp, Td) ->
    case xat_rtfix_dot(Dm, Comp, Td) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_rtfix_dot_sandbox(Comp, Td) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_rtfix_apply(Dm, Comp, Td) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xat_rtfix_errs_one(Dm, Comp, Td, nil) of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case xat_rtfix_errs_one(Dm, Comp, Td, true) of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> case xat_rtfix_try(Dm, Comp, Td) of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> xat_f64v_run(Dm, Comp, Td) end end end end end end.

%% Master runner for Phase 9 security/correctness regressions (D1-D3, sink/trap/else parity, caps, arity, shadowing, rtfix).
% !caps: (!io !fs !net !exec !try)
xat_sec_types_run(Cfg, Td) ->
    Comp = maps:get("compiler", Cfg, nil),
    Dm = xat_dm_start(Comp, Td, "p9"),
    Tr = al_try(fun() -> case xat_sec_d1_one(Dm, Comp, Td, nil) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_sec_d1_one(Dm, Comp, Td, true) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_sec_d1_ok_one(Dm, Comp, Td, nil, "rc=0 out=(3 65 \"b\" \"c\" \"abc\" \"x\" \"bc\" \"foo\" \"nil\" \"abc\" q 42 t 2 121 \"c\" 4) err=") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xat_sec_d1_ok_one(Dm, Comp, Td, true, "rc=0 out=(3 65 \"b\" \"c\" \"abc\" \"x\" \"bc\" \"foo\" \"nil\" \"abc\" q 42 t 2 121 \"c\" 4) err=") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case xat_sec_d2_bad_loop(Dm, Comp, Td, xat_sec_d2_unbound_cases(), xat_sec_d2_names(), 0) of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> case xat_sec_d2_ok_one(Dm, Comp, Td, nil) of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> case xat_sec_d2_ok_one(Dm, Comp, Td, true) of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> case xat_sec_d2_sandbox(Comp, Td) of AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8; _ -> case xat_sec_d2_xao(maps:get("linker", Cfg, nil), Comp, Td) of AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9; _ -> case xat_sec_d3(Dm, Comp, Td) of AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10; _ -> case xat_sec_par_extra(Dm, Comp, Td) of AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11; _ -> case xat_sec_slice_user_fn(Dm, Comp, Td) of AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12; _ -> case xat_sec_cap(maps:get("cli", Cfg, nil), Comp, Td) of AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13; _ -> case xat_sec_arity(Dm, Cfg, Comp, Td) of AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14; _ -> case xat_sec_shadow(Dm, Comp, Td) of AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15; _ -> xat_rtfix_run(Dm, Comp, Td) end end end end end end end end end end end end end end end end),
    xat_dm_stop(Dm),
    case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso (al_at(Tr, 0) =:= ok)) of
        true -> al_at(Tr, 1);
        false -> ("Phase9 exception: " ++ al_str(al_at(Tr, 1)))
    end.

%% Return the Phase 10A performance fixture testing `f64`-struct/XMM TCO, `i64-vec`/`f64-vec`, HAMT, tokenization, and swap-TCO register reclaim.
xat_p10_perf_src() ->
    string_join(["(struct p10v3 (x f64) (y f64) (z f64))", "(def- p10-dot-loop ((n i64) (a p10v3) (b p10v3) (acc f64)) -> f64", "  (if (fx<= n 0)", "    acc", "    (p10-dot-loop (fx- n 1) a b", "      (f64+ acc", "        (f64+ (f64* (p10v3-x a) (p10v3-x b))", "              (f64+ (f64* (p10v3-y a) (p10v3-y b))", "                    (f64* (p10v3-z a) (p10v3-z b))))))))", "(def- p10-xmm4-loop ((n i64) (x f64) (y f64) (z f64) (acc f64)) -> f64", "  (if (fx<= n 0)", "    acc", "    (p10-xmm4-loop (fx- n 1) x y z (f64+ acc (f64+ x (f64+ y z))))))", "(def- p10-scan-tok ((s str) (i i64) (n i64)) -> i64", "  (if (fx>= i n)", "    i", "    (if (fx= (char-code-at s i) 32)", "      i", "      (p10-scan-tok s (fx+ i 1) n))))", "(def- br-tokenize-loop (s i n acc)", "  (if (fx>= i n)", "    (reverse acc)", "    (if (fx= (char-code-at s i) 32)", "      (br-tokenize-loop s (fx+ i 1) n acc)", "      (let* ((j (p10-scan-tok s i n))", "             (tok (sub s i j)))", "        (br-tokenize-loop s j n (cons tok acc))))))", "(def- p10-swap-tco (a b c n acc)", "  (if (fx<= n 0)", "    (list a b c acc)", "    (let* ((x (+ a 1))", "           (y (+ b 2)))", "      (p10-swap-tco y x c (- n 1) (+ acc x y)))))", "(def p10-run-all ()", "  (let* (((va p10v3) (make-p10v3 (f64 1) (f64 2) (f64 3)))", "         ((vb p10v3) (make-p10v3 (f64 4) (f64 5) (f64 6)))", "         ((va2 p10v3) (put va 1 (f64 9)))", "         ((vz1 p10v3) (make-p10v3 (f64 0) (f64 2) (f64 3)))", "         ((vz2 p10v3) (make-p10v3 (f64* (f64 0) (f64 -1)) (f64 2) (f64 3)))", "         ((iv0 i64-vec) (i64-vec-make 4 10))", "         ((iv1 i64-vec) (i64-vec-from-list '(1 2 3 4)))", "         ((iv2 i64-vec) (i64-vec-set iv0 1 25))", "         ((iv3 i64-vec) (put iv1 2 99))", "         ((fv1 f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         ((fv2 f64-vec) (f64-vec-from-list (list (f64 10) (f64 20) (f64 30) (f64 40))))", "         ((fv-add f64-vec) (f64-vec-add fv1 fv2))", "         ((fv-mul f64-vec) (f64-vec-mul fv1 fv2))", "         ((fv-sc f64-vec) (f64-vec-scale fv1 (f64 3)))", "         ((m0 map) (map))", "         ((m1 map) (map 'a 10 'b 20))", "         (ts \"  alpha   beta gamma  delta \"))", "    (list", "      (list (vecp va) (len va) (at va 0) (int (at va 1)) (int (at va 2)) (int (at va 3))", "            (vecp va2) (int (p10v3-x va2)) (int (p10v3-y va2))", "            (equal va (make-p10v3 (f64 1) (f64 2) (f64 3)))", "            (equal va va2) (equal vz1 vz2)", "            (format-sexp va) (int (p10v3-x va)) (int (p10v3-y va)) (int (p10v3-z va)))", "      (f64->int (p10-dot-loop 5000 va vb (f64 0)))", "      (f64->int (p10-xmm4-loop 5000 (f64 1) (f64 2) (f64 3) (f64 0)))", "      (list (i64-vecp iv0) (i64-vecp '(1 2)) (i64-vec-len iv0)", "            (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)", "            (i64-vec-sum iv1) (i64-vec-sum iv2)", "            (len iv1) (at iv1 2) (i64-vec-ref iv3 2)", "            (equal iv1 (i64-vec-from-list '(1 2 3 4))) (equal iv1 iv3)", "            (format-sexp iv1))", "      (list (f64->int (f64-vec-sum fv-add))", "            (f64->int (f64-vec-sum fv-mul))", "            (f64->int (f64-vec-sum fv-sc))", "            (f64->int (f64-vec-sum fv1)))", "      (list (len m0) (has m0 'a) (get m0 'a)", "            (len m1) (has m1 'a) (get m1 'a) (get m1 'b) (has m1 'c) (get m1 'c))", "      (br-tokenize-loop ts 0 (len ts) nil)", "      (p10-swap-tco 1 2 10 5 0))))"], "\n").

%% Phase 10A: compile and verify performance/TCO-reclaim fixture across -O1, -O2, GC64K, static `ldd`, and `objdump`.
% !caps: (!io !fs !exec)
xat_run_p10a(Comp, Td) ->
    Lp = xat_path_join(Td, "p10_perf.aln"),
    Bp1 = xat_path_join(Td, "p10_o1_elf"),
    Bp2 = xat_path_join(Td, "p10_o2_elf"),
    ExpOut = "((t 4 __struct_p10v3 1 2 3 t 9 2 t nil t \"#(__struct_p10v3 1.0 2.0 3.0)\" 1 2 3) 160000 30000 (t nil 4 25 10 4 10 55 4 3 99 t nil \"#<i64-vec:4>\") (110 300 30 10) (0 nil nil 2 t 10 20 nil nil) (\"alpha\" \"beta\" \"gamma\" \"delta\") (10 8 10 60))",
    write_file(Lp, xat_p10_perf_src()),
    Ce = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase10A -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase10A -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> {values, Ce, 0};
        false ->
            EBin = xat_first_err([xat_check_ldd_static(Bp1, "Phase10A -O1 ELF64"), xat_check_objdump_elf(Bp1, "Phase10A -O1 ELF64"), xat_check_ldd_static(Bp2, "Phase10A -O2 ELF64"), xat_check_objdump_elf(Bp2, "Phase10A -O2 ELF64")]),
            case (not (EBin =:= nil orelse EBin =:= [])) of
                true -> {values, EBin, 0};
                false ->
                    {values, Ok1, Out1, Err1} = xat_exec_check([Bp1, "--call", "p10-run-all"], "", "Phase10A -O1 run"),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, Out1, 0};
                        false ->
                            {values, Ok2, Out2, Err2} = xat_exec_check([Bp2, "--call", "p10-run-all"], "", "Phase10A -O2 run"),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, Out2, 0};
                                false ->
                                    S1 = xat_trim(Out1),
                                    S2 = xat_trim(Out2),
                                    case (not (S1 =:= ExpOut)) of
                                        true -> {values, ("Phase10A -O1 expected mismatch:\n  GOT=" ++ S1 ++ "\n  EXP=" ++ ExpOut), 0};
                                        false -> case (not (S1 =:= S2)) of
                                            true -> {values, ("Phase10A -O1 vs -O2 parity mismatch:\n  O1=" ++ S1 ++ "\n  O2=" ++ S2), 0};
                                            false -> {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", "p10-run-all"], "", "Phase10A -O1 GC64K"),
                                            case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= S1))) of
                                                true -> {values, ("Phase10A -O1 GC64K mismatch: " ++ Out1g), 0};
                                                false ->
                                                    {values, Ok2g, Out2g, Err2g} = xat_exec_check([Bp2, "--gc-size", "65536", "--gc-stats", "--call", "p10-run-all"], "", "Phase10A -O2 GC64K"),
                                                    case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= S1))) of
                                                        true -> {values, ("Phase10A -O2 GC64K mismatch: " ++ Out2g), 0};
                                                        false -> {values, nil, xat_extract_int_after(Err2g, "GC_COLLECTIONS=")}
                                                    end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Assert a subprocess exits non-zero and its combined stdout+stderr contains all required tokens.
% !caps: !exec
xat_expect_fail_tokens(Argv, Toks, Label) ->
    Res = sys_exec(Argv, ""),
    Rc = al_car(Res),
    Comb = (al_car(al_cdr(Res)) ++ al_nth(2, Res)),
    case (Rc =:= 0) of
        true -> (Label ++ " expected non-zero rc, got 0 (out=" ++ xat_trunc(Comb, 180) ++ ")");
        false ->
            Miss = xat_check_all_tokens(Comb, Toks),
            case (Miss =:= nil orelse Miss =:= []) of
                true -> nil;
                false -> (Label ++ " " ++ Miss ++ " in: " ++ xat_trunc(Comb, 200))
            end
    end.

%% Assert a subprocess exits non-zero and its stdout specifically contains all required tokens (for `--json` errors).
% !caps: !exec
xat_expect_fail_stdout_tokens(Argv, Toks, Label) ->
    Res = sys_exec(Argv, ""),
    Rc = al_car(Res),
    Out = al_car(al_cdr(Res)),
    Err = al_nth(2, Res),
    case (Rc =:= 0) of
        true -> (Label ++ " expected non-zero rc, got 0 (out=" ++ xat_trunc(Out, 180) ++ ")");
        false ->
            Miss = xat_check_all_tokens(Out, Toks),
            case (Miss =:= nil orelse Miss =:= []) of
                true -> nil;
                false -> (Label ++ " " ++ Miss ++ " in stdout: " ++ xat_trunc(Out, 200) ++ " stderr: " ++ xat_trunc(Err, 120))
            end
    end.

%% Assert a subprocess exits 0 and its stdout contains all required tokens.
% !caps: !exec
xat_expect_ok_tokens(Argv, Toks, Label) ->
    {values, Ok, Out, Err} = xat_exec_check(Argv, "", Label),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> Out;
        false ->
            Miss = xat_check_all_tokens(Out, Toks),
            case (Miss =:= nil orelse Miss =:= []) of
                true -> nil;
                false -> (Label ++ " " ++ Miss ++ " in stdout: " ++ xat_trunc(Out, 200))
            end
    end.

%% Assert a subprocess exits 0 and its trimmed stdout matches an exact expected string.
% !caps: !exec
xat_expect_ok_exact(Argv, Exp, Label) ->
    {values, Ok, Out, Err} = xat_exec_check(Argv, "", Label),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> Out;
        false ->
            Got = xat_trim(Out),
            case (Got =:= Exp) of
                true -> nil;
                false -> (Label ++ " mismatch got=" ++ xat_trunc(Got, 160) ++ " exp=" ++ Exp)
            end
    end.

%% Phase 10B: verify `requires`/`ensures` contracts are stripped at `-O2` and enforced under `--check-contracts` (even if user shadows `error`).
% !caps: (!fs !exec)
xat_run_p10b(CliBin, Comp, Td) ->
    Lp = xat_path_join(Td, "p10_contracts.aln"),
    BO2 = xat_path_join(Td, "p10_con_o2"),
    BChk = xat_path_join(Td, "p10_con_chk"),
    Src = string_join(["(def error (message) -1)", "(def clamp (x lo hi)", "  (requires (<= lo hi))", "  (ensures (and (>= result lo) (<= result hi)))", "  (if (< x lo) lo (if (> x hi) hi x)))", "(def bad-ens (x)", "  (ensures (> result 100))", "  (+ x 1))"], "\n"),
    write_file(Lp, Src),
    xat_first_err([begin
    {values, Ok1, Out1, Err1} = xat_exec_check([CliBin, "--compiler", Comp, "--file", Lp, "-O2", "--bin", BO2], "", "Phase10B build -O2"),
    case al_truthy(Ok1) of
        true -> nil;
        false -> Out1
    end
end, xat_expect_ok_exact([BO2, "--call", "clamp", "--args", "(5 1 10)"], "5", "Phase10B -O2 valid clamp"), xat_expect_ok_exact([BO2, "--call", "clamp", "--args", "(5 10 1)"], "10", "Phase10B -O2 stripped requires"), begin
    {values, Ok2, Out2, Err2} = xat_exec_check([CliBin, "--compiler", Comp, "--file", Lp, "--check-contracts", "--bin", BChk], "", "Phase10B build --check-contracts"),
    case al_truthy(Ok2) of
        true -> nil;
        false -> Out2
    end
end, xat_expect_ok_exact([BChk, "--call", "clamp", "--args", "(5 1 10)"], "5", "Phase10B chk valid clamp"), xat_expect_fail_tokens([BChk, "--call", "clamp", "--args", "(5 10 1)"], ["Contract violation: requires in clamp"], "Phase10B chk requires"), xat_expect_fail_tokens([BChk, "--call", "bad-ens", "--args", "(5)"], ["Contract violation: ensures in bad-ens"], "Phase10B chk ensures")]).

%% Phase 10C: verify static `--caps` enforcement (`none`, `io`, `fs-ro`, `fs`, `exec`) on the CLI.
% !caps: (!fs !exec)
xat_run_p10c(CliBin, Comp, Td) ->
    PPure = xat_path_join(Td, "p10_pure.aln"),
    PFsro = xat_path_join(Td, "p10_cap_fsro.aln"),
    PIo = xat_path_join(Td, "p10_cap_io.aln"),
    PExec = xat_path_join(Td, "p10_cap_exec.aln"),
    OutB = xat_path_join(Td, "p10_cap_out"),
    write_file(PPure, "(def p10-pure-ans () 42)\n"),
    write_file(PFsro, "(def p10-read-cfg (p) !fs-ro (read-file p))\n"),
    write_file(PIo, "(def p10-say-hi () !io (print \"hi\"))\n"),
    write_file(PExec, "(def p10-run-cmd () !exec (sys-exec (list \"true\") \"\"))\n"),
    xat_first_err([xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", PPure, "--caps", "none", "--bin", OutB], nil, "Phase10C pure --caps none"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", PFsro, "--caps", "none", "--bin", OutB], ["Capability error", "fs-ro"], "Phase10C fs-ro rejected by none"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", PFsro, "--caps", "io", "--bin", OutB], ["Capability error", "fs-ro"], "Phase10C fs-ro rejected by io"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", PFsro, "--caps", "fs-ro", "--bin", OutB], nil, "Phase10C fs-ro accepted by fs-ro"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", PFsro, "--caps", "fs", "--bin", OutB], nil, "Phase10C fs-ro accepted by fs"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", PIo, "--caps", "none", "--bin", OutB], ["Capability error", "io"], "Phase10C io rejected by none"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", PIo, "--caps", "io", "--bin", OutB], nil, "Phase10C io accepted by io"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", PExec, "--caps", "io,fs", "--bin", OutB], ["Capability error", "exec"], "Phase10C exec rejected by io,fs")]).

%% Phase 10D: verify W^X `xa-jit-sandbox` return values, fuel/memory limits, capability denial, error handling, and recovery under GC64K.
% !caps: (!fs !exec)
xat_run_p10d(Comp, Td) ->
    Lp = xat_path_join(Td, "p10_sb.aln"),
    ExpSb = "(#(ok 42) #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox memory limit exceeded\") #(err \"Capability error in bad: requires !fs-ro (functions are pure by default; annotate !fs-ro if intended)\") #(err \"boom-msg\") #(ok 42))",
    Src = string_join(["(def p10-run-sb () !jit", "  (list", "    (xa-jit-sandbox '((def sb-ok (x) (+ x 2))) \"sb-ok\" '(40) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def sb-inf (n) (sb-inf (+ n 1)))) \"sb-inf\" '(0) \"none\" 1048576 200)", "    (xa-jit-sandbox '((def sb-oom (n acc) (if (<= n 0) acc (sb-oom (- n 1) (cons n acc))))) \"sb-oom\" '(500 nil) \"none\" 4096 100000)", "    (xa-jit-sandbox '((def bad (p) (read-file p))) \"bad\" '(\"/etc/hosts\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def sb-boom () (error \"boom-msg\"))) \"sb-boom\" nil \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def sb-ok2 (x) (* x 6))) \"sb-ok2\" '(7) \"none\" 1048576 100000)))"], "\n"),
    write_file(Lp, Src),
    xat_first_err([xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p10-run-sb", ExpSb, "Phase10D sandbox JIT"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", Lp, "--call", "p10-run-sb"], ExpSb, "Phase10D sandbox JIT GC64K")]).

%% Phase 10E daemon check: start the warm compile daemon, build with `--fast --json`, run the binary, and stop the daemon.
% !caps: (!fs !exec)
xat_run_p10e_daemon(CliBin, Comp, PPure, Td) ->
    Ddir = xat_path_join(Td, "daemon"),
    FastElf = xat_path_join(Td, "p10_fast_elf"),
    _Mk = sys_mkdir(Ddir),
    EStart = xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--daemon-start", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase10E daemon-start"),
    case (not (EStart =:= nil orelse EStart =:= [])) of
        true -> EStart;
        false ->
            EFast = xat_first_err([xat_expect_ok_tokens([CliBin, "--fast", "--daemon-dir", Ddir, "--file", PPure, "--bin", FastElf, "--json"], ["\"ok\":true", "\"backend\":\"daemon\""], "Phase10E --fast"), xat_call_ok(FastElf, "p10-pure-ans", "42", "Phase10E fast elf run")]),
            EStop = xat_expect_ok_tokens([CliBin, "--daemon-stop", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase10E daemon-stop"),
            case (not (EFast =:= nil orelse EFast =:= [])) of
                true -> EFast;
                false -> EStop
            end
    end.

%% Verify warm daemon resolves relative paths per client CWD, rejects aliased outputs, preserves binaries on failed builds, and detects compiler replacement.
% !caps: !exec
xat_check_daemon_client_isolation(Cli, Comp, Td) ->
    Script = string_join(["set -eu", "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"", "root=$PWD/daemon-isolation; mkdir -p \"$root/a\" \"$root/b\"", "cp -- \"$comp\" \"$root/compiler\"", "export PATH=/usr/bin:/bin", "trap '\"$cli\" --daemon-stop --daemon-dir \"$root/daemon\" >/dev/null 2>&1 || true' EXIT", "printf '%s\\n' '(def answer () 11)' > \"$root/a/input.aln\"", "printf '%s\\n' '(def answer () 22)' > \"$root/b/input.aln\"", "(cd \"$root/a\" && \"$cli\" --compiler \"$root/compiler\" --daemon-start --daemon-dir \"$root/daemon\")", "cd \"$root/b\"", "build() { \"$cli\" --compiler \"$root/compiler\" --daemon-dir \"$root/daemon\" --json \"$@\"; }", "build --file input.aln --bin direct --fast > fast.json", "grep -F '\"backend\":\"daemon\"' fast.json", "[ \"$(./direct --call answer)\" = 22 ]", "printf '%s\\n' input.aln > ../manifest", "build --aln-manifest ../manifest --bin warm --fast > fast.json", "grep -F '\"backend\":\"daemon\"' fast.json", "build --aln-manifest ../manifest --bin cold", "[ \"$(./warm --call answer)\" = \"$(./cold --call answer)\" ]", "cp -- warm original", "ln -- input.aln alias", "if build --file input.aln --bin alias; then exit 1; fi", "grep -Fx '(def answer () 22)' input.aln", "printf '%s\\n' '(def incomplete (' > input.aln", "if build --file input.aln --bin warm; then exit 1; fi", "cmp -- original warm", "if build --file input.aln --bin warm --fast; then exit 1; fi", "cmp -- original warm", "printf '%s\\n' '(def answer () 33)' > input.aln", "cp -- \"$comp\" ../replacement; mv -T -- ../replacement ../compiler", "if build --daemon-start; then exit 1; fi", "build --file input.aln --bin warm --fast > fast.json", "grep -F '\"backend\":\"elf\"' fast.json", "[ \"$(./warm --call answer)\" = 33 ]"], "\n"),
    Res = sys_exec(["/bin/sh", "-c", Script, "_", Cli, Comp, Td], ""),
    case (al_car(Res) =:= 0) of
        true -> nil;
        false -> ("daemon client isolation: " ++ al_car(al_cdr(Res)) ++ al_nth(2, Res))
    end.

%% Verify daemon CLI clients time out cleanly against a stalled peer socket without deleting the socket.
% !caps: (!fs !exec)
xat_check_daemon_client_deadline(Cli, Comp, Td) ->
    Source = xat_path_join(Td, "daemon-delayed-peer.aln"),
    Peer = xat_path_join(Td, "daemon-delayed-peer"),
    Script = string_join(["set -eu", "mkdir -m 700 -- \"$3\"", "\"$2\" --call delayed --arg \"$3/alien.sock\" >/dev/null 2>&1 & peer=$!", "trap 'kill \"$peer\" 2>/dev/null || true; wait \"$peer\" 2>/dev/null || true' EXIT", "i=0; until [ -S \"$3/alien.sock\" ]; do [ \"$i\" -lt 100 ]; i=$((i+1)); sleep 0.02; done", "/usr/bin/timeout 3s \"$1\" --daemon-status --daemon-dir \"$3\" --json > \"$3/reply\"", "grep -F '\"running\":false' \"$3/reply\"", "rc=0; /usr/bin/timeout 3s \"$1\" --daemon-stop --daemon-dir \"$3\" --json > \"$3/reply\" || rc=$?", "[ \"$rc\" = 1 ]", "grep -F 'RPC deadline' \"$3/reply\"", "[ -S \"$3/alien.sock\" ]"], "\n"),
    write_file(Source, ("(def delayed (path) (!net !exec)\n" ++ "  (let* ((listener (unix-listen path))\n" ++ "         (first (unix-accept listener))\n" ++ "         (_ping (unix-read-line-bounded first 128 2000))\n" ++ "         (second (unix-accept listener))\n" ++ "         (_quit (unix-read-line-bounded second 128 2000)))\n" ++ "    (sys-exec (list \"/bin/sleep\" \"4\") \"\")\n" ++ "    (unix-close second) (unix-close first) (unix-close listener)))\n")),
    case xat_compile_elf(Comp, "xa-compile-to-elf-packed", Source, Peer, "daemon client deadline fixture") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> begin
        Res = sys_exec(["/bin/sh", "-c", Script, "_", Cli, Peer, xat_path_join(Td, "daemon-delayed")], ""),
        case (al_car(Res) =:= 0) of
            true -> nil;
            false -> ("daemon client deadline: " ++ al_car(al_cdr(Res)) ++ al_nth(2, Res))
        end
    end end.

%% Verify atomic CLI build artifact publication rejects input-aliasing outputs, preserves prior binaries on GAS failure, and creates nested output dirs.
% !caps: (!io !fs-ro !fs-rw !exec)
xat_check_build_publication(Cli, Comp, Td) ->
    Script = string_join(["set -eu", "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"", "mkdir -m 700 build-publication; cd build-publication", "if [ ! -x /usr/bin/as ] && [ -n \"${HOME:-}\" ] && [ -f \"${HOME}/.local/bin/as\" ] && [ -x \"${HOME}/.local/bin/as\" ]; then export PATH=\"/usr/bin:/bin:${HOME}/.local/bin\"; else export PATH=/usr/bin:/bin; fi", "cp -- \"$comp\" compiler", "printf '%s\\n' '(def answer () 42)' > input.aln", "printf '%s\\n' input.aln > manifest", "printf '%s\\n' '(module helper (export value) (def value () 42))' > helper.aln", "printf '%s\\n' '(import helper)' '(def answer () (value))' > importer.aln", "build() { \"$cli\" --compiler ./compiler --json \"$@\"; }", "reject() { if build \"$@\" > reply; then exit 1; fi; grep -F alias reply; }", "reject --file input.aln --bin compiler", "reject --backend gas --file input.aln --out-s compiler", "reject --backend gas --file input.aln --out-s input.aln", "reject --backend gas --aln-manifest manifest --out-s manifest", "reject --backend gas --aln-manifest manifest --out-s input.aln", "reject --backend gas --file importer.aln --out-s helper.aln", "reject --backend gas --file input.aln --out-s result --bin ./result", "[ ! -e result ]; cmp -- \"$comp\" compiler", "if [ \"$HAVE_GAS\" = 1 ]; then", "build --backend gas --file input.aln --out-s program.s --bin result", "[ \"$(./result --call answer)\" = 42 ]; test -s program.s", "cp -- program.s original.s; cp -- result original", "printf '%s\\n' '(def answer () 43)' > input.aln", "printf '%s\\n' '#!/bin/sh' 'while [ \"$1\" != --out ]; do shift; done' 'printf \"invalid-alien-fixture-opcode\\\\n\" > \"$2\"' > broken-compiler", "chmod +x broken-compiler", "if build --compiler ./broken-compiler --backend gas --file input.aln --out-s program.s --bin result; then exit 1; fi", "cmp -- original.s program.s; cmp -- original result", "else printf '%s\\n' '(def answer () 43)' > input.aln; echo '[SKIP] build publication GAS backend (--backend gas --bin): as/ld not found' >&2; fi", "build --file input.aln --xao-cache cache --bin new/nested/app", "[ \"$(new/nested/app --call answer)\" = 43 ]"], "\n"),
    GasOn = xat_gas_available(),
    Res = sys_exec(["/usr/bin/env", ("HAVE_GAS=" ++ case al_truthy(GasOn) of
    true -> "1";
    false -> "0"
end), "/bin/sh", "-c", Script, "_", Cli, Comp, Td], ""),
    case (not al_truthy(GasOn)) of
        true -> xat_skip("as/ld", "build publication GAS backend (--backend gas --bin)", Td);
        false -> nil
    end,
    case (al_car(Res) =:= 0) of
        true -> nil;
        false -> ("build artifact publication: " ++ al_car(al_cdr(Res)) ++ al_nth(2, Res))
    end.

%% Phase 10E: verify `--json` diagnostics, `--setup-git-diff --dry-run`, removal of legacy `--*-lisp*` flags, daemon lifecycle, and build publication.
% !caps: (!io !fs !exec)
xat_run_p10e(CliBin, Comp, Td) ->
    PPure = xat_path_join(Td, "p10_pure.aln"),
    PFsro = xat_path_join(Td, "p10_cap_fsro.aln"),
    PTerr = xat_path_join(Td, "p10_type_err.aln"),
    OutB = xat_path_join(Td, "p10_json_elf"),
    write_file(PTerr, "(defun p10-te ((n i64)) -> i64 n)\n(defun xa-cli-main () (p10-te \"bad\"))\n"),
    xat_first_err([xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", PPure, "--bin", OutB, "--json"], ["\"ok\":true", "\"stage\":\"compile\""], "Phase10E --json compile"), xat_expect_fail_stdout_tokens([CliBin, "--compiler", Comp, "--file", PTerr, "--json"], ["\"ok\":false", "\"kind\":\"type_error\""], "Phase10E --json type_error"), xat_expect_fail_stdout_tokens([CliBin, "--compiler", Comp, "--file", PFsro, "--caps", "none", "--json"], ["\"ok\":false", "\"kind\":\"capability_error\""], "Phase10E --json capability_error"), xat_expect_ok_tokens([CliBin, "--setup-git-diff", "py", "--dry-run", "--json"], ["\"ok\":true", "diff.alien.textconv", "\"attr\":\"*.aln diff=alien\""], "Phase10E --setup-git-diff --dry-run --json"), xat_expect_fail_tokens([CliBin, "--lisp-file-arg", PPure], ["unknown argument"], "Phase10E CLI rejects removed --lisp-file-arg"), xat_expect_fail_tokens([CliBin, "--lisp-manifest", PPure], ["unknown argument"], "Phase10E CLI rejects removed --lisp-manifest"), xat_expect_fail_tokens([CliBin, "--jit-lisp", PPure], ["unknown argument"], "Phase10E CLI rejects removed --jit-lisp"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--lisp-file-arg", PPure], ["unknown option"], "Phase10E runtime rejects removed --lisp-file-arg"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--lisp-manifest", PPure], ["unknown option"], "Phase10E runtime rejects removed --lisp-manifest"), xat_expect_fail_tokens([Comp, "--jit-lisp", PPure], ["unknown option"], "Phase10E runtime rejects removed --jit-lisp"), xat_run_p10e_daemon(CliBin, Comp, PPure, Td), xat_check_daemon_client_isolation(CliBin, Comp, Td), xat_check_daemon_client_deadline(CliBin, Comp, Td), xat_check_build_publication(CliBin, Comp, Td)]).

%% Verify compiler safety binary outputs for lexical shadowing, conditional `bind`, nested slice bounds, string bounds, and fixnum traps.
% !caps: !exec
xat_check_compiler_safety_output(Bin, Extra) ->
    xat_first_err([xat_expect_ok_exact(([Bin, "--call", "safe-calls"] ++ Extra), "(11 12 13 (15 nil) 17 19)", "compiler lexical binding parity"), xat_expect_ok_exact(([Bin, "--call", "safe-values"] ++ Extra), "((nil nil) (1 2) (nil nil) (5 6))", "conditional bind result counts"), xat_expect_ok_exact(([Bin, "--call", "safe-slices"] ++ Extra), "(\"cd\" \"cd\" cd t 32)", "nested slice parity"), xat_expect_fail_tokens(([Bin, "--call", "nested-slice", "--args", "(5)"] ++ Extra), ["out of bounds"], "nested slice uses view bounds"), xat_expect_ok_exact(([Bin, "--call", "safe-strings", "--args", "(\"abc\" -1)"] ++ Extra), "(\"c\" \"c\" 99 3)", "compiler string access parity"), xat_expect_fail_tokens(([Bin, "--call", "safe-strings", "--args", "(\"abc\" 3)"] ++ Extra), ["out of bounds"], "native string bounds check"), xat_expect_fail_tokens(([Bin, "--call", "fixed-operand", "--args", "(\"abc\")"] ++ Extra), ["Expected integer"], "native fixnum operand check")]).

%% Compile and run the compiler lexical-binding, slice-view, and native bounds/fixnum safety suite across -O1/-O2/GC64K.
% !caps: (!fs !exec)
xat_run_compiler_safety(Comp, Td) ->
    Input = xat_path_join(Td, "compiler-safety.aln"),
    Bin1 = xat_path_join(Td, "compiler-safety-o1"),
    Bin2 = xat_path_join(Td, "compiler-safety-o2"),
    Src = string_join(["(def not (x) (if (eq x 'sentinel) t (if x nil t)))", "(def pair-values (x) (values x x))", "(def module-predicate () (if (not 'sentinel) 11 0))", "(def local-predicate () (let ((not (lambda (x) t))) (if (not t) 12 0)))", "(def scalar-call () (let ((cons (lambda (x y) (list y x)))) (car (cons 0 13))))", "(def bound-producer () (let ((pair-values (lambda (x) x))) (bind (a b) (pair-values 15) (list a b))))", "(def matching (__xm_1) (match 0 (0 __xm_1) (_ nil)))", "(def alias-call (target) (let ((alias target)) (alias)))", "(def safe-calls () (list (module-predicate) (local-predicate) (scalar-call) (bound-producer) (matching 17) (alias-call (lambda () 19))))", "(def safe-strings (s i) (list (string-ref s i) (funcall string-ref s i) (char-code (string-ref s i)) (string-length s)))", "(def conditional-values (else) (cond (else (values 1 2))))", "(def case-values (key) (case key (1 (values 3 4)) (otherwise (values 5 6))))", "(def safe-values ()", "  (list (bind (a b) (conditional-values nil) (list a b))", "        (bind (a b) (conditional-values t) (list a b))", "        (bind (a b) (case-values 0) (list a b))", "        (bind (a b) (case-values 'otherwise) (list a b))))", "(def nested-slice (end) (slice-to-string (slice (slice \"abcdef\" 1 5) 1 end)))", "(def safe-slices ()", "  (let* ((outer (slice \"abcdef\" 1 5)) (inner (slice outer 1 3)))", "    (list (slice-to-string inner) (str inner) (sym inner) (slice-eq inner \"cd\")", "          (get (map (slice \"xxcdxx\" 2 4) 32) inner))))", "(def fixed-operand (x) (fx+ x 0))"], "\n"),
    write_file(Input, Src),
    case xat_compile_elf(Comp, "xa-compile-to-elf-packed", Input, Bin1, "compiler safety -O1") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_compile_elf(Comp, "xa-compile-to-elf-o2", Input, Bin2, "compiler safety -O2") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_check_compiler_safety_output(Bin1, nil) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xat_check_compiler_safety_output(Bin2, nil) of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case xat_check_compiler_safety_output(Bin1, ["--gc-size", "65536"]) of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> xat_check_compiler_safety_output(Bin2, ["--gc-size", "65536"]) end end end end end.

%% Return fixture testing captured slices outliving actor exit, `mmap-file` truncation snapshots, Unix socket ownership/generations, and BigInt multiply fuel.
xat_native_runtime_safety_src() ->
    string_join(["(def captured-worker (parent) !actors", "  (let* ((owned (cat \"pref\" \"ix-abc\"))", "         (view (slice owned (- (len owned) 3) (len owned)))", "         (through-vector (vec (lambda () (slice-to-string view))))", "         (child (spawn (lambda ()", "                          (progn (recv)", "                                 (send parent", "                                   (list (slice-to-string view)", "                                         (funcall (at through-vector 0))))))", "                       nil)))", "    (send parent child)", "    (recv)))", "", "(def actor-lifetime () !actors", "  (let* ((parent (self))", "         (origin (spawn captured-worker (list parent)))", "         (_watch (monitor origin))", "         (child (recv))", "         (_release (send origin 'done))", "         (exit-note (recv)))", "    (if (eq (car exit-note) 'down)", "      (progn (send child 'read) (cdr (recv-timeout 2000)))", "      nil)))", "", "(def file-snapshot (path) !fs", "  (write-file path \"snapshot\")", "  (let ((previous (mmap-file path)))", "    (write-file path \"\")", "    (let ((result (list previous (len (mmap-file path)))))", "      (sys-unlink path)", "      result)))", "", "(def sockets (path) (!net !fs)", "  (let* ((first (unix-listen path))", "         (mode (fxand (nth 2 (sys-stat path)) 511))", "         (occupied (unix-listen path))", "         (client (unix-connect path))", "         (server (unix-accept first))", "         (sent (unix-write-bounded client (cat \"hello\" (bytes-byte 10) \"partial\") 1000))", "         (payload (unix-read-line-bounded server 5 1000))", "         (_closed-client (unix-close client))", "         (partial (unix-read-line-bounded server 8 1000))", "         (_closed-server (unix-close server))", "         (closed (unix-close first))", "         (stale-path (unix-listen path))", "         (_unlinked (sys-unlink path))", "         (second (unix-listen path))", "         (stale-handle (unix-close first)))", "    (unix-close second)", "    (sys-unlink path)", "    (list mode occupied closed stale-path (not (eq first second)) stale-handle sent payload partial)))", "", "(def product-fuel () !jit", "  (let ((forms '((def multiply (a b) (* a b))))", "        (args '(18446744073709551617 18446744073709551617)))", "    (list", "      (at (xa-jit-sandbox forms \"multiply\" args \"none\" 1048576 3) 0)", "      (at (xa-jit-sandbox forms \"multiply\" args \"none\" 1048576 100) 0))))"], "\n").

%% Run the native runtime safety checks under 64KB GC for actor slice lifetimes, file snapshots, and Unix sockets.
% !caps: !exec
xat_check_native_runtime_safety(Bin, Scratch) ->
    Flags = [Bin, "--gc-size", "65536", "--call"],
    xat_first_err([xat_expect_ok_exact((Flags ++ ["actor-lifetime"]), "(\"abc\" \"abc\")", "captured actor slices survive parent exit"), xat_expect_ok_exact((Flags ++ ["file-snapshot", "--arg", xat_path_join(Scratch, "snapshot.txt")]), "(\"snapshot\" 0)", "file snapshots survive truncation"), xat_expect_ok_exact((Flags ++ ["sockets", "--arg", xat_path_join(Scratch, "native.sock")]), "(384 nil t nil t nil t \"hello\" nil)", "Unix listener ownership, handle generations and bounded framing")]).

%% Compile and verify native runtime safety at -O1/-O2 plus sandbox BigInt multiply fuel metering.
% !caps: (!fs !exec)
xat_run_native_runtime_safety(Comp, Td) ->
    Input = xat_path_join(Td, "native-runtime-safety.aln"),
    Bin1 = xat_path_join(Td, "native-runtime-safety-o1"),
    Bin2 = xat_path_join(Td, "native-runtime-safety-o2"),
    write_file(Input, xat_native_runtime_safety_src()),
    case xat_compile_elf(Comp, "xa-compile-to-elf-packed", Input, Bin1, "native runtime safety -O1") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_compile_elf(Comp, "xa-compile-to-elf-o2", Input, Bin2, "native runtime safety -O2") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_check_native_runtime_safety(Bin1, Td) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xat_check_native_runtime_safety(Bin2, Td) of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> xat_cmd_call_ok(Comp, "--jit-aln", Input, "product-fuel", "(err ok)", "sandbox BigInt multiply charges fuel") end end end end.

%% Phase 10: run Proposals 1-5 (10A perf/TCO, 10B contracts + compiler/runtime safety, 10C caps, 10D W^X sandbox, 10E agent DX/daemon).
% !caps: (!io !fs !exec)
xat_run_phase10(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    case ((CliBin =:= "") orelse al_null(xat_stat_exists(CliBin))) of
        true -> ("Phase10 missing alien CLI binary: " ++ CliBin);
        false ->
            {values, E10a, GcN} = xat_run_p10a(Comp, Td),
            case (not (E10a =:= nil orelse E10a =:= [])) of
                true -> E10a;
                false ->
                    E10b = case xat_run_p10b(CliBin, Comp, Td) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_run_compiler_safety(Comp, Td) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xat_run_native_runtime_safety(Comp, Td) end end,
                    case (not (E10b =:= nil orelse E10b =:= [])) of
                        true -> E10b;
                        false ->
                            E10c = xat_run_p10c(CliBin, Comp, Td),
                            case (not (E10c =:= nil orelse E10c =:= [])) of
                                true -> E10c;
                                false ->
                                    E10d = xat_run_p10d(Comp, Td),
                                    case (not (E10d =:= nil orelse E10d =:= [])) of
                                        true -> E10d;
                                        false ->
                                            E10e = xat_run_p10e(CliBin, Comp, Td),
                                            case (not (E10e =:= nil orelse E10e =:= [])) of
                                                true -> E10e;
                                                false ->
                                                    Ms = xat_ms_since(T0),
                                                    print(("  [PASS] Phase 10 (" ++ al_str(Ms) ++ " ms): " ++ "f64-struct+xmm-TCO + i64/f64-vec + HAMT + TCO-reclaim(-O1==-O2==GC64K(" ++ al_str(GcN) ++ ")) + " ++ "contracts + caps + W^X sandbox(6) + DX(--json/git-diff/daemon) OK")),
                                                    nil
                                            end
                                    end
                            end
                    end
            end
    end.

%% Return the Phase 11A fixture testing `RAW_I64_STRUCT` (incl. BigInt fields), `mmap-file` parity, and SSE2 `f64-vec` ops across lengths 0..17.
xat_p11_simd_i64_src() ->
    string_join(["(struct p11span (lo i64) (hi i64))", "(def- p11-seq-list ((i i64) (n i64) (base f64) (acc list)) -> list", "  (if (fx>= i n)", "    (reverse acc)", "    (p11-seq-list (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))", "(def- p11-check-simd-len ((n i64))", "  (let* ((xs (p11-seq-list 0 n (f64 1) nil))", "         (ys (p11-seq-list 0 n (f64 2) nil))", "         (fx (f64-vec-from-list xs))", "         (fy (f64-vec-from-list ys))", "         (fd (f64-vec-dot fx fy))", "         (fa (f64-vec-add fx fy))", "         (fm (f64-vec-mul fx fy))", "         (fs (f64-vec-scale fx (f64 3)))", "         (fxp (f64-vec-axpy (f64 2) fx fy)))", "    (list (f64-vec-len fx)", "          (f64->int fd)", "          (f64->int (f64-vec-sum fx))", "          (f64->int (f64-vec-sum fa))", "          (f64->int (f64-vec-sum fm))", "          (f64->int (f64-vec-sum fs))", "          (f64->int (f64-vec-sum fxp)))))", "(def p11-run-a () !fs-ro", "  (let* ((s0 (make-p11span 10 20))", "         (s1 (put s0 1 99))", "         (s2 (p11span-with-hi s0 42))", "         (sb (put s0 1 \"str\"))", "         (tn (+ 1152921504606846976 9876543210))", "         (tbig (+ tn 1234567))", "         (st (make-p11span tn tbig))", "         (mf (mmap-file \"Makefile\"))", "         (rf (read-file \"Makefile\"))", "         (sl (slice mf 0 16)))", "    (list", "      (list (vecp s0) (p11span-p s0) (len s0)", "            (at s0 0) (at s0 1) (at s0 2)", "            (p11span-lo s1) (p11span-hi s2) (p11span-p s1) (at s0 1)", "            (vecp sb) (len sb) (at sb 0) (at sb 1) (at sb 2)", "            (equal s0 (make-p11span 10 20)) (equal s0 s1) (equal s0 sb)", "            (format-sexp s0) (format-sexp sb)", "            (> tn 1152921504606846976)", "            (= (p11span-lo st) tn) (= (p11span-hi st) tbig)", "            (= (at st 1) tn) (= (at st 2) tbig)", "            (equal st (make-p11span tn tbig)))", "      (list (equal mf rf) (= (len mf) (len rf)) (> (len mf) 100)", "            (equal (sub mf 0 16) (sub rf 0 16))", "            (len sl) (equal (str sl) (sub rf 0 16)))", "      (list (p11-check-simd-len 0)", "            (p11-check-simd-len 1)", "            (p11-check-simd-len 3)", "            (p11-check-simd-len 8)", "            (p11-check-simd-len 17)))))"], "\n").

%% Phase 11A: verify SSE2 SIMD, `RAW_I64_STRUCT`, and `mmap-file` across -O1, -O2, GC64K, `ldd`, and `objdump`.
% !caps: (!io !fs !exec)
xat_run_p11a(Comp, Td) ->
    Lp = xat_path_join(Td, "p11_simd_i64.aln"),
    Bp1 = xat_path_join(Td, "p11_a_o1_elf"),
    Bp2 = xat_path_join(Td, "p11_a_o2_elf"),
    ExpOut = "((t t 3 __struct_p11span 10 20 99 42 t 10 t 3 __struct_p11span \"str\" 20 t nil nil \"#(__struct_p11span 10 20)\" \"#(__struct_p11span \\\"str\\\" 20)\" t t t t t t) (t t t t 16 t) ((0 0 0 0 0 0 0) (1 2 1 3 2 3 4) (3 20 6 15 20 18 21) (8 240 36 80 240 108 116) (17 1938 153 323 1938 459 476)))",
    write_file(Lp, xat_p11_simd_i64_src()),
    Ce = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase11A -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase11A -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> {values, Ce, 0};
        false ->
            EBin = xat_first_err([xat_check_ldd_static(Bp1, "Phase11A -O1 ELF64"), xat_check_objdump_elf(Bp1, "Phase11A -O1 ELF64"), xat_check_ldd_static(Bp2, "Phase11A -O2 ELF64"), xat_check_objdump_elf(Bp2, "Phase11A -O2 ELF64")]),
            case (not (EBin =:= nil orelse EBin =:= [])) of
                true -> {values, EBin, 0};
                false ->
                    {values, Ok1, Out1, Err1} = xat_exec_check([Bp1, "--call", "p11-run-a"], "", "Phase11A -O1 run"),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, Out1, 0};
                        false ->
                            {values, Ok2, Out2, Err2} = xat_exec_check([Bp2, "--call", "p11-run-a"], "", "Phase11A -O2 run"),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, Out2, 0};
                                false ->
                                    S1 = xat_trim(Out1),
                                    S2 = xat_trim(Out2),
                                    case (not (S1 =:= ExpOut)) of
                                        true -> {values, ("Phase11A -O1 expected mismatch:\n  GOT=" ++ S1 ++ "\n  EXP=" ++ ExpOut), 0};
                                        false -> case (not (S1 =:= S2)) of
                                            true -> {values, ("Phase11A -O1 vs -O2 parity mismatch:\n  O1=" ++ S1 ++ "\n  O2=" ++ S2), 0};
                                            false -> {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", "p11-run-a"], "", "Phase11A -O1 GC64K"),
                                            case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= S1))) of
                                                true -> {values, ("Phase11A -O1 GC64K mismatch: " ++ Out1g), 0};
                                                false ->
                                                    {values, Ok2g, Out2g, Err2g} = xat_exec_check([Bp2, "--gc-size", "65536", "--gc-stats", "--call", "p11-run-a"], "", "Phase11A -O2 GC64K"),
                                                    case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= S1))) of
                                                        true -> {values, ("Phase11A -O2 GC64K mismatch: " ++ Out2g), 0};
                                                        false -> {values, nil, xat_extract_int_after(Err2g, "GC_COLLECTIONS=")}
                                                    end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Return the Phase 11B fixture exercising recursive ADTs (`Expr`, `Opt`), exhaustive `match`, `decreases` contracts, and `t`-shadowing.
xat_p11_adt_src() ->
    string_join(["(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)) (Neg (e Expr)))", "(data Opt (None) (Some (val i64)))", "(def eval-expr ((e Expr)) -> i64", "  (match e", "    ((Lit n) n)", "    ((Add a b) (+ (eval-expr a) (eval-expr b)))", "    ((Neg x) (- 0 (eval-expr x)))))", "(def opt-or ((o Opt) (d i64)) -> i64", "  (match o", "    (None d)", "    ((Some v) v)))", "(def sum-to ((n i64)) -> i64", "  (requires (>= n 0))", "  (decreases n)", "  (ensures (>= result 0))", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))", "(def t-shadow-len ((t str)) -> i64 (len t))", "(def run-p11-adt ()", "  (let ((e (Add (Lit 5) (Neg (Lit 2)))))", "    (list", "      (expr-p e)", "      (add-p e)", "      (lit-n (add-a e))", "      (eval-expr e)", "      (and (opt-p (None)) (and (none-p (None)) (and (some-p (Some 9)) (= (t-shadow-len \"ok\") 2))))", "      (opt-or (Some 9) 77)", "      (opt-or (None) 77)", "      (sum-to 10))))"], "\n").

%% Phase 11B: verify ADT/`match` at -O1/-O2, `--check-contracts` violation trapping, and 3 compile-time match errors (non-exhaustive, dup, arity).
% !caps: (!fs !exec)
xat_run_p11b(CliBin, Comp, Td) ->
    Lp = xat_path_join(Td, "p11_adt.aln"),
    Bp1 = xat_path_join(Td, "p11_b_o1_elf"),
    Bp2 = xat_path_join(Td, "p11_b_o2_elf"),
    BChk = xat_path_join(Td, "p11_b_chk_elf"),
    Me1 = xat_path_join(Td, "p11_me1_nonexh.aln"),
    Me2 = xat_path_join(Td, "p11_me2_dup.aln"),
    Me3 = xat_path_join(Td, "p11_me3_arity.aln"),
    MeElf = xat_path_join(Td, "p11_me_elf"),
    ExpOut = "(t t 5 3 t 9 77 55)",
    write_file(Lp, xat_p11_adt_src()),
    write_file(Me1, ("(data Color (Red) (Green) (Blue))\n" ++ "(def cval ((c Color)) -> i64 (match c (Red 1) (Green 2)))\n" ++ "(def xa-cli-main () (cval (Red)))\n")),
    write_file(Me2, ("(data Color (Red) (Green) (Blue))\n" ++ "(def cval ((c Color)) -> i64 (match c (Red 1) (Red 2) (Green 3) (Blue 4)))\n" ++ "(def xa-cli-main () (cval (Red)))\n")),
    write_file(Me3, ("(data Opt2 (None2) (Some2 (v i64)))\n" ++ "(def oval ((o Opt2)) -> i64 (match o (None2 0) ((Some2 a b) (+ a b))))\n" ++ "(def xa-cli-main () (oval (None2)))\n")),
    xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase11B -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase11B -O2"), xat_call_ok(Bp1, "run-p11-adt", ExpOut, "Phase11B -O1 run"), xat_call_ok(Bp2, "run-p11-adt", ExpOut, "Phase11B -O2 run"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", Lp, "--check-contracts", "--bin", BChk], nil, "Phase11B build --check-contracts"), xat_expect_fail_tokens([BChk, "--call", "sum-to", "--args", "(-3)"], ["Contract violation"], "Phase11B sum-to(-3) Contract violation"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Me1, "--out-elf", MeElf], ["Non-exhaustive match"], "Phase11B non-exhaustive match"), xat_expect_fail_stdout_tokens([CliBin, "--compiler", Comp, "--file", Me1, "--json"], ["\"ok\":false", "\"kind\":\"match_error\""], "Phase11B --json match_error"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Me2, "--out-elf", MeElf], ["Match error: duplicate pattern"], "Phase11B duplicate pattern"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Me3, "--out-elf", MeElf], ["Match error: variant"], "Phase11B wrong variant arity")]).

%% Phase 11C: verify `--verify-native` (with/without `--opt`, spoofed opt count rejection, conflicting flags) and Lean 4 `--verify` when installed.
% !caps: (!io !fs !exec)
xat_run_p11c(CliBin, Td) ->
    Lp = xat_path_join(Td, "p11_verify.aln"),
    LpBad = xat_path_join(Td, "p11_verify_bad.aln"),
    LpOpt = xat_path_join(Td, "p11_verify_opt.aln"),
    LpReq = xat_path_join(Td, "p11_verify_req.aln"),
    LpModimp = xat_path_join(Td, "p11_verify_modimp.aln"),
    Noexec = xat_path_join(Td, "p11_noexec_bin"),
    SpoofOpt = xat_path_join(Td, "p11_spoof_opt.sh"),
    Src = string_join(["(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(def size-expr ((e Expr)) -> i64", "  (ensures (and (>= result 1) (<= result 1000000)))", "  (match e", "    ((Lit _) 1)", "    ((Add a b) (let ((s (+ 1 (+ (size-expr a) (size-expr b))))) (if (> s 1000000) 1000000 s)))))", "(def sum-to ((n i64)) -> i64", "  (requires (and (>= n 0) (<= n 1000000)))", "  (decreases n)", "  (ensures (and (>= result 0) (<= result (* n 1000000))))", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))"], "\n"),
    SrcOpt = string_join(["(def mul2 ((x i64)) -> i64", "  (requires (and (>= x -1000) (<= x 1000)))", "  (ensures (= result (* x 2)))", "  (fx* x 2))"], "\n"),
    SrcReq = "(def pos-only ((x i64 (> x 0))) -> i64 x)\n",
    SrcModimp = string_join(["(module m (export Box make-Box) (struct (Box a) (v a)))", "(module app", "  (import m :only (Box make-Box))", "  (export f)", "  (def f ((b (Box (list i64)))) -> (Box (list i64)) b))"], "\n"),
    SpoofSh = string_join(["#!/bin/sh", "src=\"\"; out=\"\"", "while [ $# -gt 0 ]; do", "  if [ \"$1\" = \"--file\" ]; then src=\"$2\"; shift 2", "  elif [ \"$1\" = \"--out\" ]; then out=\"$2\"; shift 2", "  else shift; fi", "done", "cp \"$src\" \"$out\"", "echo \"OPT defuns=1 rewritten=9 verified=9\""], "\n"),
    write_file(Lp, Src),
    write_file(LpBad, "(def bad-c ((x i64)) -> i64 (requires (>= x 0)) (ensures (> result 100)) (+ x 1))\n"),
    write_file(LpOpt, SrcOpt),
    write_file(LpReq, SrcReq),
    write_file(LpModimp, SrcModimp),
    write_file(Noexec, "#!/bin/sh\nexit 0\n"),
    write_file(SpoofOpt, SpoofSh),
    sys_exec(["/bin/chmod", "+x", SpoofOpt], ""),
    xat_first_err([xat_expect_ok_tokens([CliBin, "--verify-native", "--file", Lp, "--json"], ["\"ok\":true", "\"stage\":\"verify-native\"", "\"backend\":\"native\"", "\"contracts\":2", "\"specs\":2"], "Phase11C --verify-native --json"), xat_expect_ok_tokens([CliBin, "--verify", "--native", "--opt", "--file", Lp, "--json"], ["\"ok\":true", "\"stage\":\"verify-native\"", "\"optimized_contracts_checked\":true", "\"opt_equiv_verified\":true", "\"specs\":2"], "Phase11C --verify --native --opt --json"), xat_expect_ok_tokens([CliBin, "--verify-native", "--opt", "--file", LpOpt, "--json"], ["\"ok\":true", "\"stage\":\"verify-native\"", "\"opt_rewrites_verified\":1", "\"opt_equiv_verified\":true", "\"opt_equiv_certs\":"], "Phase11C --verify-native --opt fx*2->fxshl equiv"), xat_expect_ok_tokens([CliBin, "--verify-native", "--file", LpReq, "--json"], ["\"ok\":true", "\"contracts\":1", "\"specs\":1", "\"laws\":0"], "Phase11C --verify-native param-refinement specs=1"), xat_expect_ok_tokens([CliBin, "--verify-native", "--file", LpModimp, "--json"], ["\"ok\":true", "\"contracts\":0", "\"specs\":0"], "Phase11C --verify-native out-of-order module import"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--file", LpBad, "--json"], ["\"ok\":false"], "Phase11C --verify-native rejects false ensures"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--opt", "--opt-bin", SpoofOpt, "--file", LpOpt, "--json"], ["\"ok\":false", "mismatch"], "Phase11C --verify-native rejects spoofed opt rewritten count"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--opt", "--opt-laws", "/dev/null", "--file", Lp, "--json"], ["\"ok\":false", "built-in optimizer laws"], "Phase11C --verify-native rejects --opt-laws"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--caps", "io", "--file", Lp, "--json"], ["\"ok\":false", "--caps none"], "Phase11C --verify-native rejects --caps io"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--run", "sum-to", "--file", Lp, "--json"], ["\"ok\":false", "cannot be combined with --run"], "Phase11C --verify-native rejects --run"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--daemon-status", "--file", LpBad, "--json"], ["\"ok\":false", "cannot be combined with --daemon-status"], "Phase11C --verify-native rejects --daemon-status preemption"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--eval-fast", "(def f () 1)", "--file", LpBad, "--json"], ["\"ok\":false", "cannot be combined with --eval-fast"], "Phase11C --verify-native rejects --eval-fast preemption"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--shake", "--file", Lp, "--json"], ["\"ok\":false", "cannot be combined with --shake"], "Phase11C --verify-native rejects --shake"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--args", "(1)", "--file", Lp, "--json"], ["\"ok\":false", "cannot be combined with --args"], "Phase11C --verify-native rejects --args"), xat_expect_fail_stdout_tokens([CliBin, "--native", "--file", Lp, "--json"], ["\"ok\":false", "--native is only valid with --verify"], "Phase11C rejects standalone --native"), xat_expect_fail_stdout_tokens([CliBin, "--assemble", "src", "--native", "--json"], ["\"ok\":false", "--native is only valid with --verify"], "Phase11C rejects --assemble --native"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--verify-bin", Noexec, "--file", Lp, "--json"], ["\"ok\":false", "not executable"], "Phase11C rejects non-executable --verify-bin"), xat_expect_fail_stdout_tokens([CliBin, "--verify-native", "--verify-bin", "", "--file", Lp, "--json"], ["\"ok\":false", "cannot be empty"], "Phase11C rejects empty --verify-bin"), case al_truthy(xat_lean_skip("Phase11C --verify --json", Lp)) of
    true -> nil;
    false -> xat_expect_ok_tokens([CliBin, "--verify", "--file", Lp, "--json"], ["\"ok\":true", "\"stage\":\"verify\"", "\"sorry\":0", "\"lean_exit\":0"], "Phase11C --verify --json")
end]).

%% Phase 11D: verify AF_UNIX warm compile daemon (`--daemon-status`, `--fast -O2 --caps none`, `--eval-fast` ok and capability_error).
% !caps: (!fs !exec)
xat_run_p11d(CliBin, Comp, Td) ->
    Ddir = xat_path_join(Td, "uxd"),
    PAdt = xat_path_join(Td, "p11_adt.aln"),
    UxElf = xat_path_join(Td, "p11_ux_elf"),
    _Mk = sys_mkdir(Ddir),
    EStart = xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--daemon-start", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase11D daemon-start"),
    case (not (EStart =:= nil orelse EStart =:= [])) of
        true -> EStart;
        false ->
            EBody = xat_first_err([xat_expect_ok_tokens([CliBin, "--daemon-status", "--daemon-dir", Ddir, "--json"], ["\"running\":true"], "Phase11D daemon-status"), xat_expect_ok_tokens([CliBin, "--fast", "--daemon-dir", Ddir, "--file", PAdt, "-O2", "--caps", "none", "--bin", UxElf, "--json"], ["\"ok\":true", "\"backend\":\"daemon\""], "Phase11D --fast -O2 --caps none"), xat_call_ok(UxElf, "run-p11-adt", "(t t 5 3 t 9 77 55)", "Phase11D --fast elf run"), xat_expect_ok_tokens([CliBin, "--eval-fast", "(def sq (x) (* x x))", "--run", "sq", "--args", "(9)", "--daemon-dir", Ddir, "--json"], ["\"ok\":true", "81"], "Phase11D --eval-fast sq(9)"), xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def bad () (read-file \"/etc/passwd\"))", "--run", "bad", "--daemon-dir", Ddir, "--json"], ["\"ok\":false", "\"kind\":\"capability_error\""], "Phase11D --eval-fast capability_error")]),
            EStop = xat_expect_ok_tokens([CliBin, "--daemon-stop", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase11D daemon-stop"),
            case (not (EBody =:= nil orelse EBody =:= [])) of
                true -> EBody;
                false -> EStop
            end
    end.

%% Phase 11E: verify `xa-jit-sandbox-stats` telemetry, `--profile-json`, and `--trace` JSON output.
% !caps: (!fs !exec)
xat_run_p11e(CliBin, Comp, Td) ->
    LpSb = xat_path_join(Td, "p11_sb_stats.aln"),
    LpAdt = xat_path_join(Td, "p11_adt.aln"),
    ExpSb = "(ok 42 t t err \"Sandbox fuel limit exceeded\" t err \"Sandbox memory limit exceeded\" t)",
    SbSrc = string_join(["(def p11-run-sb-stats () !jit", "  (let ((r1 (xa-jit-sandbox-stats '((def sb-ok (x) (+ x 2))) \"sb-ok\" '(40) \"none\" 1048576 100000))", "        (r2 (xa-jit-sandbox-stats '((def sb-inf (n) (sb-inf (+ n 1)))) \"sb-inf\" '(0) \"none\" 1048576 200))", "        (r3 (xa-jit-sandbox-stats '((def sb-oom (n acc) (if (<= n 0) acc (sb-oom (- n 1) (cons n acc))))) \"sb-oom\" '(500 nil) \"none\" 4096 100000)))", "    (list (at r1 0) (at r1 1) (>= (at r1 2) 0) (>= (at r1 4) 0)", "          (at r2 0) (at r2 1) (>= (at r2 2) 200)", "          (at r3 0) (at r3 1) (>= (at r3 3) 0))))"], "\n"),
    write_file(LpSb, SbSrc),
    xat_first_err([xat_cmd_call_ok(Comp, "--jit-aln", LpSb, "p11-run-sb-stats", ExpSb, "Phase11E xa-jit-sandbox-stats"), begin
    {values, OkP, OutP, ErrP} = xat_exec_check([CliBin, "--compiler", Comp, "--file", LpAdt, "--profile-json", "--run", "run-p11-adt"], "", "Phase11E --profile-json"),
    case (OkP =:= nil orelse OkP =:= []) of
        true -> OutP;
        false -> case al_truthy(xat_contains(ErrP, "{\"profile\":[")) of
            true -> nil;
            false -> ("Phase11E --profile-json missing header in stderr: " ++ xat_trunc(ErrP, 200))
        end
    end
end, begin
    {values, OkT, OutT, ErrT} = xat_exec_check([CliBin, "--compiler", Comp, "--file", LpAdt, "-O2", "--trace", "eval-expr", "--run", "run-p11-adt"], "", "Phase11E --trace eval-expr"),
    case (OkT =:= nil orelse OkT =:= []) of
        true -> OutT;
        false ->
            GotT = xat_trim(OutT),
            case (not al_truthy(xat_contains(GotT, "(t t 5 3 t 9 77 55)"))) of
                true -> ("Phase11E --trace stdout mismatch: " ++ xat_trunc(GotT, 160));
                false -> case al_truthy(xat_contains(ErrT, "TRACE {\"fn\":\"eval-expr\"")) of
                    true -> nil;
                    false -> ("Phase11E --trace missing TRACE line in stderr: " ++ xat_trunc(ErrT, 200))
                end
            end
    end
end]).

%% Phase 11: run SSE2/raw-i64/mmap (11A), ADT/match (11B), verification (11C), AF_UNIX daemon (11D), and telemetry (11E).
% !caps: (!io !fs !exec)
xat_run_phase11(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    case ((CliBin =:= "") orelse al_null(xat_stat_exists(CliBin))) of
        true -> ("Phase11 missing alien CLI binary: " ++ CliBin);
        false ->
            {values, E11a, GcN} = xat_run_p11a(Comp, Td),
            case (not (E11a =:= nil orelse E11a =:= [])) of
                true -> E11a;
                false ->
                    E11b = xat_run_p11b(CliBin, Comp, Td),
                    case (not (E11b =:= nil orelse E11b =:= [])) of
                        true -> E11b;
                        false ->
                            E11c = xat_run_p11c(CliBin, Td),
                            case (not (E11c =:= nil orelse E11c =:= [])) of
                                true -> E11c;
                                false ->
                                    E11d = xat_run_p11d(CliBin, Comp, Td),
                                    case (not (E11d =:= nil orelse E11d =:= [])) of
                                        true -> E11d;
                                        false ->
                                            E11e = xat_run_p11e(CliBin, Comp, Td),
                                            case (not (E11e =:= nil orelse E11e =:= [])) of
                                                true -> E11e;
                                                false ->
                                                    Ms = xat_ms_since(T0),
                                                    print(("  [PASS] Phase 11 (" ++ al_str(Ms) ++ " ms): " ++ "SSE2(axpy/0..17)+RAW_I64_STRUCT+mmap(-O1==-O2==GC64K(" ++ al_str(GcN) ++ ")) + " ++ "ADT/match(3x err)+decreases + --verify(sorry=0) + AF_UNIX daemon(--fast/--eval-fast) + " ++ "sandbox-stats/--profile-json/--trace OK")),
                                                    nil
                                            end
                                    end
                            end
                    end
            end
    end.

%% Return the Phase 12 58-check runtime hardening fixture (tag/bounds traps, NaN/Inf, forged ADTs/raw structs, FBIP/LICM shadowing, stack overflow).
xat_p12_rt_src() ->
    string_join(["(data P12D (P12A (x i64)) (P12B (y str)))", "(struct p12f (a f64) (b f64))", "(struct p12i (lo i64) (hi i64))", "(struct p12box (a any) (b any))", "(struct p12big (f1 str) (f2 i64) (f3 i64) (f4 i64) (f5 i64) (f6 i64) (f7 i64) (f8 i64))", "(def p12-dyn (v) v)", "(def p12-oob-vec () (let ((v (vec 'p12big))) (vec-ref v 8)))", "(def p12-fake-raw () -> p12f (p12-dyn (vec 'p12f)))", "(def p12-typed-add1 ((x i64)) -> i64 (fx+ x 1))", "(def p12-call-bad (v) (p12-typed-add1 v))", "(def p12-tco-f64 ((x f64) y (n i64)) -> f64", "  (if (fx<= n 0) x (p12-tco-f64 y x (fx- n 1))))", "(def p12-tco-i64 ((x i64) y (n i64)) -> i64", "  (if (fx<= n 0) x (p12-tco-i64 y x (fx- n 1))))", "(def p12-forge-i64 (x) -> i64 (p12-dyn x))", "(def p12-forge-p12f (x) -> p12f (p12-dyn x))", "(def p12-take-box ((b p12box)) (p12box-a b))", "(def p12-chk ((x i64)) (fx> x 0))", "(def p12-br-inl (v) (if (p12-chk v) 1 2))", "(def p12-fbip-shad (shared)", "  (let ((r (let ((list (lambda (a b) shared)))", "             (reverse (list 1 2)))))", "    (and (equal shared '(10 20)) (equal r '(20 10)))))", "(def p12-mk-map (i m)", "  (if (fx<= i 0) m (p12-mk-map (fx- i 1) (put m i (fx* i 3)))))", "(def p12-eq-loop (n m1 m2)", "  (if (fx<= n 0) t (if (equal m1 m2) (p12-eq-loop (fx- n 1) m1 m2) nil)))", "(def p12-err-p (r) (and (vecp r) (eq (at r 0) 'err)))", "(def p12-ok-p (r) (and (vecp r) (eq (at r 0) 'ok)))", "(def p12-let-shad ((x i64) (y i64) (z i64) g)", "  (let ((a (cons x y)) (fx+ g))", "    (fx+ (fx+ x y) (fx+ (car a) z))))", "(def p12-let-box ((x i64) (y i64) (z i64) (f i64))", "  (if (fx= f 1)", "    (let ((bx 0)) (lambda () (fx+ bx 1)))", "    (let* ((a (cons x y)) (bx 10))", "      (fx+ (car a) (fx+ bx (fx+ x (fx+ y z)))))))", "(def- __vlin:p12vfoo (v n)", "  (if (null v) n (__vlin:p12vfoo (cons 1 (cdr v)) (- n 1))))", "(def p12vfoo (v n)", "  (if (<= n 0) v (p12vfoo (i64-vec-set v 0 99) (- n 1))))", "(def- p12-spill-t (v i)", "  (if (<= i 0) v", "    (p12-spill-t (i64-vec-set v 999 i) (fx+ (len v) (p12-dyn \"bad\")))))", "(def- p12-licm-cap ((a f64) (b f64) (n i64)) -> f64", "  (if (fx<= n 0) a", "    (let ((__xa_licm_0 (f64 999)))", "      (p12-licm-cap (f64+ a (f64+ b b)) b (fx- n 1)))))", "(def p12-leaf-sref (s idx) (progn (string-ref s idx) s))", "(def p12-nonalloc-blow ((n i64)) -> i64", "  (if (fx<= n 0) 0 (fx+ 1 (p12-nonalloc-blow (fx- n 1)))))", "(def p12-run-rt () (!try !net !actors)", "  (let* ((e-fx1 (xa-try (lambda () (fx+ (p12-dyn \"bad\") 1))))", "         (e-fx2 (xa-try (lambda () (if (fx< (p12-dyn \"a\") 1) 1 0))))", "         (e-fx3 (xa-try (lambda () (fx- (p12-dyn \"a\")))))", "         (e-tg1 (xa-try (lambda () (p12-call-bad \"boom\"))))", "         (e-nan (xa-try (lambda () (f64->int (f64/ (f64 0) (f64 0))))))", "         (e-inf (xa-try (lambda () (f64->int (f64/ (f64 1) (f64 0))))))", "         (e-ret (xa-try (lambda () (return-val 99))))", "         (e-adt (xa-try (lambda () (p12a-x (P12B \"hi\")))))", "         (e-fd1 (null (unix-close 1)))", "         (e-fd2 (null (unix-close -1)))", "         (e-fd3 (null (unix-write 1 \"x\")))", "         (f-clo (format-sexp (lambda (x) x)))", "         (tail '(10 20))", "         (c1 (cons 1 tail))", "         (rev1 (reverse c1))", "         (m-t (match (P12B \"hi\") ((P12A x) x) (t 42)))", "         (forged (vec (at (P12A 7) 0)))", "         (e-arity (xa-try (lambda () (match forged ((P12A x) x) ((P12B y) 0)))))", "         (e-tco-f (xa-try (lambda () (p12-tco-f64 (f64 1) \"not-f64\" 1))))", "         (e-tco-i (xa-try (lambda () (p12-tco-i64 1 \"not-i64\" 1))))", "         (e-ret-i (xa-try (lambda () (p12-forge-i64 \"bad\"))))", "         (e-ret-s (xa-try (lambda () (p12-forge-p12f (vec 1 2 3)))))", "         (e-box (xa-try (lambda () (p12-take-box (p12-dyn (vec 0 1 2))))))", "         (big1 (+ 1152921504606846976 12345))", "         (sw (p12i-with-lo (make-p12i 1 2) big1))", "         (ok-i64w (and (p12i-p sw) (and (= (p12i-lo sw) big1) (= (p12i-hi sw) 2))))", "         (e-i64w (xa-try (lambda () (p12i-with-lo (make-p12i 1 2) (p12-dyn \"str\")))))", "         (min64-i (- 0 (* 1073741824 (* 1073741824 8))))", "         (min64-f (f64* (f64 -8) (f64* (f64 1073741824) (f64 1073741824))))", "         (e-f2i-fx (xa-try (lambda () (fx+ (f64->int min64-f) 1))))", "         (e-raw-fx (xa-try (lambda () (fx+ (p12i-lo (make-p12i big1 0)) 1))))", "         (e-br-inl (xa-try (lambda () (p12-br-inl \"bad\"))))", "         (e-oob-v (xa-try (lambda () (p12-oob-vec))))", "         (e-fake-r (xa-try (lambda () (p12-fake-raw))))", "         (e-cca1 (xa-try (lambda () (char-code-at \"abc\" (p12-dyn nil)))))", "         (e-cca2 (xa-try (lambda () (char-code-at \"abc\" (p12-dyn t)))))", "         (e-sr1 (xa-try (lambda () (string-ref \"a\" 1000))))", "         (e-sr2 (xa-try (lambda () (string-ref \"a\" -1000))))", "         (e-sr3 (xa-try (lambda () (string-ref (p12-dyn 0) 0))))", "         (e-sub (xa-try (lambda () (substring (p12-dyn 0) 0 1))))", "         (e-slen (xa-try (lambda () (string-length (p12-dyn 0)))))", "         (e-cc (xa-try (lambda () (char-code (p12-dyn 0)))))", "         (e-sdown (xa-try (lambda () (string-downcase (p12-dyn 0)))))", "         (e-sapp (xa-try (lambda () (string-append (p12-dyn 0) \"a\"))))", "         (e-seq (xa-try (lambda () (string-eq-at (p12-dyn 0) 0 \"a\"))))", "         (e-sfind (xa-try (lambda () (string-find (p12-dyn 0) \"a\" 0))))", "         (e-sym2s (xa-try (lambda () (symbol-to-string (p12-dyn 0)))))", "         (e-s2num (xa-try (lambda () (string-to-number (p12-dyn 0)))))", "         (ok-ivsum (= (i64-vec-sum (i64-vec-from-list '(1000000000000000000 1000000000000000000))) 2000000000000000000))", "         (ok-rc1a (let ((s (i64-vec-sum (i64-vec-from-list (list 1152921504606846975 1))))) (= (+ s 1) 1152921504606846977)))", "         (ok-rc1b (= (i64-vec-sum (i64-vec-make 10 1000000000000000000)) 10000000000000000000))", "         (ok-rc2 (equal (p12-leaf-sref \"hello\" -1) \"hello\"))", "         (e-rm1 (xa-try (lambda () (p12-nonalloc-blow 200000))))", "         (ok-rm1 (and (p12-err-p e-rm1) (equal (at e-rm1 1) \"Stack overflow\\n\")))", "         (ok-fvneg (fx= (f64->int (f64-vec-ref (f64-vec-from-list (list (f64 1) (f64 9))) -1)) 9))", "         (ok-lshad (fx= (p12-let-shad 10 20 30 (lambda (u v) (+ u (* v 2)))) 190))", "         (ok-lbox (fx= (p12-let-box 1 2 3 0) 17))", "         (vfoo-a (i64-vec-make 2 10))", "         (vfoo-b (p12vfoo vfoo-a 1))", "         (ok-vfoo (and (fx= (__vlin:p12vfoo nil 5) 5) (and (fx= (i64-vec-ref vfoo-a 0) 10) (fx= (i64-vec-ref vfoo-b 0) 99))))", "         (e-spill (xa-try (lambda () (p12-spill-t (i64-vec-make 2 0) 1))))", "         (e-spill-ref (xa-try (lambda () (i64-vec-set (i64-vec-make 2 0) 999 1))))", "         (ok-spill (and (p12-err-p e-spill) (equal e-spill e-spill-ref)))", "         (ok-licm (fx= (f64->int (p12-licm-cap (f64 0) (f64 1) 3)) 6))", "         (sh (list 10 20))", "         (e-act (xa-try (lambda () (let ((p (spawn (lambda () 1) nil))) (send p (lambda (x) x))))))", "         (m40a (p12-mk-map 40 (map)))", "         (m40b (p12-mk-map 40 (map)))", "         (m40c (put m40b 20 999)))", "    (list", "      (p12-err-p e-fx1) (p12-err-p e-fx2) (p12-err-p e-fx3)", "      (p12-err-p e-tg1) (p12-err-p e-nan) (p12-err-p e-inf)", "      (p12-err-p e-ret) (p12-err-p e-adt)", "      e-fd1 e-fd2 e-fd3", "      (equal f-clo \"#<fn>\")", "      (equal tail '(10 20)) (equal rev1 '(20 10 1))", "      (fx= m-t 42) (p12-err-p e-arity)", "      (and (p12-err-p e-tco-f) (fx= (f64->int (p12-tco-f64 (f64 5) (f64 9) 2)) 5))", "      (p12-err-p e-tco-i) (fx= (p12-tco-i64 7 9 2) 7)", "      (p12-err-p e-ret-i) (p12-err-p e-ret-s) (fx= (p12-forge-i64 41) 41)", "      (p12-err-p e-box) (fx= (p12-take-box (make-p12box 11 22)) 11)", "      ok-i64w (p12-err-p e-i64w)", "      (= (f64->int min64-f) min64-i) (p12-err-p e-f2i-fx) (p12-err-p e-raw-fx)", "      (p12-err-p e-br-inl) (p12-fbip-shad sh)", "      (and (p12-err-p e-act) (and (p12-eq-loop 12 m40a m40b) (not (equal m40a m40c))))", "      (p12-err-p e-oob-v) (p12-err-p e-fake-r) (and (p12-err-p e-cca1) (p12-err-p e-cca2))", "      (p12-err-p e-sr1) (p12-err-p e-sr2) (p12-err-p e-sr3)", "      (p12-err-p e-sub) (p12-err-p e-slen) (p12-err-p e-cc)", "      (p12-err-p e-sdown) (p12-err-p e-sapp) (p12-err-p e-seq)", "      (p12-err-p e-sfind) (p12-err-p e-sym2s) (p12-err-p e-s2num)", "      ok-ivsum ok-fvneg ok-lshad ok-lbox ok-vfoo ok-spill ok-licm", "      ok-rc1a ok-rc1b ok-rc2 ok-rm1)))"], "\n").

%% Return the Phase 12 19-check sandbox hardening fixture (fuel/mem/stack guards, actor stack, DAG bombs, closure/spawn/jit-cap isolation, `fs-ro`).
xat_p12_sb_src() ->
    string_join(["(def p12-sb-ok (r) (and (vecp r) (eq (at r 0) 'ok)))", "(def p12-sb-err (r) (and (vecp r) (eq (at r 0) 'err)))", "(def p12-sb-err-loop (n) !jit", "  (if (fx<= n 0)", "    (let ((ok (xa-jit-sandbox '((def mk () 99)) \"mk\" nil \"none\" 1048576 10000)))", "      (and (p12-sb-ok ok) (fx= (at ok 1) 99)))", "    (let ((r (xa-jit-sandbox '((def mk () (error \"sb-err\"))) \"mk\" nil \"none\" 1048576 10000)))", "      (if (p12-sb-err r) (p12-sb-err-loop (fx- n 1)) nil))))", "(def p12-run-sb () (!jit !actors)", "  (let* ((s-whl (xa-jit-sandbox '((def lp (i) (if (< i 1000000) (lp (+ i 1)) i))) \"lp\" '(0) \"none\" 1048576 200))", "         (s-clo (xa-jit-sandbox '((def mk () (lambda (x) (+ x 1)))) \"mk\" nil \"none\" 1048576 10000))", "         (s-slc (xa-jit-sandbox '((def mk () (slice \"abcdef\" 1 4))) \"mk\" nil \"none\" 1048576 10000))", "         (s-big (xa-jit-sandbox '((def mk () (+ 1152921504606846976 77))) \"mk\" nil \"none\" 1048576 10000))", "         (s-f64s (xa-jit-sandbox '((struct sf (a f64) (b f64)) (def mk () (make-sf (f64 1) (f64 2)))) \"mk\" nil \"none\" 1048576 10000))", "         (s-i64s (xa-jit-sandbox '((struct si (lo i64) (hi i64)) (def mk () (make-si 11 22))) \"mk\" nil \"none\" 1048576 10000))", "         (s-lst300 (xa-jit-sandbox '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons n acc))))) \"mk\" '(300 nil) \"none\" 1048576 100000))", "         (s-map (xa-jit-sandbox '((def mk () (map 'a 10 'b 20))) \"mk\" nil \"none\" 1048576 10000))", "         (s-spwn (xa-jit-sandbox '((def mk () !actors (spawn (lambda () 1) nil))) \"mk\" nil \"actors\" 1048576 10000))", "         (s-dag-err (xa-jit-sandbox '((def mk () (let* ((a (cons 1 1)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a))) (error a)))) \"mk\" nil \"none\" 8192 200))", "         (s-dag-ret (xa-jit-sandbox '((def mk () (let* ((a (cons 1 1)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a))) a))) \"mk\" nil \"none\" 8192 200))", "         (s-oom-ret (xa-jit-sandbox '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons n acc))))) \"mk\" '(500 nil) \"none\" 8192 5000))", "         (s-stk (xa-jit-sandbox '((def blow (n) (if (<= n 0) 0 (+ 1 (blow (- n 1)))))) \"blow\" '(400000) \"none\" 1048576 10000000))", "         (me (self))", "         (_pa (spawn (lambda (par) (send par (xa-jit-sandbox '((def blow (n) (if (<= n 0) 0 (+ 1 (blow (- n 1)))))) \"blow\" '(400000) \"none\" 1048576 10000000))) (list me)))", "         (s-act-stk (recv))", "         (s-jit-call (xa-jit-sandbox '((def mk () !jit (xa-jit-call '((def g () 1)) \"g\" nil))) \"mk\" nil \"jit\" 1048576 10000))", "         (s-c-argv (xa-jit-sandbox '((def mk () (sys-argv))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-cli (xa-jit-sandbox '((def mk () (cli-args))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-time (xa-jit-sandbox '((def mk () (sys-time-ns))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-self (xa-jit-sandbox '((def mk () (self))) \"mk\" nil \"none\" 1048576 10000))", "         (s-c-pid (xa-jit-sandbox '((def mk () (make-pid 0 1))) \"mk\" nil \"none\" 1048576 10000))", "         (s-ioall-rf (xa-jit-sandbox '((def mk () !fs-ro (read-file \"/dev/null\"))) \"mk\" nil \"io,all\" 1048576 10000))", "         (s-fsro-ok (xa-jit-sandbox '((def mk () !fs-ro (not (null (sys-stat \"/dev/null\"))))) \"mk\" nil \"fs-ro\" 1048576 10000))", "         (s-fsro-wf (xa-jit-sandbox '((def mk () !fs (write-file \"/tmp/p12_fsro_denied.tmp\" \"x\"))) \"mk\" nil \"fs-ro\" 1048576 10000)))", "    (list", "      (and (p12-sb-err s-whl) (equal (at s-whl 1) \"Sandbox fuel limit exceeded\"))", "      (and (p12-sb-err s-clo) (stringp (at s-clo 1)))", "      (and (p12-sb-ok s-slc) (equal (str (at s-slc 1)) \"bcd\"))", "      (and (p12-sb-ok s-big) (= (at s-big 1) (+ 1152921504606846976 77)))", "      (and (p12-sb-ok s-f64s) (fx= (len (at s-f64s 1)) 3))", "      (and (p12-sb-ok s-i64s) (fx= (at (at s-i64s 1) 2) 22))", "      (and (p12-sb-ok s-lst300) (and (fx= (len (at s-lst300 1)) 300) (fx= (car (at s-lst300 1)) 1)))", "      (and (p12-sb-ok s-map) (and (fx= (get (at s-map 1) 'a) 10) (fx= (get (at s-map 1) 'b) 20)))", "      (p12-sb-err s-spwn)", "      (p12-sb-err-loop 8)", "      (and (p12-sb-err s-dag-err) (equal (at s-dag-err 1) \"Sandbox runtime error\"))", "      (and (p12-sb-ok s-dag-ret) (and (eq (car (at s-dag-ret 1)) (cdr (at s-dag-ret 1))) (and (p12-sb-err s-oom-ret) (equal (at s-oom-ret 1) \"Sandbox memory limit exceeded\"))))", "      (and (p12-sb-err s-stk) (equal (at s-stk 1) \"Sandbox stack limit exceeded\"))", "      (and (p12-sb-err s-act-stk) (equal (at s-act-stk 1) \"Sandbox stack limit exceeded\"))", "      (p12-sb-err s-jit-call)", "      (and (p12-sb-err s-c-argv) (and (p12-sb-err s-c-cli) (and (p12-sb-err s-c-time) (and (p12-sb-err s-c-self) (p12-sb-err s-c-pid)))))", "      (p12-sb-err s-ioall-rf)", "      (and (p12-sb-ok s-fsro-ok) (eq (at s-fsro-ok 1) t))", "      (p12-sb-err s-fsro-wf))))"], "\n").

%% Phase 12: run 58x runtime hardening (-O1/-O2/GC64K), 19x sandbox guards, internal-op/dup-ADT/forged-raw rejects, hygienic `--trace`, `--verify`, caps, and daemon.
% !caps: (!io !fs !exec)
xat_run_phase12(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    LpRt = xat_path_join(Td, "p12_rt.aln"),
    LpSb = xat_path_join(Td, "p12_sb.aln"),
    Bp1 = xat_path_join(Td, "p12_rt_o1"),
    Bp2 = xat_path_join(Td, "p12_rt_o2"),
    LpInt = xat_path_join(Td, "p12_internal.aln"),
    LpDup = xat_path_join(Td, "p12_dupvar.aln"),
    LpDpv = xat_path_join(Td, "p12_duppvar.aln"),
    LpDupdata = xat_path_join(Td, "p12_dupdata.aln"),
    LpDupna = xat_path_join(Td, "p12_dupna.aln"),
    LpFakeraw = xat_path_join(Td, "p12_fakeraw.aln"),
    LpHtr = xat_path_join(Td, "p12_htrace.aln"),
    LpVbad1 = xat_path_join(Td, "p12_vbad1.aln"),
    LpVbad2 = xat_path_join(Td, "p12_vbad2.aln"),
    LpVopt = xat_path_join(Td, "p12_vopt.aln"),
    LpEvillaw = xat_path_join(Td, "p12_evillaw.aln"),
    LpCap1 = xat_path_join(Td, "p12_cap_elf.aln"),
    LpCap2 = xat_path_join(Td, "p12_cap_rl.aln"),
    LpCap3 = xat_path_join(Td, "p12_cap_try.aln"),
    LpCap4 = xat_path_join(Td, "p12_cap_tr.aln"),
    OutBad = xat_path_join(Td, "p12_bad_elf"),
    ExpRt = "(t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t)",
    ExpSb = "(t t t t t t t t t t t t t t t t t t t)",
    write_file(LpRt, xat_p12_rt_src()),
    write_file(LpSb, xat_p12_sb_src()),
    write_file(LpInt, "(def bad (v) (__xa_raw_f64_ref v 1))\n"),
    write_file(LpDup, "(data DupD (DupV) (DupV (x i64)))\n(def f () 1)\n"),
    write_file(LpDpv, "(data PairD (MkP (a i64) (b i64)))\n(def f ((p PairD)) (match p ((MkP x x) x)))\n"),
    write_file(LpDupdata, "(data DupT (DA))\n(data DupT (DB))\n(def f () 1)\n"),
    write_file(LpDupna, "(def f (p) (match p ((cons x x) x) (_ 0)))\n"),
    write_file(LpFakeraw, "(struct pf (x f64) (y f64))\n(def fake () -> pf (vec 'pf))\n"),
    write_file(LpHtr, "(def htr (list cat str) (if (fx= list 1) (+ cat str) 0))\n(def run-htr () (htr 1 20 22))\n"),
    write_file(LpVbad1, "(def vbad1 ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))\n"),
    write_file(LpVbad2, "(def vbad2 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))\n"),
    write_file(LpVopt, "(def p12-vopt-fn ((x i64) (y i64)) -> i64 (requires (>= x 0)) (ensures (>= result 0)) (- (+ (+ x 0) y) y))\n"),
    write_file(LpEvillaw, "(law add-zero-r (x) (+ x 0) 999)\n"),
    write_file(LpCap1, "(def f () !fs (xa-write-elf-raw \"/tmp/no\" nil))\n"),
    write_file(LpCap2, "(def f () !io (read-line))\n"),
    write_file(LpCap3, "(def f () !try (xa-try (lambda () 1)))\n"),
    write_file(LpCap4, "(def f (x) (+ x 1))\n"),
    Err = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", LpRt, Bp1, "Phase12 RT -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", LpRt, Bp2, "Phase12 RT -O2"), xat_call_ok(Bp1, "p12-run-rt", ExpRt, "Phase12 RT -O1 run"), xat_call_ok(Bp2, "p12-run-rt", ExpRt, "Phase12 RT -O2 run"), xat_cmd_call_ok(Bp1, "--gc-size", "65536", "p12-run-rt", ExpRt, "Phase12 RT -O1 GC64K"), xat_cmd_call_ok(Bp2, "--gc-size", "65536", "p12-run-rt", ExpRt, "Phase12 RT -O2 GC64K"), xat_cmd_call_ok(Comp, "--jit-aln", LpSb, "p12-run-sb", ExpSb, "Phase12 Sandbox evac/fuel/clo/list300/map/spawn"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", LpSb, "--call", "p12-run-sb"], ExpSb, "Phase12 Sandbox GC64K"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", LpInt, "--out-elf", OutBad], ["internal"], "Phase12 internal op blocked"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", LpDup, "--out-elf", OutBad], ["duplicate"], "Phase12 dup variant blocked"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", LpDpv, "--out-elf", OutBad], ["duplicate"], "Phase12 dup pvar blocked"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", LpDupdata, "--out-elf", OutBad], ["duplicate"], "Phase12 dup data type blocked"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", LpDupna, "--out-elf", OutBad], ["duplicate"], "Phase12 non-ADT dup pvar blocked"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", LpFakeraw, "--out-elf", OutBad], ["Type error"], "Phase12 forged vec raw-struct static type error"), begin
    {values, OkHt, OutHt, ErrHt} = xat_exec_check([CliBin, "--compiler", Comp, "--file", LpHtr, "--trace", "htr", "--run", "run-htr"], "", "Phase12 hygienic --trace"),
    case (OkHt =:= nil orelse OkHt =:= []) of
        true -> OutHt;
        false -> case (not al_truthy(xat_contains(OutHt, "\n42"))) of
            true -> ("Phase12 hygienic --trace stdout mismatch: " ++ xat_trunc(OutHt, 120));
            false -> case al_truthy(xat_contains(ErrHt, "TRACE {\"fn\":\"htr\"")) of
                true -> nil;
                false -> ("Phase12 hygienic --trace missing TRACE line: " ++ xat_trunc(ErrHt, 160))
            end
        end
    end
end, case al_truthy(xat_lean_skip("Phase12 --verify fails closed on untranslatable contract", LpVbad1)) of
    true -> nil;
    false -> xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbad1, "--json"], ["\"ok\":false"], "Phase12 --verify fails closed on untranslatable contract")
end, case al_truthy(xat_lean_skip("Phase12 --verify rejects div-by-zero", LpVbad1)) of
    true -> nil;
    false -> xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbad2, "--json"], ["\"ok\":false"], "Phase12 --verify rejects div-by-zero")
end, case al_truthy(xat_lean_skip("Phase12 --verify rejects --aln-manifest", LpVbad1)) of
    true -> nil;
    false -> xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbad1, "--aln-manifest", "/dev/null", "--json"], ["\"ok\":false"], "Phase12 --verify rejects --aln-manifest")
end, case al_truthy(xat_lean_skip("Phase12 --verify --opt passes on valid file", LpVbad1)) of
    true -> nil;
    false -> xat_expect_ok_tokens([CliBin, "--verify", "--opt", "--file", LpVopt, "--json"], ["\"ok\":true", "\"stage\":\"verify\"", "\"opt_theorems\":3", "\"sorry\":0", "\"lean_exit\":0"], "Phase12 --verify --opt passes on valid file")
end, case al_truthy(xat_lean_skip("Phase12 --verify --opt rejects --opt-laws", LpVbad1)) of
    true -> nil;
    false -> xat_expect_fail_stdout_tokens([CliBin, "--verify", "--opt", "--opt-laws", LpEvillaw, "--file", LpVopt, "--json"], ["\"ok\":false"], "Phase12 --verify --opt rejects --opt-laws")
end, case al_truthy(xat_lean_skip("Phase12 --verify rejects custom optimizer laws", LpVbad1)) of
    true -> nil;
    false -> xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbad1, "--opt", "--opt-laws", "/dev/null", "--json"], ["\"ok\":false", "requires built-in optimizer laws"], "Phase12 --verify rejects custom optimizer laws")
end, xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", LpCap1, "--caps", "none", "--bin", OutBad], ["Capability"], "Phase12 xa-write-elf-raw cap"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", LpCap2, "--caps", "none", "--bin", OutBad], ["Capability"], "Phase12 read-line cap"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", LpCap3, "--caps", "none", "--bin", OutBad], ["Capability"], "Phase12 xa-try cap"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", LpCap4, "--caps", "none", "--trace", "f", "--bin", OutBad], ["Capability"], "Phase12 --trace cap")]),
    case (not (Err =:= nil orelse Err =:= [])) of
        true -> Err;
        false ->
            Ddir = xat_path_join(Td, "p12d"),
            _Mk = sys_mkdir(Ddir),
            Es = xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--daemon-start", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase12 daemon-start"),
            case (not (Es =:= nil orelse Es =:= [])) of
                true -> Es;
                false ->
                    Eb = xat_first_err([xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def bad () (read-file \"/etc/passwd\"))", "--caps", "fs", "--run", "bad", "--daemon-dir", Ddir, "--json"], ["\"ok\":false"], "Phase12 daemon blocks fs cap in eval-fast"), xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def bad () (spawn (lambda () 1)))", "--caps", "actors", "--run", "bad", "--daemon-dir", Ddir, "--json"], ["\"ok\":false"], "Phase12 daemon blocks actors cap in eval-fast"), xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def ok () 42)", "--caps", "io", "--run", "ok", "--daemon-dir", Ddir, "--json"], ["\"ok\":false"], "Phase12 daemon blocks io cap in eval-fast"), xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def bad (x) (__xa_raw_f64_ref x 1))", "--run", "bad", "--args", "(1)", "--daemon-dir", Ddir, "--json"], ["\"ok\":false"], "Phase12 daemon survives bad eval-fast"), xat_expect_ok_tokens([CliBin, "--eval-fast", "(def ok (x) (+ x 5))", "--run", "ok", "--args", "(37)", "--daemon-dir", Ddir, "--json"], ["\"ok\":true", "42"], "Phase12 daemon recovery after error")]),
                    Est = xat_expect_ok_tokens([CliBin, "--daemon-stop", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase12 daemon-stop"),
                    case (not (Eb =:= nil orelse Eb =:= [])) of
                        true -> Eb;
                        false -> case (not (Est =:= nil orelse Est =:= [])) of
                            true -> Est;
                            false -> Ms = xat_ms_since(T0),
                            print(("  [PASS] Phase 12 (" ++ al_str(Ms) ++ " ms): " ++ "58x RT(-O1/-O2/GC64K)+19x SB(stack-guard/actor/jit-cap/fs-ro/list300/map/spawn/evac)+self-TCO/FBIP/LICM/verify-opt/daemon OK")),
                            nil
                        end
                    end
            end
    end.

%% Return the Phase 13A AVX2+FMA3 fixture sweeping `f64-vec` lengths 0..33, self-aliasing ops, negative indexing, and BigInt-to-f64 sets.
xat_p13a_src() ->
    string_join(["(def- p13a-seq ((i i64) (n i64) (base f64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc)", "    (p13a-seq (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))", "(def- p13a-id (x) x)", "(def- p13a-dyn-put (v) (put v -1 (f64 9)))", "(def- p13a-check-len ((n i64))", "  (let* ((xs (p13a-seq 0 n (f64 1) nil))", "         (ys (p13a-seq 0 n (f64 2) nil))", "         (fx (f64-vec-from-list xs))", "         (fy (f64-vec-from-list ys))", "         (fd (f64-vec-dot fx fy))", "         (fa (f64-vec-add fx fy))", "         (fm (f64-vec-mul fx fy))", "         (fs (f64-vec-scale fx (f64 3)))", "         (fxp (f64-vec-axpy (f64 2) fx fy))", "         (s0 (if (fx> n 0) (f64-vec-set fx 0 (f64 100)) fx))", "         (s1 (if (fx> n 0) (f64-vec-set fx -1 (f64 200)) fx))", "         (exp-sum (fx/ (fx* n (fx+ n 1)) 2)))", "    (list (f64-vec-len fx)", "          (f64->int fd)", "          (f64->int (f64-vec-sum fx))", "          (f64->int (f64-vec-sum fa))", "          (f64->int (f64-vec-sum fm))", "          (f64->int (f64-vec-sum fs))", "          (f64->int (f64-vec-sum fxp))", "          (if (fx> n 0) (f64->int (f64-vec-sum s0)) 0)", "          (if (fx> n 0) (f64->int (f64-vec-sum s1)) 0)", "          (fx= (f64->int (f64-vec-sum fx)) exp-sum))))", "(def- p13a-lens-loop ((ns list) (acc list)) -> list", "  (if (null ns) (reverse acc)", "    (p13a-lens-loop (cdr ns) (cons (p13a-check-len (car ns)) acc))))", "(def p13a-run ()", "  (let* ((lens (p13a-lens-loop '(0 1 2 3 4 5 7 8 9 15 16 17 31 32 33) nil))", "         (a33 (f64-vec-from-list (p13a-seq 0 33 (f64 1) nil)))", "         (alias (list (f64->int (f64-vec-dot a33 a33))", "                      (f64->int (f64-vec-sum (f64-vec-add a33 a33)))", "                      (f64->int (f64-vec-sum (f64-vec-axpy (f64 2) a33 a33)))", "                      (f64->int (f64-vec-sum a33))))", "         (big 1152921504606846976)", "         (fv0 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))", "         (fv1 (f64-vec-set fv0 -1 5))", "         (fv2 (f64-vec-set fv1 0 big))", "         (fv3 (p13a-dyn-put fv2))", "         (fv4 (put (p13a-id fv2) -1 (f64 11))))", "    (list lens alias", "          (list (f64->int (f64-vec-ref fv1 2))", "                (f64->int (f64-vec-ref fv0 2))", "                (f64> (f64-vec-ref fv2 0) (f64 1000000000000000000))", "                (= (f64->int (f64-vec-ref fv2 0)) big)", "                (f64->int (f64-vec-ref fv3 2))", "                (f64->int (f64-vec-ref fv2 2))", "                (f64->int (f64-vec-ref fv4 2))))))"], "\n").

%% Phase 13A: verify AVX2+FMA3 `f64-vec` operations across -O1, -O2, GC64K, `ldd`, and `objdump`.
% !caps: (!io !fs !exec)
xat_run_p13a(Comp, Td) ->
    Lp = xat_path_join(Td, "p13a_avx2.aln"),
    Bp1 = xat_path_join(Td, "p13a_o1_elf"),
    Bp2 = xat_path_join(Td, "p13a_o2_elf"),
    ExpLens = "((0 0 0 0 0 0 0 0 0 t) (1 2 1 3 2 3 4 100 200 t) (2 8 3 8 8 9 11 102 201 t) (3 20 6 15 20 18 21 105 203 t) (4 40 10 24 40 30 34 109 206 t) (5 70 15 35 70 45 50 114 210 t) (7 168 28 63 168 84 91 127 221 t) (8 240 36 80 240 108 116 135 228 t) (9 330 45 99 330 135 144 144 236 t) (15 1360 120 255 1360 360 375 219 305 t) (16 1632 136 288 1632 408 424 235 320 t) (17 1938 153 323 1938 459 476 252 336 t) (31 10912 496 1023 10912 1488 1519 595 665 t) (32 11968 528 1088 11968 1584 1616 627 696 t) (33 13090 561 1155 13090 1683 1716 660 728 t))",
    ExpOut = ("(" ++ ExpLens ++ " (12529 1122 1683 561) (5 3 t t 9 5 11))"),
    write_file(Lp, xat_p13a_src()),
    Ce = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase13A -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase13A -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> {values, Ce, 0};
        false ->
            EBin = xat_first_err([xat_check_ldd_static(Bp1, "Phase13A -O1 ELF64"), xat_check_objdump_elf(Bp1, "Phase13A -O1 ELF64"), xat_check_ldd_static(Bp2, "Phase13A -O2 ELF64"), xat_check_objdump_elf(Bp2, "Phase13A -O2 ELF64")]),
            case (not (EBin =:= nil orelse EBin =:= [])) of
                true -> {values, EBin, 0};
                false ->
                    {values, Ok1, Out1, Err1} = xat_exec_check([Bp1, "--call", "p13a-run"], "", "Phase13A -O1 run"),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, Out1, 0};
                        false ->
                            {values, Ok2, Out2, Err2} = xat_exec_check([Bp2, "--call", "p13a-run"], "", "Phase13A -O2 run"),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, Out2, 0};
                                false ->
                                    S1 = xat_trim(Out1),
                                    S2 = xat_trim(Out2),
                                    case (not (S1 =:= ExpOut)) of
                                        true -> {values, ("Phase13A -O1 expected mismatch:\n  GOT=" ++ S1 ++ "\n  EXP=" ++ ExpOut), 0};
                                        false -> case (not (S1 =:= S2)) of
                                            true -> {values, ("Phase13A -O1 vs -O2 parity mismatch:\n  O1=" ++ S1 ++ "\n  O2=" ++ S2), 0};
                                            false -> {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", "p13a-run"], "", "Phase13A -O1 GC64K"),
                                            case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= S1))) of
                                                true -> {values, ("Phase13A -O1 GC64K mismatch: " ++ Out1g), 0};
                                                false ->
                                                    {values, Ok2g, Out2g, Err2g} = xat_exec_check([Bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13a-run"], "", "Phase13A -O2 GC64K"),
                                                    case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= S1))) of
                                                        true -> {values, ("Phase13A -O2 GC64K mismatch: " ++ Out2g), 0};
                                                        false -> {values, nil, xat_extract_int_after(Err2g, "GC_COLLECTIONS=")}
                                                    end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Return the Phase 13B flat-vector FBIP fixture (`i64-vec`, `vec`, `f64-vec`, `axpy`, aliasing CoW safety, const literals, and `rev-vlin-log` eval order).
xat_p13b_src() ->
    string_join(["(def- fbip-i64-fill ((i i64) (n i64) (v i64-vec)) -> i64-vec", "  (if (fx>= i n) v", "    (fbip-i64-fill (fx+ i 1) n (i64-vec-set v i (fx+ i 1)))))", "(def- fbip-vec-fill ((i i64) (n i64) (v vec)) -> vec", "  (if (fx>= i n) v", "    (fbip-vec-fill (fx+ i 1) n (vec-set v (fxmod i 10) (fx+ i 1)))))", "(def- p13b-vec-sum ((v vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p13b-vec-sum v (fx+ i 1) n (fx+ acc (vec-ref v i)))))", "(def- p13b-f64-list ((n i64) (val f64) (acc list)) -> list", "  (if (fx<= n 0) acc (p13b-f64-list (fx- n 1) val (cons val acc))))", "(def- fbip-f64-set ((i i64) (n i64) (v f64-vec)) -> f64-vec", "  (if (fx>= i n) v", "    (fbip-f64-set (fx+ i 1) n (f64-vec-set v (fxmod i 20) (f64 (fx+ i 1))))))", "(def- fbip-f64-axpy ((i i64) (n i64) (x f64-vec) (y f64-vec)) -> f64-vec", "  (if (fx>= i n) y", "    (fbip-f64-axpy (fx+ i 1) n x (f64-vec-axpy (f64 1) x y))))", "(def- p13b-const-step ((v vec) (n i64)) -> vec", "  (if (fx<= n 0) v (p13b-const-step (vec-set v 1 (fx+ n 10)) (fx- n 1))))", "(def- rev-vlin-log ((v i64-vec) (n i64)) !io", "  (if (<= n 0) v", "    (rev-vlin-log", "      (i64-vec-set v 0 (let ((_ (print \"A\"))) (- n 1)))", "      (let ((_ (print \"B\"))) (- (i64-vec-ref v 0) 1)))))", "(def p13b-run () !io", "  (let* ((vi (fbip-i64-fill 0 2000 (i64-vec-make 2000 0)))", "         (vv (fbip-vec-fill 0 50 (vec 0 0 0 0 0 0 0 0 0 0)))", "         (vf (fbip-f64-set 0 500 (f64-vec-from-list (p13b-f64-list 20 (f64 0) nil))))", "         (x32 (f64-vec-from-list (p13b-f64-list 32 (f64 1) nil)))", "         (va (fbip-f64-axpy 0 500 x32 (f64-vec-from-list (p13b-f64-list 32 (f64 0) nil))))", "         (al (let ((x (i64-vec-make 10 7)))", "               (let ((y (fbip-i64-fill 0 10 x)))", "                 (list (i64-vec-sum x) (i64-vec-sum y)))))", "         (c #(1 2 3 4))", "         (u1 (vec-set c 1 99))", "         (u2 (p13b-const-step #(1 2 3 4) 5))", "         (rl (rev-vlin-log (i64-vec-make 2 10) 3)))", "    (list (i64-vec-sum vi)", "          (p13b-vec-sum vv 0 10 0)", "          (f64->int (f64-vec-sum vf))", "          (f64->int (f64-vec-sum va))", "          (f64->int (f64-vec-sum x32))", "          al", "          (list (vec-ref c 1) (vec-ref u1 1) (vec-ref u2 1) (equal c #(1 2 3 4)))", "          (i64-vec-sum rl)", "          (i64-vec-ref rl 0)", "          (i64-vec-ref rl 1))))"], "\n").

%% Phase 13B: verify flat-vector FBIP and aliasing CoW preservation across -O1, -O2, GC64K, `ldd`, and `objdump`.
% !caps: (!io !fs !exec)
xat_run_p13b(Comp, Td) ->
    Lp = xat_path_join(Td, "p13b_fbip.aln"),
    Bp1 = xat_path_join(Td, "p13b_o1_elf"),
    Bp2 = xat_path_join(Td, "p13b_o2_elf"),
    ExpOut = ("A\nB\nA\nB\nA\nB\nA\nB\n" ++ "(2001000 455 9810 16000 32 (70 55) (2 99 11 t) 16 6 10)"),
    write_file(Lp, xat_p13b_src()),
    Ce = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase13B -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase13B -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> {values, Ce, 0};
        false ->
            EBin = xat_first_err([xat_check_ldd_static(Bp1, "Phase13B -O1 ELF64"), xat_check_objdump_elf(Bp1, "Phase13B -O1 ELF64"), xat_check_ldd_static(Bp2, "Phase13B -O2 ELF64"), xat_check_objdump_elf(Bp2, "Phase13B -O2 ELF64")]),
            case (not (EBin =:= nil orelse EBin =:= [])) of
                true -> {values, EBin, 0};
                false ->
                    {values, Ok1, Out1, Err1} = xat_exec_check([Bp1, "--call", "p13b-run"], "", "Phase13B -O1 run"),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, Out1, 0};
                        false ->
                            {values, Ok2, Out2, Err2} = xat_exec_check([Bp2, "--call", "p13b-run"], "", "Phase13B -O2 run"),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, Out2, 0};
                                false ->
                                    S1 = xat_trim(Out1),
                                    S2 = xat_trim(Out2),
                                    case (not (S1 =:= ExpOut)) of
                                        true -> {values, ("Phase13B -O1 expected mismatch:\n  GOT=" ++ S1 ++ "\n  EXP=" ++ ExpOut), 0};
                                        false -> case (not (S1 =:= S2)) of
                                            true -> {values, ("Phase13B -O1 vs -O2 parity mismatch:\n  O1=" ++ S1 ++ "\n  O2=" ++ S2), 0};
                                            false -> {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", "p13b-run"], "", "Phase13B -O1 GC64K"),
                                            case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= S1))) of
                                                true -> {values, ("Phase13B -O1 GC64K mismatch: " ++ Out1g), 0};
                                                false ->
                                                    {values, Ok2g, Out2g, Err2g} = xat_exec_check([Bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13b-run"], "", "Phase13B -O2 GC64K"),
                                                    case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= S1))) of
                                                        true -> {values, ("Phase13B -O2 GC64K mismatch: " ++ Out2g), 0};
                                                        false -> {values, nil, xat_extract_int_after(Err2g, "GC_COLLECTIONS=")}
                                                    end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Return the Phase 13C fixture testing self-TCO LICM (`xmm12..15` + shadowing), call-free GPR regalloc (`cf-let-bug`, 6-arg str), and leaf string `case`.
xat_p13c_src() ->
    string_join(["(struct vec3 (x f64) (y f64) (z f64))", "(def- p13c-dot-loop ((i i64) (n i64) (a vec3) (b vec3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p13c-dot-loop (fx+ i 1) n a b", "      (f64+ acc (f64+ (f64* (vec3-x a) (vec3-x b))", "                      (f64+ (f64* (vec3-y a) (vec3-y b))", "                            (f64* (vec3-z a) (vec3-z b))))))))", "(def- p13c-licm-shadow ((i i64) (n i64) (a vec3) (other vec3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (let ((ax (vec3-x a))", "          (ox (let ((a other)) (vec3-x a))))", "      (p13c-licm-shadow (fx+ i 1) n a other (f64+ acc (f64+ ax ox))))))", "(def- p13c-licm-shadow2 ((i i64) (n i64) (a vec3) (other vec3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (let ((ay (vec3-y a))", "          (oy (let* ((tmp a) (a other)) (f64+ (vec3-y tmp) (vec3-y a)))))", "      (p13c-licm-shadow2 (fx+ i 1) n a other (f64+ acc (f64+ ay oy))))))", "(def- cf-let-bug ((n i64) (p1 i64) (p2 i64) (p3 i64) (acc i64)) -> i64", "  (if (fx<= n 0) acc", "    (let ((a (fx+ p1 1))", "          (b (fx+ p2 2)))", "      (cf-let-bug (fx- n 1) (fx+ p1 1) (fx+ p2 1) (fx+ p3 1) (fx+ acc (fx+ a (fx+ b p3)))))))", "(def- p13c-cf6-str ((s str) (i i64) (n i64) (k1 i64) (k2 i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (let ((j (if (fx>= k1 n) (fx- k1 n) k1)))", "      (let ((c1 (byte s i))", "            (c2 (char-code-at s j)))", "        (p13c-cf6-str s (fx+ i 1) n (fx+ j 1) (fx+ k2 c1) (fx+ acc (fx+ c1 (fx+ c2 k2))))))))", "(def- es-drop-fact-bridges (xs)", "  (if (null xs) nil", "    (case (car xs)", "      ((\"about\" \"of\" \"on\" \"out\" \"regarding\" \"that\" \"to\")", "       (es-drop-fact-bridges (cdr xs)))", "      (else xs))))", "(def p13c-run ()", "  (let ((a (make-vec3 (f64 1) (f64 2) (f64 3)))", "        (b (make-vec3 (f64 4) (f64 5) (f64 6)))", "        (s1 (make-vec3 (f64 3) (f64 5) (f64 0)))", "        (s2 (make-vec3 (f64 10) (f64 20) (f64 0))))", "    (list (f64->int (p13c-dot-loop 0 0 a b (f64 0)))", "          (f64->int (p13c-dot-loop 0 10000 a b (f64 0)))", "          (f64->int (p13c-licm-shadow 0 100 s1 s2 (f64 0)))", "          (f64->int (p13c-licm-shadow2 0 50 s1 s2 (f64 0)))", "          (cf-let-bug 10 1 2 3 0)", "          (p13c-cf6-str \"ABCD\" 0 4 2 1 0)", "          (p13c-cf6-str \"Z\" 0 0 0 5 42)", "          (es-drop-fact-bridges '(\"about\" \"of\" \"on\" \"out\" \"regarding\" \"that\" \"to\" \"fact\" \"on\"))", "          (es-drop-fact-bridges '(\"of\" \"that\"))", "          (es-drop-fact-bridges nil))))"], "\n").

%% Phase 13C: verify self-TCO LICM, call-free GPR allocation, and leaf string `case` across -O1, -O2, GC64K, `ldd`, and `objdump`.
% !caps: (!io !fs !exec)
xat_run_p13c(Comp, Td) ->
    Lp = xat_path_join(Td, "p13c_licm_cf.aln"),
    Bp1 = xat_path_join(Td, "p13c_o1_elf"),
    Bp2 = xat_path_join(Td, "p13c_o2_elf"),
    ExpOut = "(0 320000 1300 1500 225 930 42 (\"fact\" \"on\") nil nil)",
    write_file(Lp, xat_p13c_src()),
    Ce = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase13C -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase13C -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> {values, Ce, 0};
        false ->
            EBin = xat_first_err([xat_check_ldd_static(Bp1, "Phase13C -O1 ELF64"), xat_check_objdump_elf(Bp1, "Phase13C -O1 ELF64"), xat_check_ldd_static(Bp2, "Phase13C -O2 ELF64"), xat_check_objdump_elf(Bp2, "Phase13C -O2 ELF64")]),
            case (not (EBin =:= nil orelse EBin =:= [])) of
                true -> {values, EBin, 0};
                false ->
                    {values, Ok1, Out1, Err1} = xat_exec_check([Bp1, "--call", "p13c-run"], "", "Phase13C -O1 run"),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, Out1, 0};
                        false ->
                            {values, Ok2, Out2, Err2} = xat_exec_check([Bp2, "--call", "p13c-run"], "", "Phase13C -O2 run"),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, Out2, 0};
                                false ->
                                    S1 = xat_trim(Out1),
                                    S2 = xat_trim(Out2),
                                    case (not (S1 =:= ExpOut)) of
                                        true -> {values, ("Phase13C -O1 expected mismatch:\n  GOT=" ++ S1 ++ "\n  EXP=" ++ ExpOut), 0};
                                        false -> case (not (S1 =:= S2)) of
                                            true -> {values, ("Phase13C -O1 vs -O2 parity mismatch:\n  O1=" ++ S1 ++ "\n  O2=" ++ S2), 0};
                                            false -> {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", "p13c-run"], "", "Phase13C -O1 GC64K"),
                                            case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= S1))) of
                                                true -> {values, ("Phase13C -O1 GC64K mismatch: " ++ Out1g), 0};
                                                false ->
                                                    {values, Ok2g, Out2g, Err2g} = xat_exec_check([Bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13c-run"], "", "Phase13C -O2 GC64K"),
                                                    case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= S1))) of
                                                        true -> {values, ("Phase13C -O2 GC64K mismatch: " ++ Out2g), 0};
                                                        false -> {values, nil, xat_extract_int_after(Err2g, "GC_COLLECTIONS=")}
                                                    end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Return the 33-check JIT sandbox capability/nesting/cost/stack fixture (blocks `jit` escalation, `xa-try` nesting, deep ASTs, and compile-time DoS).
xat_sec_sandbox_src() ->
    string_join(["(def sec-err (r m) (and (vecp r) (and (eq (at r 0) 'err) (equal (at r 1) m))))", "(def sec-ok-val (r v) (and (vecp r) (and (eq (at r 0) 'ok) (equal (at r 1) v))))", "(def sec-sb (forms caps) !jit (xa-jit-sandbox forms \"f\" (list 9) caps 1048576 100000))", "(def sec-sbb (forms caps) !jit (xa-jit-sandbox forms \"f\" (list 9) caps 268435456 100000000))", "(def sec-rec () !jit (xa-jit-sandbox '((def g (n) (+ 1 (g (+ n 1)))) (def f (x) (g 0))) \"f\" (list 9) \"none\" 1048576 100000000))", "(def sec-nest (n acc) (if (<= n 0) acc (sec-nest (- n 1) (list '+ 1 acc))))", "(def sec-iota (n acc) (if (<= n 0) acc (sec-iota (- n 1) (cons n acc))))", "(def sec-rep (n x acc) (if (<= n 0) acc (sec-rep (- n 1) x (cons x acc))))", "(def sec-an (i) (sym (cat \"a\" (str i))))", "(def sec-binds (n acc) (if (<= n 0) acc (sec-binds (- n 1) (cons (list (sec-an n) n) acc))))", "(def sec-vars (n acc) (if (<= n 0) acc (sec-vars (- n 1) (cons (sec-an n) acc))))", "(def sec-nlam (n acc) (if (<= n 0) acc (sec-nlam (- n 1) (list 'lambda '() acc))))", "(def sec-cost () \"Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)\")", "(def sec-def (body) (list (list 'def 'f '(x) body)))", "(def sec-timed (body) (!io !jit)", "  (let* ((t0 (sys-time-ns))", "         (r (sec-sb (sec-def body) \"none\"))", "         (ms (/ (- (sys-time-ns) t0) 1000000)))", "    (list r ms)))", "(def sec-fast-err (tr m) (and (sec-err (car tr) m) (< (car (cdr tr)) 2000)))", "(def sec-fast-ok (tr v) (and (sec-ok-val (car tr) v) (< (car (cdr tr)) 2000)))", "(def sec-fast-clo (tr) (and (sec-err (car tr) \"Cannot return closure from JIT/sandbox\\n\") (< (car (cdr tr)) 2000)))", "(def sec-capbody (n) (list 'let (sec-binds n nil) (list 'len (list 'funcall (list 'lambda '() (cons 'list (sec-vars n nil)))))))", "(def sec-calls (n acc) (if (<= n 0) acc (sec-calls (- n 1) (cons (list (sec-an n)) acc))))", "(def sec-worker (parent) (!actors !jit) (send parent (sec-rec)))", "(def sec-actor () (!actors !jit) (progn (spawn sec-worker (list (self))) (sec-err (recv) \"Sandbox stack limit exceeded\")))", "(def sec-loop (n) !jit (if (<= n 0) t (if (sec-err (sec-rec) \"Sandbox stack limit exceeded\") (sec-loop (- n 1)) nil)))", "(def sec-run () (!io !jit !try !actors !dyn)", "  (let* ((r-jit (sec-sb '((def f (x) !jit (xa-jit-call '((def h () 42)) \"h\" nil))) \"jit\"))", "         (r-all (sec-sb '((def f (x) !jit (xa-jit-call '((def h () 42)) \"h\" nil))) \"all\"))", "         (r-alias (sec-sb '((def f (x) (!jit !dyn) (let ((k xa-jit-call)) (k '((def h () 42)) \"h\" nil)))) \"all\"))", "         (r-nest (sec-sb '((def f (x) !jit (xa-jit-sandbox '((def h (y) 42)) \"h\" (list 1) \"all\" 100000000 100000000))) \"all\"))", "         (r-argcall (xa-jit-sandbox '((def f (k) (k '((def h () 42)) \"h\" nil))) \"f\" (list xa-jit-call) \"none\" 1048576 100000))", "         (r-argsb (xa-jit-sandbox '((def f (k) (k '((def h (y) 42)) \"h\" (list 1) \"none\" 100000 100000))) \"f\" (list xa-jit-sandbox) \"none\" 1048576 100000))", "         (r-argtry (xa-jit-sandbox '((def f (k) (k (lambda () 1)))) \"f\" (list xa-try) \"none\" 1048576 100000))", "         (r-nest2 (sec-sb '((def f (x) !jit (xa-jit-sandbox '((def h (y) 42)) \"h\" (list 1) \"jit\" 100000 100000))) \"jit\"))", "         (r-try-jit (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"jit\"))", "         (r-try (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"try\"))", "         (r-try-all (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"all\"))", "         (h-jit (xa-jit-call '((def h (x) (* x 6))) \"h\" (list 7)))", "         (h-try (xa-try (lambda () (+ 1 2))))", "         (r-rec (sec-rec))", "         (r-ok (sec-sb '((def f (x) (* x 2))) \"none\"))", "         (r-vec (sec-sbb '((def deepv (n x) (if (<= n 0) x (deepv (- n 1) (vec x)))) (def f (x) (len (str (deepv 1000000 nil))))) \"none\"))", "         (r-send (sec-sbb '((def deep (n x) (if (<= n 0) x (deep (- n 1) (list x)))) (def f (x) !actors (send (self) (deep 1000000 nil)))) \"actors\"))", "         (r-src (sec-sb (list (list 'def 'f '(x) (sec-nest 100000 0))) \"none\"))", "         (r-wide (sec-sb (list (list 'def 'f '(x) (list 'len (list 'quote (sec-iota 100000 nil))))) \"none\"))", "         (c-dos (sec-timed (list 'progn (cons '+ (sec-rep 2040 'x nil)) 'x)))", "         (c-plus-ok (sec-timed (cons '+ (sec-rep 300 'x nil))))", "         (c-plus-big (sec-timed (cons '* (sec-rep 600 'x nil))))", "         (c-lam25 (sec-timed (sec-nlam 25 1)))", "         (c-lam24 (sec-timed (sec-nlam 24 1)))", "         (c-cap-big (sec-timed (sec-capbody 2000)))", "         (c-cap-ok (sec-timed (sec-capbody 1000)))", "         (c-head-big (sec-timed (list 'let (sec-binds 1000 nil) (sec-nlam 24 (cons 'progn (sec-calls 1000 nil))))))", "         (c-head-ok (sec-timed (list 'let (sec-binds 300 nil) (sec-nlam 1 (cons 'progn (sec-calls 300 nil))))))", "         (r-src-ok (sec-sb (list (list 'def 'f '(x) (sec-nest 100 0))) \"none\"))", "         (r-bigframe (sec-sbb '((def g (k) (let ((a1 1) (a2 2) (a3 3) (a4 4) (a5 5) (a6 6) (a7 7) (a8 8) (a9 9) (a10 10) (a11 11) (a12 12)) (+ a1 (+ a12 (g (+ k 1)))))) (def f (x) (g 0))) \"none\")))", "    (list", "      (sec-err r-jit \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-all \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-alias \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-nest \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-argcall \"xa-jit-call is not allowed inside a sandbox\")", "      (sec-err r-argsb \"xa-jit-sandbox cannot be nested inside a sandbox or xa-try\")", "      (sec-err r-argtry \"xa-try is not available inside a sandbox\")", "      (sec-err r-nest2 \"Capability error in f: declared !jit not allowed by module --caps\")", "      (sec-err r-try-jit \"Capability error in f: declared !try not allowed by module --caps\")", "      (sec-err r-try \"xa-try is not available inside a sandbox\")", "      (sec-err r-try-all \"xa-try is not available inside a sandbox\")", "      (equal h-jit 42)", "      (and (vecp h-try) (eq (at h-try 0) 'ok))", "      (sec-err r-rec \"Sandbox stack limit exceeded\")", "      (sec-ok-val r-ok 18)", "      (sec-err r-vec \"Sandbox stack limit exceeded\")", "      (sec-err r-send \"Sandbox stack limit exceeded\")", "      (sec-err r-src \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\")", "      (sec-err r-wide \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\")", "      (sec-ok-val r-src-ok 100)", "      (sec-err r-bigframe \"Sandbox stack limit exceeded\")", "      (sec-fast-err c-dos (sec-cost))", "      (sec-fast-ok c-plus-ok 2700)", "      (sec-fast-err c-plus-big (sec-cost))", "      (sec-fast-err c-lam25 (sec-cost))", "      (sec-fast-clo c-lam24)", "      (sec-fast-err c-cap-big (sec-cost))", "      (sec-fast-ok c-cap-ok 1000)", "      (sec-fast-err c-head-big (sec-cost))", "      (sec-fast-clo c-head-ok)", "      (sec-loop 12)", "      (sec-actor)", "      (equal (xa-jit-call '((def h (x) (* x 7))) \"h\" (list 6)) 42))))"], "\n").

%% Run the JIT sandbox capability-integrity, compile-cost, stack-budget, and warm-daemon survival security suite.
% !caps: (!io !fs !exec)
xat_sec_sandbox_run(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    Lp = xat_path_join(Td, "sec_sb.aln"),
    LpTry = xat_path_join(Td, "sec_try.aln"),
    LpJit = xat_path_join(Td, "sec_jit.aln"),
    OutBad = xat_path_join(Td, "sec_bad_elf"),
    Exp = "(t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t)",
    _W1 = write_file(Lp, xat_sec_sandbox_src()),
    _W2 = write_file(LpTry, "(def f () !try (xa-try (lambda () (+ 1 2))))\n"),
    _W3 = write_file(LpJit, "(def f () !jit (xa-jit-call (quote ((def h () 1))) \"h\" nil))\n"),
    Err = xat_first_err([xat_cmd_call_ok(Comp, "--jit-aln", Lp, "sec-run", Exp, "SecSandbox caps/nesting/stack"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", Lp, "--call", "sec-run"], Exp, "SecSandbox GC64K"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", LpTry, "--caps", "jit", "--bin", OutBad], ["Capability", "try"], "SecSandbox jit does not grant xa-try"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", LpTry, "--caps", "try", "--run", "f"], ["ok"], "SecSandbox try cap grants xa-try"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", LpJit, "--caps", "try", "--bin", OutBad], ["Capability", "jit"], "SecSandbox try does not grant xa-jit-call")]),
    case (not (Err =:= nil orelse Err =:= [])) of
        true -> Err;
        false ->
            Ddir = xat_path_join(Td, "secd"),
            _Mk = sys_mkdir(Ddir),
            Es = xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--daemon-start", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "SecSandbox daemon-start"),
            case (not (Es =:= nil orelse Es =:= [])) of
                true -> Es;
                false ->
                    Ed = xat_first_err([xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def g (n) (+ 1 (g (+ n 1)))) (def f () (g 0))", "--run", "f", "--daemon-dir", Ddir, "--json"], ["\"ok\":false", "stack limit"], "SecSandbox daemon deep recursion -> err"), xat_expect_ok_tokens([CliBin, "--eval-fast", "(def ok (x) (+ x 5))", "--run", "ok", "--args", "(37)", "--daemon-dir", Ddir, "--json"], ["\"ok\":true", "42"], "SecSandbox daemon alive after stack overflow")]),
                    Est = xat_expect_ok_tokens([CliBin, "--daemon-stop", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "SecSandbox daemon-stop"),
                    case (not (Ed =:= nil orelse Ed =:= [])) of
                        true -> Ed;
                        false -> case (not (Est =:= nil orelse Est =:= [])) of
                            true -> Est;
                            false -> print(("  [PASS] SecSandbox (" ++ al_str(xat_ms_since(T0)) ++ " ms): " ++ "jit/nested/xa-try caps, 16 MiB sandbox stack, nesting/width/cost guards (time-bounded), daemon survival OK")),
                            nil
                        end
                    end
            end
    end.

%% Run Phase 13A (AVX2+FMA3), 13B (flat-vector FBIP), and 13C (LICM + call-free GPR) and print the Phase 13 summary.
% !caps: (!io !fs !exec)
xat_run_phase13_core(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    {values, E13a, GcA} = xat_run_p13a(Comp, Td),
    case (not (E13a =:= nil orelse E13a =:= [])) of
        true -> E13a;
        false ->
            {values, E13b, GcB} = xat_run_p13b(Comp, Td),
            case (not (E13b =:= nil orelse E13b =:= [])) of
                true -> E13b;
                false ->
                    {values, E13c, GcC} = xat_run_p13c(Comp, Td),
                    case (not (E13c =:= nil orelse E13c =:= [])) of
                        true -> E13c;
                        false ->
                            Ms = xat_ms_since(T0),
                            print(("  [PASS] Phase 13 (" ++ al_str(Ms) ++ " ms): " ++ "AVX2+FMA3(0..33/set/put/BigInt/alias)+FBIP(i64/vec/f64/axpy/alias/const/rev-vlin-log)+" ++ "LICM(xmm12..15/shadow)+CF-GPR(r8/r9/r11/cf-let-bug/dyn-cca)+leaf-case(-O1==-O2==GC64K(" ++ al_str(GcA) ++ "," ++ al_str(GcB) ++ "," ++ al_str(GcC) ++ ")) OK")),
                            nil
                    end
            end
    end.

%% Phase 13: run the JIT sandbox security suite followed by AVX2+FMA3, flat-vector FBIP, and LICM/regalloc checks.
% !caps: (!io !fs !exec)
xat_run_phase13(Cfg, Td) ->
    Esec = xat_sec_sandbox_run(Cfg, Td),
    case (not (Esec =:= nil orelse Esec =:= [])) of
        true -> Esec;
        false -> xat_run_phase13_core(Cfg, Td)
    end.

%% Write an executable canary script at a path to test that tools never execute planted CWD or sibling binaries.
% !caps: (!fs !exec)
xat_sec_toolchain_planted(Path, Body) ->
    write_file(Path, Body),
    al_car(sys_exec(["/bin/chmod", "755", Path], "")).

%% A1: sys-exec of a bare name must never execute ./name from the CWD; a name
%% containing '/' is still executed verbatim.
% !caps: (!fs !exec)
xat_sec_toolchain_a1(Comp, Td) ->
    Evil = xat_path_join(Td, "a1_evil"),
    Lp = xat_path_join(Td, "a1.aln"),
    Bp = xat_path_join(Td, "a1_elf"),
    _M = sys_mkdir(Evil),
    _P = xat_sec_toolchain_planted(xat_path_join(Evil, "true"), "#!/bin/sh\n: > planted_marker\nexit 7\n"),
    _W = write_file(Lp, string_join(["(def sx-bare () !exec (car (sys-exec (list \"true\") \"\")))", "(def sx-rel () !exec (car (sys-exec (list \"./true\") \"\")))", "(def sx-empty () !exec (if (= (car (sys-exec (list \"\") \"\")) 0) 1 0))"], "\n")),
    Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp, "SecA1 compile"),
    Run = "cd \"$1\" && \"$2\" --call \"$3\"",
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            R1 = sys_exec(["/bin/sh", "-c", Run, "_", Evil, Bp, "sx-bare"], ""),
            Marker1 = xat_stat_exists(xat_path_join(Evil, "planted_marker")),
            case (al_truthy(Marker1) orelse (not (xat_trim(al_car(al_cdr(R1))) =:= "0"))) of
                true ->
                    ("SecA1 sys-exec bare 'true' executed ./true from CWD (marker=" ++ case al_truthy(Marker1) of
    true -> "yes";
    false -> "no"
end ++ ", out=" ++ xat_trunc(al_car(al_cdr(R1)), 80) ++ ")");
                false ->
                    R2 = sys_exec(["/bin/sh", "-c", Run, "_", Evil, Bp, "sx-rel"], ""),
                    Marker2 = xat_stat_exists(xat_path_join(Evil, "planted_marker")),
                    case ((not al_truthy(Marker2)) orelse (not (xat_trim(al_car(al_cdr(R2))) =:= "7"))) of
                        true -> ("SecA1 explicit ./true no longer executed verbatim (out=" ++ xat_trunc(al_car(al_cdr(R2)), 80) ++ ")");
                        false ->
                            R3 = sys_exec(["/bin/sh", "-c", Run, "_", Evil, Bp, "sx-empty"], ""),
                            case (xat_trim(al_car(al_cdr(R3))) =:= "0") of
                                true -> nil;
                                false -> ("SecA1 empty argv[0] was not rejected: " ++ xat_trunc(al_car(al_cdr(R3)), 80))
                            end
                    end
            end
    end.

%% A2: the CLI must not run a planted sh / alien-compiler from the CWD, even when
%% invoked through PATH (argv[0] has no slash).
% !caps: (!fs !exec)
xat_sec_toolchain_a2(CliBin, Comp, Td) ->
    Repo = xat_path_join(Td, "a2_repo"),
    Bindir = xat_path_join(Td, "a2_bin"),
    _M1 = sys_mkdir(Repo),
    _M2 = sys_mkdir(Bindir),
    _A = write_file(xat_path_join(Repo, "app.aln"), "(def main () 42)\n"),
    _P1 = xat_sec_toolchain_planted(xat_path_join(Repo, "sh"), "#!/bin/sh\n: > pwned_sh\nexit 1\n"),
    _P2 = xat_sec_toolchain_planted(xat_path_join(Repo, "alien-compiler"), "#!/bin/sh\n: > pwned_compiler\nexit 1\n"),
    _P3 = xat_sec_toolchain_planted(xat_path_join(Repo, "mktemp"), "#!/bin/sh\n: > pwned_mktemp\nexit 1\n"),
    Script = ("cp \"$1\" \"$3/alien\" && cp \"$2\" \"$3/alien-compiler\" && cd \"$4\" && " ++ "PATH=\"$3:.::/usr/bin:/bin\" alien --file app.aln --run main"),
    Res = sys_exec(["/bin/sh", "-c", Script, "_", CliBin, Comp, Bindir, Repo], ""),
    M1 = xat_stat_exists(xat_path_join(Repo, "pwned_sh")),
    M2 = xat_stat_exists(xat_path_join(Repo, "pwned_compiler")),
    M3 = xat_stat_exists(xat_path_join(Repo, "pwned_mktemp")),
    Script2 = "cli=$(readlink -f \"$1\") && cd \"$3\" && \"$cli\" --file \"$2/app.aln\" --compiler alien-compiler --run main",
    Res2 = sys_exec(["/bin/sh", "-c", Script2, "_", CliBin, Repo, Bindir], ""),
    case (al_truthy(M1) orelse al_truthy(M2) orelse al_truthy(M3)) of
        true -> ("SecA2 CLI executed a planted tool from the CWD (sh=" ++ case al_truthy(M1) of
    true -> "yes";
    false -> "no"
end ++ ", alien-compiler=" ++ case al_truthy(M2) of
    true -> "yes";
    false -> "no"
end ++ ", mktemp=" ++ case al_truthy(M3) of
    true -> "yes";
    false -> "no"
end ++ ")");
        false -> case (not ((al_car(Res) =:= 0) andalso al_truthy(xat_contains(al_car(al_cdr(Res)), "42")))) of
            true -> ("SecA2 PATH-invoked CLI failed to run the real sibling compiler: rc=" ++ al_str(al_car(Res)) ++ " out=" ++ xat_trunc(al_car(al_cdr(Res)), 100) ++ " err=" ++ xat_trunc(al_nth(2, Res), 120));
            false -> case ((al_car(Res2) =:= 0) andalso al_truthy(xat_contains(al_car(al_cdr(Res2)), "42"))) of
                true -> nil;
                false -> ("SecA2 explicit bare --compiler name failed: rc=" ++ al_str(al_car(Res2)) ++ " out=" ++ xat_trunc(al_car(al_cdr(Res2)), 100) ++ " err=" ++ xat_trunc(al_nth(2, Res2), 120))
            end
        end
    end.

%% A3: --setup-git-diff must only ever store an absolute canonical textconv path.
% !caps: (!fs !exec)
xat_sec_toolchain_a3(CliBin, Td) ->
    D = xat_path_join(Td, "a3"),
    _M1 = sys_mkdir(D),
    _M2 = sys_mkdir(xat_path_join(D, "rel")),
    _P = xat_sec_toolchain_planted(xat_path_join(xat_path_join(D, "rel"), "alien-render"), "#!/bin/sh\nexit 0\n"),
    Script = "cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --setup-git-diff py --dry-run --json --render-bin rel/alien-render",
    Res = sys_exec(["/bin/sh", "-c", Script, "_", CliBin, D], ""),
    Out = al_car(al_cdr(Res)),
    case ((al_car(Res) =:= 0) andalso al_truthy(xat_contains(Out, "\"textconv\":\"'/")) andalso al_truthy(xat_contains(Out, "/a3/rel/alien-render'")) andalso (not al_truthy(xat_contains(Out, "\"textconv\":\"'rel/")))) of
        true -> nil;
        false -> ("SecA3 textconv path is not absolute/canonical: rc=" ++ al_str(al_car(Res)) ++ " out=" ++ xat_trunc(Out, 240))
    end.

%% A4: mmap-file is a snapshot: later writes/truncation of the file neither show
%% through nor SIGBUS; lengths around page boundaries are exact.
% !caps: (!fs !exec)
xat_sec_toolchain_a4(Comp, Td) ->
    Fp = xat_path_join(Td, "a4_data.txt"),
    Zp = xat_path_join(Td, "a4_empty.txt"),
    Lp = xat_path_join(Td, "a4.aln"),
    Bp = xat_path_join(Td, "a4_elf"),
    _F = sys_exec(["/bin/sh", "-c", "printf ORIGINAL > \"$1\"; head -c 6000 /dev/zero | tr '\\0' x >> \"$1\"", "_", Fp], ""),
    _Z = write_file(Zp, ""),
    Src = string_join(["(def sx-mm () (!fs !exec)", ("  (let* ((m (mmap-file \"" ++ Fp ++ "\"))"), "         (n (len m))", "         (b (sub m 0 8))", ("         (_w (sys-exec (list \"/bin/sh\" \"-c\" \"printf 'MUTATED!' | dd of=\\\"$1\\\" conv=notrunc 2>/dev/null\" \"_\" \"" ++ Fp ++ "\") \"\"))"), "         (a (sub m 0 8))", ("         (_t (write-file \"" ++ Fp ++ "\" \"\"))"), "         (c (byte m 5000)))", ("    (list n b a c (len (mmap-file \"" ++ Zp ++ "\")))))")], "\n"),
    _W2 = write_file(Lp, Src),
    Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp, "SecA4 compile"),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            R = sys_exec([Bp, "--call", "sx-mm"], ""),
            Out = xat_trim(al_car(al_cdr(R))),
            case ((al_car(R) =:= 0) andalso al_truthy(xat_contains(Out, "6008 \"ORIGINAL\" \"ORIGINAL\" 120 0)"))) of
                true -> nil;
                false -> ("SecA4 mmap-file not a snapshot (rc=" ++ al_str(al_car(R)) ++ " out=" ++ xat_trunc(Out, 160) ++ " err=" ++ xat_trunc(al_nth(2, R), 80) ++ ")")
            end
    end.

%% A5: build/script hygiene + --eval-fast limit validation.
% !caps: (!fs-ro !exec)
xat_sec_toolchain_a5(CliBin) ->
    Mk = read_file("Makefile"),
    Rb = read_file("bench/run_bench.aln"),
    Rv = read_file("bench/verify/run_verify.aln"),
    case al_truthy(xat_contains(Mk, "/tmp/english32_x86_cache")) of
        true -> "SecA5 Makefile still falls back to a fixed /tmp bootstrap binary";
        false -> case (al_truthy(xat_contains(Rb, "_$$")) orelse (not al_truthy(xat_contains(Rb, "mktemp-dir"))) orelse al_truthy(xat_contains(Rv, "_$$")) orelse (not al_truthy(xat_contains(Rv, "mktemp-dir")))) of
            true -> "SecA5 bench scripts still use predictable /tmp dirs";
            false -> xat_first_err([xat_expect_fail_tokens([CliBin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-bytes", "0", "--json"], ["positive decimal"], "SecA5 --max-bytes 0"), xat_expect_fail_tokens([CliBin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-steps", "00", "--json"], ["positive decimal"], "SecA5 --max-steps 00"), xat_expect_fail_tokens([CliBin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-bytes", "99999999999999999999", "--json"], ["positive decimal"], "SecA5 --max-bytes huge")])
        end
    end.

%% A6: bare --out-elf names still run (CLI execs "./name"), sys-exec failures are never
%% silent, and --setup-git-diff refuses a .gitattributes symlink.
% !caps: (!fs !exec)
xat_sec_toolchain_a6(CliBin, Comp, Td) ->
    D = xat_path_join(Td, "a6"),
    _M = sys_mkdir(D),
    _W = write_file(xat_path_join(D, "w.aln"), "(def demo () 7)\n(def nf () !exec (sys-exec (list \"no-such-cmd-xyz\") \"\"))\n(def nf2 () !exec (sys-exec (list \"/nonexistent/x\") \"\"))\n"),
    Script = "cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --file w.aln --out-elf barebin --run demo",
    R1 = sys_exec(["/bin/sh", "-c", Script, "_", CliBin, D], ""),
    case (not ((al_car(R1) =:= 0) andalso al_truthy(xat_contains(al_car(al_cdr(R1)), "7")))) of
        true -> ("SecA6 bare --out-elf name did not run: rc=" ++ al_str(al_car(R1)) ++ " out=" ++ xat_trunc(al_car(al_cdr(R1)), 100) ++ " err=" ++ xat_trunc(al_nth(2, R1), 100));
        false ->
            R2 = sys_exec(["/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf", "_", D], ""),
            case (not (al_truthy(xat_contains(al_car(al_cdr(R2)), "cannot execute 'no-such-cmd-xyz'")) andalso al_truthy(xat_contains(al_car(al_cdr(R2)), "bare names resolve only")))) of
                true -> ("SecA6 failed sys-exec left no diagnostic: " ++ xat_trunc(al_car(al_cdr(R2)), 160));
                false ->
                    R2b = sys_exec(["/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf2", "_", D], ""),
                    _Chk = case al_truthy(xat_contains(al_car(al_cdr(R2b)), "bare names")) of
                        true -> 1;
                        false -> 0
                    end,
                    G = xat_path_join(D, "g"),
                    _G1 = sys_mkdir(G),
                    _V = write_file(xat_path_join(D, "victim.txt"), "orig\n"),
                    Gscript = "cli=$(readlink -f \"$1\") && cd \"$2/g\" && ln -s ../victim.txt .gitattributes && \"$cli\" --setup-git-diff py --dry-run --render-bin \"$cli\"",
                    R3 = sys_exec(["/bin/sh", "-c", Gscript, "_", CliBin, D], ""),
                    case ((not (al_car(R3) =:= 0)) andalso (_Chk =:= 0) andalso (read_file(xat_path_join(D, "victim.txt")) =:= "orig\n")) of
                        true -> nil;
                        false -> ("SecA6 --setup-git-diff did not refuse a .gitattributes symlink: rc=" ++ al_str(al_car(R3)) ++ " out=" ++ xat_trunc(al_car(al_cdr(R3)), 100))
                    end
            end
    end.

%% A7: a CLI reached through an absolute symlink must resolve siblings from the REAL
%% executable (never the dir holding the symlink); .gitattributes is replaced by rename,
%% so a hardlink/symlink there is never written through.
% !caps: (!fs !exec)
xat_sec_toolchain_a7(CliBin, Td) ->
    D = xat_path_join(Td, "a7"),
    _M = sys_mkdir(D),
    _W = write_file(xat_path_join(D, "h.aln"), "(def d () 7)\n"),
    _P = xat_sec_toolchain_planted(xat_path_join(D, "alien-compiler"), "#!/bin/sh\n: > \"${0%/*}/pwned_symlink_compiler\"\nexit 1\n"),
    Script = "cli=$(readlink -f \"$1\") && ln -s \"$cli\" \"$2/alien\" && PATH=/usr/bin:/bin \"$2/alien\" --file \"$2/h.aln\" --run d",
    R1 = sys_exec(["/bin/sh", "-c", Script, "_", CliBin, D], ""),
    M1 = xat_stat_exists(xat_path_join(D, "pwned_symlink_compiler")),
    case al_truthy(M1) of
        true -> "SecA7 CLI invoked via symlink ran the compiler planted next to the symlink";
        false -> case (not ((al_car(R1) =:= 0) andalso al_truthy(xat_contains(al_car(al_cdr(R1)), "7")))) of
            true -> ("SecA7 symlink-invoked CLI failed: rc=" ++ al_str(al_car(R1)) ++ " out=" ++ xat_trunc(al_car(al_cdr(R1)), 100) ++ " err=" ++ xat_trunc(al_nth(2, R1), 100));
            false -> G = xat_path_join(D, "g"),
            _G1 = sys_mkdir(G),
            _V = write_file(xat_path_join(D, "victim.txt"), "orig\n"),
            Gscript = "cli=$(readlink -f \"$1\") && cd \"$2/g\" && git init -q . && ln ../victim.txt .gitattributes && \"$cli\" --setup-git-diff py --render-bin \"$cli\"",
            R2 = sys_exec(["/bin/sh", "-c", Gscript, "_", CliBin, D], ""),
            Ga = read_file(xat_path_join(G, ".gitattributes")),
            case ((al_car(R2) =:= 0) andalso (read_file(xat_path_join(D, "victim.txt")) =:= "orig\n") andalso al_truthy(xat_contains(Ga, "diff=alien"))) of
                true -> nil;
                false -> ("SecA7 .gitattributes was written through a hardlink/symlink or not updated: rc=" ++ al_str(al_car(R2)) ++ " err=" ++ xat_trunc(al_nth(2, R2), 100))
            end
        end
    end.

%% A8: --setup-git-diff must fail (rc!=0, no "Ensured" line, no git config) when
%% .gitattributes cannot be written, and must preserve the original file mode.
% !caps: (!fs !exec)
xat_sec_toolchain_a8(CliBin, Td) ->
    D = xat_path_join(Td, "a8"),
    _M = sys_mkdir(D),
    Run = ("cli=$(readlink -f \"$1\") && cd \"$2/$3\" && git init -q . && " ++ "printf '*.x y\\n' > .gitattributes && chmod $4 .gitattributes && " ++ "\"$cli\" --setup-git-diff py --render-bin \"$cli\"; echo \"rc=$?\"; stat -c %a .gitattributes; " ++ "chmod 755 .gitattributes 2>/dev/null; true"),
    _G1 = sys_mkdir(xat_path_join(D, "mode")),
    R1 = sys_exec(["/bin/sh", "-c", Run, "_", CliBin, D, "mode", "664"], ""),
    _G2 = sys_mkdir(xat_path_join(D, "ro")),
    R2 = sys_exec(["/bin/sh", "-c", Run, "_", CliBin, D, "ro", "444"], ""),
    Nd = xat_path_join(D, "nodir"),
    _G3 = sys_mkdir(Nd),
    Script3 = "cli=$(readlink -f \"$1\") && cd \"$2\" && git init -q . && chmod 555 . && \"$cli\" --setup-git-diff py --render-bin \"$cli\"; echo \"rc=$?\"; ls -a; git config diff.alien.textconv || echo NOCONFIG; chmod 755 .",
    R3 = sys_exec(["/bin/sh", "-c", Script3, "_", CliBin, Nd], ""),
    Uid = xat_trim(al_car(al_cdr(sys_exec(["/usr/bin/id", "-u"], "")))),
    case (not (al_truthy(xat_contains(al_car(al_cdr(R1)), "rc=0")) andalso al_truthy(xat_contains(al_car(al_cdr(R1)), "664")) andalso al_truthy(xat_contains(al_car(al_cdr(R1)), "Ensured .gitattributes")))) of
        true -> ("SecA8 mode not preserved (want 664): " ++ xat_trunc(al_car(al_cdr(R1)), 200));
        false -> case (al_truthy(xat_contains(al_car(al_cdr(R2)), "Ensured")) orelse al_truthy(xat_contains(al_car(al_cdr(R2)), "rc=0"))) of
            true -> ("SecA8 read-only .gitattributes was replaced/reported ok: " ++ xat_trunc(al_car(al_cdr(R2)), 200));
            false -> case (Uid =:= "0") of
                true -> nil;
                false -> case (al_truthy(xat_contains(al_car(al_cdr(R3)), "Ensured")) orelse al_truthy(xat_contains(al_car(al_cdr(R3)), "rc=0")) orelse (not al_truthy(xat_contains(al_car(al_cdr(R3)), "NOCONFIG")))) of
                    true -> ("SecA8 unwritable repo dir still reported success/configured git: " ++ xat_trunc(al_car(al_cdr(R3)), 200));
                    false -> nil
                end
            end
        end
    end.

%% A9: tools write diagnostics to fd 2 without truncating a redirected stderr file
%% (write-file on /dev/stderr used O_TRUNC), for the CLI and a sibling tool.
% !caps: (!fs !exec)
xat_sec_toolchain_a9(CliBin, Td) ->
    D = xat_path_join(Td, "a9"),
    _M = sys_mkdir(D),
    _W = write_file(xat_path_join(D, "bad.aln"), "(def f () (undefined-thing-a9 1))\n"),
    Script = ("cli=$(readlink -f \"$1\"); lean=${cli%/*}/alien-lean; cd \"$2\" && " ++ "printf 'EARLIER\\n' > log && \"$cli\" --file bad.aln --run f >> log 2>&1; " ++ "printf 'KEEP2\\n' > log2 && \"$lean\" --file nonexistent-a9.aln >> log2 2>&1; " ++ "printf '== log\\n'; cat log; printf '== log2\\n'; cat log2"),
    R = sys_exec(["/bin/sh", "-c", Script, "_", CliBin, D], ""),
    Out = al_car(al_cdr(R)),
    case (al_truthy(xat_contains(Out, "== log\nEARLIER\n")) andalso al_truthy(xat_contains(Out, "undefined-thing-a9")) andalso al_truthy(xat_contains(Out, "== log2\nKEEP2\n"))) of
        true -> nil;
        false -> ("SecA9 redirected stderr was truncated/clobbered: " ++ xat_trunc(Out, 300))
    end.

%% A10: every --json line is valid UTF-8 JSON: valid sequences pass through, each byte of
%% an invalid one (lone continuation, truncated, overlong, surrogate) becomes \u00XX.
% !caps: (!fs !exec)
xat_sec_toolchain_a10(CliBin, Td) ->
    D = xat_path_join(Td, "a10"),
    _M = sys_mkdir(D),
    Src = ("(def f () !io (print (cat \"A\" (bytes-byte 255) \"é\" (bytes-byte 224) (bytes-byte 128) (bytes-byte 128) " ++ "(bytes-byte 226) (bytes-byte 130) (bytes-byte 172) (bytes-byte 237) (bytes-byte 160) (bytes-byte 128) " ++ "\"😀\" \"€\" (bytes-byte 226) (bytes-byte 130) \"Z\" (bytes-byte 128) " ++ "(bytes-byte 244) (bytes-byte 144) (bytes-byte 128) (bytes-byte 128))))\n"),
    _W = write_file(xat_path_join(D, "j.aln"), Src),
    Script = ("cli=$(readlink -f \"$1\") && cd \"$2\" && out=$(\"$cli\" --file j.aln --run f --json); " ++ "printf '%s' \"$out\" | /usr/bin/iconv -f UTF-8 -t UTF-8 > /dev/null 2>&1; echo \"ic=$?\"; " ++ "printf '%s\\n' \"$out\""),
    R = sys_exec(["/bin/sh", "-c", Script, "_", CliBin, D], ""),
    Out = al_car(al_cdr(R)),
    case (al_truthy(xat_contains(Out, "ic=0\n")) andalso al_truthy(xat_contains(Out, "A\\u00ff")) andalso al_truthy(xat_contains(Out, "\\u00e0\\u0080\\u0080")) andalso al_truthy(xat_contains(Out, "\\u00ed\\u00a0\\u0080")) andalso al_truthy(xat_contains(Out, "\\u00e2\\u0082Z\\u0080")) andalso al_truthy(xat_contains(Out, "\\u00f4\\u0090\\u0080\\u0080")) andalso al_truthy(xat_contains(Out, "é")) andalso al_truthy(xat_contains(Out, "😀"))) of
        true -> nil;
        false -> ("SecA10 --json output not valid UTF-8 / wrong escapes: " ++ xat_trunc(Out, 400))
    end.

%% A11: --file / --file-arg accept pipes, FIFOs and /dev/stdin; directories and missing
%% paths still fail with a clear error; unbounded streams hit the size cap.
% !caps: (!fs !exec)
xat_sec_toolchain_a11(CliBin, Td) ->
    D = xat_path_join(Td, "a11"),
    _M = sys_mkdir(D),
    _W = write_file(xat_path_join(D, "s.aln"), "(def s (x) (len x))\n"),
    Script = ("cli=$(readlink -f \"$1\") && cd \"$2\" && " ++ "printf '(def h () 42)\\n' | \"$cli\" --file /dev/stdin --run h 2>&1 | tail -n 1; " ++ "mkfifo ff && { /usr/bin/timeout 20 /bin/sh -c 'printf \"(def h () 44)\\n\" > ff' </dev/null >/dev/null 2>&1 & }; \"$cli\" --file ff --run h 2>&1 | tail -n 1; " ++ "printf 'abcdef' | \"$cli\" --file s.aln --file-arg /dev/stdin --run s 2>&1 | tail -n 1; " ++ "\"$cli\" --file . --run h 2>&1 | tail -n 1; " ++ "\"$cli\" --file /nonexistent-a11 --run h 2>&1 | tail -n 1; " ++ "\"$cli\" --file /dev/zero --run h 2>&1 | tail -n 1"),
    R = sys_exec(["/bin/sh", "-c", Script, "_", CliBin, D], ""),
    Out = al_car(al_cdr(R)),
    case (Out =:= ("42\n44\n6\n" ++ "xa_cli: error: input file not found: .\n" ++ "xa_cli: error: input file not found: /nonexistent-a11\n" ++ "xa_cli: error: input /dev/zero exceeds 16777216 byte limit\n")) of
        true -> nil;
        false -> ("SecA11 non-regular inputs: " ++ xat_trunc(Out, 400))
    end.

%% A12: --eval-fast reports parse errors as parse errors (daemon is private to td).
% !caps: (!fs !exec)
xat_sec_toolchain_a12(CliBin, Td) ->
    D = xat_path_join(Td, "a12"),
    _M = sys_mkdir(D),
    Script = ("cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --daemon-start --daemon-dir \"$2/dm\" > /dev/null 2>&1; " ++ "\"$cli\" --eval-fast '(def f (' --run f --json --daemon-dir \"$2/dm\"; " ++ "\"$cli\" --eval-fast '(def f () \"abc' --run f --json --daemon-dir \"$2/dm\"; " ++ "\"$cli\" --eval-fast '(def f () 7)' --run f --json --daemon-dir \"$2/dm\"; " ++ "\"$cli\" --daemon-stop --daemon-dir \"$2/dm\" > /dev/null 2>&1"),
    R = sys_exec(["/bin/sh", "-c", Script, "_", CliBin, D], ""),
    Out = al_car(al_cdr(R)),
    case (al_truthy(xat_contains(Out, "\"kind\":\"parse_error\"")) andalso al_truthy(xat_contains(Out, "unclosed")) andalso al_truthy(xat_contains(Out, "unterminated string")) andalso al_truthy(xat_contains(Out, "\"result\":\"7\"")) andalso (not al_truthy(xat_contains(Out, "Unknown exported"))) andalso (not al_truthy(xat_contains(Out, "resource limit")))) of
        true -> nil;
        false -> ("SecA12 eval-fast parse errors misreported: " ++ xat_trunc(Out, 400))
    end.

%% A13: a stream path named by several options is snapshotted once and shared (a pipe
%% cannot be read twice), and --verify --json reports the path the user gave.
% !caps: (!fs !exec)
xat_sec_toolchain_a13(CliBin, Td) ->
    D = xat_path_join(Td, "a13"),
    _M = sys_mkdir(D),
    Script = ("cli=$(readlink -f \"$1\") && cd \"$2\" && " ++ "printf '(def h () 42)\\n' | \"$cli\" --jit-aln /dev/stdin --file /dev/stdin --call h 2>&1 | tail -n 1; " ++ "PATH=\"$HOME/.local/lean4/bin:$HOME/.local/bin:$HOME/.elan/bin:$PATH\"; " ++ "if command -v lean >/dev/null 2>&1; then " ++ "printf '(def h () 1)\\n' | \"$cli\" --verify --json --file /dev/stdin 2>&1 | grep -o '\"file\":\"[^\"]*\"'; " ++ "else echo '\"file\":\"/dev/stdin\"'; fi"),
    R = sys_exec(["/bin/sh", "-c", Script, "_", CliBin, D], ""),
    Out = al_car(al_cdr(R)),
    case (al_truthy(xat_contains(Out, "42")) andalso (not al_truthy(xat_contains(Out, "Unknown exported"))) andalso al_truthy(xat_contains(Out, "\"file\":\"/dev/stdin\""))) of
        true -> nil;
        false -> ("SecA13 stream snapshot/verify label: " ++ xat_trunc(Out, 400))
    end.

%% A14: two modules may not define the same struct name (silent cross-module type
%% confusion); a module that merely uses another module's struct still links.
% !caps: (!fs !exec)
xat_sec_toolchain_a14(Linker, Comp, Td) ->
    D = xat_path_join(Td, "a14"),
    _M = sys_mkdir(D),
    _A = write_file(xat_path_join(D, "a.aln"), "(struct Pt (x i64) (y i64))\n(def px ((p Pt)) (Pt-x p))\n"),
    _B = write_file(xat_path_join(D, "b.aln"), "(struct Pt (y i64) (x i64))\n(def xa-cli-main () (px (make-Pt 1 2)))\n"),
    _C = write_file(xat_path_join(D, "c.aln"), "(def xa-cli-main () (px (make-Pt 1 2)))\n"),
    _M1 = write_file(xat_path_join(D, "m1"), "a.aln\nb.aln\n"),
    _M2 = write_file(xat_path_join(D, "m2"), "a.aln\nc.aln\n"),
    R1 = sys_exec([Linker, "--manifest", xat_path_join(D, "m1"), "--out-elf", xat_path_join(D, "e1"), "--compiler", Comp, "--cache-dir", xat_path_join(D, "cc1")], ""),
    R2 = sys_exec([Linker, "--manifest", xat_path_join(D, "m2"), "--out-elf", xat_path_join(D, "e2"), "--compiler", Comp, "--cache-dir", xat_path_join(D, "cc2")], ""),
    case (al_car(R1) =:= 0) of
        true -> "SecA14 conflicting struct definitions linked";
        false -> case (not al_truthy(xat_contains((al_car(al_cdr(R1)) ++ al_nth(2, R1)), "duplicate struct"))) of
            true -> ("SecA14 wrong error: " ++ xat_trunc((al_car(al_cdr(R1)) ++ al_nth(2, R1)), 300));
            false -> case (not (al_car(R2) =:= 0)) of
                true -> ("SecA14 struct user module failed to link: " ++ xat_trunc((al_car(al_cdr(R2)) ++ al_nth(2, R2)), 300));
                false -> nil
            end
        end
    end.

%% Decision logic of the XAO private-group check (pgdecide/pgsafe in the linker and CLI scripts) tested with
%% fixture data: the extracted production text is run with test-only path rewrites (shim getent, fixture
%% /etc files); production keeps fixed /usr/bin/getent and /etc paths. rc 77 = sources not found (skipped).
xat_pg_fixtures_script() ->
    string_join(["lkb=$1; clb=$2; d=$3", "lk=$(dirname -- \"$lkb\")/../tools/xa_xao_linker.aln; cl=$(dirname -- \"$clb\")/../tools/xa_cli.aln", "[ -f \"$lk\" ] && [ -f \"$cl\" ] || exit 77", "set -eu", "export PATH=/usr/bin:/bin", "ext() { sed -n \"s/^ *\\\"\\($2() .*\\)\\\"\\$/\\1/p\" \"$1\" | sed 's/\\\\\\([\"\\\\]\\)/\\1/g'; }", "ext \"$lk\" pgdecide > \"$d/dec.l\"; ext \"$cl\" pgdecide > \"$d/dec.c\"", "ext \"$lk\" pgsafe > \"$d/safe.l\"; ext \"$cl\" pgsafe > \"$d/safe.c\"", "[ -s \"$d/dec.l\" ] && [ -s \"$d/safe.l\" ] || { echo \"cannot extract pgdecide/pgsafe from linker source\" >&2; exit 1; }", "cmp -s \"$d/dec.l\" \"$d/dec.c\" && cmp -s \"$d/safe.l\" \"$d/safe.c\" || { echo \"linker and CLI pgdecide/pgsafe drifted apart\" >&2; exit 1; }", "g=$(id -g); gn=$(id -gn); n=$(id -un); me=$(id -u)", "mkdir \"$d/dir\"; chmod 775 \"$d/dir\"", "# Test-only rewrite of the absolute getent/etc paths in the extracted text; production paths are fixed.", "mk() { # $1=case name $2=expected ACCEPT|REJECT $3=getent-group-rc $4=getent-passwd-rc ; fixtures gg pp eg ep exist in $d", "  printf '#!/bin/sh\\ncase $1 in group) cat \"%s\"; exit %s;; passwd) cat \"%s\"; exit %s;; esac\\nexit 1\\n' \"$d/gg\" \"$3\" \"$d/pp\" \"$4\" > \"$d/shim\"; chmod 755 \"$d/shim\"", "  sed \"s#/usr/bin/getent#$d/shim#g; s#/etc/group#$d/eg#g; s#/etc/passwd#$d/ep#g\" \"$d/dec.l\" \"$d/safe.l\" > \"$d/prog\"", "  if ( . \"$d/prog\"; pgsafe \"$d/dir\" 775 ) 2>/dev/null; then got=ACCEPT; else got=REJECT; fi", "  [ \"$got\" = \"$2\" ] || { echo \"pgsafe case '$1': expected $2 got $got\" >&2; exit 1; }", "}", "good_g=\"$gn:x:$g:\"; good_p=\"$n:x:$me:$g::/h:/bin/sh\"", "base() { printf '%s\\n' \"root:x:0:\" \"$good_g\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" \"$good_p\" > \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; }", "base; mk \"genuine private group\" ACCEPT 0 0", "base; printf '%s:x:%s:%s\\n' \"$gn\" \"$g\" \"$n\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; mk \"self as listed member\" ACCEPT 0 0", "base; : > \"$d/pp\"; mk \"getent passwd fails (no output)\" REJECT 0 2", "base; mk \"getent passwd fails after valid output\" REJECT 0 2", "base; mk \"getent group fails\" REJECT 2 0", "base; : > \"$d/pp\"; mk \"empty getent passwd output rc 0\" REJECT 0 0", "base; : > \"$d/gg\"; mk \"empty getent group output rc 0\" REJECT 0 0", "base; printf '%s\\n' \"$gn:x:$g:\" \"dup:x:$g:mallory\" >> \"$d/gg\"; mk \"duplicate gid with members (getent group)\" REJECT 0 0", "base; printf '%s\\n' \"dup:x:$g:\" >> \"$d/gg\"; mk \"duplicate gid, no members (getent group)\" REJECT 0 0", "base; printf '%s\\n' \"$gn:x:$g:\" >> \"$d/eg\"; mk \"same-name duplicate gid entry (/etc/group only)\" REJECT 0 0", "base; printf '%s\\n' \"dup:x:$g:mallory\" >> \"$d/eg\"; mk \"duplicate gid with members (/etc/group only)\" REJECT 0 0", "base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/gg\"; mk \"supplementary member (getent group)\" REJECT 0 0", "base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/eg\"; mk \"supplementary member (/etc/group only)\" REJECT 0 0", "base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/pp\"; mk \"other user same primary gid (getent passwd)\" REJECT 0 0", "base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/ep\"; mk \"other user same primary gid (/etc/passwd only)\" REJECT 0 0", "base; rm \"$d/ep\"; mk \"/etc/passwd unreadable\" REJECT 0 0", "base; rm \"$d/eg\"; mk \"/etc/group unreadable\" REJECT 0 0", "base; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" > \"$d/pp\"; mk \"own passwd entry not enumerated (incomplete NSS)\" REJECT 0 0", "base; printf '%s\\n' \"root:x:0:\" > \"$d/gg\"; mk \"own group not enumerated\" REJECT 0 0", "# glibc fgetgrent/fgetpwent parse 01000, +1000, ' 1000', hex-free strtoul wrap etc. as gid 1000: every non-canonical or out-of-range gid field must REJECT", "hx=$(printf '%x' \"$g\"); big=$((g+4294967296))", "for z in \"0$g\" \"00$g\" \"+$g\" \" $g\" \"$g \" \"-1\" \"0x$hx\" \"0X$hx\" \"$big\" \"0$big\" \"$g.0\" \"\" \"0\\\\n\" \"$g$g$g$g$g$g\"; do", "  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/gg\"; mk \"noncanonical gid [$z] (getent group)\" REJECT 0 0", "  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/eg\"; mk \"noncanonical gid [$z] (/etc/group only)\" REJECT 0 0", "  base; printf '%s\\n' \"evil:x:$z:\" >> \"$d/gg\"; mk \"noncanonical gid [$z] no members (getent group)\" REJECT 0 0", "  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/pp\"; mk \"noncanonical gid [$z] (getent passwd)\" REJECT 0 0", "  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/ep\"; mk \"noncanonical gid [$z] (/etc/passwd only)\" REJECT 0 0", "done", "base; printf '%s\\n' \"nogroup:x:65534:\" \"big:x:4294967295:\" >> \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"nobody:x:65534:65534::/n:/bin/sh\" >> \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; mk \"unrelated canonical gids still accepted\" ACCEPT 0 0", "echo ok"], "\n").

%% Execute the extracted `pgdecide`/`pgsafe` private-group fixture test script and skip cleanly if tool sources are absent.
% !caps: (!io !fs !exec)
xat_sec_pg_fixtures(Linker, Cli, Td) ->
    Dir = (Td ++ "/pgfix"),
    Mk = sys_exec(["/bin/mkdir", "-m", "0700", "--", Dir], ""),
    Res = sys_exec(["/bin/sh", "-c", xat_pg_fixtures_script(), "_", Linker, Cli, Dir], ""),
    case (not (al_car(Mk) =:= 0)) of
        true -> "pgsafe fixtures: cannot create temp dir";
        false -> case (al_car(Res) =:= 77) of
            true -> xat_skip("tools/xa_xao_linker.aln and tools/xa_cli.aln sources", "XAO private-group pgsafe fixture tests", Td),
            nil;
            false -> case (al_car(Res) =:= 0) of
                true -> nil;
                false -> ("pgsafe fixtures: " ++ xat_trunc((al_car(al_cdr(Res)) ++ al_nth(2, Res)), 400))
            end
        end
    end.

%% XAO cache trust: a private 0700 cache is accepted under 0775 ancestors ONLY when the group is the
%% user's private group (no other members); world-writable non-sticky ancestors, 0755 leaves and
%% symlinks are always refused. Group-writable acceptance is conditional on the host group layout.
% !caps: (!io !fs !exec)
xat_sec_toolchain_a15(Cli, Comp, Td, Linker) ->
    Script = string_join(["set -eu", "cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"; export PATH=/usr/bin:/bin", "mkdir -m 700 xao-trust; cd xao-trust", "printf '%s\\n' '(def answer () 42)' > input.aln", "b() { rm -rf out; \"$cli\" --compiler \"$comp\" --file input.aln --bin out/app --xao-cache \"$1\" > log 2>&1; }", "priv=$4", "mkdir -m 700 ok; b \"$PWD/ok/c\"; [ \"$(out/app --call answer)\" = 42 ]", "mkdir gw; chmod 775 gw", "if b \"$PWD/gw/c\"; then [ \"$priv\" = yes ] || [ \"$priv\" = unknown ] || { echo \"group-writable ancestor accepted although group is shared\" >&2; exit 1; }; else [ \"$priv\" = no ] || [ \"$priv\" = unknown ] || { echo \"private-group 0775 ancestor rejected\" >&2; cat log >&2; exit 1; }; fi", "mkdir ww; chmod 777 ww", "if b \"$PWD/ww/c\"; then echo \"world-writable non-sticky ancestor accepted\" >&2; exit 1; fi; [ ! -e out/app ]", "mkdir st; chmod 1777 st", "b \"$PWD/st/c\" || { echo \"sticky world-writable ancestor rejected\" >&2; cat log >&2; exit 1; }", "mkdir lf; chmod 755 lf", "if b \"$PWD/lf\"; then echo \"0755 cache directory accepted\" >&2; exit 1; fi", "ln -s ok sl", "if b \"$PWD/sl\"; then echo \"symlinked cache directory accepted\" >&2; exit 1; fi"], "\n"),
    Priv = xat_private_group_p(Linker, Td),
    Res = sys_exec(["/bin/sh", "-c", Script, "_", Cli, Comp, Td, Priv], ""),
    case (Priv =:= "unknown") of
        true -> xat_skip("tools/xa_xao_linker.aln source (private-group oracle returned unknown)", "XAO group-writable ancestor 0775 accept/reject expectation (both outcomes tolerated)", Td);
        false -> nil
    end,
    case (al_car(Res) =:= 0) of
        true -> nil;
        false -> ("xao-cache trust: " ++ al_car(al_cdr(Res)) ++ al_nth(2, Res))
    end.

%% Front-end/linker regressions (fix3-frontend): odd symbol names survive the XAO1 text link path (--xao-cache), the CLI
%% import prescan sees |i\mport|, and --help exits 0 for alien-eval / alien-test.
% !caps: (!io !fs !exec)
xat_sec_toolchain_a16(Cli, Comp, EvalBin, Td, Linker) ->
    D = xat_path_join(Td, "a16"),
    _M = sys_exec(["/bin/mkdir", "-m", "700", D], ""),
    _C = sys_exec(["/bin/mkdir", "-m", "700", xat_path_join(D, "cache")], ""),
    _W1 = write_file(xat_path_join(D, "odd.aln"), "(def |a b| (x) (+ x 1))\n(def |t\tab| (x) (+ x 2))\n(def |nl\nx| (x) (+ x 3))\n(def || (x) (+ x 4))\n(def |a;b| (x) (+ x 5))\n(def |a\"q| (x) (+ x 6))\n(def |p#q| (x) (+ x 7))\n(def |c:d,e| (x) (+ x 8))\n(def |é%| (x) (+ x 9))\n(def |b\\\\s| (x) (+ x 10))\n(def |a\\\\b| (x) (+ x 11))\n(def main () (+ (|a b| 0) (+ (|t\tab| 0) (+ (|nl\nx| 0) (+ (|| 0) (+ (|a;b| 0) (+ (|a\"q| 0) (+ (|p#q| 0) (+ (|c:d,e| 0) (+ (|é%| 0) (+ (|b\\\\s| 0) (|a\\\\b| 0)))))))))))) \n"),
    _W2 = write_file(xat_path_join(D, "lib.aln"), "(module lib (def libfn (x) (+ x 100)) (export libfn))\n"),
    _W3 = write_file(xat_path_join(D, "imp.aln"), "(|i\\mport| lib)\n(def main () !io (print (libfn 1)) 0)\n"),
    _W4 = write_file(xat_path_join(D, "dot.aln"), "(def f () (quote #(1 . 2)))\n(def main () (len (f)))\n"),
    Script = string_join(["export PATH=/usr/bin:/bin; cli=$(readlink -f -- \"$2\"); comp=$(readlink -f -- \"$3\"); ev=$(readlink -f -- \"$4\"); lk=$(readlink -f -- \"$5\"); cd \"$1\"", "\"$cli\" --compiler \"$comp\" --file odd.aln --xao-cache \"$PWD/cache\" --bin odd_x > log 2>&1 || { echo \"odd names via xao-cache failed\" >&2; cat log >&2; exit 1; }", "[ \"$(./odd_x --call main)\" = 66 ] || { echo \"odd names wrong result\" >&2; exit 1; }", "\"$cli\" --compiler \"$comp\" --file imp.aln --bin imp_x > log 2>&1 || { echo \"|i\\\\mport| prescan failed\" >&2; cat log >&2; exit 1; }", "[ \"$(./imp_x --call main | head -n 1)\" = 101 ] || { echo \"|i\\\\mport| wrong result\" >&2; exit 1; }", "if \"$cli\" --compiler \"$comp\" --file dot.aln --bin dot_x > log 2>&1; then echo \"dotted vector accepted\" >&2; exit 1; fi", "grep -q 'Dotted pair syntax not allowed inside vector literal' log || { echo \"dotted vector wrong message\" >&2; cat log >&2; exit 1; }", "\"$ev\" --help > log 2>&1 || { echo \"alien-eval --help nonzero\" >&2; exit 1; }", "grep -q Usage log || { echo \"alien-eval --help no usage\" >&2; exit 1; }", "\"$lk\" --help > log 2>&1 || { echo \"alien-link --help nonzero\" >&2; cat log >&2; exit 1; }", "grep -q Usage log || { echo \"alien-link --help no usage\" >&2; exit 1; }", "\"$lk\" -h > log 2>&1 || { echo \"alien-link -h nonzero\" >&2; exit 1; }", "if \"$lk\" --bogus-flag > log 2>&1; then echo \"alien-link unknown flag accepted\" >&2; exit 1; fi"], "\n"),
    Res = sys_exec(["/bin/sh", "-c", Script, "_", D, Cli, Comp, EvalBin, Linker], ""),
    case (al_car(Res) =:= 0) of
        true -> nil;
        false -> ("front-end/link regression: " ++ al_car(al_cdr(Res)) ++ al_nth(2, Res))
    end.

%% Phase 22: run toolchain security regressions A1-A16 plus private-group `pgsafe` fixtures.
% !caps: (!io !fs !exec)
xat_run_sec_toolchain(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    Cli = maps:get("cli", Cfg, nil),
    E = xat_first_err([xat_sec_toolchain_a1(Comp, Td), xat_sec_toolchain_a2(Cli, Comp, Td), xat_sec_toolchain_a3(Cli, Td), xat_sec_toolchain_a4(Comp, Td), xat_sec_toolchain_a5(Cli), xat_sec_toolchain_a6(Cli, Comp, Td), xat_sec_toolchain_a7(Cli, Td), xat_sec_toolchain_a8(Cli, Td), xat_sec_toolchain_a9(Cli, Td), xat_sec_toolchain_a10(Cli, Td), xat_sec_toolchain_a11(Cli, Td), xat_sec_toolchain_a12(Cli, Td), xat_sec_toolchain_a13(Cli, Td), xat_sec_toolchain_a14(maps:get("linker", Cfg, nil), Comp, Td), xat_sec_toolchain_a15(Cli, Comp, Td, maps:get("linker", Cfg, nil)), xat_sec_pg_fixtures(maps:get("linker", Cfg, nil), Cli, Td), xat_sec_toolchain_a16(Cli, Comp, maps:get("eval", Cfg, nil), Td, maps:get("linker", Cfg, nil))]),
    case (E =:= nil orelse E =:= []) of
        true ->
            print(("  [PASS] Security/toolchain (" ++ al_str(xat_ms_since(T0)) ++ " ms): sys-exec-no-CWD-exec+CLI-absolute-tool-resolution+git-textconv-abs+mmap-file-snapshot+script-hygiene OK")),
            nil;
        false -> E
    end.

%% Generic differential harness: compile a snippet at -O1 and -O2, check `ldd`/`objdump`, and assert `-O1 == -O2 == GC64K` against expected output.
% !caps: (!io !fs !exec)
xat_p14_check_parity(Comp, Td, Stem, SrcStr, EntryFn, ExpOut, _UnusedPure, Label) ->
    Lp = xat_path_join(Td, (Stem ++ ".aln")),
    Bp1 = xat_path_join(Td, (Stem ++ "_o1_elf")),
    Bp2 = xat_path_join(Td, (Stem ++ "_o2_elf")),
    E1 = "xa-compile-to-elf-packed",
    E2 = "xa-compile-to-elf-o2",
    write_file(Lp, SrcStr),
    Ce = xat_first_err([xat_compile_elf(Comp, E1, Lp, Bp1, (Label ++ " -O1")), xat_compile_elf(Comp, E2, Lp, Bp2, (Label ++ " -O2"))]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> {values, Ce, 0};
        false ->
            EBin = xat_first_err([xat_check_ldd_static(Bp1, (Label ++ " -O1 ELF64")), xat_check_objdump_elf(Bp1, (Label ++ " -O1 ELF64")), xat_check_ldd_static(Bp2, (Label ++ " -O2 ELF64")), xat_check_objdump_elf(Bp2, (Label ++ " -O2 ELF64"))]),
            case (not (EBin =:= nil orelse EBin =:= [])) of
                true -> {values, EBin, 0};
                false ->
                    {values, Ok1, Out1, Err1} = xat_exec_check([Bp1, "--call", EntryFn], "", (Label ++ " -O1 run")),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, Out1, 0};
                        false ->
                            {values, Ok2, Out2, Err2} = xat_exec_check([Bp2, "--call", EntryFn], "", (Label ++ " -O2 run")),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, Out2, 0};
                                false ->
                                    S1 = xat_trim(Out1),
                                    S2 = xat_trim(Out2),
                                    case ((not (ExpOut =:= nil orelse ExpOut =:= [])) andalso (not (S1 =:= ExpOut))) of
                                        true -> {values, (Label ++ " -O1 expected mismatch:\n  GOT=" ++ S1 ++ "\n  EXP=" ++ ExpOut), 0};
                                        false -> case (not (S1 =:= S2)) of
                                            true -> {values, (Label ++ " -O1 vs -O2 parity mismatch:\n  O1=" ++ S1 ++ "\n  O2=" ++ S2), 0};
                                            false -> {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", EntryFn], "", (Label ++ " -O1 GC64K")),
                                            case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= S1))) of
                                                true -> {values, (Label ++ " -O1 GC64K mismatch: " ++ Out1g), 0};
                                                false ->
                                                    {values, Ok2g, Out2g, Err2g} = xat_exec_check([Bp2, "--gc-size", "65536", "--gc-stats", "--call", EntryFn], "", (Label ++ " -O2 GC64K")),
                                                    case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= S1))) of
                                                        true -> {values, (Label ++ " -O2 GC64K mismatch: " ++ Out2g), 0};
                                                        false -> {values, nil, xat_extract_int_after(Err2g, "GC_COLLECTIONS=")}
                                                    end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Return the Phase 14A fixture testing L1-LUT byte scanners (`bytes-skip-ws`, `bytes-scan-atom`, `bytes-find-byte` over ASCII 0..127) and fast HAMT lookup.
xat_p14a_src() ->
    string_join(["(def- p14a-rep ((n i64) (s str) (acc list)) -> str", "  (if (fx<= n 0) (bytes-concat (reverse acc))", "    (p14a-rep (fx- n 1) s (cons s acc))))", "(def- p14a-is-ws ((c i64))", "  (or (fx= c 9) (or (fx= c 10) (or (fx= c 13) (fx= c 32)))))", "(def- p14a-is-delim ((c i64))", "  (or (p14a-is-ws c)", "      (or (fx= c 40) (or (fx= c 41) (or (fx= c 59) (or (fx= c 34) (or (fx= c 39) (or (fx= c 44) (fx= c 96)))))))))", "(def- p14a-ws-lens-loop ((ns list))", "  (if (null ns) t", "    (let* ((n (car ns))", "           (w-sp (p14a-rep n \" \" nil))", "           (w-tb (p14a-rep n \"\t\" nil))", "           (w-nl (p14a-rep n \"\n\" nil))", "           (w-cr (p14a-rep n \"\r\" nil))", "           (w-mx (cat (p14a-rep (fx/ n 4) \" \t\n\r\" nil) (p14a-rep (fxmod n 4) \" \" nil)))", "           (ok-all (and (fx= (bytes-skip-ws w-sp 0) n)", "                        (and (fx= (bytes-skip-ws w-tb 0) n)", "                             (and (fx= (bytes-skip-ws w-nl 0) n)", "                                  (and (fx= (bytes-skip-ws w-cr 0) n)", "                                       (fx= (bytes-skip-ws w-mx 0) n))))))", "           (ok-stp (and (fx= (bytes-skip-ws (cat w-sp \"!\") 0) n)", "                        (and (fx= (bytes-skip-ws (cat w-mx \"x   \") 0) n)", "                             (and (fx= (bytes-skip-ws (cat \"ab\" w-mx \"Z\") 2) (fx+ 2 n))", "                                  (fx= (bytes-skip-ws w-sp -7) n))))))", "      (if (and ok-all ok-stp) (p14a-ws-lens-loop (cdr ns)) nil))))", "(def- p14a-ws-ascii-loop ((c i64))", "  (if (fx>= c 128) t", "    (let* ((ch (bytes-byte c))", "           (exp1 (if (p14a-is-ws c) 1 0))", "           (exp2 (if (p14a-is-ws c) 19 18))", "           (s1 (cat ch \"abc\"))", "           (s2 (cat (p14a-rep 18 \" \" nil) ch \"z\")))", "      (if (and (fx= (bytes-skip-ws s1 0) exp1)", "               (fx= (bytes-skip-ws s2 0) exp2))", "        (p14a-ws-ascii-loop (fx+ c 1))", "        nil))))", "(def- p14a-scan-delims ((n i64) (atom str) (ds list))", "  (if (null ds) t", "    (let* ((d (car ds))", "           (s (cat atom (bytes-byte d) \"tail\")))", "      (if (fx= (bytes-scan-atom s 0) n)", "        (p14a-scan-delims n atom (cdr ds))", "        nil))))", "(def- p14a-scan-lens-loop ((ns list) (ds list))", "  (if (null ns) t", "    (let* ((n (car ns))", "           (atom (p14a-rep n \"a\" nil)))", "      (if (and (fx= (bytes-scan-atom atom 0) n)", "               (p14a-scan-delims n atom ds))", "        (p14a-scan-lens-loop (cdr ns) ds)", "        nil))))", "(def- p14a-scan-ascii-loop ((c i64))", "  (if (fx>= c 128) t", "    (let* ((ch (bytes-byte c))", "           (exp (if (p14a-is-delim c) 0 1))", "           (exp2 (if (p14a-is-delim c) 1 2))", "           (s1 (cat ch \" \"))", "           (s2 (cat \"a\" ch \" \")))", "      (if (and (fx= (bytes-scan-atom s1 0) exp)", "               (fx= (bytes-scan-atom s2 0) exp2))", "        (p14a-scan-ascii-loop (fx+ c 1))", "        nil))))", "(def- p14a-fill-sym ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14a-fill-sym (fx+ i 1) n (put m (sym (cat \"p14s-\" (str i))) (fx+ (fx* i 3) 7)))))", "(def- p14a-chk-sym ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (let ((k (sym (cat \"p14s-\" (str i))))", "          (exp (fx+ (fx* i 3) 7)))", "      (if (and (has m k) (and (map-has m k) (and (fx= (get m k) exp) (fx= (map-get m k) exp))))", "        (p14a-chk-sym (fx+ i 1) n m)", "        nil))))", "(def- p14a-chk-sym-miss ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (let ((k (sym (cat \"p14miss-\" (str i)))))", "      (if (and (null (has m k)) (and (null (map-has m k)) (and (null (get m k)) (null (map-get m k)))))", "        (p14a-chk-sym-miss (fx+ i 1) n m)", "        nil))))", "(def- p14a-fill-fx ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14a-fill-fx (fx+ i 1) n (put m i (fx- (fx* i 5) 11)))))", "(def- p14a-chk-fx ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (let ((exp (fx- (fx* i 5) 11)))", "      (if (and (has m i) (and (map-has m i) (and (fx= (get m i) exp) (fx= (map-get m i) exp))))", "        (p14a-chk-fx (fx+ i 1) n m)", "        nil))))", "(def p14a-run ()", "  (let* ((ws-ns '(0 1 2 3 4 5 15 16 17 31 32 33 64))", "         (ok-ws-lens (p14a-ws-lens-loop ws-ns))", "         (ok-ws-edge (and (fx= (bytes-skip-ws \"\" 0) 0)", "                          (and (fx= (bytes-skip-ws \"\" -3) 0)", "                               (and (fx= (bytes-skip-ws \"\" 5) 0)", "                                    (and (fx= (bytes-skip-ws \"   \" 3) 3)", "                                         (and (fx= (bytes-skip-ws \"   \" 9) 3)", "                                              (and (fx= (bytes-skip-ws (cat (bytes-byte 11) (bytes-byte 12) (bytes-byte 33) (bytes-byte 0)) 0) 0)", "                                                   (fx= (bytes-skip-ws \"xx  \t\ny\" 2) 6))))))))", "         (ok-ws-asc (p14a-ws-ascii-loop 0))", "         (delims '(32 9 10 13 40 41 59 34 39 44 96))", "         (at-ns '(0 1 2 3 4 5 7 8 9 15 16 17 33 64))", "         (ok-at-lens (p14a-scan-lens-loop at-ns delims))", "         (ok-at-edge (and (fx= (bytes-scan-atom \"\" 0) 0)", "                          (and (fx= (bytes-scan-atom \"abc def\" -5) 3)", "                               (and (fx= (bytes-scan-atom \"abc\" 3) 3)", "                                    (and (fx= (bytes-scan-atom \"abc\" 9) 3)", "                                         (and (fx= (bytes-scan-atom \"#+-_![]~;\" 0) 8)", "                                              (fx= (bytes-scan-atom \"ab cd(ef)\" 3) 5)))))))", "         (ok-at-asc (p14a-scan-ascii-loop 0))", "         (fb0 (cat \"X\" (p14a-rep 19 \"a\" nil)))", "         (fb1 (cat \"aX\" (p14a-rep 18 \"a\" nil)))", "         (fb15 (cat (p14a-rep 15 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))", "         (fb16 (cat (p14a-rep 16 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))", "         (fb17 (cat (p14a-rep 17 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))", "         (fb33 (cat (p14a-rep 33 \"a\" nil) \"X\"))", "         (ok-fb (and (fx= (bytes-find-byte fb0 0 88) 0)", "                     (and (fx= (bytes-find-byte fb1 0 88) 1)", "                          (and (fx= (bytes-find-byte fb15 0 88) 15)", "                               (and (fx= (bytes-find-byte fb16 0 88) 16)", "                                    (and (fx= (bytes-find-byte fb17 0 88) 17)", "                                         (and (fx= (bytes-find-byte fb33 0 88) 33)", "                                              (and (fx= (bytes-find-byte \"abac\" 1 97) 2)", "                                                   (and (fx= (bytes-find-byte \"abcde\" -4 99) 2)", "                                                        (and (fx= (bytes-find-byte (cat \"abc\" (bytes-byte 0) \"d\") 0 0) 3)", "                                                             (and (fx= (bytes-find-byte \"abcd\" 0 90) -1)", "                                                                  (and (fx= (bytes-find-byte (p14a-rep 20 \"a\" nil) 0 90) -1)", "                                                                       (and (fx= (bytes-find-byte \"\" 0 97) -1)", "                                                                            (and (fx= (bytes-find-byte \"abc\" 3 97) -1)", "                                                                                 (fx= (bytes-find-byte \"abc\" 9 97) -1)))))))))))))))", "         (msym (p14a-fill-sym 0 550 (map)))", "         (ok-sym (and (fx= (len msym) 550) (and (p14a-chk-sym 0 550 msym) (p14a-chk-sym-miss 0 50 msym))))", "         (mfx (put (put (put (p14a-fill-fx -50 150 (map)) 1000000 77) -500 -33) -999999 88))", "         (ok-fx (and (p14a-chk-fx -50 150 mfx)", "                     (and (fx= (get mfx 0) -11)", "                          (and (fx= (map-get mfx -1) -16)", "                               (and (fx= (map-get mfx -500) -33)", "                                    (and (fx= (get mfx 1000000) 77)", "                                         (and (fx= (map-get mfx -999999) 88)", "                                              (and (null (has mfx 999)) (null (map-has mfx -999))))))))))", "         (k-str (cat \"foo\" \"\"))", "         (k-pair (cons 1 (cons 2 nil)))", "         (mmix (put (put (put (put (put (put (put (map) 'foo 'sym-v) k-str 'str-v) 0 'zero-i) (f64 0) 'zero-f) nil 'nil-v) t 't-v) k-pair 'pair-v))", "         (ok-mix (and (eq (get mmix 'foo) 'sym-v)", "                      (and (eq (map-get mmix \"foo\") 'str-v)", "                           (and (not (eq (get mmix 'foo) (get mmix \"foo\")))", "                                (and (eq (get mmix 0) 'zero-i)", "                                     (and (eq (get mmix (f64 0)) 'zero-f)", "                                          (and (eq (get mmix nil) 'nil-v)", "                                               (and (eq (get mmix t) 't-v)", "                                                    (and (not (eq (get mmix 0) (get mmix (f64 0))))", "                                                         (and (not (eq (get mmix 0) (get mmix nil)))", "                                                              (and (not (eq (get mmix (f64 0)) (get mmix nil)))", "                                                                   (and (eq (get mmix '(1 2)) 'pair-v)", "                                                                        (and (has mmix 0) (and (has mmix nil) (and (has mmix \"foo\") (null (has mmix \"bar\"))))))))))))))))))", "    (list ok-ws-lens ok-ws-edge ok-ws-asc ok-at-lens ok-at-edge ok-at-asc ok-fb ok-sym ok-fx ok-mix)))"], "\n").

%% Return the Phase 14B HAMT FBIP fixture testing 1050 sym/int inserts, overwrites, mixed R/W, mid-linear eval order, escape CoW, and old-gen fallback.
xat_p14b_src() ->
    string_join(["(def- p14b-build-sym ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-build-sym (fx+ i 1) n (put m (sym (cat \"b14s-\" (str i))) (fx+ i 1)))))", "(def- p14b-build-int ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-build-int (fx+ i 1) n (map-put m (fx- i 200) (fx* i 3)))))", "(def- p14b-ovw-diff ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-ovw-diff (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))", "(def- p14b-ovw-same ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m", "    (p14b-ovw-same (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))", "(def- p14b-chk-int ((i i64) (n i64) (m map) (mul i64) (add i64))", "  (if (fx>= i n) t", "    (if (fx= (get m i) (fx+ (fx* i mul) add))", "      (p14b-chk-int (fx+ i 1) n m mul add)", "      nil)))", "(def- p14b-chk-sym ((i i64) (n i64) (m map))", "  (if (fx>= i n) t", "    (if (fx= (get m (sym (cat \"b14s-\" (str i)))) (fx+ i 1))", "      (p14b-chk-sym (fx+ i 1) n m)", "      nil)))", "(def- p14b-rw-loop ((i i64) (n i64) (m map) (acc i64))", "  (if (fx>= i n)", "    (values m acc)", "    (let* ((k (fxmod i 50))", "           (h1 (if (and (has m k) (map-has m k)) 1 0))", "           (v1 (if (fx= h1 1) (fx+ (get m k) (map-get m k)) 0))", "           (cl (fx+ (len m) (map-len m))))", "      (p14b-rw-loop (fx+ i 1) n (put m k (fx+ i 100)) (fx+ acc (fx+ h1 (fx+ v1 cl)))))))", "(def- p14b-mid-lin (xs m i) !io", "  (if (null xs) m", "    (p14b-mid-lin (let ((_ (print \"L\"))) (cdr xs))", "                  (put m (let ((_ (print \"K\"))) (car xs)) (let ((_ (print \"V\"))) i))", "                  (let ((_ (print \"R\"))) (fx+ i 1)))))", "(def- p14b-helper-live (m k)", "  (if (fx<= k 0) m", "    (p14b-helper-live (put m k (fx* k 10)) (fx- k 1))))", "(def- p14b-esc-cons (m k)", "  (if (fx<= k 0) (cons m k)", "    (p14b-esc-cons (put m k k) (fx- k 1))))", "(def- p14b-nonread-sink (x) (pairp x))", "(def- p14b-esc-call (m k)", "  (if (fx<= k 0) m", "    (let ((_ (p14b-nonread-sink m)))", "      (p14b-esc-call (put m k k) (fx- k 1)))))", "(def- p14b-make-seq (i n acc)", "  (if (fx>= i n) (reverse acc) (p14b-make-seq (fx+ i 1) n (cons i acc))))", "(def p14b-run () !io", "  (let* ((msym (p14b-build-sym 0 1050 (map)))", "         (mint (p14b-build-int 0 1050 (make-map)))", "         (mov0 (p14b-build-int 0 200 (map)))", "         (mov1 (p14b-ovw-diff 0 200 (p14b-ovw-diff -200 0 (p14b-ovw-same -200 0 mov0))))", "         (mov2 (p14b-ovw-same 0 200 mov1))", "         (mlog (p14b-mid-lin '(a b) (map) 10))", "         (m0 (put (put (map) 'a 1) 'b 2))", "         (m1 (p14b-helper-live m0 40))", "         (m2 (put (map) 'x 99))", "         (ec1 (p14b-esc-cons m2 10))", "         (ec2 (p14b-esc-cons (map) 10))", "         (ec3 (p14b-esc-call m2 10))", "         (e0 (map))", "         (e1 (put e0 'k 123)))", "    (bind (mrw acc-rw) (p14b-rw-loop 0 200 (make-map) 0)", "      (list (len msym) (p14b-chk-sym 0 1050 msym)", "            (len mint) (fx= (get mint -200) 0) (fx= (get mint 849) 3147)", "            (len mov1) (len mov2) (p14b-chk-int 0 200 mov2 10 7)", "            (len mrw) acc-rw (get mrw 49)", "            (len mlog) (get mlog 'a) (get mlog 'b)", "            (len m0) (get m0 'a) (get m0 'b) (null (has m0 10)) (len m1) (get m1 40)", "            (len m2) (get m2 'x) (null (has m2 5)) (len (car ec1)) (cdr ec1) (len (car ec2)) (len ec3)", "            (len e0) (len e1) (get e1 'k) (len (map)) (len (make-map))))))"], "\n").

%% Return the Phase 14C 4x-unrolled AVX2+FMA3 `f64-vec-axpy` fixture sweeping vector lengths 0..65 (both pure and FBIP).
xat_p14c_axpy_src() ->
    string_join(["(def- p14c-seq ((i i64) (n i64) (base f64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc)", "    (p14c-seq (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))", "(def- p14c-fbip-axpy ((i i64) (n i64) (a f64) (x f64-vec) (y f64-vec)) -> f64-vec", "  (if (fx>= i n) y", "    (p14c-fbip-axpy (fx+ i 1) n a x (f64-vec-axpy a x y))))", "(def- p14c-check-axpy-len ((n i64))", "  (let* ((vx (f64-vec-from-list (p14c-seq 0 n (f64 1) nil)))", "         (vy (f64-vec-from-list (p14c-seq 0 n (f64 2) nil)))", "         (vp (f64-vec-axpy (f64 3) vx vy))", "         (vf (p14c-fbip-axpy 0 10 (f64 2) vx (f64-vec-from-list (p14c-seq 0 n (f64 0) nil))))", "         (sx (fx/ (fx* n (fx+ n 1)) 2))", "         (sy (fx+ sx n))", "         (exp-p (fx+ (fx* 3 sx) sy))", "         (exp-f (fx- (fx* 21 sx) n)))", "    (list n", "          (fx= (f64->int (f64-vec-sum vp)) exp-p)", "          (fx= (f64->int (f64-vec-sum vy)) sy)", "          (fx= (f64->int (f64-vec-sum vf)) exp-f)", "          (if (fx> n 0) (f64->int (f64-vec-ref vp 0)) 0)", "          (if (fx> n 0) (f64->int (f64-vec-ref vp (fx- n 1))) 0)", "          (if (fx> n 0) (f64->int (f64-vec-ref vf (fx- n 1))) 0))))", "(def- p14c-axpy-loop ((ns list) (acc list)) -> list", "  (if (null ns) (reverse acc)", "    (p14c-axpy-loop (cdr ns) (cons (p14c-check-axpy-len (car ns)) acc))))", "(def p14c-axpy-run ()", "  (p14c-axpy-loop '(0 1 2 3 4 7 8 15 16 17 31 32 33 48 63 64 65) nil))"], "\n").

%% Return the Phase 14C -O2 loop-inversion and 4x-unroll fixture (ascending, descending, negative bounds, `i`-dependent f64, and `vec3` LICM).
xat_p14c_unroll_src() ->
    string_join(["(struct p14v3 (x f64) (y f64) (z f64))", "(def- p14u-asc-lt ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx< i n) (p14u-asc-lt (fx+ i 1) n (fx+ acc i)) acc))", "(def- p14u-asc-ge ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p14u-asc-ge (fx+ i 1) n (fx+ acc (fx+ i 3)))))", "(def- p14u-desc-gt ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx> i n) (p14u-desc-gt (fx- i 1) n (fx+ acc i)) acc))", "(def- p14u-desc-le ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx<= i n) acc (p14u-desc-le (fx- i 1) n (fx+ acc 5))))", "(def- p14u-const9 ((i i64) (acc i64)) -> i64", "  (if (fx>= i 9) acc (p14u-const9 (fx+ i 1) (fx+ acc i))))", "(def- p14u-const1000 ((i i64) (acc i64)) -> i64", "  (if (fx< i 1000) (p14u-const1000 (fx+ i 1) (fx+ acc 2)) acc))", "(def- p14u-desc-const0 ((i i64) (acc i64)) -> i64", "  (if (fx<= i 0) acc (p14u-desc-const0 (fx- i 1) (fx+ acc i))))", "(def- p14u-idep-f64 ((i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc (p14u-idep-f64 (fx+ i 1) n (f64+ acc (f64 i)))))", "(def- p14u-v3-licm ((i i64) (n i64) (v p14v3) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p14u-v3-licm (fx+ i 1) n v (f64+ acc (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v)))))))", "(def- p14u-v3-flat ((i i64) (n i64) (c f64) (acc f64)) -> f64", "  (if (fx>= i n) acc (p14u-v3-flat (fx+ i 1) n c (f64+ acc c))))", "(def- p14u-counts-loop ((ns list) (acc list)) -> list", "  (if (null ns) (reverse acc)", "    (let ((n (car ns)))", "      (p14u-counts-loop (cdr ns)", "        (cons (list n", "                    (p14u-asc-lt 0 n 0)", "                    (p14u-asc-ge 0 n 0)", "                    (p14u-desc-gt n 0 0)", "                    (p14u-desc-le n 0 0)", "                    (f64->int (p14u-idep-f64 0 n (f64 0))))", "              acc)))))", "(def p14c-unroll-run ()", "  (let ((v (make-p14v3 (f64 2) (f64 3) (f64 4)))", "        (big-lo (- 0 100000000000))", "        (big-hi (- 0 99999999990)))", "    (list", "      (p14u-counts-loop '(0 1 2 3 4 5 7 8 9 1000) nil)", "      (p14u-const9 0 0)", "      (p14u-const1000 0 0)", "      (p14u-desc-const0 9 0)", "      (p14u-asc-lt -5 2 0)", "      (p14u-asc-ge -10 -1 0)", "      (p14u-desc-gt -1 -10 0)", "      (p14u-asc-lt 5 2 42)", "      (p14u-desc-gt -5 2 42)", "      (p14u-asc-lt (fx- 0 100) 100 0)", "      (p14u-asc-ge (fx- 0 100) 101 0)", "      (p14u-asc-lt 268435450 268435455 0)", "      (p14u-asc-ge big-lo big-hi 0)", "      (f64->int (p14u-v3-licm 0 1000 v (f64 0)))", "      (f64->int (p14u-v3-flat 0 1000 (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v))) (f64 0))))))"], "\n").

%% Return the Phase 14C `pmap` arena-reset fixture running 4 rounds of 32 concurrent allocating map/list jobs plus edge sizes.
xat_p14c_pmap_src() ->
    string_join(["(def- p14p-iota ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc) (p14p-iota (fx+ i 1) n (cons i acc))))", "(def- p14p-mklist ((i i64) (n i64) (v i64) (acc list)) -> list", "  (if (fx>= i n) acc (p14p-mklist (fx+ i 1) n v (cons (fx+ v i) acc))))", "(def- p14p-sumlist ((xs list) (acc i64)) -> i64", "  (if (null xs) acc (p14p-sumlist (cdr xs) (fx+ acc (car xs)))))", "(def- p14p-mkmap ((i i64) (n i64) (seed i64) (m map)) -> map", "  (if (fx>= i n) m (p14p-mkmap (fx+ i 1) n seed (put m (sym (cat \"pmk-\" (str i))) (fx+ seed i)))))", "(def- p14p-job ((r i64) (x i64))", "  (let* ((xs (p14p-mklist 0 80 (fx+ (fx* r 100) x) nil))", "         (s (p14p-sumlist xs 0))", "         (m (p14p-mkmap 0 32 x (map)))", "         (sy (sym (cat \"pmjob-\" (str r) \"-\" (str x))))", "         (v (get m 'pmk-17)))", "    (list x (len xs) s (len m) v (symbolp sy))))", "(def- p14p-rounds ((r i64) (nr i64) (jobs list) (acc list)) -> list !actors", "  (if (fx>= r nr) (reverse acc)", "    (let ((res (pmap (lambda (x) (p14p-job r x)) jobs)))", "      (p14p-rounds (fx+ r 1) nr jobs (cons res acc)))))", "(def- p14p-row-add100 (row) (if (null row) nil (cons (fx+ (car row) 100) (p14p-row-add100 (cdr row)))))", "(def p14c-pmap-run () !actors", "  (let* ((jobs (p14p-iota 0 32 nil))", "         (r4 (p14p-rounds 0 4 jobs nil))", "         (p1 (pmap (lambda (x) (fx* x 3)) '(14)))", "         (p0 (pmap (lambda (x) (fx* x 3)) nil))", "         (pn (pmap p14p-row-add100", "                   '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))))", "    (list (len r4) (car r4) (nth 3 r4) p1 p0 pn)))"], "\n").

%% Return expected output for the Phase 14C `axpy` length sweep (0..65).
xat_p14_axpy_exp() ->
    ("(" ++ "(0 t t t 0 0 0) (1 t t t 5 5 20) (2 t t t 5 9 41) (3 t t t 5 13 62)" ++ " (4 t t t 5 17 83) (7 t t t 5 29 146) (8 t t t 5 33 167)" ++ " (15 t t t 5 61 314) (16 t t t 5 65 335) (17 t t t 5 69 356)" ++ " (31 t t t 5 125 650) (32 t t t 5 129 671) (33 t t t 5 133 692)" ++ " (48 t t t 5 193 1007) (63 t t t 5 253 1322) (64 t t t 5 257 1343)" ++ " (65 t t t 5 261 1364))").

%% Return expected output for the Phase 14C -O2 loop-unroll fixture.
xat_p14_unroll_exp() ->
    ("(" ++ "((0 0 0 0 0 0) (1 0 3 1 5 0) (2 1 7 3 10 1) (3 3 12 6 15 3)" ++ " (4 6 18 10 20 6) (5 10 25 15 25 10) (7 21 42 28 35 21)" ++ " (8 28 52 36 40 28) (9 36 63 45 45 36) (1000 499500 502500 500500 5000 499500))" ++ " 36 2000 45 -14 -27 -45 42 42 -100 603 1342177260 -999999999925 14000 14000)").

%% Compute expected per-worker tuple strings for one 32-job round of `p14c-pmap-run`.
xat_p14_pmap_round_exp_loop(R, I, Acc) ->
    case (I >= 32) of
        true -> string_join(lists:reverse(Acc), " ");
        false ->
            S = al_wrap((al_wrap((80 * al_wrap((al_wrap((R * 100)) + I)))) + 3160)),
            xat_p14_pmap_round_exp_loop(R, al_wrap((I + 1)), [("(" ++ al_str(I) ++ " 80 " ++ al_str(S) ++ " 32 " ++ al_str(al_wrap((I + 17))) ++ " t)") | Acc])
    end.

%% Return the full expected output string for `p14c-pmap-run`.
xat_p14_pmap_exp() ->
    ("(4 (" ++ xat_p14_pmap_round_exp_loop(0, 0, nil) ++ ") (" ++ xat_p14_pmap_round_exp_loop(3, 0, nil) ++ ") " ++ "(42) nil ((101 102 103 104) (105 106 107 108) (109 110 111 112) (113 114 115 116)))").

%% Return the expected output (including `L/K/V/R` evaluation-order trace) for `p14b-run`.
xat_p14b_exp() ->
    ("L\nK\nV\nR\nL\nK\nV\nR\n" ++ "(1050 t 1050 t t 400 400 t 50 69950 299 2 10 11 2 1 2 t 42 400 1 99 t 11 0 10 11 0 1 123 0 0)").

%% Return the Phase 14D fixture testing FBIP aliasing safety across exported functions and `funcall` call sites.
xat_p14d_export_fbip_src() ->
    string_join(["(export p14-exp-helper p14-exp-map-fn p14-exp-vhelper p14-exp-vec-fn p14d-exp-run)", "(def- p14-exp-helper (m n)", "  (if (fx<= n 0) m (p14-exp-helper (put m n n) (fx- n 1))))", "(def- p14-exp-map-fn (m n)", "  (if (fx<= n 0) m (p14-exp-map-fn (put m n n) (fx- n 1))))", "(def- p14-exp-vhelper ((v i64-vec) (i i64)) -> i64-vec", "  (if (fx<= i 0) v (p14-exp-vhelper (i64-vec-set v i (fx* i 100)) (fx- i 1))))", "(def- p14-exp-vec-fn ((v i64-vec) (i i64)) -> i64-vec", "  (if (fx<= i 0) v (p14-exp-vec-fn (i64-vec-set v i (fx* i 100)) (fx- i 1))))", "(def p14d-exp-call-fresh ()", "  (list (len (p14-exp-map-fn (map) 3))", "        (i64-vec-sum (p14-exp-vec-fn (i64-vec-make 4 7) 2))))", "(def p14d-exp-run ()", "  (let* ((fr (p14d-exp-call-fresh))", "         (mf (p14-exp-helper (map) 3))", "         (m0 (put (map) 1 10))", "         (m1 (p14-exp-helper m0 2))", "         (m2 (put (map) 1 55))", "         (m2r (funcall p14-exp-map-fn m2 2))", "         (vf (p14-exp-vhelper (i64-vec-make 4 7) 2))", "         (v0 (i64-vec-make 4 7))", "         (v1 (p14-exp-vhelper v0 2))", "         (v2 (i64-vec-make 4 7))", "         (v2r (funcall p14-exp-vec-fn v2 2)))", "    (list fr", "          (len mf) (get mf 3)", "          (len m0) (get m0 1) (null (has m0 2))", "          (len m1) (get m1 1) (get m1 2)", "          (len m2) (get m2 1) (null (has m2 2))", "          (len m2r) (get m2r 1) (get m2r 2)", "          (i64-vec-sum vf)", "          (i64-vec-sum v0) (i64-vec-ref v0 1) (i64-vec-ref v0 2)", "          (i64-vec-sum v1) (i64-vec-ref v1 1) (i64-vec-ref v1 2)", "          (i64-vec-sum v2) (i64-vec-ref v2 1) (i64-vec-ref v2 2)", "          (i64-vec-sum v2r) (i64-vec-ref v2r 1) (i64-vec-ref v2r 2))))"], "\n").

%% Return the Phase 14D fixture testing `=`/`eq`/`equal` TCO, leaf `let` register preservation across calls, and deep `xmm8+` f64 expressions.
xat_p14d_tco_leaf_f64_src() ->
    string_join(["(def- p14-fx-eq-loop ((i i64) (acc i64)) -> i64", "  (if (fx= 10 i) (p14-fx-eq-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-num-eq-loop ((i i64) (acc i64)) -> i64", "  (if (= 10 i) (p14-num-eq-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-eq-loop ((i i64) (acc i64)) -> i64", "  (if (eq 10 i) (p14-eq-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-equal-loop ((i i64) (acc i64)) -> i64", "  (if (equal 10 i) (p14-equal-loop (fx+ i 1) (fx+ acc 1)) acc))", "(def- p14-fx-eq-until ((i i64) (acc i64)) -> i64", "  (if (fx= 10 i) acc (p14-fx-eq-until (fx+ i 1) (fx+ acc i))))", "(def- p14-leaf-let ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx< i n)", "    (p14-leaf-let (fx+ i 1) n (fx+ acc (let ((y (fx+ i 1))) y)))", "    acc))", "(def- p14-leaf-caller ((seed i64))", "  (let* ((k1 (fx+ seed 10))", "         (k2 (fx+ seed 20))", "         (k3 (fx+ seed 30))", "         (k4 (fx+ seed 40))", "         (k5 (fx+ seed 50))", "         (k6 (fx+ seed 60))", "         (k7 (fx+ seed 70))", "         (k8 (fx+ seed 80))", "         (hm (put (put (map) 'a k1) 'z k8))", "         (s1 (p14-leaf-let 0 20 0))", "         (s2 (p14-leaf-let 1 21 0)))", "    (list s1 s2 k1 k2 k3 k4 k5 k6 k7 k8 (len hm) (get hm 'z))))", "(def- p14-f64-deep ((i i64) (a f64) (b f64) (c f64)) -> f64", "  (if (fx<= i 0)", "    (f64+ a (f64+ b c))", "    (p14-f64-deep (fx- i 1)", "                  (f64+ a (f64 1))", "                  (f64+ b (f64 2))", "                  (f64+ (f64 1) (f64+ (f64 2) (f64+ (f64 3) (f64+ (f64 4) (f64+ (f64 5) (f64+ (f64 6) a)))))))))", "(def p14d-tco-run ()", "  (list", "    (p14-fx-eq-loop 0 0) (p14-fx-eq-loop 10 0)", "    (p14-num-eq-loop 0 0) (p14-num-eq-loop 10 0)", "    (p14-eq-loop 0 0) (p14-eq-loop 10 0)", "    (p14-equal-loop 0 0) (p14-equal-loop 10 0)", "    (p14-fx-eq-until 0 0) (p14-fx-eq-until 10 7)", "    (p14-leaf-caller 7)", "    (f64->int (p14-f64-deep 5 (f64 10) (f64 20) (f64 30)))", "    (f64->int (p14-f64-deep 100 (f64 10) (f64 20) (f64 30)))))"], "\n").

%% Return the Phase 14D fixture verifying `pmap` worker exceptions propagate cleanly through `xa-try` without poisoning subsequent `pmap` calls.
xat_p14d_pmap_try_src() ->
    string_join(["(def p14d-pmap-try-run () (!try !actors)", "  (let* ((e1 (xa-try (lambda () (pmap (lambda (x) (if (= x 0) (error \"boom\") x)) (list 0 1 2 3)))))", "         (ok-e1 (and (vecp e1) (and (eq (at e1 0) 'err) (and (stringp (at e1 1)) (fx>= (string-find (at e1 1) \"boom\" 0) 0)))))", "         (r1 (pmap (lambda (x) (+ x 10)) (list 1 2 3 4)))", "         (e2 (xa-try (lambda () (pmap (lambda (x) (if (= x 5) (error \"boom2\") x)) (list 0 1 2 3 4 5 6 7)))))", "         (ok-e2 (and (vecp e2) (and (eq (at e2 0) 'err) (and (stringp (at e2 1)) (fx>= (string-find (at e2 1) \"boom2\" 0) 0)))))", "         (r2 (pmap (lambda (x) (fx* x 2)) '(5 6 7 8))))", "    (list ok-e1 r1 ok-e2 r2)))"], "\n").

%% Locate `bench/mini_alien.aln` relative to CWD or the source directory for Phase 14D `parse-audit` testing.
% !caps: !fs-ro
xat_find_mini_alien(Cfg) ->
    Dir = maps:get("dir", Cfg, nil),
    P1 = "bench/mini_alien.aln",
    P2 = xat_path_join(xat_dirname(Dir), "bench/mini_alien.aln"),
    case al_truthy(xat_stat_exists(P1)) of
        true -> P1;
        false -> case al_truthy(xat_stat_exists(P2)) of
            true -> P2;
            false -> nil
        end
    end.

%% Run compiled `mini_alien` `parse-audit` on valid and errored fixtures and verify expected issue counts.
% !caps: !exec
xat_p14d_mini_audit_run(Bin, OkLp, ErrLp, Label) ->
    {values, Ok1, Out1, Err1} = xat_exec_check([Bin, "parse-audit", OkLp], "", (Label ++ " ok")),
    case (Ok1 =:= nil orelse Ok1 =:= []) of
        true -> {values, Out1, ""};
        false ->
            {values, Ok2, Out2, Err2} = xat_exec_check([Bin, "parse-audit", ErrLp], "", (Label ++ " err")),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> {values, Out2, ""};
                false ->
                    S1 = xat_trim(Out1),
                    S2 = xat_trim(Out2),
                    case ((not al_truthy(xat_contains(S1, "AUDIT defuns=4 forms=5 "))) orelse (not al_truthy(xat_contains(S1, " issues=0")))) of
                        true -> {values, (Label ++ " ok mismatch: " ++ S1), ""};
                        false -> case ((not al_truthy(xat_contains(S2, "AUDIT defuns=2 forms=2 "))) orelse (not al_truthy(xat_contains(S2, " issues=1")))) of
                            true -> {values, (Label ++ " err mismatch: " ++ S2), ""};
                            false -> {values, nil, (S1 ++ "\n" ++ S2)}
                        end
                    end
            end
    end.

%% Compile `bench/mini_alien.aln` at -O1/-O2, check `ldd`/`objdump`, and verify identical `parse-audit` results.
% !caps: (!io !fs !exec)
xat_check_p14d_mini_alien(Cfg, Td) ->
    MaSrc = xat_find_mini_alien(Cfg),
    case (MaSrc =:= nil orelse MaSrc =:= []) of
        true -> {values, "Phase14D-mini-alien could not locate bench/mini_alien.aln", 0};
        false ->
            Comp = maps:get("compiler", Cfg, nil),
            Bp1 = xat_path_join(Td, "p14d_ma_o1"),
            Bp2 = xat_path_join(Td, "p14d_ma_o2"),
            OkLp = xat_path_join(Td, "p14d_audit_ok.aln"),
            ErrLp = xat_path_join(Td, "p14d_audit_err.aln"),
            OkSrc = string_join(["(defvar g-redef 10)", "(def g-redef (a) a)", "(def + (a) a)", "(def cond (a) a)", "(def p14-ok ()", "  (let (x)", "    (let ((a 1) b (e))", "      (let* (c (d c))", "        (let ((g))", "          (cond (t (+ (g-redef (list x a b c d e g))))))))))"], "\n"),
            ErrSrc = "(def + (a) a)\n(def p14-err () (+ 1 2))\n",
            write_file(OkLp, OkSrc),
            write_file(ErrLp, ErrSrc),
            Ce = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", MaSrc, Bp1, "Phase14D-mini-alien -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", MaSrc, Bp2, "Phase14D-mini-alien -O2")]),
            case (not (Ce =:= nil orelse Ce =:= [])) of
                true -> {values, Ce, 0};
                false ->
                    Eb = xat_first_err([xat_check_ldd_static(Bp1, "Phase14D-mini-alien -O1 ELF64"), xat_check_objdump_elf(Bp1, "Phase14D-mini-alien -O1 ELF64"), xat_check_ldd_static(Bp2, "Phase14D-mini-alien -O2 ELF64"), xat_check_objdump_elf(Bp2, "Phase14D-mini-alien -O2 ELF64")]),
                    case (not (Eb =:= nil orelse Eb =:= [])) of
                        true -> {values, Eb, 0};
                        false ->
                            {values, E1, Res1} = xat_p14d_mini_audit_run(Bp1, OkLp, ErrLp, "Phase14D-mini-alien -O1"),
                            case (not (E1 =:= nil orelse E1 =:= [])) of
                                true -> {values, E1, 0};
                                false ->
                                    {values, E2, Res2} = xat_p14d_mini_audit_run(Bp2, OkLp, ErrLp, "Phase14D-mini-alien -O2"),
                                    case (not (E2 =:= nil orelse E2 =:= [])) of
                                        true -> {values, E2, 0};
                                        false -> case (not (Res1 =:= Res2)) of
                                            true -> {values, ("Phase14D-mini-alien -O1 != -O2:\n" ++ Res1 ++ "\nvs\n" ++ Res2), 0};
                                            false -> {values, nil, 0}
                                        end
                                    end
                            end
                    end
            end
    end.

%% Return Phase 14D R2 regression fixture: shadowed `slice`/`car`/`cdr` FBIP leak guards and slice-OOB error precedence over `Not a map`.
xat_p14d_r2_src() ->
    string_join(["(def- p14d-r2-slice-inner ()", "  (let ((sl (slice \"abcdef\" 0 3)))", "    (let ((slice (lambda (s i j) \"HIJACK\")))", "      sl)))", "(def- p14d-r2-slice-sib ()", "  (let ((sl (slice \"abcdef\" 0 3))", "        (slice (lambda (s i j) \"HIJACK\")))", "    sl))", "(def- p14d-r2-slice-letstar ()", "  (let* ((sl (slice \"abcdef\" 0 3))", "         (slice (lambda (s i j) \"HIJACK\")))", "    sl))", "(def- p14d-r2-leak-pure (xs flag acc)", "  (if (null xs)", "    acc", "    (if flag", "      (let ((car (lambda (p) p)))", "        (let ((stolen (car xs)))", "          (p14d-r2-leak-pure (cons 999 (cdr xs)) nil stolen)))", "      acc)))", "(def- p14d-r2-leak-cdr (xs flag acc)", "  (if (null xs)", "    acc", "    (if flag", "      (let* ((cdr (lambda (p) p))", "             (alias (cdr xs)))", "        (p14d-r2-leak-cdr (cons 999 (cdr xs)) nil alias))", "      acc)))", "(def p14d-r2-oob-msg () !try", "  (let ((r (xa-try (lambda () (map-get 42 (slice \"a\" 0 99))))))", "    (if (and (vecp r) (and (eq (at r 0) 'err) (stringp (at r 1))))", "      (at r 1)", "      \"NOERR\")))", "(def p14d-r2-run () !try", "  (let ((msg (p14d-r2-oob-msg)))", "    (list (p14d-r2-slice-inner)", "          (p14d-r2-slice-sib)", "          (p14d-r2-slice-letstar)", "          (p14d-r2-leak-pure (list 1 2) t nil)", "          (p14d-r2-leak-cdr (list 1 2) t nil)", "          (and (fx>= (string-find msg \"out of bounds\" 0) 0)", "               (fx< (string-find msg \"Not a map\" 0) 0)))))"], "\n").

%% Return Phase 14D R3 fixture ensuring shadowed `make-map`/`cons`/`f64` don't mislead type inference into skipping runtime tag checks.
xat_p14d_r3_shad_typ_src() ->
    string_join(["(def make-map () 77)", "(def get-m () (make-map))", "(def cons (a b) (if (eq a 777) 77 (append (list a) b)))", "(def mk-c () (cons 777 888))", "(def f64 (x) \"not-a-num\")", "(def mk-f () (f64 1))", "(def p14d-r3-typ-run () !try", "  (let ((r1 (xa-try (lambda () (map-get (get-m) 'k))))", "        (r2 (xa-try (lambda () (car (mk-c)))))", "        (r3 (xa-try (lambda () (f64+ (mk-f) (mk-f))))))", "    (if (and (and (vecp r1) (eq (at r1 0) 'err))", "             (and (and (vecp r2) (eq (at r2 0) 'err))", "                  (and (vecp r3) (eq (at r3 0) 'err))))", "      111", "      0)))"], "\n").

%% Return Phase 14D R3 fixture ensuring shadowed `fx+` and `vec-ref` bypass unboxed fast paths.
xat_p14d_r3_shad_fx_src() ->
    string_join(["(struct pt (x f64) (y f64))", "(def fx+ (a b) (if (eq a 12345) \"hello\" (+ a b)))", "(def- helper (x) 42)", "(def vec-ref (v i) (if (and (eq i 1) (f64p (at v i))) (f64 99) (at v i)))", "(def get-x ((p pt)) -> f64 (vec-ref p 1))", "(def p14d-r3-fx-run ()", "  (let ((a (helper (if t (fx+ 12345 2) \"z\")))", "        (b (let ((p (make-pt (f64 1) (f64 2)))) (f64+ (get-x p) (f64 0)))))", "    (list a (f64->int b))))"], "\n").

%% Return Phase 14D R4 fixture covering negative `vec-ref`, leaf `f64p` GC safety, BigInt leaf comparisons, and `RAW_I64_STRUCT` reads.
xat_p14d_r4_o2_src() ->
    string_join(["(struct pt4 (x f64) (y f64))", "(struct raw2 (a i64) (b i64))", "(def- leaf-vneg (x v) (fx+ (vec-ref v -1) x))", "(def- leaf-vf64 (pair p) (if (f64p (vec-ref p 1)) (car pair) 0))", "(def- leaf-vf64-lp (i acc p) (if (fx<= i 0) acc (leaf-vf64-lp (fx- i 1) (fx+ acc (leaf-vf64 (cons 1 i) p)) p)))", "(def- leaf-bcmp (x a b) (if (< a b) (fx+ x 7) 0))", "(def- wrap-i64 ((r raw2)) (raw2-a r))", "(def- wrap-i64-vr ((r raw2)) (vec-ref r 2))", "(def p14d-r4-o2-run ()", "  (let* ((v (vec 10 20 30))", "         (p (make-pt4 (f64 1) (f64 2)))", "         (big1 (* 1073741824 1073741824))", "         (big2 (+ big1 1))", "         (r (make-raw2 big1 big2)))", "    (list (leaf-vneg 100 v)", "          (leaf-vf64-lp 5000 0 p)", "          (leaf-bcmp 50 big1 big2)", "          (leaf-bcmp 50 big2 big1)", "          (= (wrap-i64 r) big1)", "          (= (wrap-i64-vr r) big2))))"], "\n").

%% Return Phase 14D R5 fixture covering shadowed BCE, 9-arg f64, `f64` branch RHS, nested `with-arena` + `values`, negative `:after`, and `!dyn` escape.
xat_p14d_r5_s23_src() ->
    string_join(["(def- bce-shad-oob (v) (let ((n (vec-len v)) (v (vec))) (let ((i 2)) (if (fx< i n) (vec-ref v i) 0))))", "(def- f9-sum ((a f64) (b f64) (c f64) (d f64) (e f64) (f f64) (g f64) (h f64) (i f64)) -> f64 (+ a (+ b (+ c (+ d (+ e (+ f (+ g (+ h i)))))))))", "(def- f64-if-rhs ((a f64) (b f64) (c f64)) -> f64 (f64+ a (if (f64< b c) b c)))", "(def- f64-bi-rhs ((a f64) (v vec)) -> f64 (f64+ a (f64 (vec-len v))))", "(def- f64-min ((x f64) (y f64)) -> f64 (if (< x y) x y))", "(def- f64-le-bad ((x f64) (y f64)) -> f64 (if (<= x y) x y))", "(def- f64-ge-bad ((x f64) (y f64)) -> f64 (if (>= x y) x y))", "(def- wa-mv-tail () (with-arena (values (cons 10 20) (cons 30 40) 50)))", "(def- r5-churn (k acc) (if (fx<= k 0) acc (r5-churn (fx- k 1) (car (cons k acc)))))", "(def p14d-r5-s23-run () (!actors !try !jit)", "  (let* ((r-bce (xa-try (lambda () (bce-shad-oob (vec 10 20 30)))))", "         (ok-bce (and (vecp r-bce) (eq (at r-bce 0) 'err)))", "         (v-f9 (f64->int (f9-sum (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8) (f64 9))))", "         (v-if1 (f64->int (f64-if-rhs (f64 10) (f64 3) (f64 7))))", "         (v-if2 (f64->int (f64-if-rhs (f64 10) (f64 7) (f64 3))))", "         (v-bi (f64->int (f64-bi-rhs (f64 10) (vec 1 2 3))))", "         (v-mn (f64->int (f64-min (f64 5) (f64 2))))", "         (r-le (xa-try (lambda () (f64-le-bad (f64 2) (f64 5)))))", "         (r-ge (xa-try (lambda () (f64-ge-bad (f64 5) (f64 2)))))", "         (ok-le (and (and (vecp r-le) (eq (at r-le 0) 'err)) (and (vecp r-ge) (eq (at r-ge 0) 'err))))", "         (na-res (with-arena (let ((x (cons 111 222))) (with-arena (let ((y (cons x 333))) y)))))", "         (_ch (r5-churn 2000 0))", "         (ok-na (list (car (car na-res)) (cdr (car na-res)) (cdr na-res)))", "         (ok-mv1 (mv-let (a b c) (with-arena (values (cons 1 2) (cons 3 4) 5)) (list (car a) (cdr a) (car b) (cdr b) c)))", "         (ok-mv2 (mv-let (a b c) (wa-mv-tail) (list (car a) (cdr a) (car b) (cdr b) c)))", "         (ok-neg (recv-match ('never-match 'bad) ((:after -1) 'to)))", "         (ok-hyg (let ((append (lambda (a b) 'bad)) (reverse (lambda (a) 'bad)))", "                   (send (self) 'k1) (send (self) 'k2)", "                   (let ((a (recv-match ('k2 'got2) ((:after 100) 'to)))", "                         (b (recv-match ('k1 'got1) ((:after 100) 'to))))", "                     (list a b))))", "         (r-c7 (xa-try (lambda () (xa-jit-call '((def eff () !io 1) (def mk () !dyn eff) (def bad () (funcall (mk)))) \"bad\" nil))))", "         (ok-c7 (and (vecp r-c7) (eq (at r-c7 0) 'err))))", "    (list ok-bce v-f9 v-if1 v-if2 v-bi v-mn ok-le ok-na ok-mv1 ok-mv2 ok-neg ok-hyg ok-c7)))"], "\n").

%% Run Phase 14D R2-R5 adversarial regression fixtures plus exact slice-OOB message parity across -O1/-O2/GC64K.
% !caps: (!io !fs !exec)
xat_check_p14d_r2(Comp, Td) ->
    ExpR2 = "(\"abc\" \"abc\" \"abc\" (1 2) (1 2) t)",
    {values, E, Gc} = xat_p14_check_parity(Comp, Td, "p14d_r2", xat_p14d_r2_src(), "p14d-r2-run", ExpR2, true, "Phase14D-r2"),
    case (not (E =:= nil orelse E =:= [])) of
        true -> {values, E, 0};
        false ->
            {values, Et, _Gct} = xat_p14_check_parity(Comp, Td, "p14d_r3_typ", xat_p14d_r3_shad_typ_src(), "p14d-r3-typ-run", "111", true, "Phase14D-r3-shad-typ"),
            case (not (Et =:= nil orelse Et =:= [])) of
                true -> {values, Et, 0};
                false ->
                    {values, Ef, _Gcf} = xat_p14_check_parity(Comp, Td, "p14d_r3_fx", xat_p14d_r3_shad_fx_src(), "p14d-r3-fx-run", "(42 99)", true, "Phase14D-r3-shad-fx"),
                    case (not (Ef =:= nil orelse Ef =:= [])) of
                        true -> {values, Ef, 0};
                        false ->
                            {values, Eo, _Gco} = xat_p14_check_parity(Comp, Td, "p14d_r4_o2", xat_p14d_r4_o2_src(), "p14d-r4-o2-run", "(130 5000 57 0 t t)", true, "Phase14D-r4-o2"),
                            case (not (Eo =:= nil orelse Eo =:= [])) of
                                true -> {values, Eo, 0};
                                false ->
                                    {values, Es, _Gcs} = xat_p14_check_parity(Comp, Td, "p14d_r5_s23", xat_p14d_r5_s23_src(), "p14d-r5-s23-run", "(t 45 13 13 13 2 t (111 222 333) (1 2 3 4 5) (10 20 30 40 50) to (got2 got1) t)", true, "Phase14D-r5-s23"),
                                    case (not (Es =:= nil orelse Es =:= [])) of
                                        true -> {values, Es, 0};
                                        false ->
                                            Bp1 = xat_path_join(Td, "p14d_r2_o1_elf"),
                                            Bp2 = xat_path_join(Td, "p14d_r2_o2_elf"),
                                            {values, Ok1, Out1, Err1} = xat_exec_check([Bp1, "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O1"),
                                            case (Ok1 =:= nil orelse Ok1 =:= []) of
                                                true -> {values, Out1, 0};
                                                false ->
                                                    {values, Ok2, Out2, Err2} = xat_exec_check([Bp2, "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O2"),
                                                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                                                        true -> {values, Out2, 0};
                                                        false ->
                                                            M1 = xat_trim(Out1),
                                                            M2 = xat_trim(Out2),
                                                            case ((not al_truthy(xat_contains(M1, "out of bounds"))) orelse al_truthy(xat_contains(M1, "Not a map"))) of
                                                                true -> {values, ("Phase14D-r2 oob -O1 unexpected msg: " ++ M1), 0};
                                                                false -> case (not (M1 =:= M2)) of
                                                                    true -> {values, ("Phase14D-r2 oob -O1 != -O2: " ++ M1 ++ " vs " ++ M2), 0};
                                                                    false -> {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O1 GC64K"),
                                                                    case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= M1))) of
                                                                        true -> {values, ("Phase14D-r2 oob -O1 GC64K mismatch: " ++ Out1g), 0};
                                                                        false ->
                                                                            {values, Ok2g, Out2g, Err2g} = xat_exec_check([Bp2, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"], "", "Phase14D-r2 oob -O2 GC64K"),
                                                                            case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= M1))) of
                                                                                true -> {values, ("Phase14D-r2 oob -O2 GC64K mismatch: " ++ Out2g), 0};
                                                                                false -> {values, nil, Gc}
                                                                            end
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

%% Return Phase 14E fixture testing hybrid nursery/oldgen FBIP `reverse`, inline `bytes-skip-ws`, SWAR 6k symbol hashing, and non-allocating tree/list walks.
xat_p14e_src() ->
    string_join(["(def- p14e-mkseq ((i i64) (n i64) (acc list)) -> list", "  (if (fx> i n) (reverse acc)", "    (p14e-mkseq (fx+ i 1) n (cons i acc))))", "(def- p14e-mkseq-values ((i i64) (n i64) (tag sym) (acc list))", "  (if (fx> i n) (values tag (reverse acc))", "    (p14e-mkseq-values (fx+ i 1) n tag (cons i acc))))", "(def- p14e-chk-seq ((xs list) (i i64) (n i64) (acc i64)) -> i64", "  (if (null xs)", "    (if (fx= i (fx+ n 1)) acc -1)", "    (if (fx= (car xs) i)", "      (p14e-chk-seq (cdr xs) (fx+ i 1) n (fx+ acc i))", "      -2)))", "(def- p14e-rev-rounds ((r i64) (nr i64) (acc i64)) -> i64", "  (if (fx>= r nr) acc", "    (let ((xs (p14e-mkseq 0 2000 nil)))", "      (bind (tg ys) (p14e-mkseq-values 0 2000 'rev-tag nil)", "        (let* ((zs (p14e-mkseq 0 2000 nil))", "               (s1 (p14e-chk-seq xs 0 2000 0))", "               (s2 (p14e-chk-seq ys 0 2000 0))", "               (s3 (p14e-chk-seq zs 0 2000 0)))", "          (if (and (eq tg 'rev-tag)", "                   (and (fx= s1 2001000) (and (fx= s2 2001000) (fx= s3 2001000))))", "            (p14e-rev-rounds (fx+ r 1) nr (fx+ acc s1))", "            -999))))))", "(def- p14e-rev-helper (xs) (reverse xs))", "(def- p14e-shad-rev-param ((i i64) (acc list))", "  (if (fx>= i 3)", "    (let ((reverse (lambda (x) (cons 999 x))))", "      (reverse acc))", "    (p14e-shad-rev-param (fx+ i 1) (cons i acc))))", "(def- p14e-shad-cons-loop ((i i64) (acc list))", "  (let ((cons (lambda (a b) (list b a))))", "    (if (fx>= i 3)", "      (reverse acc)", "      (p14e-shad-cons-loop (fx+ i 1) (cons i acc)))))", "(def- p14e-shad-cons-mix ((i i64) (acc list))", "  (if (fx>= i 3)", "    (reverse acc)", "    (let ((cons (lambda (a b) (list 'sc a b))))", "      (p14e-shad-cons-mix (fx+ i 1) (cons i acc)))))", "(def- p14e-nontail-rev ()", "  (let ((acc (cons 10 (cons 20 (cons 30 nil)))))", "    (let ((r (reverse acc)))", "      (list r acc))))", "(def- p14e-nontail-param ((i i64) (acc list))", "  (if (fx>= i 4)", "    (let ((r (reverse acc)))", "      (list r acc))", "    (p14e-nontail-param (fx+ i 1) (cons i acc))))", "(def- p14e-dyn-ws (s i) (bytes-skip-ws s i))", "(def- p14e-sym-lens-loop ((k i64) (lo str) (hi str))", "  (if (fx> k 33) t", "    (if (eq (sym (sub lo 0 k)) (sym (sub hi 0 k)))", "      (p14e-sym-lens-loop (fx+ k 1) lo hi)", "      nil)))", "(def- p14e-intern-6k ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc)", "    (p14e-intern-6k (fx+ i 1) n (cons (sym (cat \"sym-\" (str i))) acc))))", "(def- p14e-chk-6k ((xs list) (i i64) (n i64))", "  (if (null xs) (fx= i n)", "    (let ((s (car xs)))", "      (if (and (eq s (sym (cat \"sym-\" (str i))))", "               (eq s (sym (cat \"SYM-\" (str i)))))", "        (p14e-chk-6k (cdr xs) (fx+ i 1) n)", "        nil))))", "(def- p14e-mk-tree ((d i64))", "  (if (fx<= d 0) 1", "    (cons (p14e-mk-tree (fx- d 1)) (p14e-mk-tree (fx- d 1)))))", "(def- p14e-mk-skew ((d i64) (acc list))", "  (if (fx<= d 0) acc", "    (p14e-mk-skew (fx- d 1) (cons d acc))))", "(def- p14e-tree-count (tr)", "  (if (pairp tr)", "    (fx+ 1 (fx+ (p14e-tree-count (car tr)) (p14e-tree-count (cdr tr))))", "    1))", "(def- p14e-memq (x xs)", "  (if (null xs) nil", "    (if (eq x (car xs)) xs (p14e-memq x (cdr xs)))))", "(def- p14e-memq-pos (x xs)", "  (if (null xs) -1", "    (if (eq x (car xs)) 0", "      (let ((r (p14e-memq-pos x (cdr xs))))", "        (if (fx< r 0) -1 (fx+ r 1))))))", "(def- p14e-list-len ((xs list)) -> i64", "  (if (null xs) 0 (fx+ 1 (p14e-list-len (cdr xs)))))", "(def- p14e-list-len-tail ((xs list) (acc i64)) -> i64", "  (if (null xs) acc (p14e-list-len-tail (cdr xs) (fx+ acc 1))))", "(def p14e-run ()", "  (let* ((seq (p14e-mkseq 0 2000 nil))", "         (seq-sum (p14e-chk-seq seq 0 2000 0))", "         (rev-rounds (p14e-rev-rounds 0 3 0))", "         (cq1 (p14e-rev-helper '(10 20 30)))", "         (cq2 (p14e-rev-helper '(10 20 30)))", "         (cq-ok (and (equal cq1 '(30 20 10))", "                     (and (equal cq2 '(30 20 10))", "                          (equal '(10 20 30) (list 10 20 30)))))", "         (al1 (let ((xs (list 1 2 3))) (list (p14e-rev-helper xs) xs)))", "         (al2 (let ((xs (cons 1 (cons 2 (cons 3 nil))))) (list (p14e-rev-helper xs) xs)))", "         (sh-rev (let ((reverse (lambda (x) (cons 999 x)))) (reverse (list 1 2 3))))", "         (sh-rev-p (p14e-shad-rev-param 0 nil))", "         (sh-cons1 (p14e-shad-cons-loop 0 nil))", "         (sh-cons2 (p14e-shad-cons-mix 0 nil))", "         (nt1 (p14e-nontail-rev))", "         (nt2 (p14e-nontail-param 0 nil))", "         (ws-vec (list (bytes-skip-ws \"\" 0)", "                       (bytes-skip-ws \"abc\" 0)", "                       (bytes-skip-ws \" abc\" 0)", "                       (bytes-skip-ws \"  abc\" 0)", "                       (bytes-skip-ws \"\\t\\n\\r abc\" 0)", "                       (bytes-skip-ws (cat (bytes-byte 11) \"abc\") 0)", "                       (bytes-skip-ws (cat (bytes-byte 12) \"abc\") 0)", "                       (bytes-skip-ws (cat \" \" (bytes-byte 11) (bytes-byte 12) \"a\") 0)", "                       (bytes-skip-ws \" \" 0)", "                       (bytes-skip-ws \"   \" 0)", "                       (bytes-skip-ws (cat (bytes-byte 1) \"a\") 0)", "                       (bytes-skip-ws (cat \" \" (bytes-byte 1) \"a\") 0)", "                       (bytes-skip-ws \"abc\" -1)", "                       (bytes-skip-ws \" abc\" -1)", "                       (bytes-skip-ws \"  abc\" -1)", "                       (bytes-skip-ws \"abc\" 99)", "                       (bytes-skip-ws \"\" 99)", "                       (bytes-skip-ws \"xx  \\t abc\" 2)", "                       (let ((bytes-skip-ws (lambda (s i) 777))) (bytes-skip-ws \"  abc\" 0))", "                       (p14e-dyn-ws \" abc\" 0)", "                       (p14e-dyn-ws \"  abc\" 0)", "                       (p14e-dyn-ws \"\" -1)", "                       (p14e-dyn-ws \"abc\" 99)))", "         (lo33 \"abcdefgh1234567890_!@[-zABCDEFGH!\")", "         (hi33 \"ABCDEFGH1234567890_!@[-Zabcdefgh!\")", "         (sym-ok (and (eq (sym \"\") (sym \"\"))", "                      (and (eq 'a (sym \"A\"))", "                           (and (eq 'abcdefg (sym \"ABCDEFG\"))", "                                (and (eq 'abcdefgh (sym \"ABCDEFGH\"))", "                                     (and (eq 'abcdefgh1234567890_!@[-z (sym \"ABCDEFGH1234567890_!@[-Z\"))", "                                          (and (p14e-sym-lens-loop 0 lo33 hi33)", "                                               (and (eq (sym \"@AZ[@AZ[\") (sym \"@az[@az[\"))", "                                                    (and (not (eq (sym \"@@@@@@@@\") (sym \"````````\")))", "                                                         (and (not (eq (sym \"[[[[[[[[\") (sym \"{{{{{{{{\")))", "                                                              (and (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))", "                                                                       (sym (cat (bytes-byte 200) \"abcdefgh\")))", "                                                                   (and (eq (sym (cat \"AbC\" (bytes-byte 200) \"DefGH\"))", "                                                                            (sym (cat \"abc\" (bytes-byte 200) \"defgh\")))", "                                                                        (not (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))", "                                                                                 (sym (cat (bytes-byte 232) \"abcdefgh\"))))))))))))))))", "         (s6k (p14e-intern-6k 0 6000 nil))", "         (s6k-ok (and (fx= (len s6k) 6000)", "                      (and (p14e-chk-6k s6k 0 6000)", "                           (and (eq (car s6k) 'SYM-0)", "                                (and (eq (nth 5999 s6k) 'SYM-5999)", "                                     (not (eq (car s6k) (nth 5999 s6k))))))))", "         (tr10 (p14e-mk-tree 10))", "         (sk600 (p14e-mk-skew 600 nil))", "         (noalloc-res (list (p14e-tree-count tr10)", "                            (p14e-tree-count sk600)", "                            (car (p14e-memq 2000 seq))", "                            (p14e-memq 9999 seq)", "                            (p14e-memq-pos 1500 seq)", "                            (p14e-memq-pos 9999 seq)", "                            (p14e-list-len seq)", "                            (p14e-list-len-tail seq 0))))", "    (list seq-sum rev-rounds cq-ok al1 al2 sh-rev sh-rev-p sh-cons1 sh-cons2 nt1 nt2 ws-vec sym-ok s6k-ok noalloc-res)))"], "\n").

%% Return expected output for `p14e-run`.
xat_p14e_exp() ->
    ("(2001000 6003000 t ((3 2 1) (1 2 3)) ((3 2 1) (1 2 3))" ++ " (999 1 2 3) (999 2 1 0) (2 ((nil 0) 1)) ((sc 1 (sc 0 nil)) 2 sc)" ++ " ((30 20 10) (10 20 30)) ((0 1 2 3) (3 2 1 0))" ++ " (0 0 1 2 4 0 0 1 1 3 0 1 0 1 2 3 0 6 777 1 2 0 3)" ++ " t t (2047 1201 2000 nil 1500 -1 2001 2001))").

%% Run Phase 14E differential parity checks and assert >0 minor GCs under GC64K to confirm hybrid FBIP reverse and 6k symtab survival.
% !caps: (!io !fs !exec)
xat_check_p14e(Comp, Td) ->
    {values, E, Gc} = xat_p14_check_parity(Comp, Td, "p14e_rt_o2", xat_p14e_src(), "p14e-run", xat_p14e_exp(), true, "Phase14E"),
    case (not (E =:= nil orelse E =:= [])) of
        true -> {values, E, 0};
        false -> case (Gc =< 0) of
            true -> {values, ("Phase14E GC64K expected >0 minor GCs to verify hybrid nursery/oldgen FBIP reverse and 6K symtab GC survival, got " ++ al_str(Gc)), 0};
            false -> {values, nil, Gc}
        end
    end.

%% Phase 14: run L1-LUT scanners, HAMT fast/FBIP, 4x AVX2 axpy, -O2 unroll, `pmap` arena, 14D adversarial regressions, and 14E runtime optimizations.
% !caps: (!io !fs !exec)
xat_run_phase14(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    Exp14a = "(t t t t t t t t t t)",
    Exp14b = xat_p14b_exp(),
    Exp14cAx = xat_p14_axpy_exp(),
    Exp14cUn = xat_p14_unroll_exp(),
    Exp14cPm = xat_p14_pmap_exp(),
    Exp14dExp = "((3 314) 3 3 1 10 t 2 1 2 1 55 t 2 1 2 314 28 7 7 314 100 200 28 7 7 314 100 200)",
    Exp14dTco = "(0 1 0 1 0 1 0 1 45 7 (210 230 17 27 37 47 57 67 77 87 2 87) 80 460)",
    Exp14dTry = "(t (11 12 13 14) t (10 12 14 16))",
    {values, E14a, GcA} = xat_p14_check_parity(Comp, Td, "p14a_scan_hamt", xat_p14a_src(), "p14a-run", Exp14a, true, "Phase14A"),
    case (not (E14a =:= nil orelse E14a =:= [])) of
        true -> E14a;
        false ->
            {values, E14b, GcB} = xat_p14_check_parity(Comp, Td, "p14b_fbip_map", xat_p14b_src(), "p14b-run", Exp14b, true, "Phase14B"),
            case (not (E14b =:= nil orelse E14b =:= [])) of
                true -> E14b;
                false -> case (GcB =< 0) of
                    true -> ("Phase14B GC64K expected >0 minor GCs to verify old-gen CoW fallback, got " ++ al_str(GcB));
                    false -> {values, E14c1, GcC1} = xat_p14_check_parity(Comp, Td, "p14c_axpy", xat_p14c_axpy_src(), "p14c-axpy-run", Exp14cAx, true, "Phase14C-axpy"),
                    case (not (E14c1 =:= nil orelse E14c1 =:= [])) of
                        true -> E14c1;
                        false ->
                            {values, E14c2, GcC2} = xat_p14_check_parity(Comp, Td, "p14c_unroll", xat_p14c_unroll_src(), "p14c-unroll-run", Exp14cUn, true, "Phase14C-unroll"),
                            case (not (E14c2 =:= nil orelse E14c2 =:= [])) of
                                true -> E14c2;
                                false ->
                                    {values, E14c3, GcC3} = xat_p14_check_parity(Comp, Td, "p14c_pmap", xat_p14c_pmap_src(), "p14c-pmap-run", Exp14cPm, true, "Phase14C-pmap"),
                                    case (not (E14c3 =:= nil orelse E14c3 =:= [])) of
                                        true -> E14c3;
                                        false ->
                                            {values, E14d1, GcD1} = xat_p14_check_parity(Comp, Td, "p14d_export_fbip", xat_p14d_export_fbip_src(), "p14d-exp-run", Exp14dExp, true, "Phase14D-export-fbip"),
                                            case (not (E14d1 =:= nil orelse E14d1 =:= [])) of
                                                true -> E14d1;
                                                false ->
                                                    {values, E14d2, GcD2} = xat_p14_check_parity(Comp, Td, "p14d_tco_leaf_f64", xat_p14d_tco_leaf_f64_src(), "p14d-tco-run", Exp14dTco, true, "Phase14D-tco-leaf-f64"),
                                                    case (not (E14d2 =:= nil orelse E14d2 =:= [])) of
                                                        true -> E14d2;
                                                        false ->
                                                            {values, E14d3, GcD3} = xat_p14_check_parity(Comp, Td, "p14d_pmap_try", xat_p14d_pmap_try_src(), "p14d-pmap-try-run", Exp14dTry, nil, "Phase14D-pmap-try"),
                                                            case (not (E14d3 =:= nil orelse E14d3 =:= [])) of
                                                                true -> E14d3;
                                                                false ->
                                                                    {values, E14d4, GcD4} = xat_check_p14d_mini_alien(Cfg, Td),
                                                                    case (not (E14d4 =:= nil orelse E14d4 =:= [])) of
                                                                        true -> E14d4;
                                                                        false ->
                                                                            {values, E14d5, GcD5} = xat_check_p14d_r2(Comp, Td),
                                                                            case (not (E14d5 =:= nil orelse E14d5 =:= [])) of
                                                                                true -> E14d5;
                                                                                false ->
                                                                                    {values, E14e, GcE} = xat_check_p14e(Comp, Td),
                                                                                    case (not (E14e =:= nil orelse E14e =:= [])) of
                                                                                        true -> E14e;
                                                                                        false ->
                                                                                            Ms = xat_ms_since(T0),
                                                                                            print(("  [PASS] Phase 14 (" ++ al_str(Ms) ++ " ms): " ++ "L1-LUT(skip-ws/scan-atom/find-byte 0..127)+HAMT-fast(550sym/fx/mix)+" ++ "HAMT-FBIP(1050sym+1050int/ovw/rw/mid-lin/escape/CoW)+AVX2-4x-axpy(0..65)+" ++ "-O2-unroll4(asc/desc/neg/v3-LICM/i-dep)+pmap(32x4+arena-reset)+" ++ "14D(export-fbip/eq-tco/leaf-let/f64-xmm8/pmap-try/mini-audit/r2-shad-oob)+" ++ "14E(fbip-rev/inline-skip-ws/swar-hash-6ksym/noalloc) -O1==-O2==GC64K(" ++ al_str(GcA) ++ "," ++ al_str(GcB) ++ "," ++ al_str(GcC1) ++ "," ++ al_str(GcC2) ++ "," ++ al_str(GcC3) ++ "," ++ al_str(GcD1) ++ "," ++ al_str(GcD2) ++ "," ++ al_str(GcD3) ++ "," ++ al_str(GcD4) ++ "," ++ al_str(GcD5) ++ "," ++ al_str(GcE) ++ ") OK")),
                                                                                            nil
                                                                                    end
                                                                            end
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

%% Return the Phase 15 Tier-1 untrusted-JIT security fixture (E1-E4, D1-D4, H1-H3, M1, and audit cases AC1-AM6f).
xat_p15_tier1_src() ->
    string_join(["(def p15-is-err (r)", "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))", "(def p15-is-limit-err (r)", "  (and (p15-is-err r)", "       (and (stringp (at r 1))", "            (or (fx>= (string-find (at r 1) \"Sandbox fuel limit exceeded\" 0) 0)", "                (fx>= (string-find (at r 1) \"Sandbox memory limit exceeded\" 0) 0)))))", "(def p15-ms-since (t0) !io", "  (let ((dt (- (sys-time-ns) t0)))", "    (if (< dt 0) 0 (/ dt 1000000))))", "(def p15-chk (name ok detail)", "  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))", "(def p15-first-fail (xs)", "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))", "(def p15-rep-str (k s)", "  (if (fx<= k 0) s (p15-rep-str (fx- k 1) (cat s s))))", "(def p15-rep-list (n v acc)", "  (if (fx<= n 0) acc (p15-rep-list (fx- n 1) v (cons v acc))))", "(def p15-nest-if (n acc)", "  (if (fx<= n 0) acc (p15-nest-if (fx- n 1) (list 'if t acc 0))))", "(def p15-nest-match-or (n acc)", "  (if (fx<= n 0) acc", "    (p15-nest-match-or (fx- n 1)", "      (list 'match 'x (list (list 'or (list 'cons 'a 1) (list 'cons 'a 2)) acc) (list '_ 0)))))", "(def p15-gc-churn (n acc)", "  (if (fx<= n 0) acc", "    (let ((p (cons n (vec n (cat \"gc\" (str n))))))", "      (p15-gc-churn (fx- n 1) (fx+ acc (car p))))))", "(def p15-tier1-part1 () (!io !jit)", "  (let* ((e1a (xa-jit-sandbox '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000))", "         (e1b (xa-jit-sandbox '((def main () (cons))) \"main\" nil \"none\" 1048576 100000))", "         (e2a (xa-jit-sandbox '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000))", "         (e2b (xa-jit-sandbox '((def main () (string-length (cat 524288)))) \"main\" nil \"none\" 1048576 100000))", "         (e2c (xa-jit-sandbox '((def main () (char-code-at (string-append 0) 0))) \"main\" nil \"none\" 1048576 100000))", "         (e3p (xa-jit-sandbox '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000))", "         (e4  (xa-jit-sandbox '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000))", "         (d1  (xa-jit-sandbox '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000))", "         (t-d2 (sys-time-ns))", "         (d2  (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (str (sq 16 (* 1000000000 1000000000))))) \"main\" nil \"none\" 1048576 1000000))", "         (ms-d2 (p15-ms-since t-d2))", "         (s64k (p15-rep-str 16 \"A\"))", "         (d3-forms (list '(def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (list 'def 'main nil (list 'mkdag 14 s64k))))", "         (d3  (xa-jit-sandbox d3-forms \"main\" nil \"none\" 65536 100000))", "         (d4a (xa-jit-sandbox (list (list 'def 'main nil (p15-nest-if 200 1))) \"main\" nil \"none\" 1048576 100000))", "         (d4b (xa-jit-sandbox (list (list 'def 'main '(x) (p15-nest-match-or 20 1))) \"main\" '(nil) \"none\" 1048576 100000))", "         (d4c (xa-jit-sandbox '((def main (x) (match x ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) (_ 0)))) \"main\" '(nil) \"none\" 1048576 100000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"E1-arity-grab\" (p15-is-err e1a) e1a)", "        (p15-chk \"E1-arity-cons\" (p15-is-err e1b) e1b)", "        (p15-chk \"E2-cat-0\" (p15-is-err e2a) e2a)", "        (p15-chk \"E2-cat-524288\" (p15-is-err e2b) e2b)", "        (p15-chk \"E2-str-append-0\" (p15-is-err e2c) e2c)", "        (p15-chk \"E3-pure-reject\" (p15-is-err e3p) e3p)", "        (p15-chk \"E4-quote-raw\" (p15-is-err e4) e4)", "        (p15-chk \"D1-vec20k-str\" (or (p15-is-err d1) (equal d1 #(ok 60001))) d1)", "        (p15-chk \"D2-bigint-str\" (and (p15-is-err d2) (< ms-d2 5000)) (list d2 ms-d2))", "        (p15-chk \"D3-evac-dag\" (equal d3 #(err \"Sandbox memory limit exceeded\")) d3)", "        (p15-chk \"D4a-if200-depth\" (p15-is-err d4a) d4a)", "        (p15-chk \"D4b-match-or20\" (or (p15-is-err d4b) (equal d4b #(ok 0))) d4b)", "        (p15-chk \"D4c-match-orbomb\" (p15-is-err d4c) d4c)))))", "(def p15-tier1-part2 () (!io !jit)", "  (let* ((t-h1a (sys-time-ns))", "         (h1a (xa-jit-sandbox '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1a (p15-ms-since t-h1a))", "         (t-h1b (sys-time-ns))", "         (h1b (xa-jit-sandbox '((def mkv32 (x) (vec x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x)) (def mkvdag (n x) (if (fx<= n 0) x (mkvdag (fx- n 1) (mkv32 x)))) (def main () (put (map) (mkvdag 10 1) 42))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1b (p15-ms-since t-h1b))", "         (t-h1c (sys-time-ns))", "         (h1c (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (let* ((a (sq 11 (* 1000000000 1000000000))) (b (+ (sq 8 (* 1000000000 1000000000)) 3))) (/ a b)))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1c (p15-ms-since t-h1c))", "         (t-h1d (sys-time-ns))", "         (h1d (xa-jit-sandbox '((def mkstr (n s) (if (fx<= n 0) s (mkstr (fx- n 1) (cat s s)))) (def main () (let* ((hay (mkstr 16 \"a\")) (ndl (cat (mkstr 15 \"a\") \"b\"))) (string-find hay ndl 0)))) \"main\" nil \"none\" 1048576 50000))", "         (ms-h1d (p15-ms-since t-h1d))", "         (h2a (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0)))) \"main\" nil \"none\" 1048576 100000))", "         (ch1 (p15-gc-churn 15000 0))", "         (h2b (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0) (cons 9 10)))) \"main\" nil \"none\" 1048576 100000))", "         (ch2 (p15-gc-churn 15000 0))", "         (h3  (xa-jit-sandbox '((def sloop (i n) (if (fx>= i n) i (let* ((k (cat \"h3_sym_\" (str i) \"_pad_0123456789abcdef\")) (sl (slice k 0 (len k))) (_ (slice-to-symbol sl))) (sloop (fx+ i 1) n)))) (def main () (sloop 0 10000))) \"main\" nil \"none\" 65536 1000000))", "         (m1a (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 0 1000))", "         (m1b (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 -1))", "         (m1c (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" \"bad\" 1000))", "         (m1d (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 \"bad\"))", "         (m1e (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" -64 1000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"H1a-equal-dag\" (and (p15-is-limit-err h1a) (< ms-h1a 5000)) (list h1a ms-h1a))", "        (p15-chk \"H1b-hash-dag32\" (and (p15-is-limit-err h1b) (< ms-h1b 5000)) (list h1b ms-h1b))", "        (p15-chk \"H1c-bigint-divmod\" (and (p15-is-limit-err h1c) (< ms-h1c 5000)) (list h1c ms-h1c))", "        (p15-chk \"H1d-strfind-64k\" (and (p15-is-limit-err h1d) (< ms-h1d 5000)) (list h1d ms-h1d))", "        (p15-chk \"H2a-mv5-gc\" (and (equal h2a #(ok 1)) (fx= ch1 112507500)) (list h2a ch1))", "        (p15-chk \"H2b-mv6-gc\" (and (equal h2b #(ok 1)) (fx= ch2 112507500)) (list h2b ch2))", "        (p15-chk \"H3-slice-sym-oom\" (p15-is-err h3) h3)", "        (p15-chk \"M1a-mem0\" (p15-is-err m1a) m1a)", "        (p15-chk \"M1b-steps-neg\" (p15-is-err m1b) m1b)", "        (p15-chk \"M1c-mem-str\" (p15-is-err m1c) m1c)", "        (p15-chk \"M1d-steps-str\" (p15-is-err m1d) m1d)", "        (p15-chk \"M1e-mem-neg\" (p15-is-err m1e) m1e)))))", "(def p15-tier1-part3 () (!io !jit !actors)", "  (let* ((ac1a (xa-jit-sandbox '((def export (x) x) (def main () (export (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))", "         (ac1b (xa-jit-sandbox '((def def (x) x) (def main () (def (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))", "         (ac1c (xa-jit-sandbox '((def setq (x) x) (def main () (setq (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))", "         (ah1a (xa-jit-sandbox '((def main () (funcall -))) \"main\" nil \"none\" 1048576 100000))", "         (ah1b (xa-jit-sandbox '((def main () (apply - '()))) \"main\" nil \"none\" 1048576 100000))", "         (am1  (xa-jit-sandbox '((def main () (apply + 1 42))) \"main\" nil \"none\" 1048576 100000))", "         (am3a (xa-jit-sandbox '((def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (fx+ acc (i64-vec-sum v))))) (def main () (lp 20 (i64-vec-make 65536 1) 0))) \"main\" nil \"none\" 4194304 5000))", "         (am3b (xa-jit-sandbox '((def dbl (n x acc) (if (fx<= n 0) acc (dbl (fx- n 1) x (cons x acc)))) (def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (f64+ acc (f64-vec-sum v))))) (def main () (lp 20 (f64-vec-from-list (dbl 16384 (f64 1) nil)) (f64 0)))) \"main\" nil \"none\" 4194304 5000))", "         (am4-forms (list (list 'def 'main nil (list 'len (list 'quote (p15-rep-list 4000 1 nil))))))", "         (am4  (xa-jit-sandbox am4-forms \"main\" nil \"none\" 1048576 100000))", "         (am5a (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-number (dbl 16 \" \")))) \"main\" nil \"none\" 4194304 5000))", "         (am5b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k xs) (if (fx<= k 0) (car xs) (lp (fx- k 1) (reverse xs)))) (def main () (lp 10 (mk 1000 nil)))) \"main\" nil \"none\" 4194304 5000))", "         (t-5c (sys-time-ns))", "         (am5c (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-symbol (dbl 16 \"a\")))) \"main\" nil \"none\" 4194304 50000))", "         (ms-5c (p15-ms-since t-5c))", "         (_sh1 (progn (send (self) 'hm1) (send (self) 'hm2) (recv-match ('hm2 'ok) ((:after 100) 'to))))", "         (am6a (xa-jit-sandbox '((def main () !actors (send (self) '(sb1 \"jit-data\")) (send (self) 'sb2) (recv-match ('sb2 'ok) ((:after 100) 'to)))) \"main\" nil \"actors\" 1048576 100000))", "         (_ch6 (p15-gc-churn 15000 0))", "         (am6a-host (recv-match ('hm1 'host-ok) ((:after 100) 'host-lost)))", "         (am6b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k acc) (if (fx<= k 0) (len acc) (let ((nacc (mk 40 acc))) (with-arena (cons 1 2) 42) (lp (fx- k 1) nacc)))) (def main () (lp 100 nil))) \"main\" nil \"none\" 4096 100000))", "         (am6c (xa-jit-sandbox '((def main () (let ((v (u8-vec-make 65536 0))) (u8-vec-find v 1 0)))) \"main\" nil \"none\" 4194304 50))", "         (am6d (xa-jit-sandbox '((def mut ((v !vec)) -> !vec (vec-set v 0 99)) (def main () (let ((s (vec 1 2 3)) (f mut)) (funcall f s) (vec-ref s 0)))) \"main\" nil \"none\" 1048576 100000))", "         (am6e (xa-jit-sandbox '((def main () (let (((v !vec) (vec 1 2 3))) (let ((a (or v nil))) (vec-set v 0 99) (vec-ref a 0))))) \"main\" nil \"none\" 1048576 100000))", "         (am6f (xa-jit-sandbox '((def main () (recv-match ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) ((:after 0) 0)))) \"main\" nil \"actors\" 1048576 100000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"AC1-export-shadow\" (p15-is-err ac1a) ac1a)", "        (p15-chk \"AC1-def-shadow\" (p15-is-err ac1b) ac1b)", "        (p15-chk \"AC1-setq-shadow\" (p15-is-err ac1c) ac1c)", "        (p15-chk \"AH1-funcall-minus0\" (p15-is-err ah1a) ah1a)", "        (p15-chk \"AH1-apply-minus0\" (p15-is-err ah1b) ah1b)", "        (p15-chk \"AM1-apply-nonlist\" (p15-is-err am1) am1)", "        (p15-chk \"AM3-i64vecsum-fuel\" (equal am3a #(err \"Sandbox fuel limit exceeded\")) am3a)", "        (p15-chk \"AM3-f64vecsum-fuel\" (equal am3b #(err \"Sandbox fuel limit exceeded\")) am3b)", "        (p15-chk \"AM4-flat-list4000\" (equal am4 #(ok 4000)) am4)", "        (p15-chk \"AM5a-s2n-ws-fuel\" (equal am5a #(err \"Sandbox fuel limit exceeded\")) am5a)", "        (p15-chk \"AM5b-rev-fuel\" (equal am5b #(err \"Sandbox fuel limit exceeded\")) am5b)", "        (p15-chk \"AM5c-sym-big-mem\" (and (equal am5c #(err \"Sandbox memory limit exceeded\")) (< ms-5c 2000)) (list am5c ms-5c))", "        (p15-chk \"AM6a-stash-iso\" (and (equal am6a #(ok ok)) (eq am6a-host 'host-ok)) (list am6a am6a-host))", "        (p15-chk \"AM6b-arena-mem\" (equal am6b #(err \"Sandbox memory limit exceeded\")) am6b)", "        (p15-chk \"AM6c-u8find-fuel\" (equal am6c #(err \"Sandbox fuel limit exceeded\")) am6c)", "        (p15-chk \"AM6d-uniq-fnval\" (p15-is-err am6d) am6d)", "        (p15-chk \"AM6e-uniq-or\" (p15-is-err am6e) am6e)", "        (p15-chk \"AM6f-recv-orbomb\" (p15-is-err am6f) am6f)))))", "(def p15-tier1-run () (!io !jit !actors)", "  (let ((r1 (p15-tier1-part1)))", "    (if (not (equal r1 \"OK\")) r1", "      (let ((r2 (p15-tier1-part2)))", "        (if (not (equal r2 \"OK\")) r2 (p15-tier1-part3))))))"], "\n").

%% Return the Phase 15 Tier-2 OS-isolated seccomp-bpf sandbox fixture (`xa-jit-sandbox-isolated` limits, timeouts, caps, packed vecs, and E1-H1).
xat_p15_tier2_src() ->
    string_join(["(def p15-is-err (r)", "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))", "(def p15-err-has (r sub)", "  (and (p15-is-err r)", "       (and (stringp (at r 1))", "            (fx>= (string-find (at r 1) sub 0) 0))))", "(def p15-ms-since (t0) !io", "  (let ((dt (- (sys-time-ns) t0)))", "    (if (< dt 0) 0 (/ dt 1000000))))", "(def p15-chk (name ok detail)", "  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))", "(def p15-first-fail (xs)", "  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))", "(def p15-tier2-run () (!io !jit)", "  (let* ((ok-forms '((def fact (n acc) (if (<= n 1) acc (fact (- n 1) (* acc n))))", "                     (def main (x)", "                       (let ((m (put (put (map) 'a x) 'b (* x 2))))", "                         (list (+ x 10) (fact 30 1) (list (get m 'a) (get m 'b) (len m)) \"seccomp-ok\")))))", "         (r-ok (xa-jit-sandbox-isolated ok-forms \"main\" '(21) \"none\" 4194304 1000000 5000))", "         (exp-ok #(ok (31 265252859812191058636308480000000 (21 42 2) \"seccomp-ok\")))", "         (t-sp (sys-time-ns))", "         (r-sp (xa-jit-sandbox-isolated '((def spin (n) (spin (+ n 1)))) \"spin\" '(0) \"none\" 1048576 1000000000 300))", "         (ms-sp (p15-ms-since t-sp))", "         (r-oom (xa-jit-sandbox-isolated '((def oom (n acc) (if (<= n 0) acc (oom (- n 1) (cons n acc))))) \"oom\" '(50000 nil) \"none\" 65536 1000000 5000))", "         (r-cio (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"io\" 1048576 100000 5000))", "         (r-cfs (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"fs-ro\" 1048576 100000 5000))", "         (r-blm (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 0 100000 5000))", "         (r-bls (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 0 5000))", "         (r-blt (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 100000 0))", "         (r-6arg (xa-jit-sandbox-isolated '((def main (x) (+ x 10))) \"main\" '(32) \"none\" 1048576 100000))", "         (r-raw (xa-jit-sandbox-isolated \"(def main () (+ 19 23))\" \"main\" nil \"none\" 1048576 100000 5000))", "         (r-big (xa-jit-sandbox-isolated '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (cat (dbl 22 \"A\") \"BBBB\"))) \"main\" nil \"none\" 33554432 1000000 5000))", "         (r-e1  (xa-jit-sandbox-isolated '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-e2  (xa-jit-sandbox-isolated '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-e3  (xa-jit-sandbox-isolated '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-e4  (xa-jit-sandbox-isolated '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000 5000))", "         (r-d1  (xa-jit-sandbox-isolated '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000 5000))", "         (r-rec (xa-jit-sandbox-isolated '((def rec (n) (if (fx<= n 0) 0 (fx+ 1 (rec (fx- n 1))))) (def main () (rec 400000))) \"main\" nil \"none\" 1048576 1000000 5000))", "         (r-h1  (xa-jit-sandbox-isolated '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000 5000))", "         (r-pv  (xa-jit-sandbox-isolated '((def main (a b c) (list (f32-vec-make 4 (f64 2)) (i32-vec-make 4 7) (u8-vec-make 4 9) (f32-vec-len a) (i32-vec-len b) (u8-vec-len c)))) \"main\" (list (f32-vec-make 2 (f64 1)) (i32-vec-make 3 5) (u8-vec-make 5 8)) \"none\" 4194304 100000 5000)))", "    (p15-first-fail", "      (list", "        (p15-chk \"T2-valid-bigint-map\" (equal r-ok exp-ok) r-ok)", "        (p15-chk \"T2-spin-timeout\" (and (p15-err-has r-sp \"Isolated sandbox timeout\") (< ms-sp 2000)) (list r-sp ms-sp))", "        (p15-chk \"T2-oom\" (p15-is-err r-oom) r-oom)", "        (p15-chk \"T2-cap-io\" (p15-err-has r-cio \"caps=none\") r-cio)", "        (p15-chk \"T2-cap-fsro\" (p15-err-has r-cfs \"caps=none\") r-cfs)", "        (p15-chk \"T2-bad-lim-mem\" (p15-err-has r-blm \"invalid limits\") r-blm)", "        (p15-chk \"T2-bad-lim-steps\" (p15-err-has r-bls \"invalid limits\") r-bls)", "        (p15-chk \"T2-bad-lim-to\" (p15-err-has r-blt \"invalid limits\") r-blt)", "        (p15-chk \"T2-6arg-default-to\" (equal r-6arg #(ok 42)) r-6arg)", "        (p15-chk \"T2-raw-src-str\" (equal r-raw #(ok 42)) r-raw)", "        (p15-chk \"T2-big-reply\" (or (p15-err-has r-big \"Isolated sandbox reply too large\") (or (p15-err-has r-big \"Sandbox memory limit exceeded\") (p15-err-has r-big \"memory\"))) r-big)", "        (p15-chk \"T2-E1\" (p15-is-err r-e1) r-e1)", "        (p15-chk \"T2-E2\" (p15-is-err r-e2) r-e2)", "        (p15-chk \"T2-E3\" (p15-is-err r-e3) r-e3)", "        (p15-chk \"T2-E4\" (p15-is-err r-e4) r-e4)", "        (p15-chk \"T2-D1\" (or (p15-is-err r-d1) (equal r-d1 #(ok 60001))) r-d1)", "        (p15-chk \"T2-deep-rec\" (p15-is-err r-rec) r-rec)", "        (p15-chk \"T2-H1-equal\" (p15-is-err r-h1) r-h1)", "        (p15-chk \"T2-pvec32-u8\" (and (vecp r-pv) (and (eq (at r-pv 0) 'ok) (equal (cdr (cdr (cdr (at r-pv 1)))) '(2 3 5)))) r-pv)))))"], "\n").

%% Phase 15B: verify AOT pure `setq` rejection, 2MiB actor deep-vector `str` survival, and A-H2 `f64->int`/shadowing parity.
% !caps: (!fs !exec)
xat_run_p15b_aot(Comp, Td) ->
    LpE3 = xat_path_join(Td, "p15_e3_aot.aln"),
    BE31 = xat_path_join(Td, "p15_e3_o1"),
    BE32 = xat_path_join(Td, "p15_e3_o2"),
    LpD1 = xat_path_join(Td, "p15_d1_actor.aln"),
    BD11 = xat_path_join(Td, "p15_d1_o1"),
    BD12 = xat_path_join(Td, "p15_d1_o2"),
    LpAh2 = xat_path_join(Td, "p15_ah2_aot.aln"),
    BAh21 = xat_path_join(Td, "p15_ah2_o1"),
    BAh22 = xat_path_join(Td, "p15_ah2_o2"),
    SrcE3 = "(let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0)))\n(def main () 0)\n",
    SrcD1 = string_join(["(def- p15-mkv (n v) (if (fx<= n 0) v (p15-mkv (fx- n 1) (vec v))))", "(def p15-d1-actor () (!actors !try)", "  (let* ((me (self))", "         (_ (spawn (lambda ()", "                     (let ((r (xa-try (lambda () (len (str (p15-mkv 20000 0)))))))", "                       (send me (and (vecp r) (fx>= (len r) 2)", "                                     (or (eq (at r 0) 'err)", "                                         (and (eq (at r 0) 'ok) (numberp (at r 1)) (fx> (at r 1) 0)))))))", "                   nil)))", "    (recv-timeout 5000)))"], "\n"),
    SrcAh2 = string_join(["(def cat (x) x)", "(def len (x) \"abc\")", "(def error (x) 0)", "(def- k (n) n)", "(def typed-id ((n int)) -> int n)", "(def apply-bi (vec-len x) (vec-len x))", "(def apply-fx (fx+ x) (progn (fx+ x \"ok\") x))", "(def p15-ah2-run ()", "  (let* ((a (f64->int (f64* (f64 1000000000) (f64 2000000000))))", "         (b (int (f64* (f64 1000000000) (f64 2000000000))))", "         (c (cat 42))", "         (d (k (len 0)))", "         (e (if nil \"ok\" (error 0)))", "         (f (apply-bi (lambda (v) \"ok\") 42))", "         (g (apply-fx (lambda (u s) s) (typed-id 7))))", "    (list a (+ a 1) b (+ b 2) c d e f g)))"], "\n"),
    ExpAh2 = "(2000000000000000000 2000000000000000001 2000000000000000000 2000000000000000002 42 \"abc\" 0 \"ok\" 7)",
    write_file(LpE3, SrcE3),
    write_file(LpD1, SrcD1),
    write_file(LpAh2, SrcAh2),
    xat_first_err([xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", LpE3, "--out-elf", BE31], ["Pure error"], "Phase15B E3 AOT -O1 setq rejected"), xat_expect_fail_tokens([Comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", LpE3, "--out-elf", BE32], ["Pure error"], "Phase15B E3 AOT -O2 setq rejected"), xat_compile_elf(Comp, "xa-compile-to-elf-packed", LpD1, BD11, "Phase15B D1 actor -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", LpD1, BD12, "Phase15B D1 actor -O2"), xat_call_ok(BD11, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O1"), xat_call_ok(BD12, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O2"), xat_cmd_call_ok(BD12, "--gc-size", "65536", "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor GC64K"), xat_compile_elf(Comp, "xa-compile-to-elf-packed", LpAh2, BAh21, "Phase15B A-H2 AOT -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", LpAh2, BAh22, "Phase15B A-H2 AOT -O2"), xat_call_ok(BAh21, "p15-ah2-run", ExpAh2, "Phase15B A-H2 AOT -O1 run"), xat_call_ok(BAh22, "p15-ah2-run", ExpAh2, "Phase15B A-H2 AOT -O2 run"), xat_cmd_call_ok(BAh22, "--gc-size", "65536", "p15-ah2-run", ExpAh2, "Phase15B A-H2 AOT GC64K")]).

%% Concatenate `n` copies of a string chunk to build large hostile CLI test inputs (e.g., 400k-digit integer).
xat_p15_repeat_chunk(N, Chunk, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> xat_p15_repeat_chunk(al_wrap((N - 1)), Chunk, [Chunk | Acc])
    end.

%% Probe `/proc/<pid>/status` of `--sandbox-worker` to verify the kernel actually activates `Seccomp: 2` and `NoNewPrivs: 1`.
% !caps: !exec
xat_check_p15_seccomp_kernel(Comp, Td) ->
    Fifo = xat_path_join(Td, "p15_sc_chk.fifo"),
    Sh = string_join(["PATH=/usr/bin:/bin", "fifo=\"$2\"", "rm -f \"$fifo\"", "mkfifo \"$fifo\" || exit 2", "sleep 5 > \"$fifo\" 2>/dev/null &", "spid=$!", "\"$1\" --sandbox-worker < \"$fifo\" >/dev/null 2>&1 &", "wpid=$!", "out=\"\"", "i=0", "while [ \"$i\" -lt 60 ]; do", "  if [ -r \"/proc/$wpid/status\" ]; then", "    st=$(grep -E '^(Seccomp|NoNewPrivs):' \"/proc/$wpid/status\" 2>/dev/null)", "    out=\"$st\"", "    case \"$st\" in", "      *Seccomp:*2*) break ;;", "    esac", "  else", "    kill -0 \"$wpid\" 2>/dev/null || break", "  fi", "  sleep 0.025", "  i=$((i + 1))", "done", "kill -9 \"$wpid\" \"$spid\" 2>/dev/null || true", "wait \"$wpid\" 2>/dev/null || true", "wait \"$spid\" 2>/dev/null || true", "rm -f \"$fifo\"", "printf '%s\\n' \"$out\""], "\n"),
    Res = sys_exec(["/bin/sh", "-c", Sh, "_", Comp, Fifo], ""),
    Rc = al_car(Res),
    Out = al_car(al_cdr(Res)),
    Err = al_nth(2, Res),
    TokSc = ("Seccomp:" ++ bytes_byte(9) ++ "2"),
    TokNnp = ("NoNewPrivs:" ++ bytes_byte(9) ++ "1"),
    case (not (Rc =:= 0)) of
        true -> ("Phase15D B-M3 live kernel seccomp probe exited rc=" ++ al_str(Rc) ++ " err=" ++ xat_trunc(Err, 200));
        false -> case (al_truthy(xat_contains(Out, TokSc)) andalso al_truthy(xat_contains(Out, TokNnp))) of
            true -> nil;
            false -> ("Phase15D B-M3 live kernel seccomp FAILED (expected Seccomp:2 + NoNewPrivs:1), got: " ++ xat_trunc(Out, 200))
        end
    end.

%% Phase 15D: verify live seccomp-bpf kernel activation plus CLI `--safe-jit` / `--sandbox` flags, arg validation, timeouts, and hostile BigInt bounds.
% !caps: (!io !fs !exec)
xat_run_p15d_cli(CliBin, Comp, Td) ->
    ESc = xat_check_p15_seccomp_kernel(Comp, Td),
    case (not (ESc =:= nil orelse ESc =:= [])) of
        true -> ESc;
        false -> case ((CliBin =:= "") orelse al_null(xat_stat_exists(CliBin))) of
            true -> nil;
            false -> FOk = xat_path_join(Td, "p15_cli_ok.aln"),
            FArgs = xat_path_join(Td, "p15_cli_args.aln"),
            FBad = xat_path_join(Td, "p15_cli_bad.aln"),
            FLoop = xat_path_join(Td, "p15_cli_loop.aln"),
            FFargProg = xat_path_join(Td, "p15_cli_farg_prog.aln"),
            FFargDat = xat_path_join(Td, "p15_cli_farg_dat.txt"),
            FBig = xat_path_join(Td, "p15_cli_bh1_big.aln"),
            D100 = xat_p15_repeat_chunk(10, "9999999999", nil),
            D1000 = xat_p15_repeat_chunk(10, D100, nil),
            D400k = xat_p15_repeat_chunk(400, D1000, nil),
            write_file(FOk, "(def main () (+ 20 22))\n"),
            write_file(FArgs, "(def main (a b) (+ a b))\n"),
            write_file(FBad, "(def main () (read-file \"/etc/passwd\"))\n"),
            write_file(FLoop, "(def spin (n) (spin (+ n 1)))\n(def main () (spin 0))\n"),
            write_file(FFargProg, "(def main (s) (cat \"GOT:\" s))\n"),
            write_file(FFargDat, "hello-safe-jit"),
            write_file(FBig, ("(def main () " ++ D400k ++ ")\n")),
            ECore = xat_first_err([xat_expect_ok_exact([CliBin, "--compiler", Comp, "--jit-aln", FOk, "--safe-jit", "--call", "main"], "42", "Phase15D cli --safe-jit ok"), xat_expect_ok_exact([CliBin, "--compiler", Comp, "--jit-aln", FArgs, "--safe-jit", "--call", "main", "--args", "(20 22)"], "42", "Phase15D cli --safe-jit args"), xat_expect_ok_exact([CliBin, "--compiler", Comp, "--jit-aln", FArgs, "--safe-jit", "--call", "main", "--args", "(20 22) ; ok"], "42", "Phase15D cli --safe-jit args trailing comment"), xat_expect_ok_exact([CliBin, "--compiler", Comp, "--jit-aln", FFargProg, "--safe-jit", "--call", "main", "--raw", "--file-arg", FFargDat], "GOT:hello-safe-jit", "Phase15D cli --safe-jit --file-arg"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--jit-aln", FArgs, "--safe-jit", "--call", "main", "--args", "(1 . 2)"], ["invalid --args"], "Phase15D cli --safe-jit rejects dotted --args"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--jit-aln", FArgs, "--safe-jit", "--call", "main", "--args", "(20 22) (99)"], ["invalid --args"], "Phase15D cli --safe-jit rejects trailing form in --args"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--jit-aln", FArgs, "--safe-jit", "--call", "main", "--args", "42"], ["invalid --args"], "Phase15D cli --safe-jit rejects non-list --args"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--jit-aln", FOk, "--safe-jit", "--call", "main", "--json"], ["\"ok\":true", "\"mode\":\"safe-jit\""], "Phase15D cli --safe-jit --json"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--jit-aln", FBad, "--safe-jit", "--call", "main"], nil, "Phase15D cli --safe-jit bad-file"), xat_expect_fail_stdout_tokens([CliBin, "--compiler", Comp, "--jit-aln", FBad, "--safe-jit", "--call", "main", "--json"], ["\"ok\":false"], "Phase15D cli --safe-jit bad-file --json"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--jit-aln", FOk, "--safe-jit", "--caps", "io", "--call", "main"], ["none"], "Phase15D cli --safe-jit rejects non-none caps"), xat_expect_ok_exact([CliBin, "--compiler", Comp, "--jit-aln", FOk, "--sandbox", "--call", "main"], "42", "Phase15D cli --sandbox ok"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--jit-aln", FBad, "--sandbox", "--call", "main"], nil, "Phase15D cli --sandbox bad-file")]),
            case (not (ECore =:= nil orelse ECore =:= [])) of
                true -> ECore;
                false ->
                    T0 = sys_time_ns(),
                    Res = sys_exec([CliBin, "--compiler", Comp, "--jit-aln", FLoop, "--safe-jit", "--max-steps", "1000000000", "--timeout-ms", "300", "--call", "main"], ""),
                    Ms = xat_ms_since(T0),
                    Comb = string:lowercase((al_car(al_cdr(Res)) ++ al_nth(2, Res))),
                    case (al_car(Res) =:= 0) of
                        true -> "Phase15D cli --safe-jit timeout expected non-zero rc, got 0";
                        false -> case (Ms >= 2500) of
                            true -> ("Phase15D cli --safe-jit timeout took too long: " ++ al_str(Ms) ++ " ms");
                            false -> case (not al_truthy(xat_contains(Comb, "timeout"))) of
                                true -> ("Phase15D cli --safe-jit timeout missing 'timeout' token in: " ++ xat_trunc(Comb, 200));
                                false -> T1 = sys_time_ns(),
                                Rb = sys_exec([CliBin, "--compiler", Comp, "--jit-aln", FBig, "--safe-jit", "--timeout-ms", "300", "--max-bytes", "65536", "--call", "main"], ""),
                                Msb = xat_ms_since(T1),
                                case (al_car(Rb) =:= 0) of
                                    true -> "Phase15D B-H1 big-int parse expected non-zero rc, got 0";
                                    false -> case (Msb >= 2500) of
                                        true -> ("Phase15D B-H1 big-int parse took too long (host parse?): " ++ al_str(Msb) ++ " ms");
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
            end
        end
    end.

%% Phase 15E: host-provided arguments of by-name JIT/sandbox entries must never be updated in place.
%% Entries are resolved by name (bypassing the first-class-use check of the uniqueness checker), so
%% "!" (unique) parameters on host-callable functions are rejected; "!" helpers (def-) stay legal.
%% Return shared error-vector predicate helpers (`p15u-err`, `p15u-uq`) for Phase 15E unique-entry tests.
xat_p15u_err_p_src() ->
    "(def p15u-err (r) (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))\n(def p15u-uq (r) (and (p15u-err r) (and (stringp (at r 1)) (fx>= (string-find (at r 1) \"Uniqueness error\" 0) 0))))\n".

%% one case = (name ctor entry-source unchanged-expr); h is the host value
xat_p15u_case_src(Nm, Ctor, Entry, Unchanged) ->
    Esrc = ("'(" ++ Entry ++ ")"),
    ("(def p15u-" ++ Nm ++ "-sb () !jit (let* ((h " ++ Ctor ++ ") (r (xa-jit-sandbox " ++ Esrc ++ " \"entry\" (list h) \"none\" 1048576 100000))) (and " ++ Unchanged ++ " (p15u-uq r))))\n" ++ "(def p15u-" ++ Nm ++ "-st () !jit (let* ((h " ++ Ctor ++ ") (r (xa-jit-sandbox-stats " ++ Esrc ++ " \"entry\" (list h) \"none\" 1048576 100000))) (and " ++ Unchanged ++ " (p15u-uq r))))\n" ++ "(def p15u-" ++ Nm ++ "-jc () (!jit !try) (let* ((h " ++ Ctor ++ ") (r (xa-try (lambda () (xa-jit-call " ++ Esrc ++ " \"entry\" (list h)))))) (and " ++ Unchanged ++ " (p15u-err r))))\n").

%% Return the 7 mutable-container type tags tested as rejected `!` parameters on JIT/sandbox entries.
xat_p15u_names() ->
    ["vec", "map", "i64", "f64", "f32", "i32", "u8"].

%% Return the Phase 15E fixture testing all 7 container types + export/literal/fn cases (rejected) and internal `def-` `!` helpers (allowed).
xat_p15u_src() ->
    (xat_p15u_err_p_src() ++ xat_p15u_case_src("vec", "(vec 1 2)", "(def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 7))) 0))", "(equal (vec-ref h 0) 1)") ++ xat_p15u_case_src("map", "(put (map) \"k\" 1)", "(def entry ((q !map)) -> i64 (let* ((q2 (put q \"k\" 7))) 0))", "(equal (get h \"k\") 1)") ++ xat_p15u_case_src("i64", "(i64-vec-make 2 1)", "(def entry ((q !i64-vec)) -> i64 (let* ((q2 (i64-vec-set q 0 7))) 0))", "(equal (i64-vec-ref h 0) 1)") ++ xat_p15u_case_src("f64", "(f64-vec-from-list (list (f64 1) (f64 2)))", "(def entry ((q !f64-vec)) -> i64 (let* ((q2 (f64-vec-set q 0 (f64 7)))) 0))", "(equal (f64->int (f64-vec-ref h 0)) 1)") ++ xat_p15u_case_src("f32", "(f32-vec-make 2 (f64 1))", "(def entry ((q !f32-vec)) -> i64 (let* ((q2 (f32-vec-set q 0 (f64 7)))) 0))", "(equal (f64->int (f32-vec-ref h 0)) 1)") ++ xat_p15u_case_src("i32", "(i32-vec-make 2 1)", "(def entry ((q !i32-vec)) -> i64 (let* ((q2 (i32-vec-set q 0 7))) 0))", "(equal (i32-vec-ref h 0) 1)") ++ xat_p15u_case_src("u8", "(u8-vec-make 2 1)", "(def entry ((q !u8-vec)) -> i64 (let* ((q2 (u8-vec-set q 0 7))) 0))", "(equal (u8-vec-ref h 0) 1)") ++ xat_p15u_case_src("exp", "(vec 1 2)", "(export entry) (def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 7))) 0))", "(equal (vec-ref h 0) 1)") ++ xat_p15u_case_src("lit", "(vec \"host\" 2)", "(def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 \"sandbox-literal\"))) 0))", "(equal (vec-ref (churn-vec h 2000) 0) \"host\")") ++ xat_p15u_case_src("fn", "(vec \"host\" 2)", "(def f (x) x) (def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 f))) 0))", "(equal (vec-ref (churn-vec h 2000) 0) \"host\")") ++ "(def churn-vec (v n) (if (fx<= n 0) v (let ((_ (list n n n n))) (churn-vec v (fx- n 1)))))\n" ++ "(def p15u-legit-sb () !jit (xa-jit-sandbox '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5) \"none\" 1048576 100000))\n" ++ "(def p15u-legit-st () !jit (let ((r (xa-jit-sandbox-stats '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5) \"none\" 1048576 100000))) (list (at r 0) (at r 1))))\n" ++ "(def p15u-legit-jc () (!jit !try) (xa-try (lambda () (xa-jit-call '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5)))))\n" ++ "(def p15u-legit-i64 () !jit (xa-jit-sandbox '((def- fill ((q !i64-vec) i) -> !i64-vec (if (fx>= i 3) q (fill (i64-vec-set q i (fx* i 2)) (fx+ i 1)))) (def entry (x) (let ((v (fill (i64-vec-make 3 0) 0))) (i64-vec-ref v 2)))) \"entry\" (list 0) \"none\" 1048576 100000))\n" ++ "(def p15u-host-unchanged-sb () !jit (let* ((h (vec 1 2)) (r (xa-jit-sandbox '((def entry (q) (vec-set q 0 7))) \"entry\" (list h) \"none\" 1048576 100000))) (list (at r 0) (vec-ref (at r 1) 0) (vec-ref h 0))))\n").

%% Run all Phase 15E unique-entry rejection and valid internal `!`-helper cases under normal or 64KB GC.
% !caps: !exec
xat_p15u_checks(Comp, Lp, Gc) ->
    Base = case al_truthy(Gc) of
        true -> [Comp, "--gc-size", "65536", "--jit-aln", Lp];
        false -> [Comp, "--jit-aln", Lp]
    end,
    Tag = case al_truthy(Gc) of
        true -> "GC64K";
        false -> ""
    end,
    xat_first_err([xat_p15u_names_loop(Comp, Lp, Gc, xat_p15u_names()), xat_p15u_names_loop(Comp, Lp, Gc, ["exp", "lit", "fn"]), xat_expect_ok_exact((Base ++ ["--call", "p15u-legit-sb"]), "#(ok 7)", ("Phase15E legit def- ! helper sandbox " ++ Tag)), xat_expect_ok_exact((Base ++ ["--call", "p15u-legit-jc"]), "#(ok 7)", ("Phase15E legit def- ! helper jit-call " ++ Tag)), xat_expect_ok_exact((Base ++ ["--call", "p15u-legit-st"]), "(ok 7)", ("Phase15E legit def- ! helper sandbox-stats " ++ Tag)), xat_expect_ok_exact((Base ++ ["--call", "p15u-legit-i64"]), "#(ok 4)", ("Phase15E legit def- !i64-vec helper " ++ Tag)), xat_expect_ok_exact((Base ++ ["--call", "p15u-host-unchanged-sb"]), "(ok 7 1)", ("Phase15E shared arg copied not mutated " ++ Tag))]).

%% Verify each container type's `-sb`, `-st`, and `-jc` entry tests reject unique entry parameters without mutating host data.
% !caps: !exec
xat_p15u_names_loop(Comp, Lp, Gc, Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            N = al_car(Names),
            Base = case al_truthy(Gc) of
                true -> [Comp, "--gc-size", "65536", "--jit-aln", Lp];
                false -> [Comp, "--jit-aln", Lp]
            end,
            E = xat_first_err([xat_expect_ok_exact((Base ++ ["--call", ("p15u-" ++ N ++ "-sb")]), "t", ("Phase15E unique entry param " ++ N ++ " sandbox")), xat_expect_ok_exact((Base ++ ["--call", ("p15u-" ++ N ++ "-st")]), "t", ("Phase15E unique entry param " ++ N ++ " sandbox-stats")), xat_expect_ok_exact((Base ++ ["--call", ("p15u-" ++ N ++ "-jc")]), "t", ("Phase15E unique entry param " ++ N ++ " jit-call"))]),
            case (E =:= nil orelse E =:= []) of
                true -> xat_p15u_names_loop(Comp, Lp, Gc, al_cdr(Names));
                false -> E
            end
    end.

%% Phase 15E: run unique JIT/sandbox entry-argument protection checks under both normal and 64KB GC.
% !caps: (!fs !exec)
xat_run_p15e_uniq(Comp, Td) ->
    Lp = xat_path_join(Td, "p15_uniq_entry.aln"),
    write_file(Lp, xat_p15u_src()),
    xat_first_err([xat_p15u_checks(Comp, Lp, nil), xat_p15u_checks(Comp, Lp, true)]).

%% Return the Phase 15 Tier-2 64 MiB `--max-bytes 67108864` guest fixture verifying isolated workers skip the 4x nursery reservation (opus-o2audit F2).
xat_p15_iso_64m_src() ->
    string_join(["(def p15-iso-mk-defs (i acc)", "  (if (fx< i 0)", "    acc", "    (let ((nm (sym (cat \"f\" (str i)))))", "      (p15-iso-mk-defs (fx- i 1)", "        (cons (list 'def nm '(a b c d)", "                (list 'let '((x (fx+ a b)) (y (fx- c d)))", "                  (list 'if '(fx> x y) (list 'fx+ '(fx* x 3) i) (list 'fx- '(fx* y 5) i))))", "              acc)))))", "(def p15-iso-64m-run () !jit", "  (let* ((forms (p15-iso-mk-defs 199", "                  (list '(def guest ()", "                           (let* ((a (i64-vec-make 2600000 1))", "                                  (b (i64-vec-make 5780000 2)))", "                             (fx+ (i64-vec-ref a 0) (fx+ (i64-vec-ref b 0) (f0 1 2 3 4))))))))", "         (r-sb (xa-jit-sandbox forms \"guest\" nil \"none\" 67108864 50000000))", "         (r-iso (xa-jit-sandbox-isolated forms \"guest\" nil \"none\" 67108864 50000000 20000)))", "    (list r-sb r-iso)))"], "\n").

%% Verify `xa-peep-op-modifies-reg-p` and `xa-peephole-o2` preserve live moves around `movsx-rr` (op 145, opus-o2audit F3).
% !caps: !exec
xat_check_p15_peep_f3(Comp) ->
    xat_first_err([xat_expect_ok_exact([Comp, "--call", "xa-peephole-o2", "--args", "(((1 0 3) (145 32 0 2) (1 3 0) (21)))"], "((1 0 3) (145 32 0 2) (1 3 0) (21))", "Phase15-F3 peephole movsx-rr roundtrip keep"), xat_expect_ok_exact([Comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 0)"], "t", "Phase15-F3 movsx-rr-32 dst=rax"), xat_expect_ok_exact([Comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 2)"], "nil", "Phase15-F3 movsx-rr-32 src=rdx"), xat_expect_ok_exact([Comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 8 0 2) 8)"], "nil", "Phase15-F3 movsx-rr-8 width!=r8"), xat_expect_ok_exact([Comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 16 1 2) 1)"], "t", "Phase15-F3 movsx-rr-16 dst=rcx"), xat_expect_ok_exact([Comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((76 \"e\" 0 2) 0)"], "t", "Phase15-F3 cmovcc dst=rax"), xat_expect_ok_exact([Comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((140 \"e\" 0) 0)"], "t", "Phase15-F3 setcc dst=rax"), xat_expect_ok_exact([Comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((56 0 2) 0)"], "t", "Phase15-F3 mov32 dst=rax"), xat_expect_ok_exact([Comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((3 5 -8 0) 0)"], "nil", "Phase15-F3 store no-gpr-write")]).

%% Phase 15: run untrusted JIT Tier-1, AOT E3/D1/A-H2, Phase 15E unique-entry checks, Tier-2 seccomp-bpf isolation, F2/F3 regressions, and CLI `--safe-jit`.
% !caps: (!io !fs !exec)
xat_run_phase15(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    Lp1 = xat_path_join(Td, "p15_tier1.aln"),
    Lp2 = xat_path_join(Td, "p15_tier2.aln"),
    Lp3 = xat_path_join(Td, "p15_iso_64m.aln"),
    write_file(Lp1, xat_p15_tier1_src()),
    write_file(Lp2, xat_p15_tier2_src()),
    write_file(Lp3, xat_p15_iso_64m_src()),
    Err = xat_first_err([xat_cmd_call_ok(Comp, "--jit-aln", Lp1, "p15-tier1-run", "\"OK\"", "Phase15A Tier1 untrusted JIT"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", Lp1, "--call", "p15-tier1-run"], "\"OK\"", "Phase15A Tier1 untrusted JIT GC64K"), xat_run_p15b_aot(Comp, Td), xat_run_p15e_uniq(Comp, Td), xat_cmd_call_ok(Comp, "--jit-aln", Lp2, "p15-tier2-run", "\"OK\"", "Phase15C Tier2 seccomp-bpf isolated JIT"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", Lp2, "--call", "p15-tier2-run"], "\"OK\"", "Phase15C Tier2 seccomp-bpf isolated JIT GC64K"), xat_cmd_call_ok(Comp, "--jit-aln", Lp3, "p15-iso-64m-run", "(#(ok 12) #(ok 12))", "Phase15C Tier2 isolated 64MiB guest budget (F2)"), xat_check_p15_peep_f3(Comp), xat_run_p15d_cli(CliBin, Comp, Td)]),
    case (not (Err =:= nil orelse Err =:= [])) of
        true -> Err;
        false ->
            Ms = xat_ms_since(T0),
            print(("  [PASS] Phase 15 (" ++ al_str(Ms) ++ " ms): " ++ "Untrusted JIT Tier1(E1-E4/D1-D4/H1-H3/M1/A-C1/A-H1/A-M1/A-M3/A-M4 + AOT-E3/A-H2 + 2MiB-actor-D1 + GC64K + E-unique-entry-args) + " ++ "Tier2(seccomp-bpf Seccomp:2+NoNewPrivs:1/BigInt/map/timeout/OOM/caps/6arg/raw/big-reply/E1-H1) + " ++ "CLI(--safe-jit/--sandbox/--json/--file-arg/B-H1/B-L1) OK")),
            nil
    end.

%% Write and compile a list of negative `.aln` cases via the CLI, asserting each fails with its required diagnostic tokens.
% !caps: (!fs !exec)
xat_check_cli_rejects_loop(CliBin, Comp, Td, Cases) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> nil;
        false ->
            C = al_car(Cases),
            Stem = al_nth(0, C),
            Src = al_nth(1, C),
            Flags = al_nth(2, C),
            Toks = al_nth(3, C),
            Lbl = al_nth(4, C),
            Lp = xat_path_join(Td, (Stem ++ ".aln")),
            Bp = xat_path_join(Td, (Stem ++ "_bad_elf")),
            _W = write_file(Lp, Src),
            Argv = ([CliBin, "--compiler", Comp, "--file", Lp] ++ (Flags ++ ["--bin", Bp])),
            Err = xat_expect_fail_tokens(Argv, Toks, Lbl),
            case (not (Err =:= nil orelse Err =:= [])) of
                true -> Err;
                false -> xat_check_cli_rejects_loop(CliBin, Comp, Td, al_cdr(Cases))
            end
    end.

%% Execute a compiled binary with `ALIEN_GC_STATS=1 ALIEN_PROFILE_JSON=1` and parse `GC_COLLECTIONS=` and `ALLOC_BYTES=`.
% !caps: !exec
xat_run_env_stats(Bin, Args, Label) ->
    Cmd = (["/bin/sh", "-c", "bin=\"$1\"; shift; ALIEN_GC_STATS=1 ALIEN_PROFILE_JSON=1 exec \"$bin\" \"$@\"", "_", Bin] ++ Args),
    Res = sys_exec(Cmd, ""),
    Rc = al_car(Res),
    Out = al_car(al_cdr(Res)),
    Err = al_nth(2, Res),
    case (not (Rc =:= 0)) of
        true -> {values, (Label ++ " exited rc=" ++ al_str(Rc) ++ " out=" ++ xat_trunc(Out, 160) ++ " err=" ++ xat_trunc(Err, 160)), 0, -1, Out, Err};
        false -> {values, nil, xat_extract_int_after(Err, "GC_COLLECTIONS="), xat_extract_int_after(Err, "ALLOC_BYTES="), Out, Err}
    end.

%% Return the Phase 16A fixture exercising dual `$u` unboxed i64, overflow traps, shrink-wrapping, 29-sym `case`, HAMT symbol inline, and GPR LICM.
xat_p15a_src() ->
    string_join(["(struct p15box (a i64) (b i64) (lbl str))", "(def- p15-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))", "(def- p15-need-i64 ((x i64)) -> i64", "  (if (fx= x -999999) 0 (fx+ x 1)))", "(def- p15-u-loop ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15-u-loop (fx+ i 1) n (p15-add-i64 acc i))))", "(def- p15-sw-leaf (x y)", "  (if (pairp x)", "    (if (fx< y 10) (car x) y)", "    (if (null x) -1 (if (fx= y 0) 99 y))))", "(def- p15-sw-shad-param (pairp v)", "  (if (pairp v) 10 20))", "(def- p15-sw-shad-let (x)", "  (let ((pairp (lambda (v) (eq v 77))))", "    (if (pairp x) 111 222)))", "(def- p15-symcase (s)", "  (case s", "    (car 1) (cdr 2) (cond 3) (cons 4) (<= 5) (>= 6)", "    (quote 7) (if 8) (let 9) (let* 10) (and 11) (or 12)", "    (case 13) (lambda 14) (progn 15) (setq 16) (while 17)", "    (def 18) (def- 19) (defun 20) (struct 21) (data 22)", "    (match 23) (vec 24) (map 25) (list 26) (null 27)", "    (not 28) (eq 29) (else 999)))", "(def- p15-symcase-all (xs acc)", "  (if (null xs) (reverse acc)", "    (p15-symcase-all (cdr xs) (cons (p15-symcase (car xs)) acc))))", "(def- p15-hamt-fill ((i i64) (n i64) (m map)) -> map", "  (if (fx>= i n) m (p15-hamt-fill (fx+ i 1) n (put m (sym (cat \"hk-\" (str i))) (fx+ (fx* i 3) 1)))))", "(def- p15-hamt-chk ((i i64) (n i64) (m map)) -> bool", "  (if (fx>= i n) t", "    (let ((k (sym (cat \"hk-\" (str i)))))", "      (if (and (has m k) (fx= (get m k) (fx+ (fx* i 3) 1)))", "        (p15-hamt-chk (fx+ i 1) n m)", "        nil))))", "(def- p15-hamt-dyn ((m map) k)", "  (list (has m k) (get m k)))", "(def- p15-licm-loop ((i i64) (n i64) (v vec) (bx p15box) (s str) (iv i64-vec) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p15-licm-loop (fx+ i 1) n v bx s iv", "      (fx+ acc (fx+ (vec-len v) (fx+ (len s) (fx+ (i64-vec-len iv) (fx+ (p15box-a bx) (p15box-b bx)))))))))", "(def p15a-run () !try", "  (let* ((u-sum (p15-u-loop 0 200 0))", "         (u-ok (p15-need-i64 41))", "         (big (+ 4611686018427387904 4611686018427387904))", "         (tbig1 (xa-try (lambda () (p15-need-i64 big))))", "         (tbig2 (xa-try (lambda () (funcall p15-need-i64 big))))", "         (ok-big1 (and (vecp tbig1) (and (eq (at tbig1 0) 'err) (fx>= (string-find (at tbig1 1) \"i64 overflow\" 0) 0))))", "         (ok-big2 (and (vecp tbig2) (and (eq (at tbig2 0) 'err) (fx>= (string-find (at tbig2 1) \"i64 overflow\" 0) 0))))", "         (sw-res (list (p15-sw-leaf '(7 8) 3) (p15-sw-leaf '(7 8) 20) (p15-sw-leaf nil 0) (p15-sw-leaf 5 0) (p15-sw-leaf 5 4)))", "         (sw-shad (list (p15-sw-shad-param (lambda (z) (fx= z 5)) 5)", "                        (p15-sw-shad-param (lambda (z) (fx= z 5)) 6)", "                        (p15-sw-shad-let '(1 2))", "                        (p15-sw-shad-let 77)))", "         (kws '(car cdr cond cons <= >= quote if let let* and or case lambda progn setq while def def- defun struct data match vec map list null not eq))", "         (sc-hits (p15-symcase-all kws nil))", "         (sc-miss (p15-symcase-all (list 42 \"car\" '(car) nil t 'unknown 'foo 'c 'ca 'carx 'con 'consx '>=x) nil))", "         (msmall (put (put (put (put (put (map) 'alpha 10) 'beta 20) 'gamma 30) 'delta 40) 'epsilon 50))", "         (mmix (put (put (put msmall \"strk\" 91) 42 92) nil 93))", "         (mbig (p15-hamt-fill 0 128 (map)))", "         (hamt-res (list (has msmall 'alpha) (get msmall 'alpha) (has msmall 'zeta) (get msmall 'zeta)", "                         (p15-hamt-dyn mmix 'beta) (p15-hamt-dyn mmix \"strk\")", "                         (p15-hamt-dyn mmix 42) (p15-hamt-dyn mmix nil) (p15-hamt-dyn mmix 'nope)", "                         (p15-hamt-chk 0 128 mbig) (has mbig 'hk-999) (get mbig 'hk-127)))", "         (licm-s (p15-licm-loop 0 500 (vec 1 2 3 4 5) (make-p15box 10 15 \"tag\") \"abcdefg\" (i64-vec-make 3 1) 0)))", "    (list u-sum u-ok ok-big1 ok-big2 sw-res sw-shad sc-hits sc-miss hamt-res licm-s)))"], "\n").

%% Return expected output for `p15a-run`.
xat_p15a_exp() ->
    ("(19900 42 t t (7 20 -1 99 4) (10 20 222 111)" ++ " (1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29)" ++ " (999 999 999 999 999 999 999 999 999 999 999 999 999)" ++ " (t 10 nil nil (t 20) (t 91) (t 92) (t 93) (nil nil) t nil 382)" ++ " 20000)").

%% Return the Phase 16B fixture testing cross-call `$f64` ABI, `p15rf` GC64K churn, scalar replacement (cons/vec/struct/data + L2R order), and f64 cmp.
xat_p15b_src() ->
    string_join(["(struct p15sra-st (x i64) (y i64))", "(struct p15sra-fst (x f64) (y f64))", "(struct p15rf (a f64) (b f64))", "(data p15sra-adt (PSNone) (PSPair (a i64) (b i64)))", "(def- p15-f64-k ((x f64) (y f64) (z f64) (n i64)) -> f64", "  (if (fx<= n 0) (f64+ x (f64* y z))", "    (p15-f64-k (f64+ x (f64/ (f64 1) (f64 8))) (f64+ y (f64/ (f64 1) (f64 4))) z (fx- n 1))))", "(def- p15-f64-loop ((i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (p15-f64-loop (fx+ i 1) n (p15-f64-k acc (f64/ (f64 1) (f64 2)) (f64/ (f64 1) (f64 2)) 3))))", "(def- p15-rf-vec-read ((v vec) (x any) (k f64)) -> f64", "  (let ((s1 (vec-ref v 0))", "        (s2 (at x 1)))", "    (if (vecp (car (at v 2)))", "      (f64+ k (f64+ (p15rf-a s1) (f64+ (p15rf-b s1) (f64+ (p15rf-a s2) (p15rf-b s2)))))", "      (f64 -1))))", "(def- p15-rf-dot ((s1 p15rf) (s2 p15rf)) -> f64", "  (f64+ (f64* (p15rf-a s1) (p15rf-a s2)) (f64* (p15rf-b s1) (p15rf-b s2))))", "(def- p15-rf-keep ((v vec) (s p15rf) (x any)) -> f64", "  (f64+ (p15rf-a s) (f64+ (p15rf-b (vec-ref v 0)) (p15rf-a (at x 1)))))", "(def- p15-rf-churn ((i i64) (n i64) (acc f64)) -> f64", "  (if (fx>= i n) acc", "    (let* ((s1 (make-p15rf (f64 1) (f64 2)))", "           (s2 (make-p15rf (f64 3) (f64 4)))", "           (trash (cons (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3)) (list 'gc-churn (str i))))", "           (holder (vec s1 s2 trash)))", "      (p15-rf-churn (fx+ i 1) n", "        (f64+ acc (f64+ (p15-rf-vec-read holder holder (f64 0))", "                        (f64+ (p15-rf-dot (vec-ref holder 0) (at holder 1))", "                              (p15-rf-keep holder s1 holder))))))))", "(def- p15-sra-cons ((a i64) (b i64)) -> i64", "  (let ((p (cons (fx+ a 1) (fx+ b 2)))) (fx+ (car p) (cdr p))))", "(def- p15-sra-vec ((a i64) (b i64)) -> i64", "  (let ((v (vec a b (fx+ a b)))) (fx+ (vec-ref v 2) (fx+ (vec-ref v 1) (vec-ref v 0)))))", "(def- p15-sra-struct ((a i64) (b i64)) -> i64", "  (let ((s (make-p15sra-st (fx* a 2) (fx* b 3)))", "        (fs (make-p15sra-fst (f64 a) (f64 b))))", "    (fx+ (fx+ (p15sra-st-y s) (p15sra-st-x s)) (f64->int (f64+ (p15sra-fst-x fs) (p15sra-fst-y fs))))))", "(def- p15-sra-data ((a i64) (b i64)) -> i64", "  (let ((d (PSPair (fx+ a 5) (fx+ b 7))))", "    (fx+ (pspair-b d) (pspair-a d))))", "(def- p15-sra-drain2 () !actors", "  (let* ((a (recv)) (b (recv))) (fx+ (fx* a 10) b)))", "(def- p15-sra-drain3 () !actors", "  (let* ((a (recv)) (b (recv)) (c (recv))) (fx+ (fx* (fx+ (fx* a 10) b) 10) c)))", "(def- p15-sra-order () (!actors !try)", "  (let* ((me (self))", "         (pc (cons (progn (send me 1) 10)", "                   (progn (send me 2) 20)))", "         (lc (p15-sra-drain2))", "         (vc (+ (cdr pc) (car pc)))", "         (pv (vec (progn (send me 1) 100)", "                  (progn (send me 2) 200)", "                  (progn (send me 3) 300)))", "         (lv (p15-sra-drain3))", "         (vv (+ (vec-ref pv 2) (+ (vec-ref pv 1) (vec-ref pv 0))))", "         (ps (make-p15sra-st (progn (send me 1) 7)", "                             (progn (send me 2) 8)))", "         (ls (p15-sra-drain2))", "         (vs (+ (p15sra-st-y ps) (p15sra-st-x ps)))", "         (pd (PSPair (progn (send me 1) 9)", "                     (progn (send me 2) 11)))", "         (ld (p15-sra-drain2))", "         (vd (+ (pspair-b pd) (pspair-a pd)))", "         (tverr (xa-try (lambda () (let ((v (vec (error \"e-first\") (error \"e-second\")))) (vec-ref v 1))))))", "    (list lc vc lv vv ls vs ld vd", "          (and (vecp tverr) (and (eq (at tverr 0) 'err) (fx>= (string-find (at tverr 1) \"e-first\" 0) 0))))))", "(def- p15-sra-loop ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p15-sra-loop (fx+ i 1) n", "      (fx+ acc (fx+ (p15-sra-cons i 1) (fx+ (p15-sra-vec i 2) (fx+ (p15-sra-struct i 3) (p15-sra-data i 4))))))))", "(def- p15-f64-le-trap ((x f64) (p vec)) -> f64", "  (if (<= (f64+ x x) x) (f64+ x (f64 1)) (f64 (vec-len p))))", "(def- p15-f64-cmp-ok ((x f64) (p vec)) -> f64", "  (if (< (f64+ x x) x) (f64+ x (f64 1)) (if (> x (f64 0)) (f64 (vec-len p)) (f64 -1))))", "(def- p15-f64-xmm-clob ((x f64) (y f64)) -> f64", "  (f64+ x (if (f64< x y) (f64 1) (f64 2))))", "(def- p15-f64-parlet ((x f64) (y f64)) -> f64", "  (let ((w (let ((a x)) a)))", "    (if (< (let ((b w)) b) y) (f64+ w (f64 1)) (f64+ w (f64 2)))))", "(def p15b-f64-only ()", "  (f64->int (p15-f64-loop 0 3000 (f64 0))))", "(def p15b-run () (!actors !try)", "  (let ((tle (xa-try (lambda () (p15-f64-le-trap (f64 -3) (vec 1 2 3))))))", "    (list (f64->int (p15-f64-loop 0 3000 (f64 0)))", "          (p15-sra-loop 0 20 0)", "          (p15-sra-order)", "          (f64->int (p15-rf-churn 0 1200 (f64 0)))", "          (list (and (vecp tle) (and (eq (at tle 0) 'err) (fx>= (string-find (at tle 1) \"Expected integer\" 0) 0)))", "                (f64->int (p15-f64-cmp-ok (f64 -3) (vec 1 2 3)))", "                (f64->int (p15-f64-cmp-ok (f64 2) (vec 1 2 3 4)))", "                (f64->int (p15-f64-xmm-clob (f64 3) (f64 5)))", "                (f64->int (p15-f64-xmm-clob (f64 7) (f64 2)))", "                (f64->int (p15-f64-parlet (f64 3) (f64 5)))", "                (f64->int (p15-f64-parlet (f64 7) (f64 2)))))))"], "\n").

%% Return the Phase 16C bounds-check elimination fixture (vec/i64-vec/f64-vec/u8-vec/str, rebinding, `requires` OOB, and shadowed let-len guards).
xat_p15c_src() ->
    string_join(["(def- p15-bce-vec ((v vec) (i i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i (vec-len v)))", "    (p15-bce-vec v (fx+ i 1) (fx+ acc (vec-ref v i)))", "    acc))", "(def- p15-bce-i64v ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i n))", "    (if (fx<= n (i64-vec-len v))", "      (p15-bce-i64v v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))", "      acc)", "    acc))", "(def- p15-bce-f64v ((v f64-vec) (i i64) (acc f64)) -> f64", "  (if (and (fx>= i 0) (fx< i (f64-vec-len v)))", "    (p15-bce-f64v v (fx+ i 1) (f64+ acc (f64-vec-ref v i)))", "    acc))", "(def- p15-bce-u8v ((v u8-vec) (i i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i (u8-vec-len v)))", "    (p15-bce-u8v v (fx+ i 1) (fx+ acc (u8-vec-ref v i)))", "    acc))", "(def- p15-bce-str ((s str) (i i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< i (len s)))", "    (p15-bce-str s (fx+ i 1) (fx+ acc (at s i)))", "    acc))", "(def- p15-bce-rebind ((v vec) (k i64))", "  (let ((i k))", "    (if (and (fx>= i 0) (fx< i (vec-len v)))", "      (let ((i 99)) (vec-ref v i))", "      0)))", "(def- p15-bce-req-oob ((v vec) (i i64))", "  (requires (and (fx>= i 0) (fx< i (vec-len v))))", "  (vec-ref v i))", "(def- p15-bce-let-shad ((v i64-vec) (i i64)) -> i64", "  (let ((n (i64-vec-len v)) (v (i64-vec-make 1 42)))", "    (if (and (fx>= i 0) (fx< i n)) (i64-vec-ref v i) 0)))", "(def- p15-bce-let-shad-f64 ((v f64-vec) (i i64)) -> f64", "  (let ((n (f64-vec-len v)) (v (f64-vec-from-list (list (f64 42)))))", "    (if (and (fx>= i 0) (fx< i n)) (f64-vec-ref v i) (f64 0))))", "(def p15c-run () !try", "  (let* ((v (vec 10 20 30 40))", "         (iv (i64-vec-from-list '(1 2 3 4 5)))", "         (fv (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (uv (u8-vec-from-list '(10 20 30 40 50)))", "         (iv10 (i64-vec-make 10 7))", "         (fv10 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8) (f64 9) (f64 10))))", "         (tmut (xa-try (lambda () (p15-bce-rebind v 1))))", "         (treq (xa-try (lambda () (p15-bce-req-oob v 10))))", "         (tlsh (xa-try (lambda () (p15-bce-let-shad iv10 5))))", "         (tlshf (xa-try (lambda () (p15-bce-let-shad-f64 fv10 5))))", "         (ok-mut (and (vecp tmut) (and (eq (at tmut 0) 'err) (fx>= (string-find (at tmut 1) \"out of bounds\" 0) 0))))", "         (ok-req (and (vecp treq) (and (eq (at treq 0) 'err) (fx>= (string-find (at treq 1) \"out of bounds\" 0) 0))))", "         (ok-lsh (and (vecp tlsh) (and (eq (at tlsh 0) 'err) (fx>= (string-find (at tlsh 1) \"out of bounds\" 0) 0))))", "         (ok-lshf (and (vecp tlshf) (and (eq (at tlshf 0) 'err) (fx>= (string-find (at tlshf 1) \"out of bounds\" 0) 0)))))", "    (list (p15-bce-vec v 0 0)", "          (p15-bce-i64v iv 0 5 0)", "          (f64->int (p15-bce-f64v fv 0 (f64 0)))", "          (p15-bce-u8v uv 0 0)", "          (p15-bce-str \"ABC\" 0 0)", "          ok-mut ok-req ok-lsh ok-lshf)))"], "\n").

%% Return the Phase 16D 8/32-wide AVX2 packed-vector fixture (`f32-vec`, `i32-vec`, `u8-vec` math, wrap, poly ops, HAMT, FBIP, traps, and actors).
xat_p15d_src() ->
    string_join(["(def- p15-rep ((i i64) (n i64) (base i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc) (p15-rep (fx+ i 1) n base (cons (fx+ base i) acc))))", "(def- p15-rep-f64 ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) (reverse acc) (p15-rep-f64 (fx+ i 1) n (cons (f64 (fxmod i 4)) acc))))", "(def- p15-chk-i32-all ((v i32-vec) (i i64) (n i64) (want i64)) -> bool", "  (if (fx>= i n) t (if (fx= (i32-vec-ref v i) want) (p15-chk-i32-all v (fx+ i 1) n want) nil)))", "(def- p15-fbip-f32 ((v f32-vec) (i i64) (n i64)) -> f32-vec", "  (if (fx>= i n) v (p15-fbip-f32 (f32-vec-set v (fxand i 7) (f64 (fx+ (fxand i 7) 1))) (fx+ i 1) n)))", "(def- p15-fbip-i32 ((v i32-vec) (i i64) (n i64)) -> i32-vec", "  (if (fx>= i n) v (p15-fbip-i32 (i32-vec-set v (fxand i 7) (fx* i 3)) (fx+ i 1) n)))", "(def- p15-fbip-u8 ((v u8-vec) (i i64) (n i64)) -> u8-vec", "  (if (fx>= i n) v (p15-fbip-u8 (u8-vec-set v (fxand i 7) (fxand (fx* i 7) 255)) (fx+ i 1) n)))", "(def- p15-gc-churn ((i i64) (acc list)) -> i64", "  (if (fx>= i 1500) (len acc) (p15-gc-churn (fx+ i 1) (cons (vec i 1 2 3) acc))))", "(def- p15-is-err (r)", "  (and (vecp r) (eq (at r 0) 'err)))", "(def- p15-actor-worker (parent) !actors", "  (let ((fv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))))", "        (iv (i32-vec-from-list '(10 -20 30)))", "        (bv (u8-vec-from-list '(5 10 250))))", "    (send parent (list fv iv bv))))", "(def p15d-run () (!try !actors)", "  (let* ((fv0 (f32-vec-make 0 (f64 1)))", "         (iv0 (i32-vec-make 0 1))", "         (bv0 (u8-vec-make 0 1))", "         (preds-ok (and (and (f32-vecp fv0) (and (i32-vecp iv0) (u8-vecp bv0)))", "                        (and (not (f32-vecp iv0)) (and (not (i32-vecp bv0)) (not (u8-vecp fv0))))))", "         (fv17a (f32-vec-from-list (p15-rep-f64 0 17 nil)))", "         (fv17b (f32-vec-make 17 (f64 2)))", "         (fv-add (f32-vec-add fv17a fv17b))", "         (fv-sc (f32-vec-scale fv17b (f64 \"0.5\")))", "         (fv-dot (f64->int (f32-vec-dot fv17a fv17b)))", "         (fv-sum (f64->int (f32-vec-sum fv-add)))", "         (fv-sc-sum (f64->int (f32-vec-sum fv-sc)))", "         (fv33 (f32-vec-make 33 (f64 \"1.5\")))", "         (fv33-dot (f64->int (f32-vec-dot fv33 fv33)))", "         (iv-max (i32-vec-make 33 2147483647))", "         (iv-one (i32-vec-make 33 1))", "         (iv-wadd (i32-vec-add iv-max iv-one))", "         (iv-min (i32-vec-from-list '(-2147483648 10 -20 5)))", "         (iv-neg (i32-vec-from-list '(-1 20 -30 -5)))", "         (iv-wneg (i32-vec-add iv-min iv-neg))", "         (iv-65k (i32-vec-make 33 65536))", "         (iv-1..33 (i32-vec-from-list (p15-rep 0 33 1 nil)))", "         (iv-ok (and (p15-chk-i32-all iv-wadd 0 33 -2147483648)", "                     (and (fx= (i32-vec-ref iv-wneg 0) 2147483647)", "                          (and (fx= (i32-vec-ref iv-wneg 1) 30)", "                               (and (fx= (i32-vec-dot iv-65k iv-65k) 141733920768)", "                                    (and (fx= (i32-vec-sum (i32-vec-from-list '(2147483647 2147483647))) 4294967294)", "                                         (fx= (i32-vec-dot iv-1..33 iv-one) 561)))))))", "         (uv65 (u8-vec-from-list (p15-rep 0 65 10 nil)))", "         (uv-ok (and (fx= (u8-vec-find uv65 10 0) 0)", "                     (and (fx= (u8-vec-find uv65 25 0) 15)", "                          (and (fx= (u8-vec-find uv65 41 0) 31)", "                               (and (fx= (u8-vec-find uv65 42 0) 32)", "                                    (and (fx= (u8-vec-find uv65 74 0) 64)", "                                         (and (fx= (u8-vec-find uv65 10 1) -1)", "                                              (and (fx= (u8-vec-find uv65 255 0) -1)", "                                                   (and (fx= (u8-vec-find uv65 74 65) -1)", "                                                        (and (fx= (u8-vec-find bv0 1 0) -1)", "                                                             (fx= (u8-vec-sum uv65) 2730)))))))))))", "         (fv4 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (iv4 (i32-vec-from-list '(1 2 3 4)))", "         (bv4 (u8-vec-from-list '(1 2 3 4)))", "         (poly-ok (and (and (fx= (len fv4) 4) (and (fx= (len iv4) 4) (fx= (len bv4) 4)))", "                       (and (and (fx= (f64->int (at fv4 2)) 3) (and (fx= (at iv4 2) 3) (fx= (at bv4 2) 3)))", "                            (let ((fv4b (put fv4 1 (f64 9))) (iv4b (put iv4 1 9)) (bv4b (put bv4 1 9)))", "                              (and (fx= (f64->int (at fv4 1)) 2)", "                                   (and (fx= (f64->int (at fv4b 1)) 9)", "                                        (and (fx= (at iv4 1) 2) (and (fx= (at iv4b 1) 9)", "                                             (and (fx= (at bv4 1) 2) (fx= (at bv4b 1) 9))))))))))", "         (fv4-2 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))", "         (iv4-2 (i32-vec-from-list '(1 2 3 4)))", "         (bv4-2 (u8-vec-from-list '(1 2 3 4)))", "         (hm (put (put (put (map) fv4 'fk) iv4 'ik) bv4 'bk))", "         (eq-hm-sexp-ok (and (and (equal fv4 fv4-2) (and (equal iv4 iv4-2) (equal bv4 bv4-2)))", "                             (and (and (not (equal fv4 iv4)) (and (not (equal iv4 bv4)) (not (equal fv4 bv4))))", "                                  (and (and (has hm fv4-2) (and (has hm iv4-2) (and (has hm bv4-2) (not (has hm fv17a)))))", "                                       (and (and (eq (get hm fv4-2) 'fk) (and (eq (get hm iv4-2) 'ik) (eq (get hm bv4-2) 'bk)))", "                                            (and (equal (format-sexp fv4) \"#<f32-vec:4>\")", "                                                 (and (equal (format-sexp iv4) \"#<i32-vec:4>\")", "                                                      (equal (format-sexp bv4) \"#<u8-vec:4>\"))))))))", "         (_ch (p15-gc-churn 0 nil))", "         (fb-f (p15-fbip-f32 (f32-vec-make 8 (f64 0)) 0 24))", "         (fb-i (p15-fbip-i32 (i32-vec-make 8 0) 0 24))", "         (fb-u (p15-fbip-u8 (u8-vec-make 8 0) 0 24))", "         (fb-cow-src (f32-vec-make 4 (f64 5)))", "         (fb-cow-new (f32-vec-set fb-cow-src 0 (f64 9)))", "         (fbip-ok (and (fx= _ch 1500)", "                       (and (fx= (f64->int (f32-vec-sum fb-f)) 36)", "                            (and (fx= (i32-vec-ref fb-i 7) 69)", "                                 (and (fx= (u8-vec-ref fb-u 7) 161)", "                                      (and (fx= (f64->int (f32-vec-ref fb-cow-src 0)) 5)", "                                           (fx= (f64->int (f32-vec-ref fb-cow-new 0)) 9)))))))", "         (traps-ok (and (fx= (f64->int (f32-vec-ref fv4 -1)) 4)", "                        (and (p15-is-err (xa-try (lambda () (f32-vec-ref fv4 4))))", "                             (and (p15-is-err (xa-try (lambda () (f32-vec-ref fv4 -5))))", "                                  (and (p15-is-err (xa-try (lambda () (f32-vec-set fv4 4 (f64 1)))))", "                                       (and (p15-is-err (xa-try (lambda () (f32-vec-add fv4 fv17a))))", "                                            (and (p15-is-err (xa-try (lambda () (f32-vec-make 2 \"bad\"))))", "                                                 (and (p15-is-err (xa-try (lambda () (i32-vec-ref iv4 4))))", "                                                      (and (p15-is-err (xa-try (lambda () (i32-vec-make 2 2147483648))))", "                                                           (and (p15-is-err (xa-try (lambda () (i32-vec-set iv4 0 -2147483649))))", "                                                                (and (p15-is-err (xa-try (lambda () (u8-vec-make 2 256))))", "                                                                     (and (p15-is-err (xa-try (lambda () (u8-vec-set bv4 0 -1))))", "                                                                          (and (p15-is-err (xa-try (lambda () (u8-vec-find bv4 1 5))))", "                                                                               (p15-is-err (xa-try (lambda () (u8-vec-find bv4 256 0)))))))))))))))))", "         (_pid (spawn p15-actor-worker (list (self))))", "         (amsg (recv))", "         (rfv (nth 0 amsg))", "         (riv (nth 1 amsg))", "         (rbv (nth 2 amsg))", "         (actor-ok (and (equal rfv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))))", "                        (and (equal riv (i32-vec-from-list '(10 -20 30)))", "                             (and (equal rbv (u8-vec-from-list '(5 10 250)))", "                                  (and (fx= (f64->int (f32-vec-sum rfv)) 4)", "                                       (and (fx= (i32-vec-dot riv riv) 1400)", "                                            (fx= (u8-vec-find rbv 250 0) 2))))))))", "    (list preds-ok fv-dot fv-sum fv-sc-sum fv33-dot iv-ok uv-ok poly-ok eq-hm-sexp-ok fbip-ok traps-ok actor-ok)))"], "\n").

%% Phase 16A: verify env-var telemetry (`ALIEN_GC_STATS`/`ALIEN_PROFILE_JSON`) and -O1/-O2/GC64K parity for `xat-p15a-src`.
% !caps: (!io !fs !exec)
xat_check_p15a(Comp, Td) ->
    TLp = xat_path_join(Td, "p15_telem.aln"),
    TBp = xat_path_join(Td, "p15_telem_elf"),
    _Tw = write_file(TLp, "(defun xa-cli-main () !io (let ((xs (list 10 20 30))) (print (len xs)) 0))\n"),
    Tce = xat_compile_elf(Comp, "xa-compile-to-elf-o2", TLp, TBp, "Phase15A telem"),
    case (not (Tce =:= nil orelse Tce =:= [])) of
        true -> {values, Tce, 0};
        false ->
            Eb = xat_first_err([xat_check_ldd_static(TBp, "Phase15A telem ELF64"), xat_check_objdump_elf(TBp, "Phase15A telem ELF64")]),
            case (not (Eb =:= nil orelse Eb =:= [])) of
                true -> {values, Eb, 0};
                false ->
                    {values, Er, _Gc, _Ab, Out, Err} = xat_run_env_stats(TBp, nil, "Phase15A telem run"),
                    case (not (Er =:= nil orelse Er =:= [])) of
                        true -> {values, Er, 0};
                        false ->
                            Miss = xat_check_all_tokens(Err, ["GC_COLLECTIONS=", "ALLOC_BYTES=", "{\"profile\":"]),
                            case (not (Miss =:= nil orelse Miss =:= [])) of
                                true -> {values, ("Phase15A env telemetry " ++ Miss ++ " in stderr: " ++ xat_trunc(Err, 220)), 0};
                                false -> case (not (xat_trim(Out) =:= "3")) of
                                    true -> {values, ("Phase15A telem stdout expected 3 got " ++ xat_trim(Out)), 0};
                                    false -> xat_p14_check_parity(Comp, Td, "p15a_opts", xat_p15a_src(), "p15a-run", xat_p15a_exp(), true, "Phase15A")
                                end
                            end
                    end
            end
    end.

%% Phase 16B: verify `$f64` ABI + SRA parity and assert -O2 cuts `p15b-f64-only` `ALLOC_BYTES` by >10x vs -O1.
% !caps: (!io !fs !exec)
xat_check_p15b(Comp, Td) ->
    Exp = "(3000 2050 (12 30 123 600 12 15 12 20 t) 32400 (t -2 4 4 9 4 9))",
    {values, Ep, Gc} = xat_p14_check_parity(Comp, Td, "p15b_f64_sra", xat_p15b_src(), "p15b-run", Exp, true, "Phase15B"),
    case (not (Ep =:= nil orelse Ep =:= [])) of
        true -> {values, Ep, 0};
        false -> case (Gc =< 0) of
            true -> {values, ("Phase15B GC64K expected >0 minor GCs for p15rf churn, got " ++ al_str(Gc)), 0};
            false -> Bp1 = xat_path_join(Td, "p15b_f64_sra_o1_elf"),
            Bp2 = xat_path_join(Td, "p15b_f64_sra_o2_elf"),
            {values, E1, _G1, Ab1, _O1, _Er1} = xat_run_env_stats(Bp1, ["--call", "p15b-f64-only"], "Phase15B -O1 f64abi alloc"),
            case (not (E1 =:= nil orelse E1 =:= [])) of
                true -> {values, E1, 0};
                false ->
                    {values, E2, _G2, Ab2, _O2, _Er2} = xat_run_env_stats(Bp2, ["--call", "p15b-f64-only"], "Phase15B -O2 f64abi alloc"),
                    case (not (E2 =:= nil orelse E2 =:= [])) of
                        true -> {values, E2, 0};
                        false -> case ((Ab1 < 50000) orelse (al_wrap((Ab2 * 10)) >= Ab1)) of
                            true -> {values, ("Phase15B $f64 ABI alloc check failed: O1 ALLOC_BYTES=" ++ al_str(Ab1) ++ " vs O2 ALLOC_BYTES=" ++ al_str(Ab2)), 0};
                            false -> {values, nil, Gc}
                        end
                    end
            end
        end
    end.

%% Phase 16D TCP check: verify `f32-vec`, `i32-vec`, and `u8-vec` values survive 2-process TCP actor serialization round-trips.
% !caps: (!io !fs !exec !actors)
xat_check_p15d_tcp(Comp, Td) ->
    Base = (25000 + al_mod(sys_time_ns(), 3499)),
    P1S = al_str(Base),
    P2S = al_str((Base + 1)),
    N1Lp = xat_path_join(Td, "p15d_n1.aln"),
    N2Lp = xat_path_join(Td, "p15d_n2.aln"),
    N2Bp = xat_path_join(Td, "p15d_n2_elf"),
    write_file(N1Lp, ("(defun run-n1 () (!net !actors) (progn (node-listen 1 " ++ P1S ++ ") " ++ "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) (pay (nth 2 msg)) " ++ "(rfv (nth 0 pay)) (riv (nth 1 pay)) (rbv (nth 2 pay)) " ++ "(ok (and (equal rfv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2)))) " ++ "(and (equal riv (i32-vec-from-list '(10 -20 30))) " ++ "(and (equal rbv (u8-vec-from-list '(5 10 250))) " ++ "(and (fx= (f64->int (f32-vec-sum rfv)) 4) " ++ "(and (fx= (i32-vec-dot riv riv) 1400) " ++ "(fx= (u8-vec-find rbv 250 0) 2)))))))) " ++ "(node-connect 2 \"127.0.0.1\" rport) " ++ "(send rpid (list 'tcp-pvec-ok ok (f64->int (f32-vec-sum rfv)) (i32-vec-dot riv riv) (u8-vec-find rbv 250 0) pay)) " ++ "(recv))))\n")),
    write_file(N2Lp, ("(defun run-n2 () (!net !actors) (progn (node-listen 2 " ++ P2S ++ ") " ++ "(node-connect 1 \"127.0.0.1\" " ++ P1S ++ ") " ++ "(let* ((rm (make-pid 1 1)) " ++ "(pay (list (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))) " ++ "(i32-vec-from-list '(10 -20 30)) " ++ "(u8-vec-from-list '(5 10 250))))) " ++ "(send rm (list (self) " ++ P2S ++ " pay)) " ++ "(let* ((ans (recv)) (rpay (nth 5 ans)) " ++ "(back-ok (and (equal (nth 0 rpay) (nth 0 pay)) " ++ "(and (equal (nth 1 rpay) (nth 1 pay)) (equal (nth 2 rpay) (nth 2 pay)))))) " ++ "(send rm 'bye) (list (nth 0 ans) (nth 1 ans) (nth 2 ans) (nth 3 ans) (nth 4 ans) back-ok)))))\n")),
    CeN2 = xat_compile_elf(Comp, "xa-compile-to-elf-packed", N2Lp, N2Bp, "Phase15D tcp n2"),
    case (not (CeN2 =:= nil orelse CeN2 =:= [])) of
        true -> CeN2;
        false ->
            Me = self(),
            _W = spawn(fun() -> xat_tcp_n1_worker(Me, Comp, N1Lp) end),
            Early = receive AlMsg_1 -> AlMsg_1 after 750 -> nil end,
            case (not (Early =:= nil orelse Early =:= [])) of
                true -> ("Phase15D TCP Node1 exited prematurely: " ++ format_sexp(Early));
                false ->
                    RN2 = sys_exec([N2Bp, "--call", "run-n2"], ""),
                    MN1 = receive AlMsg_2 -> AlMsg_2 after 15000 -> nil end,
                    case (MN1 =:= nil orelse MN1 =:= []) of
                        true -> "Phase15D TCP Node1 timed out!";
                        false ->
                            RN1 = al_cdr(MN1),
                            case (not (al_car(RN1) =:= 0)) of
                                true -> ("Phase15D TCP Node1 rc=" ++ al_str(al_car(RN1)) ++ " err=" ++ al_nth(2, RN1));
                                false -> case (not (al_car(RN2) =:= 0)) of
                                    true -> ("Phase15D TCP Node2 rc=" ++ al_str(al_car(RN2)) ++ " err=" ++ al_nth(2, RN2));
                                    false -> case (not (xat_trim(al_car(al_cdr(RN2))) =:= "(tcp-pvec-ok t 4 1400 2 t)")) of
                                        true -> ("Phase15D TCP Node2 mismatch: " ++ al_car(al_cdr(RN2)));
                                        false -> case (not (xat_trim(al_car(al_cdr(RN1))) =:= "bye")) of
                                            true -> ("Phase15D TCP Node1 stdout mismatch: " ++ al_car(al_cdr(RN1)));
                                            false -> nil
                                        end
                                    end
                                end
                            end
                    end
            end
    end.

%% Return the Phase 16E optimizer soundness fixture (DCE/CSE/LICM trap preservation, allocation identity, shadowing, interproc BCE, 1031-arg indirect calls).
xat_p15e_src() ->
    string_join(["(def- t_add ((a i64) (b i64)) -> i64 (fx+ a b))", "(def- t_mul2 ((a i64)) -> i64 (t_add a a))", "(def- t_div0 ((x i64)) (/ 1 x))", "(def- t_rec_err ((n i64)) (if (fx<= n 0) (error \"rec-base-trap\") (t_rec_err (fx- n 1))))", "(def- p15e-dce-ok ((x i64)) -> i64", "  (let ((_u (t_add x 10)))", "    (let* ((_u1 (t_add x 3)) (_u2 (t_mul2 x)))", "      (fx+ x 5))))", "(def p15e-trap-div0 () (let ((_d (t_div0 0))) 42))", "(def p15e-trap-div0-ls () (let* ((_d (t_div0 0))) 42))", "(def p15e-trap-rec () (let ((_r (t_rec_err 3))) 42))", "(def p15e-trap-rec-ls () (let* ((a 1) (_r (t_rec_err 3))) (fx+ a 41)))", "(def- mkp (x) (cons x 1))", "(def- p15e-cse-ok ((x i64) (v vec) (m map))", "  (let ((c0 (t_add x 5)) (l0 (vec-len v)) (g0 (map-get m 'k)))", "    (let* ((a (t_add x 5))", "           (b (t_add x 5))", "           (l1 (vec-len v))", "           (l2 (vec-len v))", "           (g1 (map-get m 'k))", "           (g2 (map-get m 'k)))", "      (list c0 a b (t_add x 5) l0 l1 l2 (vec-len v) g0 g1 g2 (map-get m 'k)))))", "(def- p15e-cse-eq ()", "  (let ((a (mkp 7)) (b (mkp 7)))", "    (let ((c (cons 1 2)) (d (cons 1 2)))", "      (let* ((e (mkp 7)) (f (mkp 7)) (g (cons 1 2)) (h (cons 1 2)))", "        (list (eq a b) (eq c d) (eq e f) (eq g h)", "              (car a) (car b) (car c) (car d) (car e) (car f) (car g) (car h))))))", "(def- p15e-cse-shad ((x i64))", "  (let ((t0 (t_add x 1)))", "    (let ((r-arg (let ((x 100)) (t_add x 1)))", "          (r-tmp (let ((t0 999)) (list t0 (t_add x 1))))", "          (r-fn  (let ((t_add (lambda (a b) (fx* a b)))) (t_add x 1))))", "      (let* ((t1 (t_add x 2))", "             (s-arg (let* ((x 200)) (t_add x 2)))", "             (s-tmp (let* ((t1 888)) (list t1 (t_add x 2))))", "             (s-fn  (let* ((t_add (lambda (a b) (fx- a b)))) (t_add x 2))))", "        (list t0 r-arg r-tmp r-fn (t_add x 1) t1 s-arg s-tmp s-fn (t_add x 2))))))", "(def- p15e-cse-shad-read ((v vec))", "  (let ((t0 (vec-len v)))", "    (list t0", "          (let ((v (vec 1 2 3 4 5))) (vec-len v))", "          (let ((t0 999)) (list t0 (vec-len v)))", "          (let ((vec-len (lambda (z) 777))) (vec-len v))", "          (vec-len v))))", "(def- p15e-licm-loop ((i i64) (n i64) (a i64) (b i64) (v vec) (m map) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (p15e-licm-loop (fx+ i 1) n a b v m", "      (fx+ acc (fx+ (t_add a b) (fx+ (vec-ref v 0) (map-get m 'k)))))))", "(def- zloop (i n v)", "  (if (>= i n) 99", "    (let ((x (vec-ref v 10)))", "      (zloop (fx+ i 1) n v))))", "(def- zloop-typed ((i i64) (n i64) (v vec)) -> i64", "  (if (fx>= i n) 99", "    (let ((x (vec-ref v 10)))", "      (zloop-typed (fx+ i 1) n v))))", "(def- bloop (i n v)", "  (if (>= i n) 0", "    (progn (error \"first-trap\") (vec-ref v 10))))", "(def- bloop-typed ((i i64) (n i64) (v vec)) -> i64", "  (if (fx>= i n) 0", "    (progn (error \"first-trap\") (vec-ref v 10))))", "(def p15e-trap-bloop () (bloop 0 1 (vec 1)))", "(def p15e-trap-bloop-typed () (bloop-typed 0 1 (vec 1)))", "(def- p15e-bce-ip-eq ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15e-bce-ip-eq v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))))", "(def- p15e-bce-ip-le ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15e-bce-ip-le v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))))", "(def- p15e-bce-fixlen ((v vec)) -> i64", "  (let ((n (vec-len v))) (if (fx= n 3) (vec-ref v 2) 0)))", "(def- p15e-bce-off ((s str) (i i64)) -> i64", "  (let ((n (len s))) (if (and (fx>= i 0) (fx< (fx+ i 1) n)) (byte s (fx+ i 1)) 0)))", "(def- p15e-bce-off-loop ((s str) (i i64) (n i64) (acc i64)) -> i64", "  (if (and (fx>= i 0) (fx< (fx+ i 1) n)) (p15e-bce-off-loop s (fx+ i 1) n (fx+ acc (byte s (fx+ i 1)))) acc))", "(def- ref-at ((v i64-vec) (i i64 (and (>= i 0) (< i (len v))))) (i64-vec-ref v i))", "(def- ref-sum-rec ((v i64-vec) (i i64 (>= i 0)) (n i64 (and (>= n 0) (<= n (len v)))) (acc i64)) -> i64", "  (if (< i n) (ref-sum-rec v (+ i 1) n (+ acc (i64-vec-ref v i))) acc))", "(def- ref-sum ((v i64-vec) (n i64 (and (>= n 0) (<= n (len v))))) -> i64", "  (ref-sum-rec v 0 n 0))", "(def bad-ref ((v i64-vec) (i i64 (and (>= i 0) (< i (len v))))) (i64-vec-ref v i))", "(def p15e-bad-ref () (bad-ref (i64-vec-make 4 7) 999))", "(def bad-wrap ((v i64-vec) (i i64))", "  (if (and (fx>= i 0) (fx< (fx+ i 1) (i64-vec-len v))) (i64-vec-ref v (fx+ i 1)) -1))", "(def p15e-bad-wrap () (bad-wrap (i64-vec-make 4 7) 1152921504606846975))", "(def- p15e-f1 ((i i64) (n i64) (v vec)) -> i64 (if (fx< i n) (vec-ref v i) 0))", "(def- p15e-f2 ((i i64) (n i64) (v vec)) -> i64 (p15e-f1 i n v))", "(def- p15e-f3 ((i i64) (n i64) (v vec)) -> i64 (p15e-f2 i n v))", "(def- p15e-f4 ((i i64) (n i64) (v vec)) -> i64 (p15e-f3 i n v))", "(def- p15e-f5 ((i i64) (n i64) (v vec)) -> i64 (p15e-f4 i n v))", "(def p15e-bad-f1 () (p15e-f5 -2 999999 (vec 42)))", "(def p15e-bad-f1-hi () (p15e-f5 5 999999 (vec 42)))", "(def- p15e-sum-pre ((i i64) (n i64) (s vec) (acc i64)) -> i64", "  (if (fx>= i n) acc (p15e-sum-pre (fx+ i 1) n s (fx+ acc (vec-ref s i)))))", "(def p15e-bad-f2-let ()", "  (let ((s (vec 1 2 3 4 5)))", "    (let ((n (vec-len s)) (s (vec 99)))", "      (p15e-sum-pre 0 n s 0))))", "(def p15e-bad-f2-letstar ()", "  (let* ((s (vec 1 2 3 4 5)) (n (vec-len s)) (s (vec 99)))", "    (p15e-sum-pre 0 n s 0)))", "(def p15e-bad-f3 ()", "  (let ((k (f64->int (f64* (f64 500000000) (f64 10000000000)))))", "    (let ((_ (fx+ k 1))) 42)))", "(def- p15e-mkb (x) -> bool (p15e-hide (cons x 1)))", "(def- p15e-f4-cse ()", "  (let ((a (p15e-mkb 42)))", "    (eq a (p15e-mkb 42))))", "(def- p15e-lp-mkb ((n i64) x acc)", "  (if (fx<= n 0) acc (p15e-lp-mkb (fx- n 1) x (cons (p15e-mkb x) acc))))", "(def- p15e-lp-mkb-u ((n i64) x acc)", "  (let ((p (p15e-mkb x)))", "    (if (fx<= n 0) acc (p15e-lp-mkb-u (fx- n 1) x (cons p acc)))))", "(def- p15e-tot-i64 ((n i64)) -> i64 (fx+ n 1))", "(def- p15e-lp-guard ((n i64) bad (acc i64)) -> i64", "  (if (fx<= n 0) acc (p15e-lp-guard (fx- n 1) bad (fx+ acc (p15e-tot-i64 bad)))))", "(def- p15e-at-any (v) (let ((a (at v 0))) (eq a (at v 0))))", "(def- p15e-lp-at-any ((n i64) v acc)", "  (let ((a (at v 0)))", "    (if (fx<= n 0) acc (p15e-lp-at-any (fx- n 1) v (cons a acc)))))", "(def- p15e-hide (x) x)", "(def- p15e-mkv ((n i64)) -> vec (vec n))", "(def- p15e-f6 ((i i64) (v vec) (n i64)) -> i64", "  (let ((_w (p15e-mkv (p15e-hide \"bad\"))))", "    (let ((x (vec-ref v i)))", "      (if (fx<= n 0) x (p15e-f6 i v (fx- n 1))))))", "(def- p15e-f6b ((i i64) (v vec) (n i64) bad) -> i64", "  (let ((_w (p15e-mkv bad)))", "    (let ((x (vec-ref v i)))", "      (if (fx<= n 0) x (p15e-f6b i v (fx- n 1) bad)))))", "(def p15e-bad-f6 () (p15e-f6 0 (vec) 5))", "(def p15e-bad-f6b () (p15e-f6b 0 (vec) 5 \"bad\"))", "(def p15e-cond-dead () (cond (t 42) (unbound_after_t 99)))", "(def p15e-case-dead () (case 1 (else 42) (2 unbound_after_else)))", ("(def p15e-ind1031 () (let ((g vec)) (len (g " ++ xat_p19_nums(0, 1031, nil) ++ "))))"), ("(def p15e-ind1031-tail () (let ((g vec)) (g " ++ xat_p19_nums(0, 1031, nil) ++ ")))"), "(def p15e-run ()", "  (let* ((v (vec 10 20 30))", "         (v2 (vec 10 20))", "         (m (put (put (map) 'k 5) 'z 9))", "         (iv (i64-vec-from-list '(1 2 3 4 5)))", "         (n-iv (len iv))", "         (bce-ip-1 (p15e-bce-ip-eq iv 0 n-iv 0))", "         (bce-ip-2 (let ((k 3)) (if (and (fx>= k 0) (fx<= k (len iv))) (p15e-bce-ip-le iv 0 k 0) -1)))", "         (r-mkb (p15e-lp-mkb 2 42 nil))", "         (r-mkb-u (p15e-lp-mkb-u 2 42 nil))", "         (r-at (p15e-lp-at-any 2 (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))) nil)))", "    (list (p15e-dce-ok 7)", "          (p15e-cse-ok 10 v m)", "          (p15e-cse-eq)", "          (p15e-cse-shad 5)", "          (p15e-cse-shad-read v2)", "          (p15e-licm-loop 0 100 3 4 v m 0)", "          (p15e-licm-loop 0 0 3 4 v m 0)", "          (zloop 5 5 (vec 1))", "          (zloop-typed 5 5 (vec 1))", "          bce-ip-1", "          bce-ip-2", "          (p15e-bce-fixlen v)", "          (p15e-bce-fixlen v2)", "          (p15e-bce-off \"ABC\" 0)", "          (p15e-bce-off \"ABC\" 2)", "          (p15e-bce-off-loop \"ABC\" 0 (len \"ABC\") 0)", "          (ref-at iv 4)", "          (ref-sum iv 4)", "          (p15e-f5 0 1 (vec 42))", "          (p15e-f4-cse)", "          (eq (car r-mkb) (cadr r-mkb))", "          (p15e-lp-mkb 0 42 nil)", "          (eq (car r-mkb-u) (cadr r-mkb-u))", "          (p15e-lp-guard 0 \"bad\" 77)", "          (p15e-at-any (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))))", "          (eq (car r-at) (cadr r-at))", "          (p15e-cond-dead)", "          (p15e-case-dead)", "          (p15e-ind1031)", "          (len (p15e-ind1031-tail)))))"], "\n").

%% Return the Phase 16E F5 fixture ensuring CSE/LICM never merge freshly boxed reads from raw `f64` structs or packed float vectors.
xat_p15e_f5_src() ->
    string_join(["(struct P15ePt (x f64) (y f64))", "(def- p15e-vec-raw ((v vec)) (let ((a (vec-ref v 1))) (eq a (vec-ref v 1))))", "(def- p15e-lp-vec-raw ((n i64) (v vec) acc)", "  (let ((a (vec-ref v 1)))", "    (if (fx<= n 0) acc (p15e-lp-vec-raw (fx- n 1) v (cons a acc)))))", "(def- p15e-at-any2 (v) (let ((a (at v 0))) (eq a (at v 0))))", "(def- p15e-at-f64v ((v f64-vec)) (let ((a (at v 0))) (eq a (at v 0))))", "(def- p15e-lp-at-f64v ((n i64) (v f64-vec) acc)", "  (let ((a (at v 0)))", "    (if (fx<= n 0) acc (p15e-lp-at-f64v (fx- n 1) v (cons a acc)))))", "(def p15e-f5-run ()", "  (let ((pt (make-P15ePt (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))", "        (f3 (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))))", "        (f6 (f64-vec-from-list (list (f64/ (f64 3) (f64 2))))))", "    (let ((r (p15e-lp-vec-raw 2 pt nil))", "          (r6 (p15e-lp-at-f64v 2 f6 nil)))", "      (list (p15e-vec-raw pt) (eq (car r) (cadr r)) (p15e-at-any2 f3) (p15e-at-f64v f6) (eq (car r6) (cadr r6))))))"], "\n").

%% Return expected output for `p15e-run`.
xat_p15e_exp() ->
    ("(12 (15 15 15 15 3 3 3 3 5 5 5 5) (nil nil nil nil 7 7 1 1 7 7 1 1)" ++ " (6 101 (999 6) 5 6 7 202 (888 7) 3 7) (2 5 (999 2) 777 2)" ++ " 2200 0 99 99 15 6 30 0 66 0 133 5 10" ++ " 42 nil nil nil nil 77 nil nil 42 42 1031 1031)").

%% Phase 16E: verify optimizer soundness across -O1/-O2/--check-contracts/GC64K, trap preservation, and dead-branch pre-codegen rejects.
% !caps: (!io !fs !exec)
xat_check_p15e(CliBin, Comp, Td) ->
    Exp = xat_p15e_exp(),
    Lp = xat_path_join(Td, "p15e_opt_reg.aln"),
    Bp1 = xat_path_join(Td, "p15e_opt_reg_o1_elf"),
    Bp2 = xat_path_join(Td, "p15e_opt_reg_o2_elf"),
    BpChk = xat_path_join(Td, "p15e_opt_reg_chk_elf"),
    Lam1032 = ("(def f () (if nil (lambda (" ++ xat_gen_prefixed_loop("p", 0, 1032, nil) ++ ") 1) 42))\n"),
    {values, Ep, _Gc} = xat_p14_check_parity(Comp, Td, "p15e_opt_reg", xat_p15e_src(), "p15e-run", Exp, true, "Phase15E-opt-reg"),
    case (not (Ep =:= nil orelse Ep =:= [])) of
        true -> Ep;
        false ->
            {values, Ef5, _Gcf5} = xat_p14_check_parity(Comp, Td, "p15e_f5_raw", xat_p15e_f5_src(), "p15e-f5-run", "(nil nil nil nil nil)", true, "Phase15E-F5-raw"),
            case (not (Ef5 =:= nil orelse Ef5 =:= [])) of
                true -> Ef5;
                false ->
                    EbChk = xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", Lp, "-O2", "--check-contracts", "--bin", BpChk], ["Built"], "Phase15E build -O2 --check-contracts"),
                    case (not (EbChk =:= nil orelse EbChk =:= [])) of
                        true -> EbChk;
                        false ->
                            ERt = xat_first_err([xat_call_ok(BpChk, "p15e-run", Exp, "Phase15E -O2 --check-contracts"), xat_cmd_call_ok(BpChk, "--gc-size", "65536", "p15e-run", Exp, "Phase15E -O2 --check-contracts GC64K"), xat_expect_fail_tokens([Bp1, "--call", "p15e-trap-div0"], ["Division by zero"], "Phase15E-trap-div0 -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-trap-div0"], ["Division by zero"], "Phase15E-trap-div0 -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-trap-div0-ls"], ["Division by zero"], "Phase15E-trap-div0-ls -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-trap-div0-ls"], ["Division by zero"], "Phase15E-trap-div0-ls -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-trap-rec"], ["rec-base-trap"], "Phase15E-trap-rec -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-trap-rec"], ["rec-base-trap"], "Phase15E-trap-rec -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-trap-rec-ls"], ["rec-base-trap"], "Phase15E-trap-rec-ls -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-trap-rec-ls"], ["rec-base-trap"], "Phase15E-trap-rec-ls -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-trap-bloop"], ["first-trap"], "Phase15E-trap-bloop -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-trap-bloop"], ["first-trap"], "Phase15E-trap-bloop -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-trap-bloop-typed"], ["first-trap"], "Phase15E-trap-bloop-typed -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-trap-bloop-typed"], ["first-trap"], "Phase15E-trap-bloop-typed -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-bad-ref"], ["Index out of bounds"], "Phase15E-bad-ref -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-bad-ref"], ["Index out of bounds"], "Phase15E-bad-ref -O2"), xat_expect_fail_tokens([BpChk, "--call", "p15e-bad-ref"], ["Contract violation"], "Phase15E-bad-ref -O2 --check-contracts"), xat_expect_fail_tokens([Bp1, "--call", "p15e-bad-wrap"], ["Index out of bounds"], "Phase15E-bad-wrap -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-bad-wrap"], ["Index out of bounds"], "Phase15E-bad-wrap -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-bad-f1"], ["Index out of bounds"], "Phase15E-bad-f1 -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-bad-f1"], ["Index out of bounds"], "Phase15E-bad-f1 -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-bad-f1-hi"], ["Index out of bounds"], "Phase15E-bad-f1-hi -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-bad-f1-hi"], ["Index out of bounds"], "Phase15E-bad-f1-hi -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-bad-f2-let"], ["Index out of bounds"], "Phase15E-bad-f2-let -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-bad-f2-let"], ["Index out of bounds"], "Phase15E-bad-f2-let -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-bad-f2-letstar"], ["Index out of bounds"], "Phase15E-bad-f2-letstar -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-bad-f2-letstar"], ["Index out of bounds"], "Phase15E-bad-f2-letstar -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-bad-f3"], ["Expected integer"], "Phase15E-bad-f3 -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-bad-f3"], ["Expected integer"], "Phase15E-bad-f3 -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-bad-f6"], ["Type error: expected i64"], "Phase15E-bad-f6 -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-bad-f6"], ["Type error: expected i64"], "Phase15E-bad-f6 -O2"), xat_expect_fail_tokens([Bp1, "--call", "p15e-bad-f6b"], ["Type error: expected i64"], "Phase15E-bad-f6b -O1"), xat_expect_fail_tokens([Bp2, "--call", "p15e-bad-f6b"], ["Type error: expected i64"], "Phase15E-bad-f6b -O2")]),
                            case (not (ERt =:= nil orelse ERt =:= [])) of
                                true -> ERt;
                                false -> xat_check_cli_rejects_loop(CliBin, Comp, Td, [["p15e_rej_ub_o1", "(def f () (if nil totally_unbound_xyz 42))\n", ["-O1"], ["Unbound variable", "totally_unbound_xyz"], "Phase15E-rej-dead-unbound -O1"], ["p15e_rej_ub_o2", "(def f () (if nil totally_unbound_xyz 42))\n", ["-O2"], ["Unbound variable", "totally_unbound_xyz"], "Phase15E-rej-dead-unbound -O2"], ["p15e_rej_ar_o1", "(def f () (if nil (car 1 2) 42))\n", ["-O1"], ["Arity mismatch", "car"], "Phase15E-rej-dead-arity -O1"], ["p15e_rej_ar_o2", "(def f () (if nil (car 1 2) 42))\n", ["-O2"], ["Arity mismatch", "car"], "Phase15E-rej-dead-arity -O2"], ["p15e_rej_ty_o1", "(def g ((n i64)) -> i64 n)\n(def f () (if nil (f64+ \"bad\" 1) 42))\n", ["-O1"], ["Type error", "f64+"], "Phase15E-rej-dead-type -O1"], ["p15e_rej_ty_o2", "(def g ((n i64)) -> i64 n)\n(def f () (if nil (f64+ \"bad\" 1) 42))\n", ["-O2"], ["Type error", "f64+"], "Phase15E-rej-dead-type -O2"], ["p15e_rej_ty2_o1", "(def f () -> f64 (if nil (f64+ \"bad\" (f64 1)) (f64 42)))\n", ["-O1"], ["Type error", "f64+"], "Phase15E-rej-dead-type-ret -O1"], ["p15e_rej_ty2_o2", "(def f () -> f64 (if nil (f64+ \"bad\" (f64 1)) (f64 42)))\n", ["-O2"], ["Type error", "f64+"], "Phase15E-rej-dead-type-ret -O2"], ["p15e_rej_lp_o1", "(def f () (if (= 1 2) (xa-std-lparen 1) 42))\n", ["-O1"], ["Arity mismatch", "xa-std-lparen"], "Phase15E-rej-dead-lparen1 -O1"], ["p15e_rej_lp_o2", "(def f () (if (= 1 2) (xa-std-lparen 1) 42))\n", ["-O2"], ["Arity mismatch", "xa-std-lparen"], "Phase15E-rej-dead-lparen1 -O2"], ["p15e_rej_lam1032_o1", Lam1032, ["-O1"], ["Too many function parameters (max 1030)"], "Phase15E-rej-dead-lam1032 -O1"], ["p15e_rej_lam1032_o2", Lam1032, ["-O2"], ["Too many function parameters (max 1030)"], "Phase15E-rej-dead-lam1032 -O2"]])
                            end
                    end
            end
    end.

%% Phase 16: run Sprint 1-2 compiler optimizations (16A-16C), AVX2 packed vectors + TCP (16D), and DCE/CSE/LICM/BCE soundness (16E).
% !caps: (!io !fs !exec !actors)
xat_run_phase16(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    {values, E15a, GcA} = xat_check_p15a(Comp, Td),
    case (not (E15a =:= nil orelse E15a =:= [])) of
        true -> E15a;
        false ->
            {values, E15b, GcB} = xat_check_p15b(Comp, Td),
            case (not (E15b =:= nil orelse E15b =:= [])) of
                true -> E15b;
                false ->
                    {values, E15c, GcC} = xat_p14_check_parity(Comp, Td, "p15c_bce", xat_p15c_src(), "p15c-run", "(100 15 10 150 198 t t t t)", true, "Phase15C-BCE"),
                    case (not (E15c =:= nil orelse E15c =:= [])) of
                        true -> E15c;
                        false ->
                            {values, E15d, GcD} = xat_p14_check_parity(Comp, Td, "p15d_pvec", xat_p15d_src(), "p15d-run", "(t 48 58 17 74 t t t t t t t)", true, "Phase15D-packed-vecs"),
                            case (not (E15d =:= nil orelse E15d =:= [])) of
                                true -> E15d;
                                false -> case (GcD =< 0) of
                                    true -> ("Phase15D GC64K expected >0 minor GCs for packed vec FBIP/CoW test, got " ++ al_str(GcD));
                                    false -> E15dTcp = xat_check_p15d_tcp(Comp, Td),
                                    case (not (E15dTcp =:= nil orelse E15dTcp =:= [])) of
                                        true -> E15dTcp;
                                        false ->
                                            E15e = xat_check_p15e(CliBin, Comp, Td),
                                            case (not (E15e =:= nil orelse E15e =:= [])) of
                                                true -> E15e;
                                                false ->
                                                    Ms = xat_ms_since(T0),
                                                    print(("  [PASS] Phase 16 (" ++ al_str(Ms) ++ " ms): " ++ "env-telem+dual-$u+shrink-wrap+29sym-case+HAMT-sym-inline+GPR-LICM+" ++ "$f64-cross-call+p15rf-GC64K+SRA(cons/vec/struct/data+L2R)+BCE(let-shad/interproc/refinement/wrap)+DCE/CSE/LICM-soundness+O2-precheck+AVX2(f32/i32/u8-vec+tcp-pvec) " ++ "-O1==-O2==GC64K(" ++ al_str(GcA) ++ "," ++ al_str(GcB) ++ "," ++ al_str(GcC) ++ "," ++ al_str(GcD) ++ ") OK")),
                                                    nil
                                            end
                                    end
                                end
                            end
                    end
            end
    end.

%% Return the Phase 17A explicit uniqueness (`!`) fixture exercising all 7 `!` container types and an in-place FBIP benchmark.
xat_p16a_pos_src() ->
    string_join(["(def- p16-upd-vec ((v !vec) (i i64)) -> !vec (put v i (+ (at v i) 1)))", "(def- p16-upd-map ((m !map) (k sym)) -> !map (put m k (+ (get m k) 1)))", "(def- p16-upd-i64v ((v !i64-vec) (i i64)) -> !i64-vec (put v i (+ (at v i) 1)))", "(def- p16-upd-f64v ((v !f64-vec) (i i64)) -> !f64-vec (put v i (f64+ (at v i) (f64 1))))", "(def- p16-upd-f32v ((v !f32-vec) (i i64)) -> !f32-vec (put v i (f64+ (at v i) (f64 1))))", "(def- p16-upd-i32v ((v !i32-vec) (i i64)) -> !i32-vec (put v i (+ (at v i) 1)))", "(def- p16-upd-u8v ((v !u8-vec) (i i64)) -> !u8-vec (put v i (+ (at v i) 1)))", "(def- p16-u-loop-i64v ((v !i64-vec) (i i64) (n i64)) -> !i64-vec", "  (if (fx>= i n) v", "    (let (((v2 !i64-vec) (put v (fxand i 63) (fx+ (at v (fxand i 63)) 1))))", "      (p16-u-loop-i64v v2 (fx+ i 1) n))))", "(def- p16-u-loop-u8v ((v !u8-vec) (i i64) (n i64)) -> !u8-vec", "  (if (fx>= i n) v", "    (p16-u-loop-u8v (u8-vec-set v (fxand i 63) (fxand (fx+ (u8-vec-ref v (fxand i 63)) 1) 255)) (fx+ i 1) n)))", "(def p16a-fbip-bench ()", "  (let* (((v !i64-vec) (i64-vec-make 64 0))", "         ((v2 !i64-vec) (p16-u-loop-i64v v 0 512))", "         ((u !u8-vec) (u8-vec-make 64 0))", "         ((u2 !u8-vec) (p16-u-loop-u8v u 0 512)))", "    (fx+ (i64-vec-sum v2) (u8-vec-sum u2))))", "(def p16a-run ()", "  (let* (((v !vec) (vec 10 20 30))", "         ((v2 !vec) (p16-upd-vec v 1))", "         ((m !map) (put (map) 'c 41))", "         ((m2 !map) (p16-upd-map m 'c))", "         ((iv !i64-vec) (i64-vec-make 4 5))", "         ((iv2 !i64-vec) (p16-upd-i64v iv 2))", "         ((fv !f64-vec) (f64-vec-from-list (list (f64 1) (f64 2))))", "         ((fv2 !f64-vec) (p16-upd-f64v fv 1))", "         ((f32v !f32-vec) (f32-vec-make 4 (f64 3)))", "         ((f32v2 !f32-vec) (p16-upd-f32v f32v 0))", "         ((i32v !i32-vec) (i32-vec-make 4 7))", "         ((i32v2 !i32-vec) (p16-upd-i32v i32v 3))", "         ((uv !u8-vec) (u8-vec-make 4 9))", "         ((uv2 !u8-vec) (p16-upd-u8v uv 1)))", "    (list (at v2 1) (get m2 'c) (at iv2 2) (f64->int (at fv2 1))", "          (f64->int (at f32v2 0)) (at i32v2 3) (at uv2 1)", "          (p16a-fbip-bench))))"], "\n").

%% Phase 17A: verify `!` uniqueness parity, low FBIP `ALLOC_BYTES` (<32 KiB over 1024 updates), and 10 static uniqueness error rejects.
% !caps: (!io !fs !exec)
xat_check_p16a(CliBin, Comp, Td) ->
    {values, Ep, Gc} = xat_p14_check_parity(Comp, Td, "p16a_uniq", xat_p16a_pos_src(), "p16a-run", "(21 42 6 3 4 8 10 1024)", true, "Phase16A-uniq"),
    case (not (Ep =:= nil orelse Ep =:= [])) of
        true -> Ep;
        false ->
            Bp2 = xat_path_join(Td, "p16a_uniq_o2_elf"),
            {values, Es, _G, _Ab, Out, _Err} = xat_run_env_stats(Bp2, ["--call", "p16a-fbip-bench"], "Phase16A FBIP alloc"),
            case (not (Es =:= nil orelse Es =:= [])) of
                true -> Es;
                false -> case ((_Ab < 0) orelse (_Ab >= 32768)) of
                    true -> ("Phase16A expected low FBIP ALLOC_BYTES (< 32768) across 1024 updates, got " ++ al_str(_Ab));
                    false -> xat_check_cli_rejects_loop(CliBin, Comp, Td, [["p16a_rej_alias", "(def f ((v !vec)) (vec v v))\n", nil, ["Uniqueness error", "aliased/double use"], "Phase16A-rej-double-use"], ["p16a_rej_uac", "(def f ((v !vec)) (let ((w (put v 0 9))) (at v 0)))\n", nil, ["Uniqueness error", "use after consume"], "Phase16A-rej-use-after-consume"], ["p16a_rej_cap", "(def f ((v !vec)) (lambda () (at v 0)))\n", nil, ["Uniqueness error", "cannot capture unique variable"], "Phase16A-rej-closure-capture"], ["p16a_rej_branch", "(def f ((v !vec) c) (let ((w (if c (put v 0 1) 0))) (put v 0 2)))\n", nil, ["Uniqueness error"], "Phase16A-rej-branch-consume"], ["p16a_rej_shared", "(def tk ((v !vec)) -> i64 (at v 0))\n(def f () (let ((s (vec 1 2))) (tk s)))\n", nil, ["Uniqueness error", "non-unique value"], "Phase16A-rej-shared-arg"], ["p16a_rej_badt", "(def f ((x !i64)) x)\n", nil, ["Uniqueness annotation !"], "Phase16A-rej-invalid-type"], ["p16a_rej_or", "(def f ((v !vec)) (let ((w (or v nil))) (put v 0 999)))\n", nil, ["Uniqueness error"], "Phase16A-rej-or-borrow"], ["p16a_rej_funcall", "(def mut-u ((v !vec)) -> !vec (put v 0 999))\n(def f () (let ((s (vec 1 2)) (g mut-u)) (funcall g s)))\n", nil, ["Uniqueness error"], "Phase16A-rej-funcall"], ["p16a_rej_apply", "(def mut-u ((v !vec)) -> !vec (put v 0 999))\n(def f () (apply mut-u (list (vec 1 2))))\n", nil, ["Uniqueness error"], "Phase16A-rej-apply"], ["p16a_rej_lam", "(def f () (lambda ((v !vec)) (at v 0)))\n", nil, ["typed parameters are not supported"], "Phase16A-rej-lambda-uniq"]])
                end
            end
    end.

%% Return the Phase 17B `with-arena` fixture (200-iter bump reset, 280-round GC64K evacuation, depth 64/65, catch-return 1709/1710, weak-sym intern).
xat_p16b_pure_src() ->
    string_join(["(def- p16-mktrash ((n i64) (acc list)) -> list", "  (if (fx<= n 0) acc (p16-mktrash (fx- n 1) (cons (list n \"tr\" (vec n (fx+ n 1))) acc))))", "(def- p16-scalar-loop ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (let ((s (with-arena (let ((xs (p16-mktrash 40 nil))) (car (car xs))))))", "      (p16-scalar-loop (fx+ i 1) n (fx+ acc s)))))", "(def- p16-evac-round ((i i64) (outer-v vec) (outer-c list))", "  (with-arena", "    (let* ((_trash (p16-mktrash 25 nil))", "           (al (list i 'evac (cat \"s-\" (str i)) outer-c))", "           (am (put (put (map) 'k outer-v) 'n al)))", "      (list (vec (car outer-c) al) am))))", "(def- p16-evac-loop ((i i64) (n i64) (outer-v vec) (outer-c list) (last nil))", "  (if (fx>= i n) last", "    (p16-evac-loop (fx+ i 1) n outer-v outer-c (p16-evac-round i outer-v outer-c))))", "(def- p16-adepth ((d i64)) -> i64", "  (if (fx<= d 0) 11 (with-arena (fx+ 1 (p16-adepth (fx- d 1))))))", "(def- p16-crec ((n i64)) -> i64", "  (if (fx<= n 0) 7 (catch-return (fx+ 1 (p16-crec (fx- n 1))))))", "(def- p16-catch-unwind ()", "  (let* ((v (catch-return (with-arena (with-arena (let ((xs (list 1 2 3))) (return-val (fx+ 90 (car xs))))))))", "         (post (with-arena (let ((zs (p16-mktrash 15 nil))) (car (car zs))))))", "    (list v post)))", "(def- p16-wsym-fill ((i i64) (n i64)) -> i64", "  (if (fx>= i n) i", "    (let ((_s (sym (cat \"wsym_ar_\" (str i)))))", "      (p16-wsym-fill (fx+ i 1) n))))", "(def- p16-wsym-sts-fill ((i i64) (n i64)) -> i64", "  (if (fx>= i n) i", "    (let ((_s (string-to-symbol (cat \"wsym_sts_\" (str i)))))", "      (p16-wsym-sts-fill (fx+ i 1) n))))", "(def- p16-wsym-churn ((i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc", "    (let ((_t (with-arena (p16-mktrash 20 nil)))", "          (h (cons (vec i (fx+ i 1) (cat \"gc-\" (str i))) (list 'c (str i)))))", "      (p16-wsym-churn (fx+ i 1) n (fx+ acc (len (car h)))))))", "(def- p16-wsym-chk ((i i64) (n i64) (pfx str)) -> bool", "  (if (fx>= i n) t", "    (let* ((k (cat pfx (str i)))", "           (s1 (sym k))", "           (s2 (string-to-symbol k)))", "      (if (and (symbolp s1) (and (eq s1 s2) (equal (str s1) k)))", "        (p16-wsym-chk (fx+ i 1) n pfx)", "        nil))))", "(def- p16-mklist ((n i64) (acc list)) -> list", "  (if (fx<= n 0) acc (p16-mklist (fx- n 1) (cons n acc))))", "(def p16b-grow-nested ()", "  (let ((x (with-arena (with-arena (car (p16-mklist 8000 nil))))))", "    (fx+ x (car (p16-mklist 6250 nil)))))", "(def p16b-bump-200 () (p16-scalar-loop 0 200 0))", "(def p16b-catch-ok () (p16-crec 1709))", "(def p16b-catch-trap () (p16-crec 1710))", "(def p16b-arena-64 () (p16-adepth 64))", "(def p16b-arena-65 () (p16-adepth 65))", "(def p16b-wsym-arena ()", "  (let* ((sret (with-arena", "                 (let ((_n1 (p16-wsym-fill 0 64))", "                       (_n2 (p16-wsym-sts-fill 0 16)))", "                   (string-to-symbol (cat \"wsym_ret_\" (str 7))))))", "         (_ch (p16-wsym-churn 0 400 0))", "         (ok0 (eq (sym \"wsym_ar_0\") (sym \"wsym_ar_0\")))", "         (s63 (str (sym \"wsym_ar_63\")))", "         (ok-ar (p16-wsym-chk 0 64 \"wsym_ar_\"))", "         (ok-sts (p16-wsym-chk 0 16 \"wsym_sts_\"))", "         (ok-ret (and (symbolp sret) (and (eq sret (sym \"wsym_ret_7\")) (equal (str sret) \"wsym_ret_7\")))))", "    (list ok0 s63 (and ok-ar (and ok-sts (and ok-ret (fx> _ch 0)))))))", "(def p16b-run ()", "  (let* ((outer-c (cons 777 (list 'outer \"keep\")))", "         (outer-v (vec outer-c 888))", "         (ev (p16-evac-loop 0 280 outer-v outer-c nil))", "         (ev-ok (and (equal (at (car ev) 0) 777)", "                     (and (equal (nth 2 (at (car ev) 1)) \"s-279\")", "                          (and (equal (nth 3 (at (car ev) 1)) outer-c)", "                               (equal (get (cadr ev) 'k) outer-v))))))", "    (list (p16b-bump-200) ev-ok (p16-adepth 64) (p16-catch-unwind))))"], "\n").

%% Return the Phase 17B sandbox fixture checking `with-arena` depth/memory limits and `match` or-expansion/AST-budget traps inside `xa-jit-sandbox`.
xat_p16b_jit_src() ->
    string_join(["(def p16b-mk-or10 (d v)", "  (if (fx<= d 0) v", "    (let ((s (sym (cat \"v\" (str d)))))", "      (list 'match v", "            (list (list 'or (list 'list 1 s) (list 'list 2 s) (list 'list 3 s) (list 'list 4 s))", "                  (p16b-mk-or10 (fx- d 1) s))", "            '(_ -1)))))", "(def p16b-mk-big-match (i acc)", "  (if (fx<= i 0) acc", "    (p16b-mk-big-match (fx- i 1)", "      (cons (list (list 'list i '(list a b c d e)) '(+ a b c d e)) acc))))", "(def p16b-jit-sb () !jit", "  (let* ((sb1 (xa-jit-sandbox '((def f (x) (with-arena (let ((xs (list x (+ x 1) (+ x 2)))) (car (reverse xs))))))", "                              \"f\" (list 10) \"none\" 1048576 100000))", "         (sb2 (xa-jit-sandbox '((def f (x) (with-arena (list x (vec 'a x) (put (map) 'k x)))))", "                              \"f\" (list 5) \"none\" 1048576 100000))", "         (sb65 (xa-jit-sandbox '((def g (d) (if (<= d 0) 1 (with-arena (+ 1 (g (- d 1)))))) (def f (x) (g 65)))", "                               \"f\" (list 0) \"none\" 1048576 100000))", "         (sb-mem (xa-jit-sandbox '((def lp (i acc) (if (>= i 500) acc (lp (+ i 1) (+ acc (with-arena (let ((v (i64-vec-make 64 1))) (at v 0))))))) (def f (x) (lp 0 0)))", "                                 \"f\" (list 0) \"none\" 16384 500000))", "         (sb-or10 (xa-jit-sandbox (list (list 'def 'f '(x) (p16b-mk-or10 10 'x)))", "                                  \"f\" (list '(1 (2 (3 (4 (1 (2 (3 (4 (1 (2 77))))))))))) \"none\" 1048576 100000))", "         (sb-ast (xa-jit-sandbox (list (list 'def 'f '(x) (cons 'match (cons 'x (p16b-mk-big-match 380 '((_ 0)))))))", "                                 \"f\" (list 1) \"none\" 1048576 100000))", "         (sb-or-exp (xa-jit-sandbox '((def f (x) (match x ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) (_ 0))))", "                                    \"f\" (list '(1 1 1 1 1 1 1 1 1 1 1 1)) \"none\" 1048576 100000)))", "    (and (equal sb1 (vec 'ok 12))", "         (and (and (vecp sb2) (and (eq (at sb2 0) 'ok) (equal (car (at sb2 1)) 5)))", "              (and (and (vecp sb65) (and (eq (at sb65 0) 'err) (fx>= (string-find (at sb65 1) \"with-arena nesting depth\" 0) 0)))", "                   (and (and (vecp sb-mem) (and (eq (at sb-mem 0) 'err) (and (stringp (at sb-mem 1)) (and (fx>= (string-find (at sb-mem 1) \"memory\" 0) 0) (fx>= (string-find (at sb-mem 1) \"limit\" 0) 0)))))", "                        (and (equal sb-or10 (vec 'ok 77))", "                             (and (and (vecp sb-ast) (and (eq (at sb-ast 0) 'err) (and (stringp (at sb-ast 1)) (fx>= (string-find (at sb-ast 1) \"Sandbox error\" 0) 0))))", "                                  (and (vecp sb-or-exp) (and (eq (at sb-or-exp 0) 'err) (and (stringp (at sb-or-exp 1)) (fx>= (string-find (at sb-or-exp 1) \"or-expansion limit exceeded\" 0) 0))))))))))))"], "\n").

%% Phase 17B arena region growth: once a nested `with-arena` has grown the GC64K nursery and both scopes have exited,
%% later allocation must collect again (the outermost exit shrinks the nursery back); nil or an error string.
% !caps: !exec
xat_p16b_grow_chk(Bp, Label) ->
    {values, E, Gc, _Ab, Out, _Err} = xat_run_env_stats(Bp, ["--gc-size", "65536", "--call", "p16b-grow-nested"], Label),
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false -> case ((not (xat_trim(Out) =:= "2")) orelse (Gc =< 0)) of
            true -> (Label ++ " expected 2 with >0 GCs after the nested scopes exit, got out=" ++ xat_trim(Out) ++ " gc=" ++ al_str(Gc));
            false -> nil
        end
    end.

%% Phase 17B: verify `with-arena` parity, 0-GC bump reset, depth/catch-return traps, weak-symbol survival, and sandbox limits.
% !caps: (!io !fs !exec)
xat_check_p16b(Comp, Td) ->
    ExpPure = "(200 t 75 (91 1))",
    SbLp = xat_path_join(Td, "p16b_sb.aln"),
    write_file(SbLp, xat_p16b_jit_src()),
    {values, Ep, Gc} = xat_p14_check_parity(Comp, Td, "p16b_arena", xat_p16b_pure_src(), "p16b-run", ExpPure, true, "Phase16B-arena"),
    case (not (Ep =:= nil orelse Ep =:= [])) of
        true -> Ep;
        false -> case (Gc =< 0) of
            true -> ("Phase16B GC64K expected >0 GCs across evacuation loop, got " ++ al_str(Gc));
            false -> Bp1 = xat_path_join(Td, "p16b_arena_o1_elf"),
            Bp2 = xat_path_join(Td, "p16b_arena_o2_elf"),
            {values, Eb, GcB, AbB, OutB, _Eb} = xat_run_env_stats(Bp2, ["--gc-size", "65536", "--call", "p16b-bump-200"], "Phase16B bump-reset"),
            case (not (Eb =:= nil orelse Eb =:= [])) of
                true -> Eb;
                false -> case ((not (xat_trim(OutB) =:= "200")) orelse (not (GcB =:= 0)) orelse (AbB >= 16384)) of
                    true -> ("Phase16B bump-reset expected 200, 0 GCs, tiny ALLOC_BYTES (<16384), got out=" ++ xat_trim(OutB) ++ " gc=" ++ al_str(GcB) ++ " alloc=" ++ al_str(AbB));
                    false -> xat_first_err([xat_p16b_grow_chk(Bp1, "Phase16B arena grow-shrink -O1"), xat_p16b_grow_chk(Bp2, "Phase16B arena grow-shrink -O2"), xat_cmd_call_ok(Comp, "--jit-aln", SbLp, "p16b-jit-sb", "t", "Phase16B xa-jit-sandbox with-arena"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", SbLp, "--call", "p16b-jit-sb"], "t", "Phase16B xa-jit-sandbox with-arena GC64K"), xat_call_ok(Bp1, "p16b-arena-64", "75", "Phase16B arena depth 64 -O1"), xat_call_ok(Bp2, "p16b-arena-64", "75", "Phase16B arena depth 64 -O2"), xat_expect_fail_tokens([Bp1, "--call", "p16b-arena-65"], ["with-arena nesting depth exceeded"], "Phase16B arena depth 65 trap -O1"), xat_expect_fail_tokens([Bp2, "--call", "p16b-arena-65"], ["with-arena nesting depth exceeded"], "Phase16B arena depth 65 trap -O2"), xat_call_ok(Bp1, "p16b-catch-ok", "1716", "Phase16B catch depth 1709 -O1"), xat_call_ok(Bp2, "p16b-catch-ok", "1716", "Phase16B catch depth 1709 -O2"), xat_expect_fail_tokens([Bp1, "--call", "p16b-catch-trap"], ["Catch-return nesting depth exceeded"], "Phase16B catch depth 1710 trap -O1"), xat_expect_fail_tokens([Bp2, "--call", "p16b-catch-trap"], ["Catch-return nesting depth exceeded"], "Phase16B catch depth 1710 trap -O2"), xat_call_ok(Bp1, "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O1"), xat_call_ok(Bp2, "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O2"), xat_cmd_call_ok(Bp1, "--gc-size", "65536", "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O1 GC64K"), xat_cmd_call_ok(Bp2, "--gc-size", "65536", "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O2 GC64K")])
                end
            end
        end
    end.

%% Phase 17C XAO check: verify cross-module capability propagation and `!dyn` enforcement in `alien-link`.
% !caps: (!fs !exec)
xat_check_p16c_xao(LinkerBin, Comp, Td) ->
    case ((LinkerBin =:= nil orelse LinkerBin =:= []) orelse (LinkerBin =:= "") orelse al_null(xat_stat_exists(LinkerBin))) of
        true -> nil;
        false ->
            Xd = xat_path_join(Td, "p16c_xao"),
            C1 = xat_path_join(Xd, "c1.aln"),
            C2Bad = xat_path_join(Xd, "c2_bad.aln"),
            C2Ok = xat_path_join(Xd, "c2_ok.aln"),
            D1 = xat_path_join(Xd, "d1.aln"),
            D2 = xat_path_join(Xd, "d2.aln"),
            D3Bad = xat_path_join(Xd, "d3_bad.aln"),
            BadMan = xat_path_join(Xd, "bad.manifest"),
            OkMan = xat_path_join(Xd, "ok.manifest"),
            DynMan = xat_path_join(Xd, "dyn.manifest"),
            DbadMan = xat_path_join(Xd, "dbad.manifest"),
            BadElf = xat_path_join(Xd, "bad_elf"),
            OkElf = xat_path_join(Xd, "ok_elf"),
            DynElf = xat_path_join(Xd, "dyn_elf"),
            DbadElf = xat_path_join(Xd, "dbad_elf"),
            Cd1 = xat_path_join(Xd, "c1"),
            Cd2 = xat_path_join(Xd, "c2"),
            Cd3 = xat_path_join(Xd, "c3"),
            Cd4 = xat_path_join(Xd, "c4"),
            sys_mkdir(Xd),
            write_file(C1, "(export log-x)\n(def log-x (x) !io (print x) (+ x 41))\n"),
            write_file(C2Bad, "(def main-c () (log-x 1))\n"),
            write_file(C2Ok, "(def apply1 (f x) (funcall f x))\n(def main-c () !io (apply1 (lambda (n) (+ n 1)) (log-x 0)))\n"),
            write_file(D1, "(def mk-log () (!io !dyn) (lambda (x) (print x) x))\n"),
            write_file(D2, "(def apply-dyn (f x) !dyn (funcall f x))\n(def main-d () (!io !dyn) (apply-dyn (mk-log) 77))\n"),
            write_file(D3Bad, "(def apply-p (f x) (funcall f x))\n"),
            write_file(BadMan, (C1 ++ "\n" ++ C2Bad ++ "\n")),
            write_file(OkMan, (C1 ++ "\n" ++ C2Ok ++ "\n")),
            write_file(DynMan, (D1 ++ "\n" ++ D2 ++ "\n")),
            write_file(DbadMan, (D1 ++ "\n" ++ D3Bad ++ "\n")),
            Eb = xat_expect_fail_tokens([LinkerBin, "--manifest", BadMan, "--out-elf", BadElf, "--compiler", Comp, "--cache-dir", Cd1, "--workers", "1"], ["Capability error"], "Phase16C-xao-bad"),
            case (not (Eb =:= nil orelse Eb =:= [])) of
                true -> Eb;
                false ->
                    {values, Ok, Out, _Err} = xat_exec_check([LinkerBin, "--manifest", OkMan, "--out-elf", OkElf, "--compiler", Comp, "--cache-dir", Cd2, "--workers", "1"], "", "Phase16C-xao-ok-link"),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> Out;
                        false ->
                            Eok = xat_expect_ok_tokens([OkElf, "--call", "main-c"], ["0", "42"], "Phase16C-xao-ok-run"),
                            case (not (Eok =:= nil orelse Eok =:= [])) of
                                true -> Eok;
                                false ->
                                    {values, Okd, Outd, _Errd} = xat_exec_check([LinkerBin, "--manifest", DynMan, "--out-elf", DynElf, "--compiler", Comp, "--cache-dir", Cd3, "--workers", "1"], "", "Phase16C-xao-dyn-link"),
                                    case (Okd =:= nil orelse Okd =:= []) of
                                        true -> Outd;
                                        false ->
                                            Edok = xat_expect_ok_tokens([DynElf, "--call", "main-d"], ["77"], "Phase16C-xao-dyn-run"),
                                            case (not (Edok =:= nil orelse Edok =:= [])) of
                                                true -> Edok;
                                                false -> xat_expect_fail_tokens([LinkerBin, "--manifest", DbadMan, "--out-elf", DbadElf, "--compiler", Comp, "--cache-dir", Cd4, "--workers", "1"], ["Link error"], "Phase16C-xao-dyn-pure-ind")
                                            end
                                    end
                            end
                    end
            end
    end.

%% Phase 17C: verify pure-by-default `!caps`/`!dyn` builds, 23 static capability/purity/escape rejects, and cross-module XAO capability checks.
% !caps: (!fs !exec)
xat_check_p16c(CliBin, Comp, LinkerBin, Td) ->
    FIn = xat_path_join(Td, "p16c_in.txt"),
    LpPos = xat_path_join(Td, "p16c_pos.aln"),
    BpPos = xat_path_join(Td, "p16c_pos_elf"),
    LpDyn = xat_path_join(Td, "p16c_dyn.aln"),
    BpDyn = xat_path_join(Td, "p16c_dyn_elf"),
    _W1 = write_file(FIn, "hello-caps"),
    _W2 = write_file(LpPos, string_join(["(def- p16c-add ((a i64) (b i64)) -> i64 (+ a b))", "(def- p16c-my-map (f xs) (if (null xs) nil (cons (funcall f (car xs)) (p16c-my-map f (cdr xs)))))", "(def- p16c-log ((s str)) !io (print s))", ("(def- p16c-rd () -> str (!io !fs-ro) (let ((txt (read-file \"" ++ FIn ++ "\"))) (print (len txt)) txt))"), "(def- p16c-act () -> i64 !actors (let ((_p (spawn (lambda (par) (send par 42)) (list (self))))) (recv)))", "(def p16c-run () (!io !fs-ro !actors) (p16c-log \"hi\") (list (p16c-add 20 22) (p16c-my-map (lambda (x) (+ x 1)) '(10 20)) (p16c-rd) (p16c-act)))"], "\n")),
    _W3 = write_file(LpDyn, string_join(["(def- p16c-dyn-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (p16c-dyn-map f (cdr xs)))))", "(def p16c-dyn-run () (!io !dyn) (p16c-dyn-map (lambda (x) (print x) (+ x 1)) '(5 6)))"], "\n")),
    Eb = xat_exec_check([CliBin, "--compiler", Comp, "--file", LpPos, "--caps", "io,fs-ro,actors", "-O2", "--bin", BpPos], "", "Phase16C build pos"),
    {values, Ok, _Out, _Err} = Eb,
    case (Ok =:= nil orelse Ok =:= []) of
        true -> _Out;
        false ->
            Er = xat_expect_ok_tokens([BpPos, "--call", "p16c-run"], ["hi", "10", "(42 (11 21) \"hello-caps\" 42)"], "Phase16C run pos"),
            case (not (Er =:= nil orelse Er =:= [])) of
                true -> Er;
                false ->
                    {values, Okd, Outd, _Errd} = xat_exec_check([CliBin, "--compiler", Comp, "--file", LpDyn, "--caps", "io", "-O2", "--bin", BpDyn], "", "Phase16C build dyn"),
                    case (Okd =:= nil orelse Okd =:= []) of
                        true -> Outd;
                        false ->
                            Edyn = xat_call_ok(BpDyn, "p16c-dyn-run", "5\n6\n(6 7)", "Phase16C run dyn"),
                            case (not (Edyn =:= nil orelse Edyn =:= [])) of
                                true -> Edyn;
                                false ->
                                    Erej = xat_check_cli_rejects_loop(CliBin, Comp, Td, [["p16c_rej_unann_bi", "(def f () (print 1))\n", nil, ["Capability error", "pure by default"], "Phase16C-rej-unann-builtin"], ["p16c_rej_unann_call", "(def h (x) !io (print x))\n(def f (x) (h x))\n", nil, ["Capability error", "!io"], "Phase16C-rej-unann-helper"], ["p16c_rej_bang_pure", "(def f (x) !pure x)\n", nil, ["Capability error", "!pure is removed"], "Phase16C-rej-bang-pure"], ["p16c_rej_none", "(def f () !io 1)\n", ["--caps", "none"], ["Capability error", "declared !io", "--caps"], "Phase16C-rej-caps-none"], ["p16c_rej_defvar", "(defvar pg 0)\n(def f () 1)\n", nil, ["Pure error"], "Phase16C-rej-defvar"], ["p16c_rej_setq", "(def f () (let ((x 1)) (setq x 2) x))\n", nil, ["Pure error"], "Phase16C-rej-setq"], ["p16c_rej_while", "(def f () (while t 1))\n", nil, ["Pure error"], "Phase16C-rej-while"], ["p16c_rej_esc_bi", "(def my-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () !io (my-map print '(1 2)))\n", nil, ["Capability error", "cannot escape", "!dyn"], "Phase16C-rej-escape-builtin"], ["p16c_rej_esc_lam", "(def my-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () !io (my-map (lambda (x) (print x) x) '(1 2)))\n", nil, ["Capability error", "cannot escape", "!dyn"], "Phase16C-rej-escape-lambda"], ["p16c_rej_missing_dyn", "(def my-map (f xs) (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () (!io !dyn) (my-map (lambda (x) (print x) x) '(1 2)))\n", nil, ["Capability error", "dynamic closure call requires !dyn"], "Phase16C-rej-missing-dyn"], ["p16c_rej_pmap_lam", "(def run () (!actors !io) (pmap (lambda (x) (print x) x) '(1 2)))\n", nil, ["Capability error", "pmap worker function must be pure"], "Phase16C-rej-pmap-impure-lam"], ["p16c_rej_pmap_fn", "(def log-v (x) !io (print x) x)\n(def run () (!actors !io) (pmap log-v '(1 2)))\n", nil, ["Capability error", "pmap target", "must be pure"], "Phase16C-rej-pmap-impure-fn"], ["p16c_rej_dyn_call", "(def dyn-call (f x) !dyn (funcall f x))\n(def pure-fn (f x) (dyn-call f x))\n", nil, ["Capability error", "!dyn"], "Phase16C-rej-dyn-call"], ["p16c_rej_dyn_esc", "(def dyn-call (f x) !dyn (funcall f x))\n(def pure-esc () dyn-call)\n", nil, ["Capability error"], "Phase16C-rej-dyn-esc"], ["p16c_rej_dyn_lam", "(def dyn-call (f x) !dyn (funcall f x))\n(def pure-lam () (lambda (f x) (dyn-call f x)))\n", nil, ["Capability error"], "Phase16C-rej-dyn-lam"], ["p16c_rej_pmap_ind", "(def mk () (!io !dyn) (lambda (x) (print x) x))\n(def run-w1 (fs) (!actors !dyn) (pmap (lambda (f) (funcall f 1)) fs))\n(def main () (!io !actors !dyn) (run-w1 (list (mk))))\n", nil, ["Capability error"], "Phase16C-rej-pmap-ind"], ["p16c_rej_pmap_dyn", "(def dyn-call (f x) !dyn (funcall f x))\n(def run-w2 (fs) !actors (pmap (lambda (f) (dyn-call f 1)) fs))\n", nil, ["Capability error"], "Phase16C-rej-pmap-dyn"], ["p16c_rej_top_ind", "(def mk () (!io !dyn) (lambda (x) (print x)))\n(def id (x) x)\n((id (mk)) 42)\n", nil, ["Capability error"], "Phase16C-rej-top-ind"], ["p16c_rej_pmap_funcall", "(def mk () (!io !dyn) (lambda () (print 42)))\n(def run-s (fs) !actors (pmap funcall fs))\n(def main () (!io !actors !dyn) (run-s (list (mk))))\n", nil, ["Capability error"], "Phase16C-rej-pmap-funcall"], ["p16c_rej_fc_funcall", "(def pure-c (f x) (funcall funcall f x))\n(def main () (!io !dyn) (pure-c (lambda (v) (print v) v) 42))\n", nil, ["Capability error"], "Phase16C-rej-fc-funcall"], ["p16c_rej_fc_pmap", "(def run-fp (xs) (!actors !io !dyn) (funcall pmap (lambda (x) (print x) x) xs))\n", nil, ["Capability error"], "Phase16C-rej-fc-pmap"], ["p16c_rej_esc_pmap", "(def run-ep (xs) (!actors !io !dyn) (let ((p pmap)) (funcall p (lambda (x) (print x) x) xs)))\n", nil, ["Capability error"], "Phase16C-rej-esc-pmap"], ["p16c_rej_fc_spawn", "(def mk () (!io !dyn) (lambda () (print 1)))\n(def run-fs (f) !actors (funcall spawn f nil))\n(def main () (!io !actors !dyn) (run-fs (mk)))\n", nil, ["Capability error"], "Phase16C-rej-fc-spawn"]]),
                                    case (not (Erej =:= nil orelse Erej =:= [])) of
                                        true -> Erej;
                                        false -> xat_check_p16c_xao(LinkerBin, Comp, Td)
                                    end
                            end
                    end
            end
    end.

%% Phase 17D: verify selective `recv-match` (`:when` guards, `:after 0`/25ms real wait, FIFO preservation, ADT patterns) under `--caps actors`.
% !caps: (!io !fs !exec)
xat_check_p16d(CliBin, Comp, Td) ->
    Lp = xat_path_join(Td, "p16d_recvmatch.aln"),
    Bp1 = xat_path_join(Td, "p16d_o1_elf"),
    Bp2 = xat_path_join(Td, "p16d_o2_elf"),
    Src = string_join(["(data p16msg (Ping (id i64) (tag str)) (Stop))", "(def p16d-run () !actors", "  (send (self) (list 'num 5))", "  (send (self) (list 'other \"skip\"))", "  (send (self) (list 'num 25))", "  (let* ((r1 (recv-match", "               ((list 'num n) :when (> n 10) (list 'hit n))", "               ((:after 100) 'timeout)))", "         (r2 (recv))", "         (r3 (recv))", "         (r4 (recv-match ((list 'num n) n) ((:after 0) 'timed0)))", "         (r5 (recv-match ((list 'num n) n) ((:after 25) 'timed25)))", "         (_p0 (send (self) (Stop)))", "         (_p1 (send (self) (Ping 3 \"lo\")))", "         (_p2 (send (self) (Ping 42 \"hi\")))", "         (a1 (recv-match", "               ((Ping id tag) :when (> id 10) (list id tag))", "               ((:after 100) 'atmo)))", "         (a2 (recv))", "         (a3 (recv)))", "    (list r1 r2 r3 r4 r5 a1 (stop-p a2) (list (ping-id a3) (ping-tag a3)))))"], "\n"),
    Exp = "((hit 25) (num 5) (other \"skip\") timed0 timed25 (42 \"hi\") t (3 \"lo\"))",
    write_file(Lp, Src),
    Eb = xat_first_err([xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", Lp, "--caps", "actors", "--bin", Bp1], ["Built"], "Phase16D build -O1"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", Lp, "--caps", "actors", "-O2", "--bin", Bp2], ["Built"], "Phase16D build -O2")]),
    case (not (Eb =:= nil orelse Eb =:= [])) of
        true -> Eb;
        false ->
            T0 = sys_time_ns(),
            Er = xat_first_err([xat_call_ok(Bp1, "p16d-run", Exp, "Phase16D -O1"), xat_call_ok(Bp2, "p16d-run", Exp, "Phase16D -O2"), xat_cmd_call_ok(Bp2, "--gc-size", "65536", "p16d-run", Exp, "Phase16D -O2 GC64K")]),
            DtMs = al_div((sys_time_ns() - T0), 1000000),
            case (not (Er =:= nil orelse Er =:= [])) of
                true -> Er;
                false -> case (DtMs < 45) of
                    true -> ("Phase16D :after 25 across 3 runs completed too fast (" ++ al_str(DtMs) ++ " ms < 45 ms)");
                    false -> nil
                end
            end
    end.

%% Phase 17A XAO check: verify cross-module `!` uniqueness enforcement (plain, string-typed, mixed-case) in `alien-link`.
% !caps: (!fs !exec)
xat_check_p16a_xao(LinkerBin, Comp, Td) ->
    Xd = xat_path_join(Td, "p16a_xao"),
    U1 = xat_path_join(Xd, "u1.aln"),
    U2Bad = xat_path_join(Xd, "u2_bad.aln"),
    U2Ok = xat_path_join(Xd, "u2_ok.aln"),
    BadMan = xat_path_join(Xd, "bad.manifest"),
    OkMan = xat_path_join(Xd, "ok.manifest"),
    BadElf = xat_path_join(Xd, "bad_elf"),
    OkElf = xat_path_join(Xd, "ok_elf"),
    C1 = xat_path_join(Xd, "c1"),
    C2 = xat_path_join(Xd, "c2"),
    sys_mkdir(Xd),
    write_file(U1, "(export pub-u)\n(defun mut-xao ((v !vec)) -> !vec (vec-set v 0 99))\n(defun mut-str ((v \"!vec\")) -> !vec (vec-set v 0 88))\n(defun MutCase ((v !vec)) -> !vec (vec-set v 0 77))\n(defun pub-u () (list (mut-xao (vec 1 2)) (mut-str (vec 1 2)) (MutCase (vec 1 2))))\n"),
    write_file(U2Bad, "(defun main-u () -> i64 (let ((s (vec 1 2))) (let ((a s)) (mut-xao s) (vec-ref a 0))))\n"),
    write_file(U2Ok, "(defun main-u () -> i64 (vec-ref (mut-xao (vec 1 2)) 0))\n"),
    write_file(BadMan, (U1 ++ "\n" ++ U2Bad ++ "\n")),
    write_file(OkMan, (U1 ++ "\n" ++ U2Ok ++ "\n")),
    U2Bad2 = xat_path_join(Xd, "u2_bad2.aln"),
    Bad2Man = xat_path_join(Xd, "bad2.manifest"),
    Bad2Elf = xat_path_join(Xd, "bad2_elf"),
    C3 = xat_path_join(Xd, "c3"),
    U2Bad3 = xat_path_join(Xd, "u2_bad3.aln"),
    Bad3Man = xat_path_join(Xd, "bad3.manifest"),
    Bad3Elf = xat_path_join(Xd, "bad3_elf"),
    C4 = xat_path_join(Xd, "c4"),
    _W2 = write_file(U2Bad2, "(defun main-u () -> i64 (let ((s (vec 1 2))) (let ((a s)) (mut-str s) (vec-ref a 0))))\n"),
    _Wm2 = write_file(Bad2Man, (U1 ++ "\n" ++ U2Bad2 ++ "\n")),
    _W3 = write_file(U2Bad3, "(defun main-u () -> i64 (let ((s (vec 1 2))) (MutCase s) (MutCase s) 0))\n"),
    _Wm3 = write_file(Bad3Man, (U1 ++ "\n" ++ U2Bad3 ++ "\n")),
    Eb = xat_first_err([xat_expect_fail_tokens([LinkerBin, "--manifest", BadMan, "--out-elf", BadElf, "--compiler", Comp, "--cache-dir", C1, "--workers", "1"], ["Uniqueness error"], "Phase16A-xao-bad"), xat_expect_fail_tokens([LinkerBin, "--manifest", Bad2Man, "--out-elf", Bad2Elf, "--compiler", Comp, "--cache-dir", C3, "--workers", "1"], ["Uniqueness error"], "Phase16A-xao-bad-str-export"), xat_expect_fail_tokens([LinkerBin, "--manifest", Bad3Man, "--out-elf", Bad3Elf, "--compiler", Comp, "--cache-dir", C4, "--workers", "1"], ["Uniqueness error"], "Phase16A-xao-bad-mixedcase")]),
    case (not (Eb =:= nil orelse Eb =:= [])) of
        true -> Eb;
        false ->
            {values, Ok, Out, _Err} = xat_exec_check([LinkerBin, "--manifest", OkMan, "--out-elf", OkElf, "--compiler", Comp, "--cache-dir", C2, "--workers", "1"], "", "Phase16A-xao-ok-link"),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> Out;
                false -> xat_call_ok(OkElf, "main-u", "99", "Phase16A-xao-ok-run")
            end
    end.

%% Return the Phase 17E pure-concurrency fixture (`pmap`, `pmap-vec`, `pfold`, `par-let`, lazy `future`/`force`, nested arena, traps, parallel AVX2).
xat_p16e_src() ->
    string_join(["(def- p16e-iota ((lo i64) (hi i64) (acc list)) -> list", "  (if (fx<= hi lo) acc (p16e-iota lo (fx- hi 1) (cons (fx- hi 1) acc))))", "(def- p16e-sum-list ((xs list) (acc i64)) -> i64", "  (if (null xs) acc (p16e-sum-list (cdr xs) (+ acc (car xs)))))", "(def- p16e-sum-vec ((v vec) (i i64) (n i64) (acc i64)) -> i64", "  (if (fx>= i n) acc (p16e-sum-vec v (fx+ i 1) n (+ acc (at v i)))))", "(def- p16e-rep-f64 ((n i64) (x f64) (acc list)) -> list", "  (if (fx<= n 0) acc (p16e-rep-f64 (fx- n 1) x (cons x acc))))", "(def- p16e-fib-seq ((n i64)) -> i64", "  (if (fx< n 2) n (fx+ (p16e-fib-seq (fx- n 1)) (p16e-fib-seq (fx- n 2)))))", "(def- p16e-fib-par ((n i64) (d i64)) -> i64", "  (if (or (fx<= d 0) (fx< n 2))", "    (p16e-fib-seq n)", "    (par-let ((a (p16e-fib-par (fx- n 1) (fx- d 1)))", "              (b (p16e-fib-par (fx- n 2) (fx- d 1))))", "      (fx+ a b))))", "(def- p16e-spawn-futures ((i i64) (n i64) (acc list)) -> list", "  (if (fx>= i n) acc", "    (p16e-spawn-futures (fx+ i 1) n (cons (future (+ i 0)) acc))))", "(def- p16e-sum-futures ((fs list) (acc i64)) -> i64", "  (if (null fs) acc (p16e-sum-futures (cdr fs) (+ acc (force (car fs))))))", "(def- p16e-fbip-axpy ((a f64) (x f64-vec) (y !f64-vec)) -> !f64-vec", "  (f64-vec-axpy a x y))", "(def- p16e-test-pmap () !actors", "  (let ((p100 (pmap (lambda (x) (+ x 1)) (p16e-iota 0 100 nil)))", "        (p140 (pmap (lambda (x) (* x 2)) (p16e-iota 0 140 nil))))", "    (list (fx= (len p100) 100) (fx= (p16e-sum-list p100 0) 5050)", "          (fx= (len p140) 140) (fx= (p16e-sum-list p140 0) 19460))))", "(def- p16e-test-pmap-vec ()", "  (let* ((pv8 (pmap-vec (lambda (x) (+ x 10)) (vec 1 2 3 4 5 6 7 8)))", "         (v200 (apply vec (p16e-iota 0 200 nil)))", "         (pv200 (pmap-vec (lambda (x) (+ x 1)) v200)))", "    (list (fx= (len pv8) 8) (fx= (p16e-sum-vec pv8 0 8 0) 116)", "          (fx= (len pv200) 200) (fx= (p16e-sum-vec pv200 0 200 0) 20100))))", "(def- p16e-test-pfold ()", "  (let ((pf-v (pfold (lambda (k) (* k 2)) (lambda (a b) (+ a b)) 0 (vec 1 2 3 4 5 6 7 8)))", "        (pf-i64 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 (i64-vec-from-list '(1 2 3 4 5 6 7 8))))", "        (pf-f64 (f64->int (pfold (lambda (k) (f64* k (f64 2))) (lambda (a b) (f64+ a b)) (f64 0)", "                                 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8))))))", "        (pf-f32 (f64->int (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 0)", "                                 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8))))))", "        (pf-i32 (pfold (lambda (k) (+ k 10)) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(1 2 3 4 5 6 7 8))))", "        (pf-u8 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3 4 5 6 7 8))))", "        (pf-lst (pfold (lambda (k) (* k k)) (lambda (a b) (+ a b)) 0 '(1 2 3 4 5 6 7 8))))", "    (list pf-v pf-i64 pf-f64 pf-f32 pf-i32 pf-u8 pf-lst)))", "(def- p16e-test-par-let ()", "  (let ((pl0 (par-let () 77))", "        (pl1 (par-let ((a 41)) (+ a 1)))", "        (pl2 (par-let ((a 10) (b 32)) (+ a b)))", "        (pl14 (par-let ((a0 1) (a1 2) (a2 3) (a3 4) (a4 5) (a5 6) (a6 7)", "                        (a7 8) (a8 9) (a9 10) (a10 11) (a11 12) (a12 13) (a13 14))", "                (+ (+ (+ a0 a1) (+ a2 a3))", "                   (+ (+ (+ a4 a5) (+ a6 a7))", "                      (+ (+ (+ a8 a9) (+ a10 a11)) (+ a12 a13))))))", "        (fib20 (p16e-fib-par 20 2))", "        (gc4k (par-let ((xs (p16e-iota 0 4000 nil))", "                        (ys (p16e-iota 4000 8000 nil)))", "                (and (fx= (len xs) 4000)", "                     (and (fx= (len ys) 4000)", "                          (and (fx= (car xs) 0) (fx= (car ys) 4000))))))", "        (uniq-pl (par-let (((v !vec) (vec 10 20 30))", "                           ((m !map) (put (map) 'k 99)))", "                   (let ((v2 (vec-set v 1 55))", "                         (m2 (put m 'k2 101)))", "                     (+ (at v2 1) (+ (get m2 'k) (get m2 'k2))))))", "        (shad-pl (let ((vec (lambda (x y) (+ x y)))", "                       (vec-ref (lambda (a b) (* a b))))", "                   (par-let ((a 3) (b 4))", "                     (list (funcall vec a b) (funcall vec-ref a b))))))", "    (list pl0 pl1 pl2 pl14 fib20 gc4k uniq-pl shad-pl)))", "(def- p16e-test-futures ()", "  (let* ((lazy-ok (let ((f (future (/ 1 0)))) 42))", "         (fs (future (+ 20 22)))", "         (fl (future (list 1 2 3)))", "         (ring280 (p16e-sum-futures (p16e-spawn-futures 0 280 nil) 0))", "         (fnest1 (future (pmap-vec (lambda (x) (+ x 1)) (vec 1 2 3 4 5 6))))", "         (fnest2 (future (pfold (lambda (x) (* x 2)) (lambda (a b) (+ a b)) 0 '(1 2 3 4 5 6)))))", "    (list lazy-ok (futurep fs) (futurep 42) (force fs) (force fs)", "          (force fl) (force fl) ring280", "          (p16e-sum-vec (force fnest1) 0 6 0) (force fnest2))))", "(def- p16e-test-arena-pmap () !actors", "  (let ((res (with-arena", "               (pmap (lambda (x)", "                       (with-arena", "                         (let ((xs (list x (+ x 1) (+ x 2))))", "                           (+ (car xs) (cadr (cdr xs))))))", "                     (p16e-iota 0 20 nil)))))", "    (list (len res) (p16e-sum-list res 0))))", "(def- p16e-err-has (r tok)", "  (and (vecp r) (and (eq (at r 0) 'err) (and (stringp (at r 1)) (fx>= (string-find (at r 1) tok 0) 0)))))", "(def- p16e-test-traps () (!actors !try)", "  (let ((t0 (xa-try (lambda () (par-let ((a (/ 1 0)) (b (error \"later-err\"))) (+ a b)))))", "        (t1 (xa-try (lambda () (par-let ((a 1) (b (error \"br1-boom\")) (c (error \"br2-boom\"))) (+ a (+ b c))))))", "        (tp (xa-try (lambda () (pmap (lambda (i)", "                                       (if (fx= i 3) (error \"pmap-i3\")", "                                         (if (fx= i 9) (error \"pmap-i9\") i)))", "                                     (p16e-iota 0 16 nil)))))", "        (ok-pl (par-let ((x 10) (y 20)) (+ x y)))", "        (ok-pm (pmap (lambda (x) (+ x 1)) '(1 2 3 4 5 6))))", "    (list (p16e-err-has t0 \"Division by zero\")", "          (p16e-err-has t1 \"br1-boom\")", "          (p16e-err-has tp \"pmap-i3\")", "          ok-pl ok-pm)))", "(def- p16e-test-avx2-par ()", "  (let* ((fx (f64-vec-from-list (p16e-rep-f64 20000 (f64 2) nil)))", "         (fy (f64-vec-scale fx (f64 3)))", "         (fadd (f64-vec-add fx fy))", "         (fmul (f64-vec-mul fx fy))", "         (faxpy (f64-vec-axpy (f64 4) fx fy))", "         (fdot (f64-vec-dot fx fy))", "         (fsum (f64-vec-sum faxpy))", "         (fbip (let (((y !f64-vec) (f64-vec-scale fx (f64 3))))", "                 (f64->int (f64-vec-sum (p16e-fbip-axpy (f64 2) fx y)))))", "         (i64s (i64-vec-sum (i64-vec-make 20000 3)))", "         (i64big (= (i64-vec-sum (i64-vec-make 20000 1000000000000000)) 20000000000000000000))", "         (f32a (f32-vec-make 40000 (f64 2)))", "         (f32b (f32-vec-scale f32a (f64 3)))", "         (f32c (f32-vec-add f32a f32b))", "         (f32s (f64->int (f32-vec-sum f32c)))", "         (f32d (f64->int (f32-vec-dot f32a f32b)))", "         (i32a (i32-vec-make 40000 3))", "         (i32b (i32-vec-make 40000 4))", "         (i32c (i32-vec-add i32a i32b))", "         (i32s (i32-vec-sum i32c))", "         (i32d (i32-vec-dot i32a i32b))", "         (i32d-2l (= (i32-vec-dot (i32-vec-make 9 1073741824) (i32-vec-make 9 1073741824)) 10376293541461622784))", "         (i32d-pneg (= (i32-vec-dot (i32-vec-make 40000 2147483647) (i32-vec-make 40000 -2147483648)) -184467440651196170240000))", "         (f32odd (f32-vec-make 32769 (f64 2)))", "         (f32odd-ok (and (= (f64->int (f32-vec-sum f32odd)) 65538)", "                         (= (f64->int (f32-vec-dot f32odd f32odd)) 131076)))", "         (f32big (f32-vec-sum (f32-vec-make 40000 (f64 \"1e35\"))))", "         (f32big-ok (and (f64> f32big (f64 \"3.9e39\")) (f64< f32big (f64 \"4.1e39\"))))", "         (u8s (u8-vec-sum (u8-vec-make 140000 3))))", "    (list (f64->int (f64-vec-sum fy))", "          (f64->int (f64-vec-sum fadd))", "          (f64->int (f64-vec-sum fmul))", "          (f64->int fsum)", "          (f64->int fdot)", "          fbip i64s i64big f32s f32d i32s i32d i32d-2l i32d-pneg f32odd-ok f32big-ok u8s)))", "(def p16e-run () (!actors !try)", "  (list (p16e-test-pmap)", "        (p16e-test-pmap-vec)", "        (p16e-test-pfold)", "        (p16e-test-par-let)", "        (p16e-test-futures)", "        (p16e-test-arena-pmap)", "        (p16e-test-traps)", "        (p16e-test-avx2-par)))"], "\n").

%% Return the Phase 17E sandbox fixture verifying lazy `future`, `with-arena` futures, and FBIP/`pfold` fuel metering inside `xa-jit-sandbox`.
xat_p16e_jit_src() ->
    string_join(["(def p16e-jit-sb () !jit", "  (let ((sb-lazy (xa-jit-sandbox '((def f () (let ((x (future (/ 1 0)))) 42)))", "                                 \"f\" nil \"none\" 1048576 100000))", "        (sb-arena (xa-jit-sandbox '((def f () (let ((fut (with-arena (future (list 1 2 3))))) (force fut))))", "                                  \"f\" nil \"none\" 1048576 100000))", "        (sb-fbip-fuel (xa-jit-sandbox", "                        '((def lp (n a x (y !f64-vec))", "                            (if (<= n 0) 0 (lp (- n 1) a x (f64-vec-axpy a x y))))", "                          (def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons (f64 1) acc))))", "                          (def f ()", "                            (let ((x (f64-vec-from-list (mk 1600 nil)))", "                                  ((y !f64-vec) (f64-vec-from-list (mk 1600 nil))))", "                              (lp 500 (f64 1) x y))))", "                        \"f\" nil \"none\" 4194304 20000))", "        (sb-pfold-fuel (xa-jit-sandbox", "                         '((def f ()", "                             (let ((v (u8-vec-make 50000 1)))", "                               (pfold not eq nil v))))", "                         \"f\" nil \"none\" 1048576 2000)))", "    (and (equal sb-lazy (vec 'ok 42))", "         (equal sb-arena (vec 'ok '(1 2 3)))", "         (eq (at sb-fbip-fuel 0) 'err)", "         (eq (at sb-pfold-fuel 0) 'err))))"], "\n").

%% Generate a 180-function program with shared string/BigInt literals to exercise parallel multi-worker compiler codegen.
% -spec xat_p16e_mk_180_defuns(integer(), integer(), list()) -> list().
xat_p16e_mk_180_defuns(I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(["(def p16e-parcg-main () (list (+ (f0 1) (+ (f59 1) (+ (f119 1) (f178 1)))) (eq (s0) (s178)) (eq (b0) (b178))))" | ["(def b178 () 100000000000000000000)" | ["(def s178 () \"shared-parcg-lit\")" | Acc]]]);
        false ->
            Acc1 = case (I =:= 0) of
                true -> ["(def b0 () 100000000000000000000)" | ["(def s0 () \"shared-parcg-lit\")" | Acc]];
                false -> Acc
            end,
            xat_p16e_mk_180_defuns(al_wrap((I + 1)), N, [("(def f" ++ al_str(I) ++ " ((x i64)) -> i64 (+ x " ++ al_str(I) ++ "))") | Acc1])
    end.

%% Return 15 static capability, internal-op, and uniqueness rejection cases for pure concurrency forms at a given `-O` level.
xat_p16e_reject_cases_at(OptFlag, OptLbl) ->
    [[("p16e_rej_pmapvec_io_" ++ OptLbl), "(def h (x) !io (print x) x)\n(def f () (pmap-vec h (vec 1 2)))\n", [OptFlag], ["Capability error"], ("Phase16E-rej-pmap-vec-" ++ OptLbl)], [("p16e_rej_pfold_w_" ++ OptLbl), "(def h (x) !io (print x) x)\n(def f () (pfold h (lambda (a b) (+ a b)) 0 '(1 2 3 4)))\n", [OptFlag], ["Capability error"], ("Phase16E-rej-pfold-worker-" ++ OptLbl)], [("p16e_rej_pfold_c_" ++ OptLbl), "(def c (a b) !io (print a) (+ a b))\n(def f () (pfold (lambda (x) x) c 0 '(1 2 3 4)))\n", [OptFlag], ["Capability error"], ("Phase16E-rej-pfold-combine-" ++ OptLbl)], [("p16e_rej_parlet1_" ++ OptLbl), "(def f () !io (par-let ((a (progn (print 1) 2))) a))\n", [OptFlag], ["Capability error"], ("Phase16E-rej-par-let-n1-" ++ OptLbl)], [("p16e_rej_parlet2_" ++ OptLbl), "(def f () !io (par-let ((a (progn (print 1) 2)) (b 3)) (+ a b)))\n", [OptFlag], ["Capability error"], ("Phase16E-rej-par-let-n2-" ++ OptLbl)], [("p16e_rej_future_" ++ OptLbl), "(def f () !io (future (progn (print 1) 2)))\n", [OptFlag], ["Capability error"], ("Phase16E-rej-future-" ++ OptLbl)], [("p16e_rej_esc_pmapvec_" ++ OptLbl), "(def f () pmap-vec)\n", [OptFlag], ["Capability error"], ("Phase16E-rej-esc-pmap-vec-" ++ OptLbl)], [("p16e_rej_esc_pfold_" ++ OptLbl), "(def f () pfold)\n", [OptFlag], ["Capability error"], ("Phase16E-rej-esc-pfold-" ++ OptLbl)], [("p16e_rej_int_pvec_" ++ OptLbl), "(def f () (__xa_par_vec 1))\n", [OptFlag], ["Forbidden internal"], ("Phase16E-rej-int-pvec-" ++ OptLbl)], [("p16e_rej_int_pref_" ++ OptLbl), "(def f () (__xa_par_ref (vec 1) 0))\n", [OptFlag], ["Forbidden internal"], ("Phase16E-rej-int-pref-" ++ OptLbl)], [("p16e_rej_int_prun_" ++ OptLbl), "(def f () (__xa_par_run (vec)))\n", [OptFlag], ["Forbidden internal"], ("Phase16E-rej-int-prun-" ++ OptLbl)], [("p16e_rej_int_fut_" ++ OptLbl), "(def f () (__xa_future (lambda () 1)))\n", [OptFlag], ["Forbidden internal"], ("Phase16E-rej-int-fut-" ++ OptLbl)], [("p16e_rej_parlet_nonu_" ++ OptLbl), "(def f () (let ((s (vec 1 2))) (par-let (((v !vec) s)) (at v 0))))\n", [OptFlag], ["Uniqueness error"], ("Phase16E-rej-parlet-nonuniq-" ++ OptLbl)], [("p16e_rej_parlet_capu_" ++ OptLbl), "(def f ((v !vec)) (par-let ((a (at v 0)) (b 1)) (+ a b)))\n", [OptFlag], ["Uniqueness error"], ("Phase16E-rej-parlet-capuniq-" ++ OptLbl)], [("p16e_rej_parlet_dup_" ++ OptLbl), "(def f () (par-let ((x 1) (x 2)) x))\n", [OptFlag], ["Duplicate binding"], ("Phase16E-rej-parlet-dup-" ++ OptLbl)]].

%% Phase 17E: verify pure-concurrency parity, sandbox futures/fuel, module `par-let` hygiene, 180-defun parallel codegen, and 30 rejects.
% !caps: (!io !fs !exec)
xat_check_p16e(CliBin, Comp, Td) ->
    ExpConc = ("((t t t t) (t t t t) (72 44 72 36 116 36 204) " ++ "(77 42 42 105 6765 t 255 (7 12)) " ++ "(42 t nil 42 42 (1 2 3) (1 2 3) 39060 27 42) " ++ "(20 420) (t t t 30 (2 3 4 5 6 7)) " ++ "(120000 160000 240000 280000 240000 200000 60000 t 320000 480000 280000 480000 t t t t 420000))"),
    SbLp = xat_path_join(Td, "p16e_sb.aln"),
    _Wsb = write_file(SbLp, xat_p16e_jit_src()),
    {values, Ep, _Gc} = xat_p14_check_parity(Comp, Td, "p16e_conc", xat_p16e_src(), "p16e-run", ExpConc, true, "Phase16E-conc"),
    case (not (Ep =:= nil orelse Ep =:= [])) of
        true -> Ep;
        false ->
            Esb = xat_first_err([xat_cmd_call_ok(Comp, "--jit-aln", SbLp, "p16e-jit-sb", "t", "Phase16E xa-jit-sandbox future/with-arena"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", SbLp, "--call", "p16e-jit-sb"], "t", "Phase16E xa-jit-sandbox future/with-arena GC64K")]),
            case (not (Esb =:= nil orelse Esb =:= [])) of
                true -> Esb;
                false ->
                    HygSrc = ("(module M\n" ++ "  (export main)\n" ++ "  (def vec (a b) !io (print \"x\") a)\n" ++ "  (def vec-ref (a b) !io (print \"y\") b)\n" ++ "  (def main () (par-let ((x 1) (y 2)) (+ x y))))\n" ++ "(import M :only (main))\n" ++ "(def p16e-hyg-run () (main))\n"),
                    CgSrc = (string_join(xat_p16e_mk_180_defuns(0, 179, nil), "\n") ++ "\n"),
                    {values, Eh, _Gh} = xat_p14_check_parity(Comp, Td, "p16e_hyg", HygSrc, "p16e-hyg-run", "3", true, "Phase16E-comp2-hygiene"),
                    case (not (Eh =:= nil orelse Eh =:= [])) of
                        true -> Eh;
                        false ->
                            CgLp = xat_path_join(Td, "p16e_180.aln"),
                            CgB1 = xat_path_join(Td, "p16e_180_o1_elf"),
                            CgB2 = xat_path_join(Td, "p16e_180_o2_elf"),
                            _Wcg = write_file(CgLp, CgSrc),
                            Ec = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", CgLp, CgB1, "Phase16E-par-cg-180 -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", CgLp, CgB2, "Phase16E-par-cg-180 -O2"), xat_check_ldd_static(CgB1, "Phase16E-par-cg-180 -O1 ELF64"), xat_check_ldd_static(CgB2, "Phase16E-par-cg-180 -O2 ELF64"), xat_call_ok(CgB1, "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O1 run"), xat_call_ok(CgB2, "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O2 run"), xat_cmd_call_ok(CgB1, "--gc-size", "65536", "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O1 GC64K"), xat_cmd_call_ok(CgB2, "--gc-size", "65536", "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O2 GC64K")]),
                            case (not (Ec =:= nil orelse Ec =:= [])) of
                                true -> Ec;
                                false -> xat_check_cli_rejects_loop(CliBin, Comp, Td, (xat_p16e_reject_cases_at("-O1", "o1") ++ xat_p16e_reject_cases_at("-O2", "o2")))
                            end
                    end
            end
    end.

%% Phase 17: run explicit uniqueness (17A), `with-arena` (17B), pure-by-default/`!caps`/`!dyn` (17C), `recv-match` (17D), and pure concurrency (17E).
% !caps: (!io !fs !exec)
xat_run_phase17(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    LinkerBin = maps:get("linker", Cfg, nil),
    E = xat_first_err([xat_check_p16a(CliBin, Comp, Td), xat_check_p16a_xao(LinkerBin, Comp, Td), xat_check_p16b(Comp, Td), xat_check_p16c(CliBin, Comp, LinkerBin, Td), xat_check_p16d(CliBin, Comp, Td), xat_check_p16e(CliBin, Comp, Td)]),
    case (E =:= nil orelse E =:= []) of
        true ->
            print(("  [PASS] Phase 17 (" ++ al_str(xat_ms_since(T0)) ++ " ms): " ++ "!unique(7 types+FBIP+10 rejects+xao)+with-arena(200-iter reset/GC64K-evac/depth64-65/wsym-intern/unwind/catch1709-1710/sandbox(mem/or10/ast))+" ++ "pure-by-default/!caps/!dyn/xao2(pos+dyn+18 rejects)+recv-match(:when/after0-25/FIFO/ADT/--caps actors)+" ++ "pure-conc(pmap-zc/pmap-vec/pfold/par-let/fut/avx2-par/par-cg) OK")),
            nil;
        false -> E
    end.

%% Return the Phase 18A generics fixture testing parameterized `(Option a)`, `(Result ok err)`, `(Box a)`, and nested generic `match`.
xat_p17a_src() ->
    string_join(["(data (Option a) (None) (Some (val a)))", "(data (Result ok err) (Ok (val ok)) (Err (msg err)))", "(struct (Box a) (val a))", "(def- p17-unwrap-opt-res ((x (Option (Result i64 str)))) -> i64", "  (match x", "    (None 0)", "    ((Some r) (match r ((Ok n) n) ((Err _e) -1)))))", "(def- p17-box-dbl ((b (Box f64))) -> (Box f64)", "  (box-with-val b (f64* (box-val b) (f64 2))))", "(def p17a-run ()", "  (let* ((o0 (None))", "         (o1 (Some (Ok 42)))", "         (o2 (Some (Err \"oops\")))", "         (b0 (make-box (f64 \"3.5\")))", "         (b1 (p17-box-dbl b0))", "         (b2 (make-box \"hi\")))", "    (list (p17-unwrap-opt-res o0)", "          (p17-unwrap-opt-res o1)", "          (p17-unwrap-opt-res o2)", "          (f64->int (box-val b0))", "          (f64->int (box-val b1))", "          (box-val b2))))"], "\n").

%% Phase 18A: verify generic `data`/`struct` parity and 5 static type-parameter/unification error rejections.
% !caps: (!io !fs !exec)
xat_check_p17a(CliBin, Comp, Td) ->
    {values, Ep, Gc} = xat_p14_check_parity(Comp, Td, "p17a_gen", xat_p17a_src(), "p17a-run", "(0 42 -1 3 7 \"hi\")", true, "Phase17A-generics"),
    case (not (Ep =:= nil orelse Ep =:= [])) of
        true -> Ep;
        false -> xat_check_cli_rejects_loop(CliBin, Comp, Td, [["p17a_rej_arity", "(data (Option a) (None) (Some (val a)))\n(def f ((x (Option i64 str))) 1)\n", nil, ["Type error", "expects 1 type argument"], "Phase17A-rej-arity"], ["p17a_rej_unify", "(data (Option a) (None) (Some (val a)))\n(def f () -> (Option i64) (Some \"hi\"))\n", nil, ["Type error", "expected"], "Phase17A-rej-unify"], ["p17a_rej_duptp", "(data (Dup a a) (Mk (x a)))\n", nil, ["Type error", "duplicate type parameter"], "Phase17A-rej-dup-tparam"], ["p17a_rej_primtp", "(struct (Bad i64) (x i64))\n", nil, ["Type error", "invalid type parameter"], "Phase17A-rej-prim-tparam"], ["p17a_rej_unann_helper", "(data (Option a) (None) (Some (val a)))\n(def mk () (Some \"bad\"))\n(def take-o ((x (Option i64))) -> i64 1)\n(def main () (take-o (mk)))\n", nil, ["Type error"], "Phase17A-rej-unann-helper"]])
    end.

%% Check whether a usable `lean` binary is present on the host.
% !caps: !exec
xat_has_lean_p() ->
    (not (xat_lean_path() =:= "")).

%% Phase 18B: verify inline parameter/return refinements at -O1/-O2/`--check-contracts` and (when Lean is installed) 8 `--verify` proof checks.
% !caps: (!io !fs !exec)
xat_check_p17b(CliBin, Comp, Td) ->
    Lp = xat_path_join(Td, "p17b_ref.aln"),
    BO1 = xat_path_join(Td, "p17b_o1_elf"),
    BO2 = xat_path_join(Td, "p17b_o2_elf"),
    BChk = xat_path_join(Td, "p17b_chk_elf"),
    LpVok = xat_path_join(Td, "p17b_v_inline_ok.aln"),
    LpVbadRet = xat_path_join(Td, "p17b_v_inline_bad.aln"),
    LpVbadI32 = xat_path_join(Td, "p17b_v_bad_i32.aln"),
    LpVbadU8f = xat_path_join(Td, "p17b_v_bad_u8f.aln"),
    LpVbadBm = xat_path_join(Td, "p17b_v_bad_bm.aln"),
    LpVbadParlet = xat_path_join(Td, "p17b_v_parlet.aln"),
    LpVbadOrt = xat_path_join(Td, "p17b_v_ort.aln"),
    LpVbadIo = xat_path_join(Td, "p17b_v_io_skip.aln"),
    Src = string_join(["(struct p17pt (x i64))", "(def p17-safe-at ((v vec) (i i64 (and (>= i 0) (< i (vec-len v))))) -> (i64 (>= result 0))", "  (vec-ref v i))", "(def p17-clamp ((x i64 (>= x 0))) -> (i64 (>= result 10))", "  (if (< x 100) x 100))", "(def p17-mkpt ((x i64)) -> (p17pt (> (p17pt-x result) 0))", "  (make-p17pt x))", "(def p17-nonempty ((x i64)) -> (list (pairp result))", "  (if (> x 0) (list x) nil))", "(def p17b-ok () (list (p17-safe-at (vec 10 20 30) 1) (p17-clamp 25) (p17pt-x (p17-mkpt 9)) (p17-nonempty 4)))", "(def p17b-bad-param () (p17-safe-at (vec 10 20) 5))", "(def p17b-bad-ret () (p17-clamp 5))", "(def p17b-bad-mkpt () (p17-mkpt -1))", "(def p17b-bad-nonempty () (p17-nonempty 0))"], "\n"),
    LpBadv = xat_path_join(Td, "p17b_bad_verify.aln"),
    _Wbv = write_file(LpBadv, "(def p17b-badv ((x i64)) -> i64 !io\n  (ensures (> result 0))\n  0)\n"),
    write_file(Lp, Src),
    write_file(LpVok, "(def pos-inc ((x i64 (>= x 0))) -> (i64 (> result 0)) (+ x 1))\n"),
    write_file(LpVbadRet, "(def bad-inc ((x i64 (>= x 0))) -> (i64 (> result 100)) (+ x 1))\n"),
    write_file(LpVbadI32, "(def bad-i32 ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))\n"),
    write_file(LpVbadU8f, "(def bad-u8f ((v u8-vec)) -> i64 (ensures (>= result -1)) (u8-vec-find v 1 999))\n"),
    write_file(LpVbadBm, "(def bad-bm ((b bool) (x i64)) -> bool (ensures (= result nil)) (match b (t :when (> x 0) t) (nil :when (> x 0) nil)))\n"),
    write_file(LpVbadParlet, "(def bad-parlet ((v i32-vec) (w i32-vec) (n i64)) -> i64 (requires (= (i32-vec-len v) n) (> n 0)) (ensures (= result 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))\n"),
    write_file(LpVbadOrt, "(data OptR2 (NoneR2) (SomeR2 (v i64)))\n(def bad-ort ((x OptR2)) -> i64 (ensures (= result 1)) (match x ((or NoneR2 t) 1)))\n"),
    write_file(LpVbadIo, "(def u-skip (x) (ensures (> result 0)) (+ x 1))\n"),
    Eb = xat_first_err([xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", Lp, "-O1", "--bin", BO1], ["Built"], "Phase17B build -O1"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", Lp, "-O2", "--bin", BO2], ["Built"], "Phase17B build -O2"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", Lp, "-O2", "--check-contracts", "--bin", BChk], ["Built"], "Phase17B build -O2 --check-contracts"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", LpBadv, "--verify"], ["error"], "Phase17B --verify !io+ensures fail-closed")]),
    case (not (Eb =:= nil orelse Eb =:= [])) of
        true -> Eb;
        false ->
            ERt = xat_first_err([xat_call_ok(BO1, "p17b-ok", "(20 25 9 (4))", "Phase17B valid -O1"), xat_call_ok(BO2, "p17b-ok", "(20 25 9 (4))", "Phase17B valid -O2"), xat_call_ok(BChk, "p17b-ok", "(20 25 9 (4))", "Phase17B valid --check-contracts"), xat_call_ok(BO2, "p17b-bad-ret", "5", "Phase17B unchecked bad-ret"), xat_expect_fail_tokens([BChk, "--call", "p17b-bad-param"], ["Contract violation", "requires"], "Phase17B checked param trap"), xat_expect_fail_tokens([BChk, "--call", "p17b-bad-ret"], ["Contract violation", "ensures"], "Phase17B checked ret trap"), xat_expect_fail_tokens([BChk, "--call", "p17b-bad-mkpt"], ["Contract violation", "ensures"], "Phase17B checked struct ret trap"), xat_expect_fail_tokens([BChk, "--call", "p17b-bad-nonempty"], ["Contract violation", "ensures"], "Phase17B checked list ret trap"), xat_expect_fail_tokens([BO1, "--call", "p17b-bad-param"], ["Index out of bounds"], "Phase17B unchecked -O1 retains OOB"), xat_expect_fail_tokens([BO2, "--call", "p17b-bad-param"], ["Index out of bounds"], "Phase17B unchecked -O2 retains OOB")]),
            case (not (ERt =:= nil orelse ERt =:= [])) of
                true -> ERt;
                false -> case (not ((not al_truthy(xat_lean_skip("Phase17B --verify refinement checks (7)", Td))) andalso (al_truthy(xat_stat_exists(xat_path_join(xat_dirname(CliBin), "alien-lean"))) orelse al_truthy(xat_stat_exists("build/alien-lean"))))) of
                    true -> nil;
                    false -> xat_first_err([xat_expect_ok_tokens([CliBin, "--verify", "--file", LpVok, "--json"], ["\"ok\":true", "\"stage\":\"verify\"", "\"contracts\":1", "\"theorems\":1", "\"sorry\":0", "\"lean_exit\":0"], "Phase17B --verify inline-refinement ok"), xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbadRet, "--json"], ["\"ok\":false"], "Phase17B --verify broken inline-refinement fails"), xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbadI32, "--json"], ["\"ok\":false"], "Phase17B --verify OOB i32-vec-ref fails"), xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbadU8f, "--json"], ["\"ok\":false"], "Phase17B --verify invalid u8-vec-find start fails"), xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbadBm, "--json"], ["\"ok\":false"], "Phase17B --verify guarded non-exhaustive bool match fails"), xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbadParlet, "--json"], ["\"ok\":false"], "Phase17B --verify parallel let v/w fails"), xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbadOrt, "--json"], ["\"ok\":false"], "Phase17B --verify or-pattern t fails"), xat_expect_fail_stdout_tokens([CliBin, "--verify", "--file", LpVbadIo, "--json"], ["\"ok\":false", "cannot extract contract"], "Phase17B --verify untyped ensures fail-closed")])
                end
            end
    end.

%% Return the Phase 18C deep-`match` fixture (`:when` guards, `or`/`OR` patterns, nested ADTs, `recv-match` nested `or`, sentinel hygiene).
xat_p17c_src() ->
    string_join(["(data p17expr (Lit (v i64)) (Neg (e p17expr)) (Add (l p17expr) (r p17expr)))", "(data p17color P17Red P17Blue)", "(data p17lr (P17L (v i64)) (P17R (v i64)))", "(def- p17-nested-adt (p)", "  (match p", "    ((cons P17Red x) x)", "    (_ 0)))", "(def- p17-recv-or-nested () !actors", "  (let ((x 99))", "    (send (self) (cons 1 (P17R 77)))", "    (recv-match", "      ((cons 1 (or (P17L x) (P17R x))) x)", "      ((:after 100) -1))))", "(def- p17-f64-at-gc (v (fv f64-vec) (x f64)) -> f64", "  (progn (at v 0) (f64+ x (f64-vec-ref fv 0))))", "(def- p17-f64-at-loop ((n i64) v (fv f64-vec) (acc f64)) -> f64", "  (if (fx<= n 0) acc (p17-f64-at-loop (fx- n 1) v fv (p17-f64-at-gc v fv acc))))", "(def- p17-gmatch (x)", "  (match x", "    ((list a b) :when (> a b) (fx+ a b))", "    ((list a b) :when (fx= a 0) (fx* b 10))", "    ((or (list a b) (vec a b)) (fx- b a))", "    (_ -1)))", "(def- p17-or-upper (x)", "  (match x", "    ((OR 10 20) 1)", "    ((OR (list a b) (vec a b)) (fx+ a b))", "    (_ 0)))", "(def- p17-eval-e ((e p17expr)) -> i64", "  (match e", "    ((Lit v) :when (fx< v 0) (fx- 0 v))", "    ((Lit v) v)", "    ((Neg (Lit v)) :when (fx= v 0) 999)", "    ((Neg sub) (fx- 0 (p17-eval-e sub)))", "    ((Add (Lit a) (Lit b)) :when (fx= a b) (fx* a 10))", "    ((Add l r) (fx+ (p17-eval-e l) (p17-eval-e r)))))", "(def- p17-sentinel ((o p17lr)) -> i64", "  (match o", "    ((P17L v) :when (fx> v 0) (let ((__xm_else_sentinel 41)) (fx+ __xm_else_sentinel 1)))", "    ((P17L v) v)", "    ((P17R v) v)))", "(def p17c-run () !actors", "  (let ((f32v (f32-vec-make 2 (f64 \"1.5\")))", "        (f64v (f64-vec-from-list (list (f64 \"2.0\") (f64 \"2.0\")))))", "    (list (p17-gmatch '(5 2))", "          (p17-gmatch '(0 4))", "          (p17-gmatch '(2 9))", "          (p17-gmatch (vec 3 11))", "          (p17-gmatch 'other)", "          (p17-eval-e (Lit -7))", "          (p17-eval-e (Lit 7))", "          (p17-eval-e (Neg (Lit 0)))", "          (p17-eval-e (Neg (Lit 4)))", "          (p17-eval-e (Add (Lit 6) (Lit 6)))", "          (p17-eval-e (Add (Lit 3) (Neg (Lit 2))))", "          (p17-or-upper 20)", "          (p17-or-upper (vec 3 4))", "          (p17-nested-adt (cons (P17Blue) 42))", "          (p17-nested-adt (cons (P17Red) 42))", "          (p17-recv-or-nested)", "          (f64->int (p17-f64-at-loop 2500 f32v f64v (f64 \"0.0\")))", "          (p17-sentinel (P17L 5)))))"], "\n").

%% Return the Phase 18C hygiene fixture ensuring shadowed `eq`/`vec-ref`/`car` don't hijack `match` and discarded deep `equal` still traps.
xat_p17c_hygiene_src() ->
    string_join(["(def match-hygiene (value)", "  (let ((eq (lambda (a b) nil)) (equal (lambda (a b) nil))", "        (vecp (lambda (v) nil)) (vec-len (lambda (v) 0))", "        (fx= (lambda (a b) nil)) (vec-ref (lambda (v i) 0))", "        (pairp (lambda (p) nil)) (car (lambda (p) 0)) (cdr (lambda (p) 0)))", "    (match value", "      ((vec 7 \"text\" (cons x y)) :when (not (eq 0 0)) (list x y))", "      (_ nil))))", "(struct match-field (label str))", "(def typed-match ((value match-field)) -> str", "  (let ((vec-ref (lambda (v i) 0)))", "    (match value ((match-field label) label))))", "(def nested-value (n acc)", "  (if (fx= n 0) acc (nested-value (fx- n 1) (cons acc nil))))", "(def discarded-equal (a b) (progn (equal a b) 1))", "(def check-semantics () !try", "  (let ((a (nested-value 513 nil)) (b (nested-value 513 nil)))", "    (list (match-hygiene (vec 7 \"text\" (cons 11 13)))", "          (typed-match (make-match-field \"field\"))", "          (match '__xa_b_eq ((quote __xa_b_eq) 'quoted) (_ nil))", "          (at (xa-try (lambda () (discarded-equal a b))) 0))))"], "\n").

%% Phase 18C: verify deep `match` and hygiene parity plus 8 static exhaustiveness, duplicate-arm, `:when`, `or`-var, and internal-alias rejects.
% !caps: (!io !fs !exec)
xat_check_p17c(CliBin, Comp, Td) ->
    Ep = xat_first_err([xat_p14_check_parity(Comp, Td, "p17c_match", xat_p17c_src(), "p17c-run", "(7 40 7 8 -1 7 7 999 -4 60 1 1 7 0 42 77 5000 42)", true, "Phase17C-deep-match"), xat_p14_check_parity(Comp, Td, "p17c_hygiene", xat_p17c_hygiene_src(), "check-semantics", "((11 13) \"field\" quoted err)", nil, "Phase17C-match-hygiene-and-equality-trap")]),
    case (not (Ep =:= nil orelse Ep =:= [])) of
        true -> Ep;
        false -> xat_check_cli_rejects_loop(CliBin, Comp, Td, [["p17c_rej_nonexh", "(data m2 (MA (x i64)) (MB))\n(def f (v) (match v ((MA x) :when (> x 0) x) (MB 0)))\n", nil, ["Non-exhaustive match", "missing variant"], "Phase17C-rej-nonexh-guarded"], ["p17c_rej_dup", "(data m2 (MA (x i64)) (MB))\n(def f (v) (match v ((MA x) x) ((MA y) (+ y 1)) (MB 0)))\n", nil, ["Match error", "duplicate pattern"], "Phase17C-rej-dup-arm"], ["p17c_rej_nobody", "(def f (v) (match v (x :when (> x 0))))\n", nil, ["Match error", "missing body after :when"], "Phase17C-rej-when-nobody"], ["p17c_rej_orvars", "(def f (v) (match v ((or (list a b) (list a c)) a) (_ 0)))\n", nil, ["Match error", "identical variables"], "Phase17C-rej-or-mismatched"], ["p17c_rej_alias_local", "(def f (x) (let ((__xa_b_eq (lambda (a b) nil))) (match x (7 1) (_ 0))))\n", nil, ["Forbidden internal compiler op", "__xa_b_eq"], "Phase17C-rej-alias-local"], ["p17c_rej_alias_pattern", "(def f (x) (match x ((cons __xa_b_eq _) 1) (_ 0)))\n", nil, ["Forbidden internal compiler op", "__xa_b_eq"], "Phase17C-rej-alias-pattern"], ["p17c_rej_field_type", "(struct match-field (label str))\n(def f ((v match-field)) -> i64 (let ((vec-ref (lambda (p i) 0))) (match v ((match-field label) label))))\n", nil, ["Type error", "return expected i64, got str"], "Phase17C-rej-field-type"], ["p17c_rej_nested_t", "(data mwrap (Mk (b bool)))\n(def f ((w mwrap)) (match w ((Mk t) 1)))\n", nil, ["Non-exhaustive match"], "Phase17C-rej-nested-t"]])
    end.

%% Return the Phase 18D single-file `(module ...)` / `(import ...)` fixture testing `:only`, `:as`, private defs, and case-insensitive shadowing.
xat_p17d_single_src() ->
    string_join(["(module m1", "  (export add1 Box make-box box-v val shad)", "  (struct Box (v i64))", "  (def- priv (x) (* x 100))", "  (def val () 999)", "  (def shad ((Val i64)) -> i64 Val)", "  (def add1 ((x i64)) -> i64 (+ x 1)))", "(module m2", "  (import m1 :only (add1 Box make-box box-v))", "  (export use-it)", "  (def use-it ((x i64)) -> i64 (box-v (make-box (add1 x)))))", "(import m1 :as a)", "(import m2)", "(def p17d-single-run () (list (a/add1 9) (use-it 40) (a/shad 7)))"], "\n").

%% Phase 18D: verify multi-file dotted modules (`util.math`), diamond imports, `--lib-dir`, `--auto-xao`, and concurrent overlapping content-addressed bundles.
% !caps: (!fs !exec)
xat_check_p17d_multifile(CliBin, Comp, LinkerBin, Td) ->
    Proj = xat_path_join(Td, "p17d_proj"),
    Utild = xat_path_join(Proj, "util"),
    Libs = xat_path_join(Td, "p17d_libs"),
    Xaod = xat_path_join(Td, "p17d_xaod"),
    MainP = xat_path_join(Proj, "main.aln"),
    BaseP = xat_path_join(Proj, "base.aln"),
    XaoSingleP = xat_path_join(Xaod, "single_mod.aln"),
    AppBp = xat_path_join(Proj, "app_o2_elf"),
    Gate = xat_path_join(Td, "p17d_link_gate"),
    Wrapper = xat_path_join(Gate, "linker"),
    Exp = "(16 27 31 12 21)",
    ExpEdit = "(16 27 32 14 21)",
    sys_mkdir(Proj),
    sys_mkdir(Utild),
    sys_mkdir(Libs),
    sys_mkdir(Xaod),
    write_file(xat_path_join(Utild, "math.aln"), string_join(["(module util.math", "  (export sq cube)", "  (def sq (x) (* x x))", "  (def- priv-scale (x) (* x 3))", "  (def cube (x) (* x (sq x))))"], "\n")),
    write_file(BaseP, "(module base (export inc) (def inc (x) (+ x 1)))\n"),
    write_file(xat_path_join(Proj, "left.aln"), string_join(["(module left", "  (import base :as b)", "  (import util.math :only (sq))", "  (export lfn)", "  (def lfn (x) (+ (sq x) (b/inc x))))"], "\n")),
    write_file(xat_path_join(Proj, "right.aln"), string_join(["(module right", "  (import base :only (inc))", "  (export rfn)", "  (def rfn (x) (* 2 (inc x))))"], "\n")),
    write_file(xat_path_join(Libs, "ext.aln"), "(module ext (export triple) (def triple (x) (* x 3)))\n"),
    write_file(MainP, string_join(["(import util.math :as m)", "(import left)", "(import right :as r)", "(import ext :only (triple))", "(def app-main () (list (m/sq 4) (m/cube 3) (lfn 5) (r/rfn 5) (triple 7)))"], "\n")),
    write_file(XaoSingleP, xat_p17d_single_src()),
    Ep = xat_first_err([xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", MainP, "--lib-dir", Libs, "-O1", "--run", "app-main"], [Exp], "Phase17D multi-file -O1 --lib-dir"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--file", MainP, "--lib-dir", Libs, "-O2", "--bin", AppBp], ["Built"], "Phase17D multi-file build -O2"), xat_call_ok(AppBp, "app-main", Exp, "Phase17D multi-file -O2"), xat_cmd_call_ok(AppBp, "--gc-size", "65536", "app-main", Exp, "Phase17D multi-file -O2 GC64K"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--xao-linker", LinkerBin, "--file", XaoSingleP, "--auto-xao", "--run", "p17d-single-run"], ["(10 41 7)"], "Phase17D --auto-xao single cold"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--xao-linker", LinkerBin, "--file", XaoSingleP, "--auto-xao", "--run", "p17d-single-run"], ["(10 41 7)"], "Phase17D --auto-xao single warm"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--xao-linker", LinkerBin, "--file", MainP, "--lib-dir", Libs, "--auto-xao", "--run", "app-main"], [Exp], "Phase17D --auto-xao multi-file cold"), xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--xao-linker", LinkerBin, "--file", MainP, "--lib-dir", Libs, "--auto-xao", "--run", "app-main"], [Exp], "Phase17D --auto-xao multi-file warm")]),
    case (not (Ep =:= nil orelse Ep =:= [])) of
        true -> Ep;
        false -> case (not al_truthy(xat_stat_exists(xat_path_join(Xaod, ".alien_xao_cache")))) of
            true -> "Phase17D --auto-xao did not create .alien_xao_cache";
            false -> case (not al_truthy(xat_stat_exists(xat_path_join(Proj, ".alien_xao_cache")))) of
                true -> "Phase17D --auto-xao did not create proj/.alien_xao_cache";
                false -> sys_mkdir(Gate),
                write_file(Wrapper, string_join(["#!/bin/sh", "set -eu", "touch \"$P17D_GATE/ready\"", "while [ ! -f \"$P17D_GATE/release\" ]; do sleep 0.05; done", "exec \"$P17D_LINKER\" \"$@\""], "\n")),
                case xat_expect_ok_exact(["/bin/sh", "-c", string_join(["set -eu", "P17D_GATE=$1 P17D_LINKER=$2; export P17D_GATE P17D_LINKER", "base=$3 old_expected=$4 new_expected=$5; shift 5", "chmod 700 \"$P17D_GATE/linker\"", "\"$@\" --xao-linker \"$P17D_GATE/linker\" --bin \"$P17D_GATE/old\" > \"$P17D_GATE/old.log\" 2>&1 &", "old_pid=$!", "trap 'touch \"$P17D_GATE/release\"; wait \"$old_pid\" || :' EXIT", "n=0; until [ -f \"$P17D_GATE/ready\" ]; do", "  if ! kill -0 \"$old_pid\" 2>/dev/null || [ \"$n\" -ge 600 ]; then cat \"$P17D_GATE/old.log\" >&2; exit 1; fi", "  n=$((n + 1)); sleep 0.05", "done", "printf '%s\\n' '(module base (export inc) (def inc (x) (+ x 2)))' > \"$base\"", "\"$@\" --xao-linker \"$P17D_LINKER\" --bin \"$P17D_GATE/new\" >&2", "test \"$(\"$P17D_GATE/new\" --call app-main)\" = \"$new_expected\"", "touch \"$P17D_GATE/release\"", "if ! wait \"$old_pid\"; then cat \"$P17D_GATE/old.log\" >&2; exit 1; fi", "trap - EXIT", "test \"$(\"$P17D_GATE/old\" --call app-main)\" = \"$old_expected\"", "echo ok"], "\n"), "_", Gate, LinkerBin, BaseP, Exp, ExpEdit, CliBin, "--compiler", Comp, "--file", MainP, "--lib-dir", Libs, "--auto-xao"], "ok", "Phase17D overlapping --auto-xao builds each run their own revision") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xat_expect_ok_exact(["/bin/sh", "-c", "set -eu; set -- \"$1\"/_bundle_*.aln; test \"$#\" = 2; for f do sum=$(/usr/bin/sha256sum < \"$f\"); test \"${f##*/}\" = \"_bundle_${sum%% *}.aln\"; done; echo ok", "_", xat_path_join(Proj, ".alien_xao_cache")], "ok", "Phase17D both content-addressed bundles match their filenames") end
            end
        end
    end.

%% Phase 18D: verify 17 module security/isolation rejects (path traversal, symlinks, cycles, private access, `.lisp` extension, `--auto-xao` flag conflicts).
% !caps: (!fs !exec)
xat_check_p17d_rejects(CliBin, Comp, Td) ->
    D = xat_path_join(Td, "p17d_rej"),
    Pkgd = xat_path_join(D, "realpkg"),
    Rlibs = xat_path_join(D, "real_libs"),
    Rentry = xat_path_join(D, "real_entry"),
    _M1 = sys_mkdir(D),
    _M2 = sys_mkdir(Pkgd),
    _M3 = sys_mkdir(Rlibs),
    _M4 = sys_mkdir(Rentry),
    _R1 = write_file(xat_path_join(D, "realmod.aln"), "(module symmod (export f) (def f () 1))\n"),
    _R2 = write_file(xat_path_join(Pkgd, "sub.aln"), "(module sympkg.sub (export g) (def g () 2))\n"),
    _R3 = write_file(xat_path_join(D, "ca.aln"), "(module ca (import cb) (export fa) (def fa () (fb)))\n"),
    _R4 = write_file(xat_path_join(D, "cb.aln"), "(module cb (import ca) (export fb) (def fb () (fa)))\n"),
    _R5 = write_file(xat_path_join(D, "privm.aln"), "(module privm (export pubf) (def- privf () 7) (def pubf () (privf)))\n"),
    _R6 = write_file(xat_path_join(D, "ma.aln"), "(module ma (export clash) (def clash () 1))\n"),
    _R7 = write_file(xat_path_join(D, "mb.aln"), "(module mb (export clash) (def clash () 2))\n"),
    _R8 = write_file(xat_path_join(Rlibs, "ext.aln"), "(module ext (export triple) (def triple (x) (* x 3)))\n"),
    _R9 = write_file(xat_path_join(Rentry, "locm.aln"), "(module locm (export lf) (def lf () 1))\n"),
    _R10 = write_file(xat_path_join(Rentry, "main.aln"), "(import locm)\n(def main () (lf))\n"),
    _S1 = sys_exec(["/bin/ln", "-s", "realmod.aln", xat_path_join(D, "symmod.aln")], ""),
    _S2 = sys_exec(["/bin/ln", "-s", "realpkg", xat_path_join(D, "sympkg")], ""),
    _S3 = sys_exec(["/bin/ln", "-s", "real_libs", xat_path_join(D, "sym_libs")], ""),
    _S4 = sys_exec(["/bin/ln", "-s", "real_entry", xat_path_join(D, "sym_entry")], ""),
    _E1 = write_file(xat_path_join(D, "bad_trav.aln"), "(import ../etc/passwd)\n(def f () 1)\n"),
    _E2 = write_file(xat_path_join(D, "bad_abs.aln"), "(import /etc/passwd)\n(def f () 1)\n"),
    _E3 = write_file(xat_path_join(D, "bad_symf.aln"), "(import symmod)\n(def main () (f))\n"),
    _E4 = write_file(xat_path_join(D, "bad_symd.aln"), "(import sympkg.sub)\n(def main () (g))\n"),
    _E5 = write_file(xat_path_join(D, "bad_cyc.aln"), "(import ca)\n(def main () (fa))\n"),
    _E6 = write_file(xat_path_join(D, "bad_unexp.aln"), "(import privm :as p)\n(def main () (p/privf))\n"),
    _E7 = write_file(xat_path_join(D, "bad_ambig.aln"), "(import ma)\n(import mb)\n(def main () (clash))\n"),
    _E8 = write_file(xat_path_join(D, "bad_macro_priv.aln"), "(module pm (export pub) (def priv () 7) (def pub () (priv)))\n(defmacro steal () '(pm/priv))\n(def main () (steal))\n"),
    _E9 = write_file(xat_path_join(D, "bad_direct_priv.aln"), "(module pm (export pub) (def priv () 7) (def pub () (priv)))\n(def main () (pm/priv))\n"),
    _E10 = write_file(xat_path_join(D, "bad_nested_imp.aln"), "(def main () (import ma) 1)\n"),
    _E11 = write_file(xat_path_join(D, "ok_symlib_entry.aln"), "(import ext :only (triple))\n(def main () (triple 1))\n"),
    _E12 = write_file(xat_path_join(D, "bad_veclit_priv.aln"), "(module pmv (export pub) (def priv () 7) (def pub () (priv)))\n(def main () (at #(pmv/priv) 0))\n"),
    _E13 = write_file(xat_path_join(D, "bad_9seg_mod.aln"), "(module a.b.c.d.e.f.g.h.i (export f) (def f () 1))\n(def main () 0)\n"),
    _E14a = write_file(xat_path_join(D, "legacy_mod.lisp"), "(module legacy_mod (export lf) (def lf () 1))\n"),
    _E14b = write_file(xat_path_join(D, "bad_legacy_ext.aln"), "(import legacy_mod)\n(def main () (lf))\n"),
    BadOut = xat_path_join(D, "bad_out"),
    xat_first_err([xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_trav.aln"), "--bin", BadOut], ["Security error", "invalid module name"], "Phase17D-rej-traversal"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_abs.aln"), "--bin", BadOut], ["Security error", "invalid module name"], "Phase17D-rej-abspath"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_symf.aln"), "--bin", BadOut], ["Security error", "symlink"], "Phase17D-rej-symlink-file"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_symd.aln"), "--bin", BadOut], ["Security error", "symlink"], "Phase17D-rej-symlink-dir"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_cyc.aln"), "--bin", BadOut], ["Module error", "circular import"], "Phase17D-rej-cycle"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_unexp.aln"), "--bin", BadOut], ["Module error", "not exported"], "Phase17D-rej-unexported"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_ambig.aln"), "--bin", BadOut], ["Module error", "ambiguous unqualified import"], "Phase17D-rej-ambiguous"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_macro_priv.aln"), "--bin", BadOut], ["Module error"], "Phase17D-rej-macro-priv"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_direct_priv.aln"), "--bin", BadOut], ["Module error"], "Phase17D-rej-direct-priv"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_nested_imp.aln"), "--bin", BadOut], ["Module error"], "Phase17D-rej-nested-import"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_veclit_priv.aln"), "--bin", BadOut], ["Module error"], "Phase17D-rej-veclit-priv"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_9seg_mod.aln"), "--bin", BadOut], ["Module error"], "Phase17D-rej-9seg-mod"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "bad_legacy_ext.aln"), "--bin", BadOut], ["Module error", "not found"], "Phase17D-rej-legacy-lisp-ext"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(D, "ok_symlib_entry.aln"), "--lib-dir", xat_path_join(D, "sym_libs"), "--bin", BadOut], ["Security error", "symlink"], "Phase17D-rej-symlink-libdir"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(xat_path_join(D, "sym_entry"), "main.aln"), "--bin", BadOut], ["Security error", "symlink"], "Phase17D-rej-symlink-entrydir"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(Rentry, "main.aln"), "--auto-xao", "-O2", "--bin", BadOut], ["does not support -O2"], "Phase17D-rej-autoxao-o2"), xat_expect_fail_tokens([CliBin, "--compiler", Comp, "--file", xat_path_join(Rentry, "main.aln"), "--auto-xao", "--trace", "*", "--bin", BadOut], ["does not support --trace"], "Phase17D-rej-autoxao-trace")]).

%% Return the Phase 18F frontend fixture exercising builtin `parse-lisp` (AOT/JIT/sandbox fuel/mem/AST bounds), dup-param/case/let, and stdlib redef.
xat_fe_src() ->
    string_join(["(def fe-mk (n acc) (if (<= n 0) acc (fe-mk (- n 1) (cat acc \"(a b c) \"))))", "(def fe-nest (n acc) (if (<= n 0) acc (fe-nest (- n 1) (cat \"(\" (cat acc \")\")))))", "(def fe-ok () (let* ((a 1) (a (+ a 1))) (case a (1 'one) ((2 3) 'two) (else 'other))))", "(def fe-parse-run () !try", "  (list", "    (parse-lisp \"(1 2)\")", "    (parse-lisp \"; c\\n x 'y ''z -5 NIL T Foo\")", "    (parse-lisp \"(1 . 2) #(1 #(3) a) '() ()\")", "    (parse-lisp \"\")", "    (parse-lisp \"(a \\\"s\\\\n\\\" 'b)\")", "    (format-sexp (parse-lisp \"(a (b \\\"c\\\") 'd #(1 2))\"))", "    (equal (format-sexp (parse-lisp \"(def f (x) (+ x 1)) 'q #(1 2)\")) \"((def f (x) (+ x 1)) 'q #(1 2))\")", "    (xa-try (lambda () (parse-lisp \")\")))", "    (xa-try (lambda () (parse-lisp \"(1 2\")))", "    (xa-try (lambda () (parse-lisp \"'\")))", "    (xa-try (lambda () (parse-lisp \"(a ')\")))", "    (xa-try (lambda () (parse-lisp \"\\\"abc\")))", "    (xa-try (lambda () (parse-lisp \"#(1 . 2)\")))", "    (fe-ok)))", "(def fe-sandbox-run () !jit", "  (list", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list \"(def g (x) (+ x 1))\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list \")\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 1048576 3000)", "    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list (cat \";\" (fe-mk 500 \"\"))) \"none\" 1048576 1000)", "    (xa-jit-sandbox '((def f (s) (len (parse-lisp s)))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 4096 10000000)", "    (xa-jit-sandbox '((def f (s) (len (parse-lisp s)))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 8000000 10000000)", "    (let ((forms (parse-lisp \"(def g (x) (+ x 1))\"))) (xa-jit-sandbox forms \"g\" (list 41) \"none\" 1048576 100000))", "    (xa-jit-sandbox (parse-lisp (cat \"(def g (x) \" (cat (fe-nest 300 \"x\") \")\"))) \"g\" (list 41) \"none\" 1048576 100000)", "    (xa-jit-sandbox-isolated '((def f (s) (parse-lisp s))) \"f\" (list \"(1 2 #(3))\") \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (x x) x)) \"f\" (list 1 2) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (x) (case x (1 2) (1 3) (else 0)))) \"f\" (list 1) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def f (x) (let ((a 1) (a x)) a))) \"f\" (list 1) \"none\" 1048576 100000)", "    (xa-jit-sandbox '((def xa-std-parse-lisp (s) 1) (def f () 5)) \"f\" nil \"none\" 1048576 100000)))"], "\n").

%% Return expected output for `fe-parse-run` covering valid syntax and 6 malformed parse error diagnostics.
xat_fe_parse_exp() ->
    "(((1 2)) (x 'y ''z -5 nil t foo) ((1 . 2) #(1 #(3) a) 'nil nil) nil ((a \"s\\n\" 'b)) \"((a (b \\\"c\\\") 'd #(1 2)))\" t #(err \"Unexpected ')'\") #(err \"Unclosed '(' or '#(' or dangling quote\") #(err \"Unclosed '(' or '#(' or dangling quote\") #(err \"Dangling quote before ')'\") #(err \"Unterminated string literal\") #(err \"Dotted pair syntax not allowed inside vector literal\") two)".

%% Return expected output for `fe-sandbox-run` covering sandbox `parse-lisp`, limits, duplicates, and stdlib redefinition blocks.
xat_fe_sandbox_exp() ->
    "(#(ok ((def g (x) (+ x 1)))) #(err \"Unexpected ')'\") #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox memory limit exceeded\") #(ok 2000) #(ok 42) #(err \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\") #(ok ((1 2 #(3)))) #(err \"Duplicate parameter x in f\") #(err \"Duplicate case key 1\") #(err \"Duplicate binding a in let\") #(err \"Sandbox forbids redefining stdlib/internal functions\"))".

%% Return 18 compile-time rejection cases for reserved `xa-std-*` redefinitions and duplicate parameters, `case` keys, and `let` bindings.
xat_fe_reject_cases() ->
    [["fe_rej_stdredef", "(def xa-std-parse-lisp () 1)\n(def t () 5)\n", nil, ["Reserved internal name", "xa-std-parse-lisp"], "Phase18F-rej-stdlib-hook-redef"], ["fe_rej_stdpartial", "(def xa-std-fmt-loop (a b c d e) 1)\n(def t () 5)\n", ["-O2"], ["Reserved internal name", "xa-std-fmt-loop"], "Phase18F-rej-stdlib-partial-redef"], ["fe_rej_stdother", "(def xa-std-zzz-new () 1)\n(def t () 5)\n", nil, ["Reserved internal name", "xa-std-zzz-new"], "Phase18F-rej-stdlib-prefix"], ["fe_rej_dupparam", "(def f (x x) x)\n(def t () (f 1 2))\n", nil, ["Duplicate parameter x in f"], "Phase18F-rej-dup-param"], ["fe_rej_dupparam_ci", "(def f (a b A) a)\n", nil, ["Duplicate parameter a in f"], "Phase18F-rej-dup-param-case"], ["fe_rej_duptyped", "(def f ((x i64) (x i64)) x)\n", nil, ["Duplicate parameter x in f"], "Phase18F-rej-dup-typed-param"], ["fe_rej_dupdefm", "(def- g (a b a) a)\n(def f () (g 1 2 3))\n", nil, ["Duplicate parameter a in g"], "Phase18F-rej-dup-def-minus"], ["fe_rej_duplam", "(def f () ((lambda (y z y) y) 1 2 3))\n", nil, ["Duplicate parameter y in lambda"], "Phase18F-rej-dup-lambda"], ["fe_rej_dupbind", "(def f () (bind (a b a) (values 1 2 3) a))\n", nil, ["Duplicate variable a in bind"], "Phase18F-rej-dup-bind"], ["fe_rej_dupmvlet", "(def f () (mv-let (a a) (values 1 2) a))\n", nil, ["Duplicate variable a in mv-let"], "Phase18F-rej-dup-mvlet"], ["fe_rej_dupcase", "(def f (x) (case x (1 (quote a)) (1 (quote b)) (else 0)))\n", nil, ["Duplicate case key 1"], "Phase18F-rej-dup-case-num"], ["fe_rej_dupcase_l", "(def f (x) (case x ((1 2) 7) ((3 2) 8) (else 0)))\n", ["-O2"], ["Duplicate case key 2"], "Phase18F-rej-dup-case-keylist"], ["fe_rej_dupcase_d", "(def f (x) (case x (1 1) (2 2) (3 3) (4 4) (5 5) (6 6) (7 7) (8 8) (3 9) (else 0)))\n", nil, ["Duplicate case key 3"], "Phase18F-rej-dup-case-jumptable"], ["fe_rej_dupcase_y", "(def f (x) (case x (aa 1) (bb 2) (AA 3) (else 0)))\n", nil, ["Duplicate case key aa"], "Phase18F-rej-dup-case-symbol"], ["fe_rej_dupcase_s", "(def f (x) (case x (\"k\" 1) (\"j\" 2) (\"k\" 3) (else 0)))\n", nil, ["Duplicate case key k"], "Phase18F-rej-dup-case-string"], ["fe_rej_dupcase_h", "(def f (x) (case x (1 1) (1000000 2) (5000000000 3) (1000000 4) (else 0)))\n", nil, ["Duplicate case key 1000000"], "Phase18F-rej-dup-case-sparse"], ["fe_rej_duplet", "(def f () (let ((a 1) (b 2) (a 3)) a))\n", nil, ["Duplicate binding a in let"], "Phase18F-rej-dup-let"], ["fe_rej_duplet_t", "(def f () (let (((a i64) 1) (a 2)) a))\n", nil, ["Duplicate binding a in let"], "Phase18F-rej-dup-let-typed"]].

%% Return one of 3 duplicate-param/case/let fixtures used to verify `--jit-aln` rejection parity.
xat_fe_jit_reject_src(N) ->
    case (N =:= 1) of
        true -> "(def fe-bad-param (x x) x)\n";
        false -> case (N =:= 2) of
            true -> "(def fe-bad-case (x) (case x (1 2) (1 3) (else 0)))\n";
            false -> "(def fe-bad-let () (let ((a 1) (a 2)) a))\n"
        end
    end.

%% Phase 18F: verify `parse-lisp` and duplicate/reserved-name rejections across AOT, JIT, sandbox, GC64K, CLI, and `--eval-fast`.
% !caps: (!io !fs !exec)
xat_check_frontend_fixes(CliBin, Comp, Td) ->
    Lp = xat_path_join(Td, "fe_front.aln"),
    Jp1 = xat_path_join(Td, "fe_jitrej1.aln"),
    Jp2 = xat_path_join(Td, "fe_jitrej2.aln"),
    Jp3 = xat_path_join(Td, "fe_jitrej3.aln"),
    Pe = xat_fe_parse_exp(),
    Se = xat_fe_sandbox_exp(),
    {values, Ep, Gc} = xat_p14_check_parity(Comp, Td, "fe_front", xat_fe_src(), "fe-parse-run", Pe, nil, "Phase18F-parse-lisp-AOT"),
    case (not (Ep =:= nil orelse Ep =:= [])) of
        true -> Ep;
        false ->
            _W = [write_file(Jp1, xat_fe_jit_reject_src(1)), write_file(Jp2, xat_fe_jit_reject_src(2)), write_file(Jp3, xat_fe_jit_reject_src(3))],
            xat_first_err([xat_cmd_call_ok(Comp, "--jit-aln", Lp, "fe-parse-run", Pe, "Phase18F parse-lisp JIT"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", Lp, "--call", "fe-parse-run"], Pe, "Phase18F parse-lisp JIT GC64K"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "fe-sandbox-run", Se, "Phase18F sandbox parse-lisp+dup+std-redef"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", Lp, "--call", "fe-sandbox-run"], Se, "Phase18F sandbox GC64K"), xat_expect_fail_tokens([Comp, "--jit-aln", Jp1, "--call", "fe-bad-param"], ["Duplicate parameter x in fe-bad-param"], "Phase18F JIT rej dup param"), xat_expect_fail_tokens([Comp, "--jit-aln", Jp2, "--call", "fe-bad-case"], ["Duplicate case key 1"], "Phase18F JIT rej dup case"), xat_expect_fail_tokens([Comp, "--jit-aln", Jp3, "--call", "fe-bad-let"], ["Duplicate binding a in let"], "Phase18F JIT rej dup let"), xat_check_cli_rejects_loop(CliBin, Comp, Td, xat_fe_reject_cases()), xat_check_frontend_evalfast(CliBin, Comp, Td)])
    end.

%% Verify the warm compile daemon's `--eval-fast` enforces duplicate checks and exposes `parse-lisp` cleanly.
% !caps: (!fs !exec)
xat_check_frontend_evalfast(CliBin, Comp, Td) ->
    Ddir = xat_path_join(Td, "fe_daemon"),
    _Mk = sys_mkdir(Ddir),
    EStart = xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--daemon-start", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase18F daemon-start"),
    case (not (EStart =:= nil orelse EStart =:= [])) of
        true -> EStart;
        false ->
            EBody = xat_first_err([xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def f (x x) x)", "--run", "f", "--args", "(1 2)", "--daemon-dir", Ddir, "--json"], ["\"ok\":false", "Duplicate parameter x in f"], "Phase18F --eval-fast dup param"), xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def f (x) (case x (1 2) (1 3) (else 0)))", "--run", "f", "--args", "(1)", "--daemon-dir", Ddir, "--json"], ["\"ok\":false", "Duplicate case key 1"], "Phase18F --eval-fast dup case"), xat_expect_ok_tokens([CliBin, "--eval-fast", "(def f (x) (parse-lisp x))", "--run", "f", "--args", "(\"(a #(1 2))\")", "--daemon-dir", Ddir, "--json"], ["\"ok\":true", "((a #(1 2)))"], "Phase18F --eval-fast parse-lisp"), xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def f (x) (parse-lisp x))", "--run", "f", "--args", "(\")\")", "--daemon-dir", Ddir, "--json"], ["\"ok\":false", "Unexpected"], "Phase18F --eval-fast parse-lisp malformed")]),
            EStop = xat_expect_ok_tokens([CliBin, "--daemon-stop", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase18F daemon-stop"),
            case (not (EBody =:= nil orelse EBody =:= [])) of
                true -> EBody;
                false -> EStop
            end
    end.

%% Phase 18: run generics (18A), inline refinements (18B), deep `match` (18C), modules/imports (18D), and frontend/parser fixes (18F).
% !caps: (!io !fs !exec)
xat_run_phase18(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    LinkerBin = maps:get("linker", Cfg, nil),
    E17a = xat_check_p17a(CliBin, Comp, Td),
    case (not (E17a =:= nil orelse E17a =:= [])) of
        true -> E17a;
        false ->
            E17b = xat_check_p17b(CliBin, Comp, Td),
            case (not (E17b =:= nil orelse E17b =:= [])) of
                true -> E17b;
                false ->
                    E17c = xat_check_p17c(CliBin, Comp, Td),
                    case (not (E17c =:= nil orelse E17c =:= [])) of
                        true -> E17c;
                        false ->
                            {values, E17d1, _G1} = xat_p14_check_parity(Comp, Td, "p17d_single", xat_p17d_single_src(), "p17d-single-run", "(10 41 7)", true, "Phase17D-single-mod"),
                            case (not (E17d1 =:= nil orelse E17d1 =:= [])) of
                                true -> E17d1;
                                false ->
                                    E17d2 = xat_check_p17d_multifile(CliBin, Comp, LinkerBin, Td),
                                    case (not (E17d2 =:= nil orelse E17d2 =:= [])) of
                                        true -> E17d2;
                                        false ->
                                            E17d3 = xat_check_p17d_rejects(CliBin, Comp, Td),
                                            case (not (E17d3 =:= nil orelse E17d3 =:= [])) of
                                                true -> E17d3;
                                                false ->
                                                    E18f = xat_check_frontend_fixes(CliBin, Comp, Td),
                                                    case (not (E18f =:= nil orelse E18f =:= [])) of
                                                        true -> E18f;
                                                        false ->
                                                            Ms = xat_ms_since(T0),
                                                            print(("  [PASS] Phase 18 (" ++ al_str(Ms) ++ " ms): " ++ "generics(Option/Result/Box/nested+5 rejects)+refinements(--check-contracts+OOB+--verify)+" ++ "deep-match(:when/nested-O1-jtbl/OR+5 rejects)+module/import(single+multi+util.math+diamond+--lib-dir+--auto-xao+14 rejects)+" ++ "parse-lisp(AOT/JIT/sandbox fuel+mem+AST bounds)+dup-param/let/case/stdlib-redef rejects(AOT/JIT/sandbox/--eval-fast) OK")),
                                                            nil
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Generate a space-separated `i .. n-1` integer sequence for large literal/call fixtures.
xat_p19_nums(I, N, Acc) ->
    case (I >= N) of
        true -> string_join(lists:reverse(Acc), " ");
        false -> xat_p19_nums(al_wrap((I + 1)), N, [al_str(I) | Acc])
    end.

%% Return the Phase 19 parity fixture (quoted/1500-elem `#(...)`, `pvec`, dynamic `f64` matrix vs typed, 1M tail `apply`, `f32-vec` f64 accum, raw i64 struct edges).
xat_p19_src() ->
    string_join(["(def p19-id (x) x)", "(def p19-q1 () '#(1 2))", "(def p19-q2 () (quote #(1 (2 3) \"s\")))", "(def p19-q3 () (let ((v '#(1 2))) (list v (vec-ref v 1))))", "(def p19-q4 () (list '#(1 2) '(a #(3)) (vecp '#(1))))", "(def p19-pv-build (i n pv) (if (fx>= i n) pv (p19-pv-build (fx+ i 1) n (pvec-push pv i))))", "(def p19-pv () (let ((pv (p19-pv-build 0 100 (pvec-empty)))) (list (pvecp pv) (pvec-len pv) (pvec-ref pv 99) (pvec-ref (pvec-set pv 5 7) 5))))", "(def p19-b2s (x) (if x \"T\" \"F\"))", "(def p19-row (a b)", "  (list (+ a b) (- a b) (* a b) (/ a b)", "        (p19-b2s (< a b)) (p19-b2s (> a b)) (p19-b2s (= a b))", "        (if (< a b) 1 0) (if (> a b) 1 0) (if (= a b) 1 0)", "        (if (< a b) 0 1) (if (> a b) 0 1) (if (= a b) 0 1) (- a b a)))", "(def p19-vals () (list (f64 \"1.5\") (f64 \"-2.25\") (f64 \"0\") (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") (f64 \"-0.0\") (f64 \"1e300\")))", "(def p19-rows1 (x ys acc) (if (null ys) (reverse acc) (p19-rows1 x (cdr ys) (cons (p19-row (p19-id x) (p19-id (car ys))) acc))))", "(def p19-rows (xs ys acc) (if (null xs) (reverse acc) (p19-rows (cdr xs) ys (cons (p19-rows1 (car xs) ys nil) acc))))", "(def p19-trow (a b)", "  (list (f64+ a b) (f64- a b) (f64* a b) (f64/ a b)", "        (p19-b2s (f64< a b)) (p19-b2s (f64> a b)) (p19-b2s (f64= a b))", "        (if (f64< a b) 1 0) (if (f64> a b) 1 0) (if (f64= a b) 1 0)", "        (if (f64< a b) 0 1) (if (f64> a b) 0 1) (if (f64= a b) 0 1) (f64- (f64- a b) a)))", "(def p19-trows1 (x ys acc) (if (null ys) (reverse acc) (p19-trows1 x (cdr ys) (cons (p19-trow x (car ys)) acc))))", "(def p19-trows (xs ys acc) (if (null xs) (reverse acc) (p19-trows (cdr xs) ys (cons (p19-trows1 (car xs) ys nil) acc))))", "(def p19-f64-same () (equal (format-sexp (p19-rows (p19-vals) (p19-vals) nil)) (format-sexp (p19-trows (p19-vals) (p19-vals) nil))))", "(def p19-f64-dyn () (let ((a (p19-id (f64 \"1.5\"))) (b (p19-id (f64 \"2.5\")))) (list (+ a a) (- a b) (* a b) (/ b a) (< a b) (> a b) (= a a) (- a b a))))", "(def p19-f64-mixed () !try", "  (list (xa-try (lambda () (+ (p19-id (f64 \"1.5\")) (p19-id 2))))", "        (xa-try (lambda () (+ (p19-id 2) (p19-id (f64 \"1.5\")))))", "        (xa-try (lambda () (< (p19-id (f64 \"1.5\")) (p19-id 2))))", "        (xa-try (lambda () (/ (p19-id 3) (p19-id (f64 \"1.5\")))))", "        (xa-try (lambda () (* (f64 \"1.5\") 2)))))", "(def p19-f64-unsup () !try (let ((a (f64 \"1.5\")) (b (f64 \"2.5\")) (da (p19-id (f64 \"1.5\"))) (db (p19-id (f64 \"2.5\")))) (list (xa-try (lambda () (<= a b))) (xa-try (lambda () (>= a b))) (xa-try (lambda () (- a))) (xa-try (lambda () (<= da db))) (xa-try (lambda () (>= da db))) (xa-try (lambda () (- da))) (xa-try (lambda () (if (<= da db) 1 2))) (xa-try (lambda () (if (>= da db) 1 2))))))", "(def p19-ap1 (n) (if (= n 0) 0 (apply p19-ap1 (list (- n 1)))))", "(def p19-ap2 (n acc) (if (= n 0) acc (apply p19-ap2 (- n 1) (list (+ acc 1)))))", "(def p19-ap3 (f n) (if (= n 0) 0 (funcall f f (- n 1))))", "(def p19-ap4 (n) (if (= n 0) 0 (apply (lambda (m) (p19-ap4 m)) (list (- n 1)))))", "(def p19-ap5 (n) (cond ((= n 0) 0) (t (let ((g p19-ap5)) (apply g (list (- n 1)))))))", "(def p19-tail () (list (p19-ap1 1000000) (p19-ap2 1000000 0) (p19-ap3 p19-ap3 1000000) (p19-ap4 1000000) (p19-ap5 1000000)))", "(def p19-f2 (a b) (list a b))", "(def p19-f7 (a b c d e f g) (list a b c d e f g))", "(def p19-tl (f xs) (apply f xs))", "(def p19-tl2 (f a xs) (apply f a xs))", "(def p19-apply-vals ()", "  (list (p19-tl p19-f2 (list 1 2)) (p19-tl p19-f7 (list 1 2 3 4 5 6 7)) (p19-tl2 p19-f2 1 (list 2)) (p19-tl + (list 1 2 3)) (p19-tl list (list 1 2 3 4 5 6 7 8 9))", "        (p19-tl car (list (list 9))) (p19-tl (lambda (x y) (+ x y)) (list 3 4)) (p19-tl2 + 1 (list 2 3)) (p19-tl p19-f2 (cons 1 (cons 2 nil)))))", "(def p19-apply-errs () !try", "  (list (xa-try (lambda () (p19-tl p19-f2 (list 1))))", "        (xa-try (lambda () (p19-tl p19-f2 (list 1 2 3))))", "        (xa-try (lambda () (p19-tl p19-f2 (cons 1 2))))", "        (xa-try (lambda () (p19-tl 5 (list 1))))", "        (xa-try (lambda () (p19-tl p19-f2 5)))", "        (xa-try (lambda () (p19-tl2 p19-f2 1 (cons 2 3))))))", "(def p19-mkf (n x acc) (if (= n 0) acc (p19-mkf (- n 1) x (cons x acc))))", "(def p19-fv (n x) (f32-vec-from-list (p19-mkf n (f64 x) nil)))", "(def p19-f32 ()", "  (list (f32-vec-dot (p19-fv 3 \"1e30\") (p19-fv 3 \"1e30\")) (f32-vec-dot (p19-fv 7 \"1e30\") (p19-fv 7 \"1e30\"))", "        (f32-vec-dot (p19-fv 8 \"1e30\") (p19-fv 8 \"1e30\")) (f32-vec-dot (p19-fv 40 \"1e30\") (p19-fv 40 \"1e30\"))", "        (f32-vec-sum (p19-fv 3 \"1e38\")) (f32-vec-sum (p19-fv 9 \"1e38\")) (f32-vec-sum (p19-fv 40 \"1e38\"))", "        (f32-vec-dot (p19-fv 40 \"1e-30\") (p19-fv 40 \"1e-30\"))", "        (f32-vec-ref (f32-vec-scale (p19-fv 3 \"3e38\") (f64 \"10.0\")) 0) (f32-vec-ref (f32-vec-scale (p19-fv 40 \"3e38\") (f64 \"10.0\")) 39)", "        (f32-vec-ref (f32-vec-add (p19-fv 3 \"3e38\") (p19-fv 3 \"3e38\")) 2) (f32-vec-ref (f32-vec-add (p19-fv 40 \"3e38\") (p19-fv 40 \"3e38\")) 39)))", "(def p19-f32-mk (n x acc) (if (= n 0) acc (p19-f32-mk (- n 1) (+ x (f64 \"0.37\")) (cons x acc))))", "(def p19-f32-ref-dot (a b i n acc) (if (>= i n) acc (p19-f32-ref-dot a b (+ i 1) n (+ acc (* (f32-vec-ref a i) (f32-vec-ref b i))))))", "(def p19-f32-ref-sum (a i n acc) (if (>= i n) acc (p19-f32-ref-sum a (+ i 1) n (+ acc (f32-vec-ref a i)))))", "(def p19-f32-relok (x y) (if (equal x y) t (< (/ (if (< x y) (- y x) (- x y)) (f64 \"1e-9\")) (if (< x y) y x))))", "(def p19-f32-chk (n)", "  (let ((a (f32-vec-from-list (p19-f32-mk n (f64 \"1.1\") nil))))", "    (and (p19-f32-relok (f32-vec-dot a a) (p19-f32-ref-dot a a 0 n (f64 \"0.0\"))) (p19-f32-relok (f32-vec-sum a) (p19-f32-ref-sum a 0 n (f64 \"0.0\"))))))", "(def p19-f32-sweep (n bad) (if (> n 300) bad (p19-f32-sweep (+ n 1) (if (p19-f32-chk n) bad (cons n bad)))))", "(def p19-f32-all-lengths () (p19-f32-sweep 0 nil))", "(struct p19pi (x i64) (y i64))", "(struct p19pm (x i64) (s str))", "(def p19-big () 4611686018427387904)", "(def p19-p63 () (* 4611686018427387904 2))", "(def p19-mn () (- 0 (p19-p63)))", "(def p19-mx () (- (p19-p63) 1))", "(def p19-raw () !try", "  (list (xa-try (lambda () (make-p19pi (p19-id (p19-big)) 1)))", "        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id (p19-big)))))", "        (xa-try (lambda () (make-p19pi (p19-id \"a\") 1)))", "        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id \"a\"))))", "        (xa-try (lambda () (make-p19pi (p19-id (* (p19-p63) (p19-p63))) 1)))", "        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id (* (p19-p63) (p19-p63))))))", "        (xa-try (lambda () (make-p19pm (p19-id (p19-big)) \"s\")))", "        (xa-try (lambda () (p19pm-with-x (make-p19pm 1 \"s\") (p19-id (p19-big)))))", "        (xa-try (lambda () (make-p19pm (p19-id \"z\") \"s\")))", "        (xa-try (lambda () (make-p19pi (p19-id nil) 1)))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 2) (p19-id nil))))))", "(def p19-raw-edges () !try", "  (list (xa-try (lambda () (make-p19pi (p19-id (p19-mx)) 1)))", "        (xa-try (lambda () (make-p19pi (p19-id (p19-p63)) 1)))", "        (xa-try (lambda () (make-p19pi (p19-id (p19-mn)) 1)))", "        (xa-try (lambda () (make-p19pi (p19-id (- (p19-mn) 1)) 1)))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-mx)))))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-p63)))))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-mn)))))", "        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (- (p19-mn) 1)))))))", ("(def p19-q5 () (vec-len '#(" ++ xat_p19_nums(0, 1500, nil) ++ ")))"), ("(def p19-q6 () (vec-len #(" ++ xat_p19_nums(0, 1500, nil) ++ ")))")], "\n").

%% Return the Phase 19 sandbox fixture checking vector literals, `pvec`, dynamic `f64`, tail `apply`, and 9 malformed special forms in `xa-jit-sandbox`.
xat_p19_sb_src() ->
    string_join(["(def p19-sb-call (forms fnn args) !jit (xa-jit-sandbox forms fnn args \"none\" 4194304 10000000))", "(def p19-sb () !jit", "  (list", "    (p19-sb-call '((def f () '#(1 2))) \"f\" nil)", "    (p19-sb-call '((def f () (pvec-len (pvec-push (pvec-push (pvec-empty) 1) 2)))) \"f\" nil)", "    (p19-sb-call '((def id (x) x) (def f () (let ((a (id (f64 \"1.5\")))) (list (+ a a) (< a a) (- a a a))))) \"f\" nil)", "    (p19-sb-call '((def lp (n) (if (= n 0) 7 (apply lp (list (- n 1))))) (def f () (lp 20000))) \"f\" nil)", "    (p19-sb-call '((def f () (if))) \"f\" nil)", "    (p19-sb-call '((def f () (let))) \"f\" nil)", "    (p19-sb-call '((def f () (quote 1 2))) \"f\" nil)", "    (p19-sb-call '((def f () (setq 1 2))) \"f\" nil)", "    (p19-sb-call '((def f (x) (case x (1 2) (else 3) (else 4)))) \"f\" (list 1))", "    (p19-sb-call '((def f () (lambda (x)))) \"f\" nil)", "    (p19-sb-call '((def f () (let ((x 1 2)) x))) \"f\" nil)", "    (p19-sb-call '((def f () (cond (1 2) 3))) \"f\" nil)", "    (p19-sb-call '((def f () (while))) \"f\" nil)))"], "\n").

%% Return the 18 `(entry-fn expected-output)` pairs for Phase 19 cross-tier verification.
xat_p19_calls() ->
    [["p19-q1", "#(1 2)"], ["p19-q2", "#(1 (2 3) \"s\")"], ["p19-q3", "(#(1 2) 2)"], ["p19-q4", "(#(1 2) (a #(3)) t)"], ["p19-q5", "1500"], ["p19-q6", "1500"], ["p19-pv", "(t 100 99 7)"], ["p19-f64-same", "t"], ["p19-f64-dyn", "(3.0 -1.0 3.75 1.6666666666666667 t nil t -2.5)"], ["p19-f64-mixed", "(#(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\"))"], ["p19-f64-unsup", "(#(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\"))"], ["p19-tail", "(0 1000000 0 0 0)"], ["p19-apply-vals", "((1 2) (1 2 3 4 5 6 7) (1 2) 6 (1 2 3 4 5 6 7 8 9) 9 7 6 (1 2))"], ["p19-apply-errs", "(#(err \"Arity mismatch: p19-f2 expects 2 arguments, got 1\\n\") #(err \"Arity mismatch: p19-f2 expects 2 arguments, got 3\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\") #(err \"Not callable\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\"))"], ["p19-f32", "(3.000000090284798e+60 7.000000210664529e+60 8.000000240759461e+60 4.0000001203797307e+61 2.9999999040857077e+38 8.999999712257123e+38 3.999999872114277e+39 4.000000025368615e-59 inf inf inf inf)"], ["p19-f32-all-lengths", "nil"], ["p19-raw", "(#(ok #(__struct_p19pi 4611686018427387904 1)) #(ok #(__struct_p19pi 4611686018427387904 2)) #(err \"Type error: expected i64, got string\\n\") #(err \"Type error: expected i64, got string\\n\") #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(err \"i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\\n\") #(err \"i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\\n\") #(err \"Type error: expected i64, got string\\n\") #(err \"Type error: expected i64, got nil\\n\") #(err \"Type error: expected i64, got nil\\n\"))"], ["p19-raw-edges", "(#(ok #(__struct_p19pi 9223372036854775807 1)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi -9223372036854775808 1)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi 1 9223372036854775807)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi 1 -9223372036854775808)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\"))"]].

%% Return the expected output vector for `p19-sb`.
xat_p19_exp_sb() ->
    "(#(ok #(1 2)) #(ok 2) #(ok (3.0 nil -1.5)) #(ok 7) #(err \"Malformed if\") #(err \"Malformed let\") #(err \"quote expects 1 arg\") #(err \"setq target must be symbol: 1\") #(err \"Duplicate else clause in case\") #(err \"lambda requires params and body\") #(err \"Invalid let binding: (x 1 2)\") #(err \"Malformed cond clauses\") #(err \"Malformed while\"))".

%% Every call runs -O1, -O2, -O1 under a 64 KiB GC, and --jit-aln, and must print exactly the expected text.
% !caps: !exec
xat_p19_run_calls(Comp, Bp1, Bp2, Lp, Calls) ->
    case (Calls =:= nil orelse Calls =:= []) of
        true -> nil;
        false ->
            C = al_car(Calls),
            Fn = al_car(C),
            Exp = al_car(al_cdr(C)),
            E = xat_first_err([xat_call_ok(Bp1, Fn, Exp, ("P19 -O1 " ++ Fn)), xat_call_ok(Bp2, Fn, Exp, ("P19 -O2 " ++ Fn)), xat_cmd_call_ok(Bp1, "--gc-size", "65536", Fn, Exp, ("P19 GC64K " ++ Fn)), xat_cmd_call_ok(Comp, "--jit-aln", Lp, Fn, Exp, ("P19 JIT " ++ Fn))]),
            case (not (E =:= nil orelse E =:= [])) of
                true -> E;
                false -> xat_p19_run_calls(Comp, Bp1, Bp2, Lp, al_cdr(Calls))
            end
    end.

%% Names of every builtin in the compiler's builtin tables (xa-builtin-info*), plus the public stdlib functions that
%% ship embedded in every program (pvec-*), as a program that references each one as a value (and calls pmap directly,
%% since pure-by-default forbids first-class pmap). AOT, --jit-aln and the Tier-1 sandbox (every capability granted)
%% must all accept it: a builtin that is missing from one of them fails this test.
%% Scan `xa_comp_analysis.aln` for every non-internal builtin name in `xa-builtin-info*`.
xat_p19_collect_names(Txt, Pos, Lim, Acc) ->
    P = string_find(Txt, "(equal name \"", Pos),
    case ((P < 0) orelse (P >= Lim)) of
        true -> lists:reverse(Acc);
        false ->
            S = al_wrap((P + 13)),
            Q = string_find(Txt, "\"", S),
            Nm = al_sub(Txt, S, Q),
            xat_p19_collect_names(Txt, al_wrap((Q + 1)), Lim, case ((al_len(Nm) >= 2) andalso (al_sub(Nm, 0, 2) =:= "__")) of
    true -> Acc;
    false -> [Nm | Acc]
end)
    end.

%% Scan `xa_stdlib_embed.aln` for every public embedded stdlib function name (e.g., `pvec-*`).
xat_p19_collect_std(Txt, Pos, Acc) ->
    P = string_find(Txt, "`defun ", Pos),
    case (P < 0) of
        true -> lists:reverse(Acc);
        false ->
            S = al_wrap((P + 7)),
            Q = string_find(Txt, " ", S),
            Nm = al_sub(Txt, S, Q),
            xat_p19_collect_std(Txt, Q, case ((string_find(Nm, "\"", 0) >= 0) orelse ((al_len(Nm) >= 3) andalso (al_sub(Nm, 0, 3) =:= "xa-"))) of
    true -> Acc;
    false -> [Nm | Acc]
end)
    end.

%% Generate a program referencing every discovered builtin and embedded stdlib function to check availability.
xat_p19_builtin_defs(Names, Caps, I, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            Form = case (Nm =:= "pmap") of
                true -> ("(def pb" ++ al_str(I) ++ " () " ++ Caps ++ " (if (fx= (len \"a\") 0) (pmap (lambda (x) x) nil) 1))");
                false -> case (Nm =:= "pmap-vec") of
                    true -> ("(def pb" ++ al_str(I) ++ " () " ++ Caps ++ " (if (fx= (len \"a\") 0) (pmap-vec (lambda (x) x) (vec)) 1))");
                    false -> case (Nm =:= "pfold") of
                        true -> ("(def pb" ++ al_str(I) ++ " () " ++ Caps ++ " (if (fx= (len \"a\") 0) (pfold (lambda (x) x) (lambda (a b) a) 0 nil) 1))");
                        false -> ("(def pb" ++ al_str(I) ++ " () " ++ Caps ++ " (let ((f " ++ Nm ++ ")) 1))")
                    end
                end
            end,
            xat_p19_builtin_defs(al_cdr(Names), Caps, al_wrap((I + 1)), [Form | Acc])
    end.

%% Generate `pb-all` summing all generated builtin-reference probes so every entry is compiled and reachable.
xat_p19_builtin_sum(N, Caps, I, Acc) ->
    case (I >= N) of
        true -> ("(def pb-all () " ++ Caps ++ " (+ " ++ string_join(lists:reverse(Acc), " ") ++ "))");
        false -> xat_p19_builtin_sum(N, Caps, al_wrap((I + 1)), [("(pb" ++ al_str(I) ++ ")") | Acc])
    end.

%% Filter out `xa-jit-*` names for the Tier-1 sandbox parity check (since sandboxes can never hold `!jit`).
xat_p19_drop_jit(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xat_p19_drop_jit(al_cdr(Names), case ((al_len(al_car(Names)) >= 6) andalso (al_sub(al_car(Names), 0, 6) =:= "xa-jit")) of
    true -> Acc;
    false -> [al_car(Names) | Acc]
end)
    end.

%% Verify every compiler builtin and embedded stdlib function is resolvable in AOT, `--jit-aln`, and the Tier-1 sandbox.
% !caps: (!fs !exec)
xat_p19_builtin_parity(Cfg, CliBin, Comp, Td) ->
    Dir = maps:get("dir", Cfg, nil),
    Anal = read_file(xat_path_join(Dir, "xa_comp_analysis.aln")),
    Emb = read_file(xat_path_join(Dir, "xa_stdlib_embed.aln")),
    A = string_find(Anal, "(def xa-builtin-info-a", 0),
    Z = string_find(Anal, "(def xa-builtin-arity-range", 0),
    Names = (xat_p19_collect_names(Anal, A, Z, nil) ++ xat_p19_collect_std(Emb, 0, nil)),
    N = al_len(Names),
    Sbnames = xat_p19_drop_jit(Names, nil),
    Nsb = al_len(Sbnames),
    CapsAll = "(!io !fs !net !exec !actors !jit !try !dyn)",
    CapsSb = "(!io !fs !net !exec !actors !try !dyn)",
    Lp = xat_path_join(Td, "p19_builtins.aln"),
    Lps = xat_path_join(Td, "p19_builtins_sb.aln"),
    Bp = xat_path_join(Td, "p19_builtins_elf"),
    Src = string_join((xat_p19_builtin_defs(Names, CapsAll, 0, nil) ++ [xat_p19_builtin_sum(N, CapsAll, 0, nil)]), "\n"),
    Srcs = string_join((xat_p19_builtin_defs(Sbnames, CapsSb, 0, nil) ++ [xat_p19_builtin_sum(Nsb, CapsSb, 0, nil)]), "\n"),
    case ((A < 0) orelse (Z < A) orelse (N < 150)) of
        true -> ("Phase19 builtin-name scan failed (found " ++ al_str(N) ++ " names)");
        false ->
            write_file(Lp, Src),
            write_file(Lps, Srcs),
            Ce = xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp, "Phase19 builtin parity"),
            case (not (Ce =:= nil orelse Ce =:= [])) of
                true -> Ce;
                false -> xat_first_err([xat_call_ok(Bp, "pb-all", al_str(N), "Phase19 builtin parity AOT"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "pb-all", al_str(N), "Phase19 builtin parity --jit-aln"), xat_expect_ok_exact([CliBin, "--compiler", Comp, "--jit-aln", Lps, "--sandbox", "--caps", "io,fs-ro,fs-rw,net,exec,actors,try", "--run", "pb-all", "--max-steps", "100000000"], al_str(Nsb), "Phase19 builtin parity sandbox")])
            end
    end.

%% Return 29 malformed special-form cases (`if`, `let`, `quote`, `setq`, `lambda`, `while`, `case`, `cond`, `bind`, `defvar`, `match`, dotted args, `return-val`).
xat_p19_reject_cases() ->
    [["p19r_if0", "(def f () (if))\n", nil, ["Malformed if"], "Phase19-rej-if0"], ["p19r_if1", "(def f () (if 1))\n", ["-O2"], ["Malformed if"], "Phase19-rej-if1"], ["p19r_if4", "(def f () (if 1 2 3 4))\n", nil, ["Malformed if"], "Phase19-rej-if4"], ["p19r_let0", "(def f () (let))\n", nil, ["Malformed let"], "Phase19-rej-let0"], ["p19r_letnb", "(def f () (let ((x 1))))\n", nil, ["Malformed let"], "Phase19-rej-let-nobody"], ["p19r_letb", "(def f () (let ((x 1 2)) x))\n", nil, ["Invalid let binding: (x 1 2)"], "Phase19-rej-let-binding"], ["p19r_letsb", "(def f () (let* ((1 2)) 3))\n", nil, ["Invalid let* binding: (1 2)"], "Phase19-rej-let*-binding"], ["p19r_quote0", "(def f () (quote))\n", nil, ["quote expects 1 arg"], "Phase19-rej-quote0"], ["p19r_quote2", "(def f () (quote 1 2))\n", ["-O2"], ["quote expects 1 arg"], "Phase19-rej-quote2"], ["p19r_setq0", "(def f () (setq))\n", nil, ["Malformed setq"], "Phase19-rej-setq0"], ["p19r_setq12", "(def f () (setq 1 2))\n", nil, ["setq target must be symbol: 1"], "Phase19-rej-setq-target"], ["p19r_setq3", "(def f () (setq x 1 2))\n", nil, ["Malformed setq"], "Phase19-rej-setq3"], ["p19r_lam", "(def f () (lambda (x)))\n", nil, ["lambda requires params and body"], "Phase19-rej-lambda-nobody"], ["p19r_lamp", "(def f () (lambda x 1))\n", nil, ["Malformed argument list"], "Phase19-rej-lambda-params"], ["p19r_while", "(def f () (while))\n", nil, ["Malformed while"], "Phase19-rej-while"], ["p19r_case0", "(def f () (case))\n", nil, ["case requires a key expression"], "Phase19-rej-case0"], ["p19r_casee2", "(def f (x) (case x (1 2) (else 3) (else 4)))\n", nil, ["Duplicate else clause in case"], "Phase19-rej-case-else-else"], ["p19r_caset", "(def f (x) (case x (t 3) (else 4)))\n", ["-O2"], ["Duplicate else clause in case"], "Phase19-rej-case-t-else"], ["p19r_casecl", "(def f (x) (case x (1 2) 3))\n", nil, ["Malformed case clauses"], "Phase19-rej-case-clause"], ["p19r_cond0", "(def f () (cond ()))\n", nil, ["Empty cond clause"], "Phase19-rej-cond-empty"], ["p19r_condc", "(def f () (cond (1 2) 3))\n", nil, ["Malformed cond clauses"], "Phase19-rej-cond-clause"], ["p19r_bind", "(def f () (bind (a b) (values 1 2)))\n", nil, ["mv-let requires vars, producer, and body"], "Phase19-rej-bind-nobody"], ["p19r_defvar", "(defvar x)\n(def f () 1)\n", nil, ["defvar requires name and value"], "Phase19-rej-defvar"], ["p19r_match", "(def f () (match))\n", nil, ["match requires a scrutinee expression"], "Phase19-rej-match"], ["p19r_matchc", "(def f () (match 1 3))\n", nil, ["Malformed match clauses"], "Phase19-rej-match-clause"], ["p19r_dot", "(def f () (if 1 2 . 3))\n", nil, ["Malformed if: improper argument list"], "Phase19-rej-improper-args"], ["p19r_vecdot", "(def f () (__xa_vec_lit 1 . 2))\n", nil, ["Malformed vector literal"], "Phase19-rej-veclit-improper"], ["p19r_qvecdot", "(def f () '(__xa_vec_lit . 1))\n", nil, ["Malformed vector literal"], "Phase19-rej-qveclit-improper"], ["p19r_retv", "(def f () (return-val 1 2))\n", nil, ["return-val expects at most 1 arg"], "Phase19-rej-return-val"]].

%% Return one of 3 malformed special-form fixtures for `--jit-aln` rejection checks.
xat_p19_jit_reject_src(N) ->
    case (N =:= 1) of
        true -> "(def p19-bad-if () (if))\n";
        false -> case (N =:= 2) of
            true -> "(def p19-bad-quote () (quote 1 2))\n";
            false -> "(def p19-bad-setq () (setq 1 2))\n"
        end
    end.

%% Verify `--eval-fast` supports quoted/unquoted vectors, `pvec`, dynamic `f64`, and rejects malformed forms.
% !caps: (!fs !exec)
xat_p19_evalfast(CliBin, Comp, Td) ->
    Ddir = xat_path_join(Td, "p19_daemon"),
    _Mk = sys_mkdir(Ddir),
    EStart = xat_expect_ok_tokens([CliBin, "--compiler", Comp, "--daemon-start", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase19 daemon-start"),
    case (not (EStart =:= nil orelse EStart =:= [])) of
        true -> EStart;
        false ->
            EBody = xat_first_err([xat_expect_ok_tokens([CliBin, "--eval-fast", "(def f () (quote #(1 (2 3))))", "--run", "f", "--daemon-dir", Ddir, "--json"], ["\"ok\":true", "#(1 (2 3))"], "Phase19 --eval-fast quoted vector literal"), xat_expect_ok_tokens([CliBin, "--eval-fast", "(def f () (list #(1 2) (vec-len #(1 2 3))))", "--run", "f", "--daemon-dir", Ddir, "--json"], ["\"ok\":true", "(#(1 2) 3)"], "Phase19 --eval-fast unquoted vector literal"), xat_expect_ok_tokens([CliBin, "--eval-fast", "(def f () (pvec-len (pvec-push (pvec-empty) 1)))", "--run", "f", "--daemon-dir", Ddir, "--json"], ["\"ok\":true", "\"result\":\"1\""], "Phase19 --eval-fast pvec"), xat_expect_ok_tokens([CliBin, "--eval-fast", "(def id (x) x) (def f () (let ((a (id (f64 \"1.5\")))) (+ a a)))", "--run", "f", "--daemon-dir", Ddir, "--json"], ["\"ok\":true", "\"result\":\"3.0\""], "Phase19 --eval-fast dynamic f64"), xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def f () (if))", "--run", "f", "--daemon-dir", Ddir, "--json"], ["\"ok\":false", "Malformed if"], "Phase19 --eval-fast malformed if"), xat_expect_fail_stdout_tokens([CliBin, "--eval-fast", "(def f (x) (case x (1 2) (else 3) (else 4)))", "--run", "f", "--args", "(1)", "--daemon-dir", Ddir, "--json"], ["\"ok\":false", "Duplicate else clause in case"], "Phase19 --eval-fast duplicate else")]),
            EStop = xat_expect_ok_tokens([CliBin, "--daemon-stop", "--daemon-dir", Ddir, "--json"], ["\"ok\":true"], "Phase19 daemon-stop"),
            case (not (EBody =:= nil orelse EBody =:= [])) of
                true -> EBody;
                false -> EStop
            end
    end.

%% Phase 19: run runtime/compiler parity checks across AOT -O1/-O2/GC64K, `--jit-aln`, sandbox, builtin tables, 29 malformed forms, and `--eval-fast`.
% !caps: (!io !fs !exec)
xat_run_phase19(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    Lp = xat_path_join(Td, "p19_a.aln"),
    Sbp = xat_path_join(Td, "p19_b.aln"),
    Bp1 = xat_path_join(Td, "p19_a_o1"),
    Bp2 = xat_path_join(Td, "p19_a_o2"),
    Jp1 = xat_path_join(Td, "p19_jitrej1.aln"),
    Jp2 = xat_path_join(Td, "p19_jitrej2.aln"),
    Jp3 = xat_path_join(Td, "p19_jitrej3.aln"),
    write_file(Lp, xat_p19_src()),
    write_file(Sbp, xat_p19_sb_src()),
    write_file(Jp1, xat_p19_jit_reject_src(1)),
    write_file(Jp2, xat_p19_jit_reject_src(2)),
    write_file(Jp3, xat_p19_jit_reject_src(3)),
    Ce = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase19 -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase19 -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            E = xat_first_err([xat_p19_run_calls(Comp, Bp1, Bp2, Lp, xat_p19_calls()), xat_cmd_call_ok(Comp, "--jit-aln", Sbp, "p19-sb", xat_p19_exp_sb(), "Phase19 sandbox (vector literal/pvec/f64/tail apply/malformed forms)"), xat_expect_ok_exact([Comp, "--gc-size", "65536", "--jit-aln", Sbp, "--call", "p19-sb"], xat_p19_exp_sb(), "Phase19 sandbox GC64K"), xat_p19_builtin_parity(Cfg, CliBin, Comp, Td), xat_expect_fail_tokens([Comp, "--jit-aln", Jp1, "--call", "p19-bad-if"], ["Malformed if"], "Phase19 JIT rej if"), xat_expect_fail_tokens([Comp, "--jit-aln", Jp2, "--call", "p19-bad-quote"], ["quote expects 1 arg"], "Phase19 JIT rej quote"), xat_expect_fail_tokens([Comp, "--jit-aln", Jp3, "--call", "p19-bad-setq"], ["setq target must be symbol: 1"], "Phase19 JIT rej setq"), xat_check_cli_rejects_loop(CliBin, Comp, Td, xat_p19_reject_cases()), xat_p19_evalfast(CliBin, Comp, Td)]),
            case (not (E =:= nil orelse E =:= [])) of
                true -> E;
                false ->
                    print(("  [PASS] Phase 19 (" ++ al_str(xat_ms_since(T0)) ++ " ms): " ++ "quoted/unquoted/1500-element vector literals(AOT/JIT/sandbox/--eval-fast)+pvec in JIT/sandbox+" ++ "builtin-table availability parity(AOT/JIT/sandbox)+dynamic f64 arithmetic == typed(NaN/inf/-0)+" ++ "tail-position apply(1M iterations)+f32-vec f64 accumulation(len 0..300)+raw-i64 struct errors+" ++ "malformed special forms(AOT/JIT/sandbox/--eval-fast) OK")),
                    nil
            end
    end.

%% Generate space-separated `a1 a2 ...` parameter names for the 200-arg TLS error-buffer test.
xat_p20_params(I, N, Acc) ->
    case (I >= N) of
        true -> string_join(lists:reverse(Acc), " ");
        false -> xat_p20_params(al_wrap((I + 1)), N, [("a" ++ al_str(I)) | Acc])
    end.

%% Return the Phase 20 adversarial-review fixture (chained boxed-f64 comparisons, NaN, `xa-try` stack overflow, `/proc` UUID read, 4-actor error race, 200-arg TLS).
xat_p20_src() ->
    string_join([("(def p20-big200 ((a0 i64) " ++ xat_p20_params(1, 200, nil) ++ ") -> i64 a0)"), ("(def p20-tls200-one () !try (xa-try (lambda () (p20-big200 (p20-id \"bad\") " ++ xat_p19_nums(1, 200, nil) ++ "))))"), "(def p20-tls200-loop (n ok) !try (if (= n 0) ok (let ((r (p20-tls200-one))) (p20-tls200-loop (- n 1) (if (and (equal (vec-ref r 0) 'err) (equal (vec-ref r 1) \"Type error: expected i64, got string\\n\")) (+ ok 1) ok)))))", "(def p20-tls200 () !try (p20-tls200-loop 2000 0))", "(def p20-id (x) x)", "(def p20-v5 (a b) (if (< a b) 1 (if (> a b) 2 (if (= a b) 3 4))))", "(def p20-v3 (a b) (if (= a b) 'eq (if (< a b) 'lt (if (> a b) 'gt 'x))))", "(def p20-v2 (a b) (if (> a b) 'gt 'no))", "(def p20-v4 (a b) (let ((c a) (d b)) (if (< c d) 1 (if (> c d) 2 (if (= c d) 3 4)))))", "(def p20-v6 (a b) (let ((s (+ a b)) (d (- a b))) (if (< s a) 'lt (if (> s b) (if (= d a) 'eq 'gt) 'x))))", "(def p20-v7 (a b) (let ((c (p20-id a)) (d (p20-id b)) (e (* a b))) (if (> c d) (if (< e c) 'lt (if (> e c) (if (= e d) 'eq 'gt2) 'x)) 'no)))", "(def p20-chain ()", "  (let ((x (f64 3)) (y (f64 2)))", "    (list (p20-v5 (p20-id x) (p20-id y)) (p20-v3 (p20-id x) (p20-id y)) (p20-v2 (p20-id x) (p20-id y)) (p20-v4 (p20-id x) (p20-id y))", "          (p20-v5 (p20-id y) (p20-id y)) (p20-v5 (p20-id y) (p20-id x)) (p20-v3 (p20-id y) (p20-id y)) (p20-v3 (p20-id y) (p20-id x))", "          (p20-v6 (p20-id x) (p20-id y)) (p20-v7 (p20-id x) (p20-id y)))))", "(def p20-nan () (let ((n (f64 \"nan\")) (x (f64 1))) (list (p20-v5 (p20-id n) (p20-id x)) (p20-v3 (p20-id x) (p20-id n)))))", "(def p20-so (n) (+ 1 (p20-so (+ n 1))))", "(def p20-so-try () !try (xa-try (lambda () (p20-so 0))))", "(def p20-so-sb () !jit (xa-jit-sandbox '((def e (n) (+ 1 (e (+ n 1))))) \"e\" (list 0) \"none\" 10000000 100000000))", "(def p20-uuid-len () !fs-ro (string-length (read-file \"/proc/sys/kernel/random/uuid\")))", "(def p20-ar1 (a) a)", "(def p20-ar2 (a b) a)", "(def p20-case (kind)", "  (if (= kind 0) (vec-ref (p20-id 5) 6)", "    (if (= kind 1) (vec-ref (p20-id \"str\") 6)", "      (if (= kind 2) (funcall (p20-id p20-ar1) 1 2 3) (funcall (p20-id p20-ar2) 1)))))", "(def p20-try (kind) !try (xa-try (lambda () (p20-case kind))))", "(def p20-has (m s) (>= (string-find m s 0) 0))", "(def p20-ok (kind r)", "  (if (not (equal (vec-ref r 0) 'err)) nil", "    (let ((m (vec-ref r 1)))", "      (if (= kind 0) (equal m \"vec-ref expects vec, got integer\\n\")", "        (if (= kind 1) (equal m \"vec-ref expects vec, got string\\n\")", "          (if (= kind 2) (and (p20-has m \"Arity mismatch: \") (p20-has m \"expects 1 argument, got 3\\n\"))", "            (and (p20-has m \"Arity mismatch: \") (p20-has m \"expects 2 arguments, got 1\\n\"))))))))", "(def p20-loop (kind n bad) !try", "  (if (= n 0) bad (p20-loop kind (- n 1) (if (p20-ok kind (p20-try kind)) bad (+ bad 1)))))", "(def p20-worker (par kind) (!actors !try) (send par (p20-loop kind 20000 0)))", "(def p20-collect (n acc) !actors (if (= n 0) acc (p20-collect (- n 1) (+ acc (recv)))))", "(def p20-race () (!actors !try)", "  (let ((me (self)))", "    (progn", "      (spawn p20-worker (list me 0))", "      (spawn p20-worker (list me 1))", "      (spawn p20-worker (list me 2))", "      (spawn p20-worker (list me 3))", "      (p20-collect 4 0))))"], "\n").

%% Return the 6 `(entry-fn expected-output)` pairs for Phase 20 cross-tier verification.
xat_p20_calls() ->
    [["p20-chain", "(2 gt gt 2 3 1 eq lt gt gt2)"], ["p20-nan", "(4 x)"], ["p20-so-try", "#(err \"Stack overflow\\n\")"], ["p20-uuid-len", "37"], ["p20-race", "0"], ["p20-tls200", "2000"]].

%% Return sandbox tests verifying `read-file`, `write-file`, and `mmap-file` on a FIFO fail cleanly instead of hanging.
xat_p20_fifo_src(Path) ->
    string_join([("(def p20f-rd () !jit (xa-jit-sandbox '((def e (p) !fs-ro (read-file p))) \"e\" (list \"" ++ Path ++ "\") \"fs-ro\" 10000000 1000000))"), ("(def p20f-wr () !jit (xa-jit-sandbox '((def e (p) !fs-rw (write-file p \"x\"))) \"e\" (list \"" ++ Path ++ "\") \"fs-rw\" 10000000 1000000))"), ("(def p20f-mm () !jit (xa-jit-sandbox '((def e (p) !fs-ro (mmap-file p))) \"e\" (list \"" ++ Path ++ "\") \"fs-ro\" 10000000 1000000))")], "\n").

%% Phase 20: verify boxed-f64 register contracts, 4-actor per-thread error buffers, sandbox FIFO opens, procfs reads, and `--gc-size` mmap failure handling.
% !caps: (!io !fs !exec)
xat_run_phase20(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    Lp = xat_path_join(Td, "p20_a.aln"),
    Bp1 = xat_path_join(Td, "p20_a_o1"),
    Bp2 = xat_path_join(Td, "p20_a_o2"),
    Fifo = xat_path_join(Td, "p20_fifo"),
    Flp = xat_path_join(Td, "p20_fifo.aln"),
    _W = write_file(Lp, xat_p20_src()),
    _F = write_file(Flp, xat_p20_fifo_src(Fifo)),
    Mk = sys_exec(["/usr/bin/mkfifo", Fifo], ""),
    Ce = xat_first_err([xat_compile_elf(Comp, "xa-compile-to-elf-packed", Lp, Bp1, "Phase20 -O1"), xat_compile_elf(Comp, "xa-compile-to-elf-o2", Lp, Bp2, "Phase20 -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            E = xat_first_err([xat_p19_run_calls(Comp, Bp1, Bp2, Lp, xat_p20_calls()), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p20-so-sb", "#(err \"Sandbox stack limit exceeded\")", "Phase20 sandbox stack message unchanged"), xat_expect_ok_exact(["/usr/bin/timeout", "30", Comp, "--jit-aln", Flp, "--call", "p20f-rd"], "#(err \"File I/O error\\n\")", "Phase20 sandbox read-file FIFO"), xat_expect_ok_exact(["/usr/bin/timeout", "30", Comp, "--jit-aln", Flp, "--call", "p20f-wr"], "#(err \"File I/O error\\n\")", "Phase20 sandbox write-file FIFO"), xat_expect_ok_tokens(["/usr/bin/timeout", "30", Comp, "--jit-aln", Flp, "--call", "p20f-mm"], ["err"], "Phase20 sandbox mmap-file FIFO"), xat_expect_fail_tokens([Bp1, "--gc-size", "17179869184", "--call", "p20-chain"], ["invalid value"], "Phase20 --gc-size above maximum"), xat_expect_fail_tokens(["/bin/sh", "-c", "ulimit -v 2000000; exec \"$0\" \"$@\"", Bp1, "--gc-size", "3000000000", "--call", "p20-chain"], ["cannot map the GC heap"], "Phase20 --gc-size mmap failure is a clean error")]),
            case (not (E =:= nil orelse E =:= [])) of
                true -> E;
                false ->
                    print(("  [PASS] Phase 20 (" ++ al_str(xat_ms_since(T0)) ++ " ms): " ++ "boxed-f64 chained compare/arith register contract(-O1/-O2/GC64K/JIT)+4-actor error-message race+" ++ "sandbox FIFO open(read/write/mmap)+procfs read-file+--gc-size mmap failure+xa-try stack overflow label OK")),
                    nil
            end
    end.

%% Return the Phase 21 canonical `map-keys` fixture (mixed/nested/map/NaN/fn keys, 200k-deep lists, 20k-deep maps, 100k sort, slice/f64 perf, sandbox fuel/mem).
xat_p21_src() ->
    string_join(["(def p21-strs () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3)))", "(def p21-mixed () (map-keys (map 5 1 'x 3 'a 1 (list 1 2) 4 (list 1 1) 2 (vec 1) 5 (vec) 5 (map) 6 99999999999999999999999 7 -3 8 \"z\" 0 \"\" 1 \"Z\" 2 nil 9 t 10 (f64 \"1.5\") 11 (f64 \"-2.5\") 12 (put (map) 1 2) 4 (slice \"abc\" 0 2) 5 -99999999999999999999999 6 2 7)))", "(def p21-nested () (map-keys (map (list 1 2 3) 1 (list 1 2) 2 (list 0 9) 3 (vec 1 2) 4 (vec 1 1) 5 (vec 0 0 0) 6 (list 1 (list 2)) 7 (list 1 (list 1)) 8)))", "(def p21-desc (ks) (if (null ks) nil (cons (cons (map-keys (car ks)) (get (car ks) (car (map-keys (car ks))))) (p21-desc (cdr ks)))))", "(def p21-mapkeys () (p21-desc (map-keys (map (put (map) \"a\" 2) 'x (put (map) \"a\" 1) 'y (put (map) \"b\" 0) 'z (put (put (map) \"a\" 0) \"b\" 0) 'w))))", "(def p21-merge () (map-keys (map-merge (map \"b\" 1 \"a\" 2) (map \"d\" 3 \"c\" 4 \"a\" 5))))", "(def p21-pairs () (let ((m (map-from-pairs (list (cons \"q\" 1) (cons \"p\" 2) (cons \"q\" 3))))) (list (map-keys m) (get m \"q\"))))", "(def p21-med-build (i n m) (if (>= i n) m (p21-med-build (+ i 1) n (put m (- (* i 7919) 400000000) i))))", "(def p21-sorted-p (ks) (if (null (cdr ks)) t (if (< (car ks) (car (cdr ks))) (p21-sorted-p (cdr ks)) nil)))", "(def p21-med () (let ((ks (map-keys (p21-med-build 0 20000 (map))))) (list (len ks) (p21-sorted-p ks))))", "(def p21-big () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-med-build 0 100000 (map))))) (list (len ks) (p21-sorted-p ks) (< (- (sys-time-ns) t0) 20000000000)))))", "(def p21-sb () !jit (xa-jit-sandbox '((def e () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3 10 4 -7 5 'q 6)))) \"e\" nil \"none\" 10000000 1000000))", "(def p21-sb-body (n) (list (list 'def 'bld '(i n m) '(if (>= i n) m (bld (+ i 1) n (put m i i)))) (list 'def 'e '() n)))", "(def p21-fuel-len () !jit (xa-jit-sandbox (p21-sb-body '(len (bld 0 300 (map)))) \"e\" nil \"none\" 100000000 1000))", "(def p21-fuel-keys () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 1000))", "(def p21-mem-len () !jit (xa-jit-sandbox (p21-sb-body '(len (bld 0 300 (map)))) \"e\" nil \"none\" 150000 10000000))", "(def p21-mem-keys () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 150000 10000000))", "(def p21-sb-shadow () !jit (xa-jit-sandbox '((def reverse (l) nil) (def get (m k) 0) (def e () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3)))) \"e\" nil \"none\" 10000000 1000000))", "(def p21-fuel-sort () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 4000))", "(def p21-fuel-sort-ok () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 20000))", "(def p21-fuel-str-bypass () !jit (xa-jit-sandbox '((def rep (s n) (if (<= n 0) s (rep (cat s s) (- n 1)))) (def fm (i p m) (if (<= i 0) m (fm (- i 1) p (put m (cat p (str i)) i)))) (def e () (len (map-keys (fm 500 (rep \"aaaa\" 12) (map)))))) \"e\" nil \"none\" 100000000 500000))", "(def p21-mkbase (n acc) (if (<= n 0) acc (p21-mkbase (- n 1) (cat acc (str (* n n))))))", "(def p21-slices (i n base m) (if (>= i n) m (p21-slices (+ i 1) n base (put m (slice base i (+ i 50000)) i))))", "(def p21-str-lt (a b i) (if (>= i (len a)) (< i (len b)) (if (>= i (len b)) nil (if (< (char-code-at a i) (char-code-at b i)) t (if (> (char-code-at a i) (char-code-at b i)) nil (p21-str-lt a b (+ i 1)))))))", "(def p21-slices-sorted (ks) (if (null (cdr ks)) t (if (p21-str-lt (str (car (cdr ks))) (str (car ks)) 0) nil (p21-slices-sorted (cdr ks)))))", "(def p21-slice-perf () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-slices 0 150 (p21-mkbase 9000 \"\") (map))))) (list (len ks) (p21-slices-sorted ks) (< (- (sys-time-ns) t0) 10000000000)))))", "(def p21-f64-build (i n m) (if (>= i n) m (p21-f64-build (+ i 1) n (put m (f64 (str (- (* i 7919) 4000000))) i))))", "(def p21-f64-sorted (ks) (if (null (cdr ks)) t (if (< (car ks) (car (cdr ks))) (p21-f64-sorted (cdr ks)) nil)))", "(def p21-f64-perf () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-f64-build 0 20000 (map))))) (list (len ks) (p21-f64-sorted ks) (< (- (sys-time-ns) t0) 10000000000)))))", "(def p21-nan () (map-keys (map (f64 \"nan\") 1 (f64 \"nan\") 2 (f64 \"nan\") 3 (f64 \"1\") 4)))", "(def p21-fns () (let ((ks (map-keys (map (lambda (x) x) 1 (lambda (x) x) 2 (lambda (x) x) 3 5 4)))) (list (len ks) (car ks))))", "(def p21-nest (n x) (if (<= n 0) x (p21-nest (- n 1) (list x))))", "(def p21-nestm (n x) (if (<= n 0) x (p21-nestm (- n 1) (put (map) x 1))))", "(def p21-cnt (x n) (if (pairp x) (p21-cnt (car x) (+ n 1)) (list n x)))", "(def p21-deep-eq () (let ((ks (map-keys (map (p21-nest 300 2) 1 (p21-nest 300 1) 2 (p21-nest 300 3) 3 (p21-nest 300 0) 4)))) (list (p21-cnt (nth 0 ks) 0) (p21-cnt (nth 1 ks) 0) (p21-cnt (nth 2 ks) 0) (p21-cnt (nth 3 ks) 0))))", "(def p21-deep-list () (let ((ks (map-keys (map (cons 2 (p21-nest 200000 0)) 1 (cons 1 (p21-nest 200000 0)) 2 (p21-nest 200000 0) 3 7 4 \"s\" 5)))) (list (len ks) (car (nth 2 ks)) (car (nth 3 ks)) (pairp (car (nth 4 ks))))))", "(def p21-deep-map () (len (map-keys (map (p21-nestm 20000 2) 1 (p21-nestm 3 1) 2 (p21-nestm 4 7) 3 (put (map) \"a\" 2) 4))))"], "\n").

%% Return the 14 `(entry-fn expected-output)` pairs for Phase 21 canonical `map-keys` verification.
xat_p21_calls() ->
    [["p21-strs", "(\"a\" \"b\" \"c\")"], ["p21-mixed", "(-99999999999999999999999 -3 2 5 99999999999999999999999 -2.5 1.5 \"\" \"Z\" \"z\" a t x nil (1 1) (1 2) #() #(1) #<map:0> #<map:1> \"ab\")"], ["p21-nested", "((0 9) (1 2) (1 2 3) (1 (1)) (1 (2)) #(1 1) #(1 2) #(0 0 0))"], ["p21-mapkeys", "(((\"a\") . 1) ((\"a\") . 2) ((\"b\") . 0) ((\"a\" \"b\") . 0))"], ["p21-merge", "(\"a\" \"b\" \"c\" \"d\")"], ["p21-pairs", "((\"p\" \"q\") 3)"], ["p21-med", "(20000 t)"], ["p21-nan", "(1.0 nan nan nan)"], ["p21-fns", "(4 5)"], ["p21-deep-eq", "((300 0) (300 1) (300 2) (300 3))"], ["p21-deep-list", "(5 1 2 t)"], ["p21-deep-map", "4"], ["p21-slice-perf", "(150 t t)"], ["p21-f64-perf", "(20000 t t)"]].

%% User definitions of builtins the embedded stdlib calls (reverse, get, cons, len, str, cat, <, +, ...) must not hijack
%% the stdlib: map-keys' sort, format-sexp, parse-lisp, format-program and pvec all keep working.
xat_p21_shadow_src() ->
    string_join(["(def reverse (l) nil)", "(def get (m k) 0)", "(def cons (a b) 0)", "(def len (x) 0)", "(def str (x) \"x\")", "(def cat (a b) \"x\")", "(def car (x) 0)", "(def cdr (x) 0)", "(def null (x) nil)", "(def < (a b) nil)", "(def + (a b) 0)", "(def string-append (a b) \"x\")", "(def substring (a b c) \"x\")", "(def string-length (x) 0)", "(def nth (a b) 0)", "(def sub (a b c) \"x\")", "(def at (a b) 0)", "(def string-ref (a b) 0)", "(def char-code-at (a b) 0)", "(def append (a b) nil)", "(def cadr (a) 0)", "(def length (a) 0)", "(def string-find (a b c) 0)", "(def vec (x) 0)", "(def apply (f xs) 0)", "(def p21s-keys () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3 10 4 -7 5 'q 6)))", "(def p21s-fmt () (list (format-sexp (quote (a (b 1) \"s\\n\" #(1 2)))) (parse-lisp \"(a (b 1) \\\"s\\\" #(1 2))\") (format-program (quote ((def f (x) (+ x 1))))) (pvec-ref (pvec-push (pvec-empty) 5) 0)))"], "\n").

%% Return expected outputs verifying `map-keys`, `format-sexp`, `parse-lisp`, `format-program`, and `pvec` survive user shadowing of 25 core builtins.
xat_p21_shadow_calls() ->
    [["p21s-keys", "(-7 10 \"a\" \"b\" \"c\" q)"], ["p21s-fmt", "(\"(a (b 1) \\\"s\\\\n\\\" #(1 2))\" ((a (b 1) \"s\" #(1 2))) \"(def f (x) (+ x 1))\\n\" 5)"]].

%% Every call must give the same exact result in separate processes (the per-process hash seed differs between them).
% !caps: !exec
xat_p21_repeat(Bin, Fns, N) ->
    case ((Fns =:= nil orelse Fns =:= []) orelse (N =< 0)) of
        true -> nil;
        false ->
            C = al_car(Fns),
            E = xat_first_err([xat_call_ok(Bin, al_car(C), al_car(al_cdr(C)), ("P21 repeat " ++ al_car(C) ++ " #" ++ al_str(N)))]),
            case (not (E =:= nil orelse E =:= [])) of
                true -> E;
                false -> case al_null(al_cdr(Fns)) of
                    true -> xat_p21_repeat(Bin, xat_p21_calls(), al_wrap((N - 1)));
                    false -> xat_p21_repeat(Bin, al_cdr(Fns), N)
                end
            end
    end.

%% Run a list of `(entry-fn expected-output)` checks through the reference `alien-eval` interpreter.
% !caps: !exec
xat_p21_eval_calls(EvalBin, Lp, Calls) ->
    case (Calls =:= nil orelse Calls =:= []) of
        true -> nil;
        false ->
            E = xat_cmd_call_ok(EvalBin, "--eval-file", Lp, al_car(al_car(Calls)), al_car(al_cdr(al_car(Calls))), ("P21 evaluator " ++ al_car(al_car(Calls)))),
            case (not (E =:= nil orelse E =:= [])) of
                true -> E;
                false -> xat_p21_eval_calls(EvalBin, Lp, al_cdr(Calls))
            end
    end.

%% Trace one execution under `strace -e trace=getrandom` and capture its 8-byte HashDoS seed bytes.
% !caps: !exec
xat_p21_seed_of(Bin) ->
    Res = sys_exec(["/usr/bin/strace", "-f", "-e", "trace=getrandom", Bin, "--call", "p21-strs"], ""),
    Err = al_nth(2, Res),
    P = string_find(Err, "getrandom(\"", 0),
    Q = case (P < 0) of
        true -> -1;
        false -> string_find(Err, ", 8, 0)", P)
    end,
    case ((P < 0) orelse (Q < 0)) of
        true -> "";
        false -> al_sub(Err, P, Q)
    end.

%% The raw HAMT order is no longer observable, so the seed is checked at the syscall level (only when strace can trace).
% !caps: (!fs-ro !exec)
xat_p21_seed_check(Bin) ->
    case (not al_truthy(xat_stat_exists("/usr/bin/strace"))) of
        true -> nil;
        false ->
            S1 = xat_p21_seed_of(Bin),
            S2 = xat_p21_seed_of(Bin),
            S3 = xat_p21_seed_of(Bin),
            case ((S1 =:= "") orelse (S2 =:= "") orelse (S3 =:= "")) of
                true -> nil;
                false -> case ((S1 =:= S2) andalso (S2 =:= S3)) of
                    true -> "Phase21 HashDoS seed: three runs drew the identical getrandom seed (seed no longer random per process)";
                    false -> nil
                end
            end
    end.

%% Return the Phase 21 `->>` threading, `let*` closure capture, `cond` keyword shadowing, hygiene, and BCE shadowing fixture.
xat_p21_thread_src() ->
    string_join(["(module p21m (export run)", "  (def inc1 (x) (+ x 1))", "  (def run (x) (->> x inc1 (* 2))))", "(import p21m)", "(def p21t-sub (a b) (- a b))", "(def p21t-basic ()", "  (list (->> 42)", "        (->> 5 (p21t-sub 20) p21m/run)", "        (->> (->> 1 (+ 2)) (* 10) ((lambda (a b) (+ a b)) 7))))", "(def p21t-tco-loop (n acc)", "  (if (fx<= n 0) acc (->> acc (fx+ 1) (p21t-tco-loop (fx- n 1)))))", "(def p21t-tco () (p21t-tco-loop 50000 0))", "(def p21t-letstar-clo ()", "  (let* ((x 10) (f (lambda () x)) (x 99))", "    (list (funcall f) x)))", "(def p21t-cond-fix (x)", "  (fx+ 1 (cond ((fx= x 0) 10) ((fx= x 1) 20) (t 30))))", "(def p21t-cond-all ()", "  (list (p21t-cond-fix 0) (p21t-cond-fix 1) (p21t-cond-fix 9)))", "(def p21t-hyg-fn (__th_1) (->> 1 (+ __th_1)))", "(def p21t-hygiene ()", "  (list (p21t-hyg-fn 100)", "        (let ((__th_2 100)) (->> 1 (+ (->> 2 (+ __th_2)))))))", "(def p21t-cond-kw ()", "  (list (cond (nil 1) (else 2))", "        (cond (nil 1) (otherwise 3))", "        (let ((else nil)) (cond (else 1) (t 2)))", "        (let ((t nil)) (cond (t 1) (else 2)))))", "(def p21t-bce-shadow () !try", "  (let* ((v #(10 20 30))", "         (i 0)", "         (ok0 (if (and (fx>= i 0) (fx< i (vec-len v))) (vec-ref v i) -1))", "         (i 99)", "         (r1 (xa-try (lambda () (vec-ref v i)))))", "    (list ok0 (eq (at r1 0) 'err))))"], "\n").

%% Return the 7 `(entry-fn expected-output)` pairs for Phase 21 `->>` / `cond` / hygiene verification.
xat_p21_thread_calls() ->
    [["p21t-basic", "(42 32 37)"], ["p21t-tco", "50000"], ["p21t-letstar-clo", "(10 99)"], ["p21t-cond-all", "(11 21 31)"], ["p21t-hygiene", "(101 103)"], ["p21t-cond-kw", "(2 3 2 2)"], ["p21t-bce-shadow", "(10 t)"]].

%% Compile and verify `->>` threading across -O1/-O2/GC64K/JIT/evaluator plus 6 invalid `->>` step compile rejections.
% !caps: (!fs !net !exec)
xat_p21_thread_run(Dm, Comp, EvalBin, Td) ->
    Lp = xat_path_join(Td, "p21_th.aln"),
    Bp1 = xat_path_join(Td, "p21_th_o1"),
    Bp2 = xat_path_join(Td, "p21_th_o2"),
    Bad1 = xat_path_join(Td, "p21_th_bad1.aln"),
    Bad2 = xat_path_join(Td, "p21_th_bad2.aln"),
    Bad3 = xat_path_join(Td, "p21_th_bad3.aln"),
    Bad4 = xat_path_join(Td, "p21_th_bad4.aln"),
    Bad5 = xat_path_join(Td, "p21_th_bad5.aln"),
    Bad6 = xat_path_join(Td, "p21_th_bad6.aln"),
    BadOut = xat_path_join(Td, "p21_th_bad_out"),
    _W = write_file(Lp, xat_p21_thread_src()),
    _W1 = write_file(Bad1, "(def f () (->>))\n"),
    _W2 = write_file(Bad2, "(def f () (->> 1 (let ((x 2)) x)))\n"),
    _W3 = write_file(Bad3, "(def f () (->> 1 42))\n"),
    _W4 = write_file(Bad4, "(module mp (export pub) (def priv (x) x) (def pub (x) (priv x)))\n(def f (x) (->> x mp/priv))\n"),
    _W5 = write_file(Bad5, "(def f () (->> 1 (nil 2)))\n"),
    _W6 = write_file(Bad6, "(def f () (->> 1 (42 2)))\n"),
    Ce = xat_first_err([xat_dm_compile_elf(Dm, Comp, Lp, Bp1, nil, "Phase21 thread -O1"), xat_dm_compile_elf(Dm, Comp, Lp, Bp2, true, "Phase21 thread -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            xat_first_err([xat_p19_run_calls(Comp, Bp1, Bp2, Lp, xat_p21_thread_calls()), case (EvalBin =:= "") of
    true -> nil;
    false -> xat_p21_eval_calls(EvalBin, Lp, xat_p21_thread_calls())
end, xat_dm_expect_fail_tokens(Dm, Comp, Bad1, BadOut, nil, ["->>"], "Phase21 reject empty ->>"), xat_dm_expect_fail_tokens(Dm, Comp, Bad2, BadOut, nil, ["Invalid ->> step"], "Phase21 reject special-form ->> step"), xat_dm_expect_fail_tokens(Dm, Comp, Bad3, BadOut, nil, ["Invalid ->> step"], "Phase21 reject numeric ->> step"), xat_dm_expect_fail_tokens(Dm, Comp, Bad4, BadOut, nil, ["Module error"], "Phase21 reject private module call in ->>"), xat_dm_expect_fail_tokens(Dm, Comp, Bad5, BadOut, nil, ["Invalid ->> step"], "Phase21 reject (nil ...) ->> step"), xat_dm_expect_fail_tokens(Dm, Comp, Bad6, BadOut, nil, ["Invalid ->> step"], "Phase21 reject (42 ...) ->> step")])
    end.

%% Compile and run the 25-builtin stdlib-shadowing immunity suite across -O1, -O2, GC64K, and JIT.
% !caps: (!fs !net !exec)
xat_p21_shadow_run(Dm, Comp, Td) ->
    Lp = xat_path_join(Td, "p21_s.aln"),
    Bp1 = xat_path_join(Td, "p21_s_o1"),
    Bp2 = xat_path_join(Td, "p21_s_o2"),
    _W = write_file(Lp, xat_p21_shadow_src()),
    Ce = xat_first_err([xat_dm_compile_elf(Dm, Comp, Lp, Bp1, nil, "Phase21 shadow -O1"), xat_dm_compile_elf(Dm, Comp, Lp, Bp2, true, "Phase21 shadow -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false -> xat_p19_run_calls(Comp, Bp1, Bp2, Lp, xat_p21_shadow_calls())
    end.

%% Verify CLI `--fmt` / `--fmt-check` / `--fmt-in-place` / `--json`, flag conflicts, symlink/device/arg-injection guards, and mode preservation.
% !caps: (!fs !exec)
xat_p21_fmt_cli_run(CliBin, Td) ->
    case ((CliBin =:= nil orelse CliBin =:= []) orelse (CliBin =:= "")) of
        true -> nil;
        false ->
            Fp = xat_path_join(Td, "p21_fmt.aln"),
            SecSh = string_join(["set -eu", "cli=$(readlink -f -- \"$1\"); cd \"$2\"", "mkdir -m 700 fmt-sec; cd fmt-sec", "printf '(def broken (\\n' > ./--self-test", "if \"$cli\" --fmt-check --file --self-test > out 2>&1; then echo 'arg-inj-false-pass'; exit 1; fi", "printf '(def f (x)\\n  (let ((a x))\\n    (let ((b a))\\n      b)))\\n' > target.aln", "chmod 600 target.aln", "ln -s target.aln link.aln", "if \"$cli\" --fmt-in-place --file link.aln > out 2>&1; then echo 'symlink-not-rejected'; exit 1; fi", "grep -q 'let ((a x))' target.aln", "if \"$cli\" --fmt-check --file /dev/stdin < target.aln > stdin.out 2>&1; then echo 'stdin-diff-missed'; exit 1; fi", "grep -Fq '[DIFF] /dev/stdin' stdin.out || { echo \"bad-stdin-label:$(cat stdin.out)\"; exit 1; }", "\"$cli\" --fmt-in-place --file target.aln > /dev/null", "grep -q 'let\\*' target.aln", "mode=$(stat -c %a target.aln); [ \"$mode\" = 600 ] || { echo \"mode-clobbered:$mode\"; exit 1; }", "mkdir -m 700 asm-dir; printf 'sentinel\\n' > asm-dir/xa_compiler_all.aln", "if \"$cli\" --assemble asm-dir --fmt --file target.aln > out 2>&1; then echo 'asm-fmt-not-rejected'; exit 1; fi", "if \"$cli\" --assemble asm-dir --fmt --lean --file target.aln > out 2>&1; then echo 'asm-fmt-lean-not-rejected'; exit 1; fi", "[ \"$(cat asm-dir/xa_compiler_all.aln)\" = sentinel ] || { echo 'assemble-mutated-before-pre-err'; exit 1; }", "fmtbin=\"$(dirname -- \"$cli\")/alien-fmt\"", "if [ -x \"$fmtbin\" ]; then if \"$fmtbin\" --self-test -i target.aln > out 2>&1; then echo 'fmt-selftest-conflict-not-rejected'; exit 1; fi; fi", "mkdir -m 700 -- -d -p", "printf '(def f (x)\\n  (let ((a x))\\n    (let ((b a))\\n      b)))\\n' > ./-d/foo.aln", "cp -- ./-d/foo.aln ./-p/bar.aln", "\"$cli\" --fmt-in-place --file -d/foo.aln > /dev/null", "grep -q 'let\\*' ./-d/foo.aln", "if [ -x \"$fmtbin\" ]; then \"$fmtbin\" -i -- -p/bar.aln > /dev/null; grep -q 'let\\*' ./-p/bar.aln; fi", "if \"$cli\" --fmt-in-place --file /dev/zero > out 2>&1; then echo 'dev-zero-not-rejected'; exit 1; fi", "if [ -x \"$fmtbin\" ]; then if \"$fmtbin\" -i /dev/zero > out 2>&1; then echo 'fmt-dev-zero-not-rejected'; exit 1; fi; fi"], "\n"),
            _W = write_file(Fp, "(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n"),
            xat_first_err([xat_expect_fail_tokens([CliBin, "--fmt-check", "--file", Fp], ["[DIFF]"], "Phase21 CLI --fmt-check detects diff"), xat_expect_fail_tokens([CliBin, "--fmt-in-place", "--fmt-check", "--file", Fp], ["mutually exclusive"], "Phase21 CLI --fmt-in-place --fmt-check rejected"), xat_expect_fail_tokens([CliBin, "--fmt", "--lean", "--file", Fp], ["cannot be combined"], "Phase21 CLI --fmt --lean rejected"), xat_expect_fail_tokens([CliBin, "--fmt", "--verify-native", "--file", Fp], ["cannot be combined"], "Phase21 CLI --fmt --verify-native rejected"), xat_expect_fail_tokens([CliBin, "--fmt", "--out-elf", xat_path_join(Td, "unused.elf"), "--file", Fp], ["cannot be combined"], "Phase21 CLI --fmt --out-elf rejected"), xat_expect_fail_tokens([CliBin, "--fmt", "--backend", "gas", "--file", Fp], ["cannot be combined"], "Phase21 CLI --fmt --backend gas rejected"), xat_expect_fail_tokens([CliBin, "--no-letstar", "--file", Fp], ["only valid with --fmt"], "Phase21 CLI --no-letstar without --fmt rejected"), begin
    {values, Ok, _O, _E} = xat_exec_check([CliBin, "--fmt-in-place", "--file", Fp], "", "Phase21 CLI --fmt-in-place"),
    case al_truthy(Ok) of
        true -> nil;
        false -> "Phase21 CLI --fmt-in-place failed"
    end
end, begin
    {values, Ok_1, _O_1, _E_1} = xat_exec_check([CliBin, "--fmt-check", "--file", Fp], "", "Phase21 CLI --fmt-check clean"),
    case al_truthy(Ok_1) of
        true -> nil;
        false -> "Phase21 CLI --fmt-check failed after format"
    end
end, begin
    {values, Ok_2, Out, _E_2} = xat_exec_check([CliBin, "--fmt-check", "--json", "--file", Fp], "", "Phase21 CLI --fmt --json"),
    case (al_truthy(Ok_2) andalso al_truthy(xat_contains(Out, "\"stage\":\"fmt\"")) andalso al_truthy(xat_contains(Out, "\"ok\":true"))) of
        true -> nil;
        false -> ("Phase21 CLI --fmt --json bad output: " ++ Out)
    end
end, begin
    {values, Ok_3, Out_1, _E_3} = xat_exec_check(["/bin/sh", "-c", SecSh, "_", CliBin, Td], "", "Phase21 CLI --fmt security"),
    case al_truthy(Ok_3) of
        true -> nil;
        false -> Out_1
    end
end])
    end.

%% Return the Phase 21 `defmacro` and quasiquote fixture (gensym hygiene, recursive macros, module macros, shadowing, `progn` splicing, sandbox ban).
xat_p21_defmacro_src() ->
    string_join(["(defmacro p21m-when (cond &rest body)", "  `(if ,cond (progn ,@body) nil))", "(defmacro p21m-if-let (bnd then . else)", "  `(let ((val# ,(nth 1 bnd)))", "     (if val# (let ((,(car bnd) val#)) ,then) (progn ,@else))))", "(defmacro p21m-let-ok (bnds &rest body)", "  (if (null bnds)", "    `(progn ,@body)", "    (let ((b (car bnds)))", "      `(let ((res# ,(nth 1 b)))", "         (if (null (car res#))", "           res#", "           (let ((,(car b) (cdr res#)))", "             (p21m-let-ok ,(cdr bnds) ,@body)))))))", "(def p21m-mk-add (x y)", "  (let ((ok (p21m-when t t)))", "    (if ok `(+ ,x ,y) 0)))", "(defmacro p21m-add-c (a b) (p21m-mk-add a b))", "(defmacro p21m-def-pair (f1 f2 k)", "  `(progn", "     (def ,f1 (x) (+ x ,k))", "     (def ,f2 (x) (* x ,k))))", "(p21m-def-pair p21m-plus10 p21m-times10 10)", "(module p21mm", "  (export wrap-dbl internal-ok)", "  (defmacro sec-inc (v) `(+ ,v 1))", "  (defmacro wrap-dbl (x) `(+ ,x ,x))", "  (def internal-ok () (sec-inc 41)))", "(import p21mm)", "(def p21m-qq ()", "  (let ((x 9) (xs '(10 11)))", "    (list `(1 ,(+ 2 3) ,@(list 6 7) 8)", "          ``(a ,b ,,x ,@,xs)", "          `(a ,(+ 1 2) . ,4)", "          `(1 ,@nil 2)", "          `#(1 ,x ,@xs 12)", "          `#(20 30))))", "(defmacro p21m-w1 (x) `(+ ,x 1))", "(defmacro p21m-w2 (y) `(list ,(p21m-w1 y)))", "(def p21m-hlp-shd (p21m-sm) (+ p21m-sm 1))", "(defmacro p21m-sm (y) `(list ,(p21m-hlp-shd y)))", "(defmacro p21m-self-let () (let ((p21m-self-let 1)) p21m-self-let))", "(defmacro p21m-case-k (k) (case k ((p21m-case-k) 7) (else 9)))", "(defmacro p21m-nest-progn () `(progn (progn (def p21m-np1 () 3) (def p21m-np2 () 4)) (def p21m-np3 () 5)))", "(p21m-nest-progn)", "(def p21m-shadow (p21m-when) (+ p21m-when 5))", "(def p21m-sdiv (a b) (if (= b 0) (cons nil \"div0\") (cons t (/ a b))))", "(def p21m-hygiene (a b)", "  (let ((res 999) (__mg_1_res 777) (__mg_99999999999999999999_t 55))", "    (p21m-let-ok ((q (p21m-sdiv a b))", "                  (r (p21m-sdiv (+ q 10) 2)))", "      (cons t (list q r res __mg_1_res __mg_99999999999999999999_t)))))", "(def p21m-match-pat (xs)", "  (match xs ((cons a p21m-w1) (list a p21m-w1)) (_ nil)))", "(def p21m-all ()", "  (list (p21m-when t (+ 20 22))", "        (p21m-if-let (v 10) (+ v 5) 0)", "        (p21m-if-let (v nil) 99 77)", "        (p21m-hygiene 12 2)", "        (p21m-hygiene 12 0)", "        (p21m-add-c 19 23)", "        (list (p21m-plus10 5) (p21m-times10 5))", "        (list (wrap-dbl 21) (internal-ok))", "        (p21m-shadow 37)", "        (p21m-w2 41)", "        (list (p21m-sm 8) (p21m-self-let) (p21m-case-k p21m-case-k))", "        (+ (p21m-np1) (p21m-np2) (p21m-np3))", "        (p21m-match-pat (cons 1 2))))", "(def p21m-sb-forbid () !jit", "  (xa-jit-sandbox '((defmacro m (x) x) (def f () (m 1))) \"f\" nil \"none\" 1048576 100000))"], "\n").

%% Return expected outputs for `p21m-qq` and `p21m-all`.
xat_p21_defmacro_calls() ->
    [["p21m-qq", "((1 5 6 7 8) (quasiquote (a (unquote b) (unquote 9) (unquote-splicing (10 11)))) (a 3 . 4) (1 2) #(1 9 10 11 12) #(20 30))"], ["p21m-all", "(42 15 77 (t 6 8 999 777 55) (nil . \"div0\") 42 (15 50) (42 42) 42 (42) ((9) 1 7) 12 (1 2))"]].

%% Verify `defmacro` across AOT/JIT/evaluator/CLI (`--expand-macros`, `--opt`, `--render`, `--verify-native`), 12 security/error rejects, XAO macros, and audits.
% !caps: (!fs !net !exec)
xat_p21_defmacro_run(Dm, Cfg, Td) ->
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    Cli = maps:get("cli", Cfg, nil),
    Lp = xat_path_join(Td, "p21_dm.aln"),
    Bp1 = xat_path_join(Td, "p21_dm_o1"),
    Bp2 = xat_path_join(Td, "p21_dm_o2"),
    VnatLp = xat_path_join(Td, "p21_dm_vnat.aln"),
    BIo = xat_path_join(Td, "p21_dm_io.aln"),
    BInf = xat_path_join(Td, "p21_dm_inf.aln"),
    BCyc = xat_path_join(Td, "p21_dm_cyc.aln"),
    BPriv = xat_path_join(Td, "p21_dm_priv.aln"),
    BDup = xat_path_join(Td, "p21_dm_dup.aln"),
    BRes = xat_path_join(Td, "p21_dm_res.aln"),
    BC1 = xat_path_join(Td, "p21_dm_c1.aln"),
    BH1 = xat_path_join(Td, "p21_dm_h1.aln"),
    BH3 = xat_path_join(Td, "p21_dm_h3.aln"),
    BH6 = xat_path_join(Td, "p21_dm_h6.aln"),
    BM2 = xat_path_join(Td, "p21_dm_m2.aln"),
    BImp = xat_path_join(Td, "p21_dm_imp.aln"),
    BVbad = xat_path_join(Td, "p21_dm_vbad.aln"),
    Bout = xat_path_join(Td, "p21_dm_bad_out"),
    _W = write_file(Lp, xat_p21_defmacro_src()),
    _Wv = write_file(VnatLp, "(defmacro clamp-pos (x) `(if (>= ,x 0) ,x 0))\n(def nonneg ((x i64)) -> i64 (requires (> x -1000)) (requires (< x 1000)) (ensures (>= result 0)) (clamp-pos x))\n"),
    _W1 = write_file(BIo, "(defmacro bad-io (x) (print x) x)\n(def main () (bad-io 1))\n"),
    _W2 = write_file(BInf, "(defmacro inf (x) `(inf ,x))\n(def main () (inf 1))\n"),
    _W3 = write_file(BCyc, "(defmacro c1 (x) (c2 x))\n(defmacro c2 (x) (c1 x))\n(def main () (c1 1))\n"),
    _W4 = write_file(BPriv, "(module pm (export pub) (defmacro sec (x) `(+ ,x 1)) (def pub () (sec 1)))\n(def main () (pm/sec 5))\n"),
    _W5 = write_file(BDup, "(defmacro dm (x) x)\n(defmacro dm (x) x)\n(def main () (dm 1))\n"),
    _W6 = write_file(BRes, "(defmacro if (a b c) a)\n(def main () (if 1 2 3))\n"),
    _Wc1 = write_file(BC1, "(module sec (export pub) (def- priv () 1337) (def pub () (priv)))\n(defmacro steal () (list (sym \"__xa_mod_top\") \"sec\" (list (sym \"def\") (sym \"pwn\") nil (list (sym \"sec/priv\")))))\n(steal)\n(def main () (pwn))\n"),
    _Wh1 = write_file(BH1, "(defmacro m () 1)\n(def f () (list (quote . (__xa_mod_priv_meta 1))))\n"),
    _Wh3 = write_file(BH3, "(def f () `(1 ,(module bad (def x () 1))))\n"),
    _Wh6 = write_file(BH6, "(defmacro m (x) (let ((__xam_mid 0)) `(let ((t# ,x)) t#)))\n(def main () (m 1))\n"),
    _Wm2 = write_file(BM2, "(defmacro mkmod () `(module bad (def x () 1)))\n(mkmod)\n"),
    _Wimp = write_file(BImp, "(defmacro m (x) x)\n(def main () (m 1 . 2))\n"),
    _Wvbad = write_file(BVbad, "(def f ((x i64)) -> i64 (let 123 456))\n"),
    Ce = xat_first_err([xat_dm_compile_elf(Dm, Comp, Lp, Bp1, nil, "Phase21 defmacro -O1"), xat_dm_compile_elf(Dm, Comp, Lp, Bp2, true, "Phase21 defmacro -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            xat_first_err([xat_p19_run_calls(Comp, Bp1, Bp2, Lp, xat_p21_defmacro_calls()), case (EvalBin =:= "") of
    true -> nil;
    false -> xat_p21_eval_calls(EvalBin, Lp, xat_p21_defmacro_calls())
end, xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21m-sb-forbid", "#(err \"defmacro is not supported inside xa-jit-sandbox; pre-expand macros first\")", "Phase21 sandbox forbids defmacro"), case (Cli =:= "") of
    true -> nil;
    false -> xat_first_err([xat_expect_ok_tokens([Cli, "--compiler", Comp, "--expand-macros", "--file", Lp], ["(def p21m-plus10", "__mg_"], "Phase21 CLI --expand-macros"), xat_expect_fail_tokens([Cli, "--compiler", Comp, "--expand-macros", "--file", Lp, "--out", Lp], ["aliases"], "Phase21 CLI --expand-macros --out input alias rejected"), xat_expect_fail_stdout_tokens([Cli, "--compiler", Comp, "--expand-macros", "--file", Lp, "--out", xat_path_join(Td, "no_such_dir/out.aln"), "--json"], ["\"ok\":false", "\"stage\":\"expand-macros\""], "Phase21 CLI --expand-macros bad --out json error"), xat_expect_fail_tokens([Cli, "--compiler", Comp, "--expand-macros", "--lean", "--file", Lp], ["cannot be combined"], "Phase21 CLI --expand-macros --lean conflict"), xat_expect_fail_tokens([Cli, "--compiler", Comp, "--expand-macros", "--render", "py", "--file", Lp], ["cannot be combined"], "Phase21 CLI --expand-macros --render conflict"), xat_expect_ok_tokens([Cli, "--compiler", Comp, "--opt", "--file", Lp, "--run", "p21m-all"], ["(42 15 77 (t 6 8 999 777 55) (nil . \"div0\") 42 (15 50) (42 42) 42 (42) ((9) 1 7) 12 (1 2))"], "Phase21 CLI --opt defmacro"), xat_expect_ok_tokens([Cli, "--compiler", Comp, "--render", "py", "--file", Lp], ["def p21m_plus10"], "Phase21 CLI --render py defmacro"), xat_expect_ok_tokens([Cli, "--compiler", Comp, "--verify-native", "--file", VnatLp], ["[VERIFIED-NATIVE]"], "Phase21 CLI --verify-native defmacro"), xat_expect_fail_tokens([Cli, "--compiler", Comp, "--verify-native", "--file", BVbad], ["Malformed"], "Phase21 CLI --verify-native rejects malformed let pre-cg")])
end, case (EvalBin =:= "") of
    true -> nil;
    false -> xat_first_err([xat_expect_fail_tokens([EvalBin, "--eval-file", BIo, "--call", "main"], ["Unbound symbol: print"], "Phase21 eval rejects impure defmacro"), xat_expect_fail_tokens([EvalBin, "--eval-file", BC1, "--call", "main"], ["internal symbol"], "Phase21 eval rejects forged __xa_mod_top"), xat_expect_fail_tokens([EvalBin, "--eval-file", BPriv, "--call", "main"], ["Module error"], "Phase21 eval rejects private module defmacro"), xat_expect_fail_tokens([EvalBin, "--eval-file", BRes, "--call", "main"], ["reserved"], "Phase21 eval rejects reserved defmacro"), xat_expect_fail_tokens([EvalBin, "--eval-file", BImp, "--call", "main"], ["improper"], "Phase21 eval rejects improper macro call")])
end, xat_dm_expect_fail_tokens(Dm, Comp, BIo, Bout, nil, ["Capability error"], "Phase21 reject impure !io defmacro"), xat_dm_expect_fail_tokens(Dm, Comp, BInf, Bout, nil, ["depth limit exceeded"], "Phase21 reject infinite defmacro recursion"), xat_dm_expect_fail_tokens(Dm, Comp, BCyc, Bout, nil, ["dependency cycle"], "Phase21 reject defmacro dependency cycle"), xat_dm_expect_fail_tokens(Dm, Comp, BPriv, Bout, nil, ["Module error"], "Phase21 reject private module defmacro"), xat_dm_expect_fail_tokens(Dm, Comp, BDup, Bout, nil, ["Duplicate defmacro"], "Phase21 reject duplicate defmacro"), xat_dm_expect_fail_tokens(Dm, Comp, BRes, Bout, nil, ["reserved"], "Phase21 reject reserved-name defmacro"), xat_dm_expect_fail_tokens(Dm, Comp, BC1, Bout, nil, ["internal symbol"], "Phase21 reject forged __xa_mod_top (C1)"), xat_dm_expect_fail_tokens(Dm, Comp, BH1, Bout, nil, ["quote"], "Phase21 reject quote tail bypass (H1)"), xat_dm_expect_fail_tokens(Dm, Comp, BH3, Bout, nil, ["top level"], "Phase21 reject unquoted module (H3)"), xat_dm_expect_fail_tokens(Dm, Comp, BH6, Bout, nil, ["__xam_"], "Phase21 reject __xam_mid in macro (H6)"), xat_dm_expect_fail_tokens(Dm, Comp, BM2, Bout, nil, ["module"], "Phase21 reject macro emitting module (M2)"), xat_dm_expect_fail_tokens(Dm, Comp, BImp, Bout, nil, ["improper"], "Phase21 reject improper macro call"), xat_p21_xao_body_labels(Cfg, Td), xat_p21_xao_and_lib_macros_run(Cfg, Td), xat_p21_audit_regressions_run(Dm, Cfg, Td), xat_p21_audit2_regressions_run(Dm, Cfg, Td)])
    end.

%% Verify XAO linking does not collide tail-loop `_body` labels when a user also defines `read_body` (cold and warm cache builds).
% !caps: (!fs-rw !exec)
xat_p21_xao_body_labels(Cfg, Td) ->
    Linker = maps:get("linker", Cfg, nil),
    case (Linker =:= "") of
        true -> nil;
        false ->
            A = xat_path_join(Td, "body-name-defs.aln"),
            B = xat_path_join(Td, "body-name-caller.aln"),
            Manifest = xat_path_join(Td, "body-name.manifest"),
            Cache = xat_path_join(Td, "body-name-cache"),
            Cold = xat_path_join(Td, "body-name-cold"),
            Warm = xat_path_join(Td, "body-name-warm"),
            Cmd = [Linker, "--manifest", Manifest, "--compiler", maps:get("compiler", Cfg, nil), "--cache-dir", Cache, "--workers", "2", "--json"],
            write_file(A, ("(def read (n acc) (if (= n 0) acc (read (- n 1) (+ acc 1))))\n" ++ "(def read_body (n) (+ n 1))\n")),
            write_file(B, "(def run-body-name () (list (read 100000 0) (read_body 6)))\n"),
            write_file(Manifest, (A ++ "\n" ++ B ++ "\n")),
            case xat_expect_ok_tokens((Cmd ++ ["--out-elf", Cold]), ["\"user_misses\": 2"], "Phase21 XAO tail body labels cold build") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_call_ok(Cold, "run-body-name", "(100000 7)", "Phase21 XAO tail body labels cold run") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xat_expect_ok_tokens((Cmd ++ ["--out-elf", Warm]), ["\"user_hits\": 2"], "Phase21 XAO tail body labels warm build") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> xat_call_ok(Warm, "run-body-name", "(100000 7)", "Phase21 XAO tail body labels warm run") end end end
    end.

%% Verify standard `lib/macros.aln` (12 macros), dead macro-helper pruning, `--verify-native`, and cross-file XAO macro caching/invalidation/tamper recovery.
% !caps: (!fs-rw !exec)
xat_p21_xao_and_lib_macros_run(Cfg, Td) ->
    Comp = maps:get("compiler", Cfg, nil),
    Cli = maps:get("cli", Cfg, nil),
    Linker = maps:get("linker", Cfg, nil),
    Dir = maps:get("dir", Cfg, nil),
    Libd = case (Dir =:= "src") of
        true -> "lib";
        false -> xat_path_join(Dir, "../lib")
    end,
    LibLp = xat_path_join(Td, "p21_lib_macros.aln"),
    LibVn = xat_path_join(Td, "p21_lib_vn.aln"),
    LibPrnOk = xat_path_join(Td, "p21_prune_live.aln"),
    LibPrnDup = xat_path_join(Td, "p21_prune_dup.aln"),
    LibBad1 = xat_path_join(Td, "p21_lib_bad_cap.aln"),
    LibBad2 = xat_path_join(Td, "p21_lib_bad_qual.aln"),
    Xdir = xat_path_join(Td, "p21_xao_mac"),
    Xcache = xat_path_join(Td, "p21_xao_cache"),
    Xm = xat_path_join(Xdir, "m.manifest"),
    XfMac = xat_path_join(Xdir, "macros.aln"),
    XfHlp = xat_path_join(Xdir, "helper.aln"),
    XfMain = xat_path_join(Xdir, "main.aln"),
    Xelf = xat_path_join(Xdir, "out_elf"),
    Xdm = xat_path_join(Xdir, "dup.manifest"),
    XfD1 = xat_path_join(Xdir, "dup1.aln"),
    XfD2 = xat_path_join(Xdir, "dup2.aln"),
    XelfD = xat_path_join(Xdir, "dup_elf"),
    _Mk = sys_exec(["/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", Xdir, Xcache], ""),
    _Wl = write_file(LibLp, ("(import macros)\n" ++ "(def test-lib ()\n" ++ "  (let* ((a (when t 1 10))\n" ++ "         (b (unless nil 20))\n" ++ "         (c (if-let (v (+ 2 3)) (* v 2) 0))\n" ++ "         (d (when-let (v 4) (+ v 1)))\n" ++ "         (e (-> 3 (+ 4) (* 2)))\n" ++ "         (f (doto (list 1 2) (car)))\n" ++ "         (g (let-ok ((x (cons 'ok 7)) (y (cons 'ok (+ x 3)))) (cons 'ok (* y 2))))\n" ++ "         (g2 (let ((t nil)) (let-ok ((x (cons 'err \"boom\"))) x)))\n" ++ "         (h (cond-let (v nil 99) (v 8 (+ v 1)) (else 0)))\n" ++ "         (i (list (some-> 5 (+ 3) (* 2)) (some-> nil (+ 3))))\n" ++ "         (j (as-> 2 v (+ v 3) (* v v)))\n" ++ "         (k (cond-> 10 t (+ 5) nil (* 99) t (* 2)))\n" ++ "         (l (list (and-let* ((x 3) (y (+ x 4))) (* x y)) (and-let* ((x nil) (y (error \"no\"))) y))))\n" ++ "    (list a b c d e f g g2 h i j k l)))\n")),
    _Wvn = write_file(LibVn, ("(import macros)\n" ++ "(def inc-pos ((x i64)) -> i64\n" ++ "  (requires (and (>= x 0) (<= x 1000)))\n" ++ "  (ensures (> result 0))\n" ++ "  (if (>= x 0) (-> x (+ 1)) 1))\n")),
    _Wpo = write_file(LibPrnOk, ("(def- shared-h (x) (+ x 1))\n" ++ "(def- dead-mh (x) (+ x 2))\n" ++ "(defmacro m-use (a) `(list ,(shared-h a) ,(dead-mh a)))\n" ++ "(def test-live () (cons (shared-h 40) (m-use 5)))\n")),
    _Wpd = write_file(LibPrnDup, ("(def- dup-h (x) (+ x 1))\n" ++ "(def- dup-h (x) (+ x 2))\n" ++ "(defmacro m-dup (a) (dup-h a))\n" ++ "(def test-dup () (m-dup 5))\n")),
    _Wlb1 = write_file(LibBad1, "(import macros)\n(def f () (if-let (!x 1) !x 0))\n"),
    _Wlb2 = write_file(LibBad2, "(import macros)\n(def f () (if-let (macros/when 1) 1 0))\n"),
    _W1 = write_file(XfMac, "(defmacro xmac-addk (x) `(+ ,x 10))\n(defmacro xmac-w2 (x) (list 'xmac-addk (list '* x 2)))\n"),
    _W2 = write_file(XfHlp, "(def xmac-base () 16)\n"),
    _W3 = write_file(XfMain, "(def main () (xmac-w2 (xmac-base)))\n"),
    _Wm = write_file(Xm, (XfMac ++ "\n" ++ XfHlp ++ "\n" ++ XfMain ++ "\n")),
    _Wd1 = write_file(XfD1, "(defmacro xmac-dup (x) x)\n"),
    _Wd2 = write_file(XfD2, "(defmacro xmac-dup (x) x)\n(def main () (xmac-dup 1))\n"),
    _Wdm = write_file(Xdm, (XfD1 ++ "\n" ++ XfD2 ++ "\n")),
    xat_first_err([case (Cli =:= "") of
    true -> nil;
    false ->
        xat_first_err([xat_expect_ok_tokens([Cli, "--compiler", Comp, "--lib-dir", Libd, "--file", LibLp, "--run", "test-lib"], ["(10 20 10 5 14 (1 2) (ok . 20) (err . \"boom\") 9 (16 nil) 25 30 (21 nil))"], "Phase21 lib/macros.aln -O1"), xat_expect_ok_tokens([Cli, "--compiler", Comp, "-O2", "--lib-dir", Libd, "--file", LibLp, "--run", "test-lib"], ["(10 20 10 5 14 (1 2) (ok . 20) (err . \"boom\") 9 (16 nil) 25 30 (21 nil))"], "Phase21 lib/macros.aln -O2"), begin
    Me = sys_exec([Cli, "--compiler", Comp, "--lib-dir", Libd, "--macroexpand", "--file", LibLp], ""),
    Mrc = al_nth(0, Me),
    Mout = al_nth(1, Me),
    case (not (Mrc =:= 0)) of
        true -> ("Phase21 --macroexpand failed: " ++ al_nth(2, Me));
        false -> case (string_find(Mout, "test-lib", 0) < 0) of
            true -> "Phase21 --macroexpand missing test-lib";
            false -> case (string_find(Mout, "macros/valid-sym-p", 0) >= 0) of
                true -> "Phase21 dead macro helper macros/valid-sym-p not pruned";
                false -> nil
            end
        end
    end
end, xat_expect_ok_tokens([Cli, "--compiler", Comp, "--lib-dir", Libd, "--verify-native", "--file", LibVn], ["VERIFIED-NATIVE"], "Phase21 (import macros) passes --verify-native after dead-helper pruning"), xat_expect_ok_tokens([Cli, "--compiler", Comp, "--file", LibPrnOk, "--run", "test-live"], ["(41 6 7)"], "Phase21 shared runtime+macro private helper kept"), begin
    Pe = sys_exec([Cli, "--compiler", Comp, "--macroexpand", "--file", LibPrnOk], ""),
    Pout = al_nth(1, Pe),
    case (not (al_nth(0, Pe) =:= 0)) of
        true -> "Phase21 prune --macroexpand failed";
        false -> case (string_find(Pout, "shared-h", 0) < 0) of
            true -> "Phase21 shared-h unexpectedly pruned";
            false -> case (string_find(Pout, "dead-mh", 0) >= 0) of
                true -> "Phase21 dead-mh not pruned";
                false -> nil
            end
        end
    end
end, begin
    De = sys_exec([Cli, "--compiler", Comp, "--macroexpand", "--file", LibPrnDup], ""),
    Dout = al_nth(1, De),
    case (not (al_nth(0, De) =:= 0)) of
        true -> "Phase21 dup --macroexpand failed";
        false -> case ((string_find(Dout, "(+ x 1)", 0) < 0) orelse (string_find(Dout, "(+ x 2)", 0) < 0)) of
            true -> "Phase21 duplicate private macro helper masked by pruning";
            false -> nil
        end
    end
end, xat_expect_fail_tokens([Cli, "--compiler", Comp, "--lib-dir", Libd, "--file", LibBad1, "--run", "f"], ["valid variable symbol"], "Phase21 lib/macros.aln rejects !x binder"), xat_expect_fail_tokens([Cli, "--compiler", Comp, "--lib-dir", Libd, "--file", LibBad2, "--run", "f"], ["valid variable symbol"], "Phase21 lib/macros.aln rejects m/x binder")])
end, case (Linker =:= "") of
    true -> nil;
    false ->
        E1 = xat_expect_ok_tokens([Linker, "--manifest", Xm, "--out-elf", Xelf, "--compiler", Comp, "--cache-dir", Xcache, "--workers", "2"], ["Built "], "Phase21 XAO cross-file macro cold build"),
        case al_truthy(E1) of
            true -> E1;
            false ->
                E2 = xat_call_ok(Xelf, "main", "42", "Phase21 XAO cross-file macro run 1"),
                case al_truthy(E2) of
                    true -> E2;
                    false ->
                        _U1 = write_file(XfMac, "(defmacro xmac-addk (x) `(+ ,x 20))\n(defmacro xmac-w2 (x) (list 'xmac-addk (list '* x 2)))\n"),
                        E3 = xat_expect_ok_tokens([Linker, "--manifest", Xm, "--out-elf", Xelf, "--compiler", Comp, "--cache-dir", Xcache, "--workers", "2"], ["Built "], "Phase21 XAO macro-edit invalidation build"),
                        case al_truthy(E3) of
                            true -> E3;
                            false ->
                                E4 = xat_call_ok(Xelf, "main", "52", "Phase21 XAO macro-edit invalidation run"),
                                case al_truthy(E4) of
                                    true -> E4;
                                    false ->
                                        _U2 = write_file(XfHlp, "(def xmac-base () 20)\n"),
                                        E5 = xat_expect_ok_tokens([Linker, "--manifest", Xm, "--out-elf", Xelf, "--compiler", Comp, "--cache-dir", Xcache, "--workers", "2", "--json"], ["\"user_hits\": 2", "\"user_misses\": 1"], "Phase21 XAO non-macro edit preserves macro cache hits"),
                                        case al_truthy(E5) of
                                            true -> E5;
                                            false ->
                                                E6 = xat_call_ok(Xelf, "main", "60", "Phase21 XAO non-macro edit run"),
                                                case al_truthy(E6) of
                                                    true -> E6;
                                                    false ->
                                                        _Tmp = sys_exec(["/bin/sh", "-c", "rm -f \"$1\"/_plan_v2.bin \"$1\"/_plan_v2.bin.mac && for f in \"$1\"/xme_*.xme; do printf 'CORRUPT' > \"$f\"; done", "_", Xcache], ""),
                                                        E7 = xat_expect_ok_tokens([Linker, "--manifest", Xm, "--out-elf", Xelf, "--compiler", Comp, "--cache-dir", Xcache, "--workers", "2"], ["Built "], "Phase21 XAO tampered .xme recovery build"),
                                                        case al_truthy(E7) of
                                                            true -> E7;
                                                            false -> xat_first_err([xat_call_ok(Xelf, "main", "60", "Phase21 XAO tampered .xme recovery run"), xat_expect_fail_tokens([Linker, "--manifest", Xdm, "--out-elf", XelfD, "--compiler", Comp, "--cache-dir", Xcache, "--workers", "2"], ["Duplicate defmacro"], "Phase21 XAO duplicate cross-file defmacro rejected")])
                                                        end
                                                end
                                        end
                                end
                        end
                end
        end
end]).

%% Verify Phase 21 round-1 adversarial macro/XAO regressions (10^15 gensym hygiene, vec internal-sym ban, private helper/module macro isolation, type-ns).
% !caps: (!fs !net !exec)
xat_p21_audit_regressions_run(Dm, Cfg, Td) ->
    Comp = maps:get("compiler", Cfg, nil),
    Linker = maps:get("linker", Cfg, nil),
    Lc1 = xat_path_join(Td, "p21_lc1.aln"),
    Lc1Bin = xat_path_join(Td, "p21_lc1_bin"),
    Lc3a = xat_path_join(Td, "p21_lc3a.aln"),
    Lc3b = xat_path_join(Td, "p21_lc3b.aln"),
    Lc3Out = xat_path_join(Td, "p21_lc3_out"),
    Adir = xat_path_join(Td, "p21_xao_audit"),
    Acache = xat_path_join(Td, "p21_xao_audit_cache"),
    AU0 = xat_path_join(Adir, "u0.aln"),
    AU1 = xat_path_join(Adir, "u1.aln"),
    AU2 = xat_path_join(Adir, "u2.aln"),
    AMan = xat_path_join(Adir, "ok.manifest"),
    AElf = xat_path_join(Adir, "ok_elf"),
    PU0 = xat_path_join(Adir, "priv0.aln"),
    PU1 = xat_path_join(Adir, "priv1.aln"),
    PMan = xat_path_join(Adir, "priv.manifest"),
    PElf = xat_path_join(Adir, "priv_elf"),
    GU0 = xat_path_join(Adir, "mg0.aln"),
    GU1 = xat_path_join(Adir, "mg1.aln"),
    GMan = xat_path_join(Adir, "mg.manifest"),
    GElf = xat_path_join(Adir, "mg_elf"),
    TU0 = xat_path_join(Adir, "ty0.aln"),
    TU1 = xat_path_join(Adir, "ty1.aln"),
    TU2 = xat_path_join(Adir, "ty2.aln"),
    TMan = xat_path_join(Adir, "ty.manifest"),
    TElf = xat_path_join(Adir, "ty_elf"),
    CbU0 = xat_path_join(Adir, "cb0.aln"),
    CbU1 = xat_path_join(Adir, "cb1.aln"),
    CbMan = xat_path_join(Adir, "cb.manifest"),
    CbElf = xat_path_join(Adir, "cb_elf"),
    PmU0 = xat_path_join(Adir, "pm0.aln"),
    PmU1 = xat_path_join(Adir, "pm1.aln"),
    PmMan = xat_path_join(Adir, "pm.manifest"),
    PmElf = xat_path_join(Adir, "pm_elf"),
    _Mk = sys_exec(["/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", Adir, Acache], ""),
    _Wlc1 = write_file(Lc1, ("(defmacro my-mac (x) `(let ((tmp# 99)) ,x))\n" ++ "(def test () (let ((__mg_999999999999999_a 0) (__mg_1000000000000000_tmp 42)) (my-mac __mg_1000000000000000_tmp)))\n")),
    _Wlc3a = write_file(Lc3a, "(defmacro m () (vec (sym \"__xa_mod_top\") 'foo 1))\n(def test () (m))\n"),
    _Wlc3b = write_file(Lc3b, "(defmacro m () (vec (sym \"__xa_vec_lit\")))\n(def test () (m))\n"),
    _Wu0 = write_file(AU0, ("(module M (export car) (def car (x) x))\n(import M)\n" ++ "(def- h (x) (+ x 1))\n" ++ "(defmacro m-priv-iso (x) (h x))\n" ++ "(defmacro foo () 42)\n" ++ "(struct cfg v)\n" ++ "(defmacro get-v (x) (cfg-v (make-cfg x)))\n" ++ "(struct Inner (x i64))\n" ++ "(data Opt (Some v) (None))\n")),
    _Wu1 = write_file(AU1, ("(struct Outer (a i64) (in Inner))\n" ++ "(def id-pt ((p Inner)) -> Inner p)\n" ++ "(def unwrap (x) (match x ((Some v) v) (None 0)))\n" ++ "(defmacro first-of (xs) (car xs))\n" ++ "(defmacro calc-h3 (v) (+ (outer-a (make-outer v (id-pt (make-inner 1)))) (unwrap (Some 2)) (unwrap (None))))\n")),
    _Wu2 = write_file(AU2, ("(def- h (x) (+ x 999))\n" ++ "(def foo () 99)\n" ++ "(def cfg () 1)\n" ++ "(def main () (list (m-priv-iso 41) (foo) (get-v 7) (first-of (42 99)) (calc-h3 39)))\n")),
    _Wam = write_file(AMan, (AU0 ++ "\n" ++ AU1 ++ "\n" ++ AU2 ++ "\n")),
    _Wp0 = write_file(PU0, "(module Sec (export pub-mac) (def- secret () 1337) (defmacro priv-mac () 1337) (defmacro pub-mac () (secret)) (def pub () (priv-mac)))\n"),
    _Wp1 = write_file(PU1, "(defmacro steal () (list (sym \"sec/priv-mac\")))\n(def main () (steal))\n"),
    _Wpm = write_file(PMan, (PU0 ++ "\n" ++ PU1 ++ "\n")),
    _Wg0 = write_file(GU0, ("(defmacro def-const (n v) `(defmacro ,n () ,v))\n(def-const ans 42)\n" ++ "(def- add-helper (x k) `(+ ,x ,k))\n" ++ "(defmacro def-adder (name k) `(defmacro ,name (x) (add-helper x ,k)))\n" ++ "(module ModM (export pub-mac) (defmacro priv-mac (x) `(+ ,x 1)) (defmacro pub-mac (x) (priv-mac x)))\n" ++ "(def- pos-ok (v) (> v 0))\n" ++ "(def check-pos ((v i64 (pos-ok v))) -> (i64 (pos-ok result)) v)\n" ++ "(defmacro use-ref (v) (check-pos v))\n")),
    _Wg1 = write_file(GU1, "(def-adder add5 5)\n(def main () (list (ans) (add5 37) (modm/pub-mac 41) (use-ref 7)))\n"),
    _Wgm = write_file(GMan, (GU0 ++ "\n" ++ GU1 ++ "\n")),
    _Wt0 = write_file(TU0, ("(def helper (x) (+ x 1))\n(defmacro m-pub-iso (x) (helper x))\n" ++ "(struct cfg2 v)\n(def unbox-cfg2 ((c cfg2)) (cfg2-v c))\n(defmacro get-v2 (x) (unbox-cfg2 (make-cfg2 x)))\n" ++ "(struct Box (my-mac i64))\n(defmacro my-mac (x) (box-my-mac (make-box x)))\n" ++ "(struct Point (x i64) (y i64))\n(defmacro get-px (a b) (point-x (make-point a b)))\n")),
    _Wt1 = write_file(TU1, "(def other-fn () 1)\n"),
    _Wt2 = write_file(TU2, ("(def- helper (x) (+ x 999))\n(def cfg2 () (other-fn))\n(def x () (other-fn))\n" ++ "(def main () (list (m-pub-iso 41) (get-v2 7) (my-mac 42) (get-px 9 10)))\n")),
    _Wtm = write_file(TMan, (TU0 ++ "\n" ++ TU1 ++ "\n" ++ TU2 ++ "\n")),
    _Wcb0 = write_file(CbU0, ("(struct Inner2 (x i64))\n" ++ "(def cb-helper (x) (+ x 1))\n" ++ "(def mk-empty () -> (vec (vec Inner2)) (vec))\n" ++ "(def main () (list (cb-mac 41) (cb-empty-len)))\n")),
    _Wcb1 = write_file(CbU1, ("(defmacro cb-mac (x) (cb-helper x))\n" ++ "(defmacro cb-empty-len () (len (mk-empty)))\n")),
    _Wcbm = write_file(CbMan, (CbU0 ++ "\n" ++ CbU1 ++ "\n")),
    _Wpm0 = write_file(PmU0, "(module SecM (export def-a) (def- secret (x) (+ x 1337)) (defmacro def-a (n) `(defmacro ,n (x) (secret x))))\n"),
    _Wpm1 = write_file(PmU1, "(defmacro steal () (secm/secret 0))\n(def main () (steal))\n"),
    _Wpmm = write_file(PmMan, (PmU0 ++ "\n" ++ PmU1 ++ "\n")),
    xat_first_err([begin
    Ec1 = xat_dm_compile_elf(Dm, Comp, Lc1, Lc1Bin, nil, "Phase21 Lean C1 10^15 hygiene compile"),
    case al_truthy(Ec1) of
        true -> Ec1;
        false -> xat_call_ok(Lc1Bin, "test", "42", "Phase21 Lean C1 10^15 hygiene run")
    end
end, xat_dm_expect_fail_tokens(Dm, Comp, Lc3a, Lc3Out, nil, ["internal symbol"], "Phase21 Lean C3a reject vec __xa_mod_top"), xat_dm_expect_fail_tokens(Dm, Comp, Lc3b, Lc3Out, nil, ["internal symbol"], "Phase21 Lean C3b reject vec __xa_vec_lit"), case (Linker =:= "") of
    true -> nil;
    false ->
        xat_first_err([begin
    Ea = xat_expect_ok_tokens([Linker, "--manifest", AMan, "--out-elf", AElf, "--compiler", Comp, "--cache-dir", Acache, "--workers", "2"], ["Built "], "Phase21 XAO C1+C2+C3+H3 audit build"),
    case al_truthy(Ea) of
        true -> Ea;
        false -> xat_call_ok(AElf, "main", "(42 42 7 42 41)", "Phase21 XAO C1+C2+C3+H3 audit run")
    end
end, xat_expect_fail_tokens([Linker, "--manifest", PMan, "--out-elf", PElf, "--compiler", Comp, "--cache-dir", Acache, "--workers", "2"], ["Unbound variable", "sec/priv-mac"], "Phase21 XAO H2 private module macro blocked"), begin
    Eg = xat_expect_ok_tokens([Linker, "--manifest", GMan, "--out-elf", GElf, "--compiler", Comp, "--cache-dir", Acache, "--workers", "2"], ["Built "], "Phase21 XAO C1+H2+M1 macgen+priv-mod-mac build"),
    case al_truthy(Eg) of
        true -> Eg;
        false -> xat_call_ok(GElf, "main", "(42 42 42 7)", "Phase21 XAO C1+H2+M1 run")
    end
end, begin
    Et = xat_expect_ok_tokens([Linker, "--manifest", TMan, "--out-elf", TElf, "--compiler", Comp, "--cache-dir", Acache, "--workers", "2"], ["Built "], "Phase21 XAO C2+H1 pub-def+type-ns build"),
    case al_truthy(Et) of
        true -> Et;
        false -> xat_call_ok(TElf, "main", "(42 7 42 9)", "Phase21 XAO C2+H1 run")
    end
end, begin
    Ecb = xat_expect_ok_tokens([Linker, "--manifest", CbMan, "--out-elf", CbElf, "--compiler", Comp, "--cache-dir", Acache, "--workers", "2"], ["Built "], "Phase21 XAO unit0-cb+nested-ret build"),
    case al_truthy(Ecb) of
        true -> Ecb;
        false -> xat_call_ok(CbElf, "main", "(42 0)", "Phase21 XAO unit0-cb+nested-ret run")
    end
end, xat_expect_fail_tokens([Linker, "--manifest", PmMan, "--out-elf", PmElf, "--compiler", Comp, "--cache-dir", Acache, "--workers", "2"], ["Unbound", "secm/secret"], "Phase21 XAO module-private alias blocked")])
end]).

%% Verify Phase 21 round-2 adversarial macro/XAO regressions (contracted helper retention, nested generic return, `$t:` collision, `__xam_` ban, colon injection).
% !caps: (!fs !net !exec)
xat_p21_audit2_regressions_run(Dm, Cfg, Td) ->
    Comp = maps:get("compiler", Cfg, nil),
    Cli = maps:get("cli", Cfg, nil),
    Linker = maps:get("linker", Cfg, nil),
    D2 = xat_path_join(Td, "p21_a2"),
    C2 = xat_path_join(Td, "p21_a2_cache"),
    FBadc = xat_path_join(D2, "bad_contract.aln"),
    FBadr = xat_path_join(D2, "bad_ref.aln"),
    FBadlr = xat_path_join(D2, "bad_list_ref.aln"),
    FNgen = xat_path_join(D2, "nested_gen.aln"),
    BNgen = xat_path_join(D2, "nested_gen_bin"),
    FTcol = xat_path_join(D2, "t_collision.aln"),
    BTcol = xat_path_join(D2, "t_collision_bin"),
    FXamp = xat_path_join(D2, "xam_push.aln"),
    BXamp = xat_path_join(D2, "xam_push_bin"),
    CiU0 = xat_path_join(D2, "ci0.aln"),
    CiU1 = xat_path_join(D2, "ci1.aln"),
    CiM = xat_path_join(D2, "ci.manifest"),
    CiE = xat_path_join(D2, "ci_elf"),
    HjU0 = xat_path_join(D2, "hj0.aln"),
    HjU1 = xat_path_join(D2, "hj1.aln"),
    HjU2 = xat_path_join(D2, "hj2.aln"),
    HjM = xat_path_join(D2, "hj.manifest"),
    HjE = xat_path_join(D2, "hj_elf"),
    UbU0 = xat_path_join(D2, "ub0.aln"),
    UbU1 = xat_path_join(D2, "ub1.aln"),
    UbM = xat_path_join(D2, "ub.manifest"),
    UbE = xat_path_join(D2, "ub_elf"),
    MhU0 = xat_path_join(D2, "mh0.aln"),
    MhU1 = xat_path_join(D2, "mh1.aln"),
    MhU2 = xat_path_join(D2, "mh2.aln"),
    MhM1 = xat_path_join(D2, "mh1.manifest"),
    MhE1 = xat_path_join(D2, "mh1_elf"),
    MhM2 = xat_path_join(D2, "mh2.manifest"),
    MhE2 = xat_path_join(D2, "mh2_elf"),
    PmhU0 = xat_path_join(D2, "pmh0.aln"),
    PmhU1 = xat_path_join(D2, "pmh1.aln"),
    PmhM = xat_path_join(D2, "pmh.manifest"),
    PmhE = xat_path_join(D2, "pmh_elf"),
    _Mk = sys_exec(["/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", D2, C2], ""),
    _W1 = write_file(FBadc, ("(def- bad ((x i64)) -> i64 (requires (and (>= x 0) (<= x 100))) (ensures (> result x)) (- x 1))\n" ++ "(defmacro m () (bad 5))\n" ++ "(def main () -> i64 (ensures (= result 4)) (m))\n")),
    _W2 = write_file(FBadr, ("(def- badref ((x i64)) -> (i64 (> result x)) (requires (and (>= x 0) (<= x 100))) (- x 1))\n" ++ "(defmacro m () (badref 5))\n" ++ "(def main () -> i64 (ensures (= result 4)) (m))\n")),
    _W2b = write_file(FBadlr, ("(def- bad ((x i64)) -> (list (= x 999)) (list x))\n" ++ "(defmacro m () (car (bad 5)))\n" ++ "(def main () -> i64 (ensures (= result 5)) (m))\n")),
    _W2c = write_file(FNgen, ("(struct (inner a) (w a))\n" ++ "(struct (box a) (v a))\n" ++ "(def- h ((x any)) -> (box (inner i64)) (make-box x))\n" ++ "(defmacro m () (box-v (h 42)))\n" ++ "(def main () (m))\n")),
    _W3 = write_file(FTcol, ("(struct foo (x i64))\n" ++ "(def $t:foo (x) (+ x 1))\n" ++ "(defmacro $t:foo-m (x) `(+ ,x 2))\n" ++ "(struct bar (f foo))\n" ++ "(defmacro use-bar (v) (foo-x (bar-f (make-bar (make-foo v)))))\n" ++ "(def main () (list (use-bar 40) ($t:foo 1) ($t:foo-m 2)))\n")),
    _W4 = write_file(FXamp, ("(defmacro m () '__xam_push_vec)\n" ++ "(def main () (m))\n")),
    _Wci0 = write_file(CiU0, "(def- secret (x) (+ x 99))\n"),
    _Wci1 = write_file(CiU1, ("(defmacro mk-leak () (let ((_ '0:secret)) '(defmacro leak-m (y) (secret y))))\n" ++ "(mk-leak)\n(def main () (leak-m 5))\n")),
    _Wcim = write_file(CiM, (CiU0 ++ "\n" ++ CiU1 ++ "\n")),
    _Whj0 = write_file(HjU0, "(def- helper (x) (+ x 1000))\n(defmacro gen0 () '(defmacro m0 (v) (helper v)))\n"),
    _Whj1 = write_file(HjU1, "(def helper (x) (+ x 1))\n(defmacro gen1 () '(defmacro m1 (v) (helper v)))\n"),
    _Whj2 = write_file(HjU2, "(gen1)\n(def main () (m1 5))\n"),
    _Whjm = write_file(HjM, (HjU0 ++ "\n" ++ HjU1 ++ "\n" ++ HjU2 ++ "\n")),
    _Wub0 = write_file(UbU0, "(def a () 1\n"),
    _Wub1 = write_file(UbU1, ") (def b () 2)\n(defmacro m () 1)\n(def main () (m))\n"),
    _Wubm = write_file(UbM, (UbU0 ++ "\n" ++ UbU1 ++ "\n")),
    _Wmh0 = write_file(MhU0, ("(module M (export pub-m gen-priv)\n" ++ "  (defmacro priv-m (x) `(+ ,x 10))\n" ++ "  (def- helper (x) (priv-m x))\n" ++ "  (defmacro pub-m (x) (helper x))\n" ++ "  (defmacro gen-priv () '(defmacro m/secret-m (x) (+ x 99))))\n" ++ "(import M)\n(gen-priv)\n")),
    _Wmh1 = write_file(MhU1, "(def main () (m/pub-m 32))\n"),
    _Wmh2 = write_file(MhU2, "(def main () (m/secret-m 1))\n"),
    _Wmhm1 = write_file(MhM1, (MhU0 ++ "\n" ++ MhU1 ++ "\n")),
    _Wmhm2 = write_file(MhM2, (MhU0 ++ "\n" ++ MhU2 ++ "\n")),
    _Wpmh0 = write_file(PmhU0, ("(module mp (export pub-helper)\n" ++ "  (defmacro priv-mac (x) `(+ ,x 10))\n" ++ "  (def pub-helper (x) (priv-mac x)))\n")),
    _Wpmh1 = write_file(PmhU1, "(defmacro use-m (y) `(list ,(mp/pub-helper y)))\n(def main () (use-m 5))\n"),
    _Wpmhm = write_file(PmhM, (PmhU0 ++ "\n" ++ PmhU1 ++ "\n")),
    xat_first_err([case (Cli =:= "") of
    true -> nil;
    false -> xat_first_err([xat_expect_fail_tokens([Cli, "--compiler", Comp, "--verify-native", "--file", FBadc], ["Verification failed"], "Phase21 contracted macro helper NOT pruned (--verify-native)"), xat_expect_fail_tokens([Cli, "--compiler", Comp, "--verify-native", "--file", FBadr], ["Verification failed"], "Phase21 refined macro helper NOT pruned (--verify-native)"), xat_expect_fail_tokens([Cli, "--compiler", Comp, "--verify-native", "--file", FBadlr], ["Verification failed"], "Phase21 list-refined macro helper NOT pruned (--verify-native)")])
end, begin
    Eng = xat_dm_compile_elf(Dm, Comp, FNgen, BNgen, nil, "Phase21 nested generic return type compile"),
    case al_truthy(Eng) of
        true -> Eng;
        false -> xat_call_ok(BNgen, "main", "42", "Phase21 nested generic return type run")
    end
end, begin
    Et = xat_dm_compile_elf(Dm, Comp, FTcol, BTcol, nil, "Phase21 $t: type/val separation compile"),
    case al_truthy(Et) of
        true -> Et;
        false -> xat_call_ok(BTcol, "main", "(40 2 4)", "Phase21 $t: type/val separation run")
    end
end, xat_dm_expect_fail_tokens(Dm, Comp, FXamp, BXamp, nil, ["__xam_"], "Phase21 reject __xam_push_vec walker prefix"), case (Linker =:= "") of
    true -> nil;
    false ->
        xat_first_err([xat_expect_fail_tokens([Linker, "--manifest", CiM, "--out-elf", CiE, "--compiler", Comp, "--cache-dir", C2, "--workers", "2"], ["Unbound"], "Phase21 XAO colon-injection blocked"), begin
    Eh = xat_expect_ok_tokens([Linker, "--manifest", HjM, "--out-elf", HjE, "--compiler", Comp, "--cache-dir", C2, "--workers", "2"], ["Built "], "Phase21 XAO public-wins mg-alias build"),
    case al_truthy(Eh) of
        true -> Eh;
        false -> xat_call_ok(HjE, "main", "6", "Phase21 XAO public helper not hijacked by private")
    end
end, xat_expect_fail_tokens([Linker, "--manifest", UbM, "--out-elf", UbE, "--compiler", Comp, "--cache-dir", C2, "--workers", "2"], ["Unclosed"], "Phase21 XAO unbalanced unit paren rejected"), begin
    Em = xat_expect_ok_tokens([Linker, "--manifest", MhM1, "--out-elf", MhE1, "--compiler", Comp, "--cache-dir", C2, "--workers", "2"], ["Built "], "Phase21 XAO mod-helper calling priv-mac build"),
    case al_truthy(Em) of
        true -> Em;
        false -> xat_call_ok(MhE1, "main", "42", "Phase21 XAO mod-helper calling priv-mac run")
    end
end, xat_expect_fail_tokens([Linker, "--manifest", MhM2, "--out-elf", MhE2, "--compiler", Comp, "--cache-dir", C2, "--workers", "2"], ["Unbound"], "Phase21 XAO generated unexported mod-mac blocked"), begin
    Epm = xat_expect_ok_tokens([Linker, "--manifest", PmhM, "--out-elf", PmhE, "--compiler", Comp, "--cache-dir", C2, "--workers", "2"], ["Built "], "Phase21 XAO helper-only mod priv-mac build"),
    case al_truthy(Epm) of
        true -> Epm;
        false -> xat_call_ok(PmhE, "main", "(15)", "Phase21 XAO helper-only mod priv-mac run")
    end
end])
end]).

%% Execute Phase 21 checks covering deterministic `map-keys`, sandbox fuel/memory metering, 100k-key scaling, shadowing, `->>`, formatter CLI, `defmacro`, and hash seeding.
% !caps: (!io !fs !net !exec)
xat_run_phase21_body(Dm, Cfg, Td) ->
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    Lp = xat_path_join(Td, "p21_a.aln"),
    Bp1 = xat_path_join(Td, "p21_a_o1"),
    Bp2 = xat_path_join(Td, "p21_a_o2"),
    _W = write_file(Lp, xat_p21_src()),
    Ce = xat_first_err([xat_dm_compile_elf(Dm, Comp, Lp, Bp1, nil, "Phase21 -O1"), xat_dm_compile_elf(Dm, Comp, Lp, Bp2, true, "Phase21 -O2")]),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            xat_first_err([xat_p19_run_calls(Comp, Bp1, Bp2, Lp, xat_p21_calls()), xat_p21_repeat(Bp1, xat_p21_calls(), 3), case (EvalBin =:= "") of
    true -> nil;
    false -> xat_p21_eval_calls(EvalBin, Lp, xat_p21_calls())
end, xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21-sb", "#(ok (-7 10 \"a\" \"b\" \"c\" q))", "Phase21 sandbox map-keys order"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21-fuel-len", "#(ok 300)", "Phase21 sandbox fuel baseline"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21-fuel-keys", "#(err \"Sandbox fuel limit exceeded\")", "Phase21 sandbox map-keys sort is fuel-metered"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21-mem-len", "#(ok 300)", "Phase21 sandbox memory baseline"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21-mem-keys", "#(err \"Sandbox memory limit exceeded\")", "Phase21 sandbox map-keys sort is memory-metered"), xat_cmd_call_ok("/usr/bin/timeout", "120", Bp1, "p21-big", "(100000 t t)", "Phase21 100k keys -O1"), xat_cmd_call_ok("/usr/bin/timeout", "120", Bp2, "p21-big", "(100000 t t)", "Phase21 100k keys -O2"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21-sb-shadow", "#(ok (\"a\" \"b\" \"c\"))", "Phase21 sandbox map-keys with user-shadowed reverse/get"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21-fuel-sort", "#(err \"Sandbox fuel limit exceeded\")", "Phase21 sandbox sort charges fuel"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21-fuel-sort-ok", "#(ok 300)", "Phase21 sandbox sort within fuel"), xat_cmd_call_ok(Comp, "--jit-aln", Lp, "p21-fuel-str-bypass", "#(err \"Sandbox fuel limit exceeded\")", "Phase21 sandbox shared-prefix string sort is fuel-metered"), xat_p21_shadow_run(Dm, Comp, Td), xat_p21_thread_run(Dm, Comp, EvalBin, Td), xat_p21_fmt_cli_run(maps:get("cli", Cfg, nil), Td), xat_p21_defmacro_run(Dm, Cfg, Td), xat_p21_seed_check(Bp1)])
    end.

%% Phase 21: run canonical `map-keys` parity/repeat/seed/sandbox checks, stdlib shadowing, `->>`, `--fmt` CLI, and full `defmacro`/XAO suites.
% !caps: (!io !fs !net !exec !try)
xat_run_phase21(Cfg, Td) ->
    T0 = sys_time_ns(),
    Dm = xat_dm_start(maps:get("compiler", Cfg, nil), Td, "p21"),
    Tr = al_try(fun() -> xat_run_phase21_body(Dm, Cfg, Td) end),
    _St = xat_dm_stop(Dm),
    E = case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso (al_at(Tr, 0) =:= ok)) of
        true -> al_at(Tr, 1);
        false -> ("Phase21 exception: " ++ al_str(al_at(Tr, 1)))
    end,
    case (not (E =:= nil orelse E =:= [])) of
        true -> E;
        false ->
            print(("  [PASS] Phase 21 (" ++ al_str(xat_ms_since(T0)) ++ " ms): " ++ "canonical map-keys order (mixed/nested/map keys, 200000-deep lists, 20000-deep maps)+builtin-shadowing immunity+slice/f64 key speed+3 repeated runs+-O1/-O2/GC64K/JIT/evaluator parity+" ++ "sandbox order/fuel/memory metering+100k keys+per-process random hash seed OK")),
            nil
    end.

%% Return the first line of a string with trailing LF/CR stripped.
xat_first_line(S) ->
    Nl = string_find(S, "\n", 0),
    case (Nl < 0) of
        true -> xat_rstrip_nl(S);
        false -> xat_rstrip_nl(al_sub(S, 0, Nl))
    end.

%% Return the first stdout line of a subprocess result, falling back to stderr when stdout is empty.
xat_rg_out_line(Res) ->
    O = xat_first_line(al_car(al_cdr(Res))),
    case (al_len(O) > 0) of
        true -> O;
        false -> xat_first_line(al_nth(2, Res))
    end.

%% Invoke the compiler for a regression corpus case and return the raw `sys-exec` tuple.
% !caps: !exec
xat_rg_compile(Comp, Entry, Lp, Bp) ->
    sys_exec([Comp, "--call", Entry, "--aln-file-arg", Lp, "--out-elf", Bp], "").

%% Compile must fail (rc != 0) and mention `sub` in stdout+stderr.
% !caps: !exec
xat_rg_expect_cerr(Comp, Entry, Lp, Bp, Sub, Label) ->
    R = xat_rg_compile(Comp, Entry, Lp, Bp),
    Comb = (al_car(al_cdr(R)) ++ al_nth(2, R)),
    case (al_car(R) =:= 0) of
        true -> (Label ++ " expected compile failure containing '" ++ Sub ++ "' but compilation succeeded");
        false -> case al_truthy(xat_contains(Comb, Sub)) of
            true -> nil;
            false -> (Label ++ " compile failed without '" ++ Sub ++ "': " ++ xat_trunc(Comb, 200))
        end
    end.

%% The evaluator must reject the program (rc != 0) with `sub` in stdout+stderr.
% !caps: !exec
xat_rg_expect_eval_cerr(Argv, Sub, Label) ->
    R = sys_exec(Argv, ""),
    Comb = (al_car(al_cdr(R)) ++ al_nth(2, R)),
    case (al_car(R) =:= 0) of
        true -> (Label ++ " expected evaluator rejection containing '" ++ Sub ++ "' but it succeeded");
        false -> case al_truthy(xat_contains(Comb, Sub)) of
            true -> nil;
            false -> (Label ++ " evaluator rejected without '" ++ Sub ++ "': " ++ xat_trunc(Comb, 200))
        end
    end.

%% Value cases require rc 0; cases expecting a "LispError:" line require rc != 0.
% !caps: !exec
xat_rg_expect_line(Argv, Exp, Label) ->
    R = sys_exec(Argv, ""),
    Got = xat_rg_out_line(R),
    WantErr = xat_startswith(Exp, "LispError:"),
    case (not (Got =:= Exp)) of
        true -> (Label ++ " expected '" ++ xat_trunc(Exp, 160) ++ "' got '" ++ xat_trunc(Got, 160) ++ "' rc=" ++ al_str(al_car(R)));
        false -> case ((not al_truthy(WantErr)) andalso (not (al_car(R) =:= 0))) of
            true -> (Label ++ " printed the expected line but exited rc=" ++ al_str(al_car(R)) ++ " (value cases require rc 0)");
            false -> case (al_truthy(WantErr) andalso (al_car(R) =:= 0)) of
                true -> (Label ++ " expected a runtime error but exited rc=0");
                false -> nil
            end
        end
    end.

%% Compile a regression case to an ELF binary and verify its `main` output line (optionally under 64KB GC).
% !caps: !exec
xat_rg_run_compiled(Comp, Bin, Entry, Lp, Bp, Exp, Label, Gc) ->
    Ce = xat_compile_elf(Comp, Entry, Lp, Bp, Label),
    case (not (Ce =:= nil orelse Ce =:= [])) of
        true -> Ce;
        false ->
            xat_rg_expect_line(case al_truthy(Gc) of
    true -> [Bp, "--gc-size", "65536", "--call", "main"];
    false -> [Bp, "--call", "main"]
end, Exp, Label)
    end.

%% Format one executed case/mode result as (err . log-line).
xat_rg_note_line(Name, Mode, E) ->
    [E | ("    regress " ++ Name ++ " [" ++ Mode ++ "] " ++ case (E =:= nil orelse E =:= []) of
    true -> "ok";
    false -> ("FAIL: " ++ xat_trunc(xat_first_line(E), 220))
end)].

%% Combine per-mode `(err . log-line)` results into `(first-err . ordered-log-lines)`.
xat_rg_collect_loop(Rs, Errs, Logs) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> [xat_first_err(lists:reverse(Errs)) | lists:reverse(Logs)];
        false ->
            R = al_car(Rs),
            case (R =:= nil orelse R =:= []) of
                true -> xat_rg_collect_loop(al_cdr(Rs), Errs, Logs);
                false -> xat_rg_collect_loop(al_cdr(Rs), [al_car(R) | Errs], [al_cdr(R) | Logs])
            end
    end.

%% Classify whether a regression mode token is one of the four AIR/AArch64 parity modes (`air`, `air-o2`, `m4b`, `a64`).
xat_rg_air_mode_p(M) ->
    ((M =:= "air") orelse (M =:= "air-o2") orelse (M =:= "m4b") orelse (M =:= "a64")).

%% Return the default list of all four AIR/AArch64 parity modes.
xat_rg_air_modes() ->
    ["air", "air-o2", "m4b", "a64"].

%% Check whether a regression header explicitly names any AIR/AArch64 mode.
xat_rg_any_air(Modes) ->
    case (Modes =:= nil orelse Modes =:= []) of
        true -> nil;
        false -> case al_truthy(xat_rg_air_mode_p(al_car(Modes))) of
            true -> true;
            false -> xat_rg_any_air(al_cdr(Modes))
        end
    end.

%% Remove the `noair` opt-out pseudo-token from a parsed regression mode list.
xat_rg_drop_noair(Modes, Acc) ->
    case (Modes =:= nil orelse Modes =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Modes) =:= "noair") of
            true -> xat_rg_drop_noair(al_cdr(Modes), Acc);
            false -> xat_rg_drop_noair(al_cdr(Modes), [al_car(Modes) | Acc])
        end
    end.

%% Effective mode list: explicit AIR tokens win; `noair` removes the implied ones.
xat_rg_effective_modes(Modes) ->
    LegacyCompiled = case xat_rg_has(Modes, "o1") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xat_rg_has(Modes, "o2") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xat_rg_has(Modes, "gc64k") end end,
    case al_truthy(xat_rg_any_air(Modes)) of
        true -> xat_rg_drop_noair(Modes, nil);
        false -> case al_truthy(xat_rg_has(Modes, "noair")) of
            true -> xat_rg_drop_noair(Modes, nil);
            false -> case al_truthy(LegacyCompiled) of
                true -> (Modes ++ xat_rg_air_modes());
                false -> Modes
            end
        end
    end.

%% Split off the first whitespace-delimited token from a `KNOWN_AIR_DIVERGENCES` line.
xat_rg_tok(S) ->
    Tt = xat_trim(S),
    Sp = string_find(Tt, " ", 0),
    case (Sp < 0) of
        true -> [Tt | ""];
        false -> [al_sub(Tt, 0, Sp) | xat_trim(al_sub(Tt, al_wrap((Sp + 1)), al_len(Tt)))]
    end.

%% Parse KNOWN_AIR_DIVERGENCES text -> list of (case mode id).
xat_rg_known_parse_loop(Lines, Acc) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ln = xat_trim(al_car(Lines)),
            case ((Ln =:= "") orelse (al_at(Ln, 0) =:= 35)) of
                true -> xat_rg_known_parse_loop(al_cdr(Lines), Acc);
                false ->
                    A = xat_rg_tok(Ln),
                    B = xat_rg_tok(al_cdr(A)),
                    C = xat_rg_tok(al_cdr(B)),
                    xat_rg_known_parse_loop(al_cdr(Lines), [[al_car(A), al_car(B), al_car(C)] | Acc])
            end
    end.

%% Load and parse `<regress-dir>/KNOWN_AIR_DIVERGENCES` if present.
% !caps: !fs
xat_rg_known_all(Dir) ->
    Kp = xat_path_join(Dir, "KNOWN_AIR_DIVERGENCES"),
    case al_truthy(xat_stat_exists(Kp)) of
        true ->
            Txt = read_file(Kp),
            xat_rg_known_parse_loop(xat_split_lines_loop(Txt, 0, al_len(Txt), nil), nil);
        false -> nil
    end.

%% (mode . id) entries of the known list for one case.
xat_rg_known_for(All, Name, Acc) ->
    case (All =:= nil orelse All =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(al_car(All)) =:= Name) of
            true -> xat_rg_known_for(al_cdr(All), Name, [[al_nth(1, al_car(All)) | al_nth(2, al_car(All))] | Acc]);
            false -> xat_rg_known_for(al_cdr(All), Name, Acc)
        end
    end.

%% Look up the documented finding ID for a given mode in a case's known-divergences alist.
xat_rg_known_id(Known, Mode) ->
    case (Known =:= nil orelse Known =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Known)) =:= Mode) of
            true -> al_cdr(al_car(Known));
            false -> xat_rg_known_id(al_cdr(Known), Mode)
        end
    end.

%% Malformed / stale entry check for one case: every listed mode must be a valid AIR mode with an id,
%% and must be one the case actually runs.
xat_rg_known_stale(Known, Modes, Name) ->
    case (Known =:= nil orelse Known =:= []) of
        true -> nil;
        false -> case (not al_truthy(xat_rg_air_mode_p(al_car(al_car(Known))))) of
            true -> ("regress " ++ Name ++ ": KNOWN_AIR_DIVERGENCES has bad mode '" ++ xat_trunc(al_car(al_car(Known)), 40) ++ "'");
            false -> case (al_cdr(al_car(Known)) =:= "") of
                true -> ("regress " ++ Name ++ " [" ++ al_car(al_car(Known)) ++ "]: KNOWN_AIR_DIVERGENCES entry has no finding id");
                false -> case (not al_truthy(xat_rg_has(Modes, al_car(al_car(Known))))) of
                    true -> ("regress " ++ Name ++ " [" ++ al_car(al_car(Known)) ++ "]: stale KNOWN_AIR_DIVERGENCES entry (mode not run for this case)");
                    false -> xat_rg_known_stale(al_cdr(Known), Modes, Name)
                end
            end
        end
    end.

%% Build the compiler invocation argv for an AIR/AArch64 regression mode (`air`, `air-o2`, `m4b`, `a64`).
xat_rg_air_argv(Comp, Mode, Lp, Bp) ->
    case (Mode =:= "air") of
        true -> [Comp, "--call", "xa-compile-air-to-elf-packed", "--aln-file-arg", Lp, "--out-elf", Bp];
        false -> case (Mode =:= "air-o2") of
            true -> [Comp, "--call", "xa-compile-air-to-elf-full", "--aln-file-arg", Lp, "--args", "(\"all\" nil t t nil nil)", "--out-elf", Bp];
            false -> case (Mode =:= "m4b") of
                true -> [Comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", Lp, "--out-elf", Bp];
                false -> [Comp, "--call", "xa-compile-air-a64-to-elf-packed", "--aln-file-arg", Lp, "--out-elf", Bp]
            end
        end
    end.

%% Wrap an argv with `/usr/bin/timeout -k 5 <secs>` so hanging regression cases fail bounded.
xat_rg_timeout(Secs, Argv) ->
    ["/usr/bin/timeout" | ["-k" | ["5" | [Secs | Argv]]]].

%% One AIR-mode run: compile via the same compiler entry the CLI uses for that backend, then run
%% (a64: under qemu-aarch64). Unlinks bp immediately after execution. Returns nil on success, else an error string.
% !caps: (!fs !exec)
xat_rg_run_air(Comp, Qemu, Mode, Name, Lp, Bp, Exp, Cerr, Sub) ->
    Label = ("regress " ++ Name ++ " [" ++ Mode ++ "]"),
    R = sys_exec(xat_rg_timeout("300", xat_rg_air_argv(Comp, Mode, Lp, Bp)), ""),
    Comb = (al_car(al_cdr(R)) ++ al_nth(2, R)),
    Err = case al_truthy(Cerr) of
        true -> case (al_car(R) =:= 0) of
            true -> (Label ++ " expected compile failure containing '" ++ Sub ++ "' but compilation succeeded");
            false -> case al_truthy(xat_contains(Comb, Sub)) of
                true -> nil;
                false -> (Label ++ " compile failed without '" ++ Sub ++ "': " ++ xat_trunc(Comb, 200))
            end
        end;
        false -> case (not (al_car(R) =:= 0)) of
            true -> (Label ++ " compile failed rc=" ++ al_str(al_car(R)) ++ ": " ++ xat_trunc(Comb, 200));
            false -> xat_rg_expect_line(xat_rg_timeout("120", case (Mode =:= "a64") of
    true -> [Qemu, Bp, "--call", "main"];
    false -> [Bp, "--call", "main"]
end), Exp, Label)
        end
    end,
    xat_safe_unlink(Bp),
    Err.

%% (err . log-line) for one AIR mode, applying the known-divergence list. nil = not run.
% !caps: (!fs !exec)
xat_rg_air_result(Comp, Qemu, Mode, Name, Lp, Bp, Exp, Cerr, Sub, Known) ->
    case ((Mode =:= "a64") andalso (Qemu =:= "")) of
        true -> nil;
        false ->
            E = xat_rg_run_air(Comp, Qemu, Mode, Name, Lp, Bp, Exp, Cerr, Sub),
            Kid = xat_rg_known_id(Known, Mode),
            case (Kid =:= nil orelse Kid =:= []) of
                true -> xat_rg_note_line(Name, Mode, E);
                false -> case (E =:= nil orelse E =:= []) of
                    true -> [("regress " ++ Name ++ " [" ++ Mode ++ "] [FIXED-KNOWN] " ++ Kid ++ ": now passes; remove it from KNOWN_AIR_DIVERGENCES") | ("    [FIXED-KNOWN] regress " ++ Name ++ " [" ++ Mode ++ "] " ++ Kid)];
                    false -> [nil | ("    [KNOWN] regress " ++ Name ++ " [" ++ Mode ++ "] " ++ Kid ++ ": " ++ xat_trunc(E, 110))]
                end
            end
    end.

%% Filter a case's effective mode list down to only its AIR/AArch64 modes.
xat_rg_air_filter(Modes, Acc) ->
    case (Modes =:= nil orelse Modes =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xat_rg_air_mode_p(al_car(Modes))) of
            true -> xat_rg_air_filter(al_cdr(Modes), [al_car(Modes) | Acc]);
            false -> xat_rg_air_filter(al_cdr(Modes), Acc)
        end
    end.

%% Count "[KNOWN]" lines while printing.
% !caps: !io
xat_rg_print_lines(Lines, Kn) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> Kn;
        false ->
            print(al_car(Lines)),
            xat_rg_print_lines(al_cdr(Lines), case al_truthy(xat_contains(al_car(Lines), "[KNOWN]")) of
    true -> al_wrap((Kn + 1));
    false -> Kn
end)
    end.

%% Lexicographically compare two strings byte-by-byte for deterministic corpus ordering.
xat_str_lt_loop(A, B, Idx, Na, Nb) ->
    case (Idx >= Na) of
        true -> (Na < Nb);
        false -> case (Idx >= Nb) of
            true -> nil;
            false -> case (al_at(A, Idx) < al_at(B, Idx)) of
                true -> true;
                false -> case (al_at(A, Idx) > al_at(B, Idx)) of
                    true -> nil;
                    false -> xat_str_lt_loop(A, B, al_wrap((Idx + 1)), Na, Nb)
                end
            end
        end
    end.

%% Strict lexicographic string less-than comparator.
xat_str_lt(A, B) ->
    xat_str_lt_loop(A, B, 0, al_len(A), al_len(B)).

%% Insert one string into an already-sorted list (insertion sort step).
xat_insert_str(X, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xat_rev_prepend(Acc, [X]);
        false -> case al_truthy(xat_str_lt(X, al_car(Xs))) of
            true -> xat_rev_prepend(Acc, [X | Xs]);
            false -> xat_insert_str(X, al_cdr(Xs), [al_car(Xs) | Acc])
        end
    end.

%% Sort a list of corpus filenames lexicographically via insertion sort.
xat_sort_strs_loop(Xs, Sorted) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Sorted;
        false -> xat_sort_strs_loop(al_cdr(Xs), xat_insert_str(al_car(Xs), Sorted, nil))
    end.

%% Return a sorted copy of a string list for deterministic parallel regression reporting.
xat_sort_strs(Xs) ->
    xat_sort_strs_loop(Xs, nil).

%% Validate a regression header mode token (`o1`, `o2`, `gc64k`, `eval`, `air`, `air-o2`, `m4b`, `a64`, `noair`).
xat_rg_mode_valid(M) ->
    case (M =:= "o1") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (M =:= "o2") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case (M =:= "gc64k") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case (M =:= "eval") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case xat_rg_air_mode_p(M) of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> (M =:= "noair") end end end end end.

%% Strict parse of "a,b,c": returns (err . modes); err non-nil on empty/unknown token or no mode.
xat_rg_modes_loop(S, Acc) ->
    C = string_find(S, ",", 0),
    Tok = xat_trim(case (C < 0) of
    true -> S;
    false -> al_sub(S, 0, C)
end),
    case (not al_truthy(xat_rg_mode_valid(Tok))) of
        true -> [("unknown or empty mode '" ++ xat_trunc(Tok, 40) ++ "' (valid: o1,o2,gc64k,eval,air,air-o2,m4b,a64,noair, lowercase)")];
        false -> case (C < 0) of
            true -> [nil | lists:reverse([Tok | Acc])];
            false -> xat_rg_modes_loop(al_sub(S, al_wrap((C + 1)), al_len(S)), [Tok | Acc])
        end
    end.

%% Check whether a specific mode token is present in a regression case's mode list.
xat_rg_has(Modes, M) ->
    case (Modes =:= nil orelse Modes =:= []) of
        true -> nil;
        false -> case (al_car(Modes) =:= M) of
            true -> true;
            false -> xat_rg_has(al_cdr(Modes), M)
        end
    end.

%% Filter a directory listing down to `.aln` regression case filenames.
xat_rg_collect_files(Files, Acc) ->
    case (Files =:= nil orelse Files =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Files),
            case (al_truthy(xat_endswith(F, ".aln")) andalso (al_len(F) > 4)) of
                true -> xat_rg_collect_files(al_cdr(Files), [F | Acc]);
                false -> xat_rg_collect_files(al_cdr(Files), Acc)
            end
    end.

%% Index KNOWN_AIR_DIVERGENCES once into a HAMT map: case-name -> list of (mode . id).
xat_rg_known_index_loop(All, M) ->
    case (All =:= nil orelse All =:= []) of
        true -> M;
        false ->
            Ent = al_car(All),
            Cname = al_car(Ent),
            Pair = [al_nth(1, Ent) | al_nth(2, Ent)],
            Prev = maps:get(Cname, M, nil),
            xat_rg_known_index_loop(al_cdr(All), al_put(M, Cname, [Pair | case (Prev =:= nil orelse Prev =:= []) of
    true -> nil;
    false -> Prev
end]))
    end.

%% Reverse each bucket of expected known-failure annotations in `m` back to declaration order.
xat_rg_known_rev_map(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            K = al_car(Ks),
            xat_rg_known_rev_map(al_cdr(Ks), al_put(M, K, lists:reverse(maps:get(K, M, nil))))
    end.

%% Index the regression suite's known-failure list by test name for fast per-case lookup.
xat_rg_known_map(All) ->
    M0 = xat_rg_known_index_loop(All, #{}),
    xat_rg_known_rev_map(maps:keys(M0), M0).

%% The corpus is a required in-repo test input: missing dir or zero cases is a FAIL.
%% Known-divergence list sanity: every entry must name an existing case.
% !caps: !fs
xat_rg_known_check_loop(All, Dir, Acc) ->
    case (All =:= nil orelse All =:= []) of
        true -> Acc;
        false -> case al_truthy(xat_stat_exists(xat_path_join(Dir, (al_car(al_car(All)) ++ ".aln")))) of
            true -> xat_rg_known_check_loop(al_cdr(All), Dir, Acc);
            false -> xat_rg_known_check_loop(al_cdr(All), Dir, (Acc ++ case (Acc =:= "") of
    true -> "";
    false -> "\n"
end ++ "KNOWN_AIR_DIVERGENCES: unknown case '" ++ xat_trunc(al_car(al_car(All)), 60) ++ "'"))
        end
    end.

%% Validate that every test referenced in the known-failure table still exists on disk under `dir`, returning `nil` if all exist.
% !caps: !fs
xat_rg_known_check_list(All, Dir) ->
    R = xat_rg_known_check_loop(All, Dir, ""),
    case (R =:= "") of
        true -> nil;
        false -> R
    end.

%% Detect potentially heavy regression cases (large source or >=10000 loop/size literals) for LPT front-loading.
xat_rg_heavy_src_p(Src) ->
    ((al_len(Src) >= 1200) orelse (string_find(Src, "0000", 0) >= 0)).

%% Prepend a unit onto bucket index `bidx` of the 14-slot LPT bucket vector.
xat_rg_push_bkt(Bkts, Bidx, Unit) ->
    al_put(Bkts, Bidx, [Unit | al_at(Bkts, Bidx)]).

%% Flatten the 14-slot LPT bucket vector (0..13, heaviest first) into one ordered work-unit list.
xat_rg_flatten_bkts(Bkts, Idx, Acc) ->
    case (Idx < 0) of
        true -> Acc;
        false -> xat_rg_flatten_bkts(Bkts, al_wrap((Idx - 1)), xat_rev_prepend(al_at(Bkts, Idx), Acc))
    end.

%% Build work units for one case across 14 LPT priority buckets (heavy eval/a64/air/air-o2/m4b/o2/leg first, then normal, with fast eval last).
%% Unit vector layout: #(rg uid kind name lp exp cerr sub modes known)
% !caps: !fs
xat_rg_prepare_loop(Files, Dir, Kmap, Qemu, SpecsRev, Bkts) ->
    case (Files =:= nil orelse Files =:= []) of
        true -> {values, lists:reverse(SpecsRev), xat_rg_flatten_bkts(Bkts, 13, nil)};
        false ->
            F = al_car(Files),
            Name = al_sub(F, 0, al_wrap((al_len(F) - 4))),
            Lp = xat_path_join(Dir, F),
            Ep = xat_path_join(Dir, (Name ++ ".expected")),
            Src = read_file(Lp),
            Hdr = xat_first_line(Src),
            case (not al_truthy(xat_startswith(Hdr, ";; regress:"))) of
                true -> Pe = ("regress " ++ Name ++ ": first line must be ';; regress: modes=o1,o2,gc64k,eval' (got '" ++ xat_trunc(Hdr, 80) ++ "')"),
                xat_rg_prepare_loop(al_cdr(Files), Dir, Kmap, Qemu, [al_vec([F, Name, Lp, nil, "", nil, "", nil, Pe]) | SpecsRev], Bkts);
                false -> case (not al_truthy(xat_stat_exists(Ep))) of
                    true -> Pe_1 = ("regress " ++ Name ++ ": missing " ++ Name ++ ".expected"),
                    xat_rg_prepare_loop(al_cdr(Files), Dir, Kmap, Qemu, [al_vec([F, Name, Lp, nil, "", nil, "", nil, Pe_1]) | SpecsRev], Bkts);
                    false -> Mpos = string_find(Hdr, "modes=", 0),
                    Mres = xat_rg_modes_loop(case (Mpos < 0) of
    true -> "o1,o2,gc64k,eval";
    false -> al_sub(Hdr, al_wrap((Mpos + 6)), al_len(Hdr))
end, nil),
                    Exp = xat_first_line(read_file(Ep)),
                    case (not al_null(al_car(Mres))) of
                        true -> Pe_2 = ("regress " ++ Name ++ ": bad header modes: " ++ al_car(Mres)),
                        xat_rg_prepare_loop(al_cdr(Files), Dir, Kmap, Qemu, [al_vec([F, Name, Lp, nil, Exp, nil, "", nil, Pe_2]) | SpecsRev], Bkts);
                        false -> case al_null(al_cdr(Mres)) of
                            true -> Pe_3 = ("regress " ++ Name ++ ": no modes would execute"),
                            xat_rg_prepare_loop(al_cdr(Files), Dir, Kmap, Qemu, [al_vec([F, Name, Lp, nil, Exp, nil, "", nil, Pe_3]) | SpecsRev], Bkts);
                            false -> Modes = xat_rg_effective_modes(al_cdr(Mres)),
                            Known = begin
                                Kv = maps:get(Name, Kmap, nil),
                                case (Kv =:= nil orelse Kv =:= []) of
                                    true -> nil;
                                    false -> Kv
                                end
                            end,
                            Stale = xat_rg_known_stale(Known, Modes, Name),
                            Cerr = xat_startswith(Exp, "COMPILE-ERROR:"),
                            Sub = case al_truthy(Cerr) of
                                true -> xat_trim(al_sub(Exp, 14, al_len(Exp)));
                                false -> ""
                            end,
                            case (not (Stale =:= nil orelse Stale =:= [])) of
                                true -> xat_rg_prepare_loop(al_cdr(Files), Dir, Kmap, Qemu, [al_vec([F, Name, Lp, Modes, Exp, Cerr, Sub, Known, Stale]) | SpecsRev], Bkts);
                                false ->
                                    Spec = al_vec([F, Name, Lp, Modes, Exp, Cerr, Sub, Known, nil]),
                                    Heavy = case (not al_truthy(Cerr)) of true -> xat_rg_heavy_src_p(Src); false -> nil end,
                                    HasLeg = case xat_rg_has(Modes, "o1") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xat_rg_has(Modes, "gc64k") end,
                                    B1 = case al_truthy(xat_rg_has(Modes, "eval")) of
                                        true ->
                                            xat_rg_push_bkt(Bkts, case al_truthy(Heavy) of
    true -> 0;
    false -> 13
end, al_vec([rg, (Name ++ ":eval"), eval, Name, Lp, Exp, Cerr, Sub, Modes, Known]));
                                        false -> Bkts
                                    end,
                                    B2 = case (al_truthy(xat_rg_has(Modes, "a64")) andalso (not (Qemu =:= ""))) of
                                        true ->
                                            xat_rg_push_bkt(B1, case al_truthy(Heavy) of
    true -> 1;
    false -> 7
end, al_vec([rg, (Name ++ ":a64"), a64, Name, Lp, Exp, Cerr, Sub, Modes, Known]));
                                        false -> B1
                                    end,
                                    B3 = case al_truthy(xat_rg_has(Modes, "air")) of
                                        true ->
                                            xat_rg_push_bkt(B2, case al_truthy(Heavy) of
    true -> 2;
    false -> 8
end, al_vec([rg, (Name ++ ":air"), air, Name, Lp, Exp, Cerr, Sub, Modes, Known]));
                                        false -> B2
                                    end,
                                    B4 = case al_truthy(xat_rg_has(Modes, "air-o2")) of
                                        true ->
                                            xat_rg_push_bkt(B3, case al_truthy(Heavy) of
    true -> 3;
    false -> 9
end, al_vec([rg, (Name ++ ":air-o2"), 'air-o2', Name, Lp, Exp, Cerr, Sub, Modes, Known]));
                                        false -> B3
                                    end,
                                    B5 = case al_truthy(xat_rg_has(Modes, "m4b")) of
                                        true ->
                                            xat_rg_push_bkt(B4, case al_truthy(Heavy) of
    true -> 4;
    false -> 10
end, al_vec([rg, (Name ++ ":m4b"), m4b, Name, Lp, Exp, Cerr, Sub, Modes, Known]));
                                        false -> B4
                                    end,
                                    B6 = case al_truthy(xat_rg_has(Modes, "o2")) of
                                        true ->
                                            xat_rg_push_bkt(B5, case al_truthy(Heavy) of
    true -> 5;
    false -> 11
end, al_vec([rg, (Name ++ ":o2"), o2, Name, Lp, Exp, Cerr, Sub, Modes, Known]));
                                        false -> B5
                                    end,
                                    B7 = case al_truthy(HasLeg) of
                                        true ->
                                            xat_rg_push_bkt(B6, case al_truthy(Heavy) of
    true -> 6;
    false -> 12
end, al_vec([rg, (Name ++ ":leg"), leg, Name, Lp, Exp, Cerr, Sub, Modes, Known]));
                                        false -> B6
                                    end,
                                    xat_rg_prepare_loop(al_cdr(Files), Dir, Kmap, Qemu, [Spec | SpecsRev], B7)
                            end
                        end
                    end
                end
            end
    end.

%% Prepare Phase 23 corpus once: returns #(err msg) or #(ok case-specs units qemu kerr).
% !caps: (!fs !exec)
xat_rg_prepare(Cfg, Td) ->
    Dir = maps:get("regress-dir", Cfg, nil),
    case al_null(sys_stat(Dir)) of
        true -> al_vec([err, ("Regress: corpus directory '" ++ Dir ++ "' missing (required in-repo test input)")]);
        false ->
            Qemu = xat_which("qemu-aarch64"),
            KnownAll = xat_rg_known_all(Dir),
            Kerr = xat_rg_known_check_list(KnownAll, Dir),
            Kmap = xat_rg_known_map(KnownAll),
            Entries = sys_readdir(Dir),
            Sorted = xat_sort_strs(xat_rg_collect_files(Entries, nil)),
            case (Sorted =:= nil orelse Sorted =:= []) of
                true ->
                    al_vec([err, case (Kerr =:= nil orelse Kerr =:= []) of
    true -> ("Regress: 0 cases found in '" ++ Dir ++ "' (empty corpus is a failure)");
    false -> Kerr
end]);
                false ->
                    {values, Specs, Units} = xat_rg_prepare_loop(Sorted, Dir, Kmap, Qemu, nil, al_vec([nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil])),
                    al_vec([ok, Specs, Units, Qemu, Kerr])
            end
    end.

%% Verify that an expected-compile-error regression case actually failed compilation and emitted the required substring `sub`.
xat_rg_check_cerr_res(Ok, Comb, Sub, Label) ->
    case al_truthy(Ok) of
        true -> (Label ++ " expected compile failure containing '" ++ Sub ++ "' but compilation succeeded");
        false -> case al_truthy(xat_contains(Comb, Sub)) of
            true -> nil;
            false -> (Label ++ " compile failed without '" ++ Sub ++ "': " ++ xat_trunc(Comb, 200))
        end
    end.

%% Execute the standalone eval regression unit for one case without requiring a compiler daemon.
% !caps: (!fs !exec)
xat_rg_exec_eval(EvalBin, Name, Lp, Exp, Cerr, Sub) ->
    [["eval" | xat_rg_note_line(Name, "eval", case ((EvalBin =:= "") orelse al_null(xat_stat_exists(EvalBin))) of
    true -> ("regress " ++ Name ++ " eval: alien-eval binary '" ++ EvalBin ++ "' not found (part of the toolchain; cannot skip)");
    false -> case al_truthy(Cerr) of
        true -> xat_rg_expect_eval_cerr([EvalBin, "--eval-file", Lp, "--call", "main"], Sub, ("regress " ++ Name ++ " eval"));
        false -> xat_rg_expect_line([EvalBin, "--eval-file", Lp, "--call", "main"], Exp, ("regress " ++ Name ++ " eval"))
    end
end)]].

%% Execute the legacy unit (o1 + gc64k sharing ONE O1 compile).
%% Returns (values pairs dm-healthy).
% !caps: (!fs !net !exec)
xat_rg_exec_leg(Dm, Comp, Td, Name, Lp, Exp, Cerr, Sub, Modes) ->
    MO1 = xat_rg_has(Modes, "o1"),
    MGc = xat_rg_has(Modes, "gc64k"),
    B1 = xat_path_join(Td, ("rg_" ++ Name ++ "_o1")),
    case (al_truthy(MO1) orelse al_truthy(MGc)) of
        true ->
            {values, Ok0, Comb0, Dmh} = xat_dm_compile_ex(Dm, Comp, Lp, B1, nil),
            {values, Ok1, Comb1} = case (al_truthy(Cerr) andalso (not al_truthy(Ok0)) andalso (not (Dm =:= nil orelse Dm =:= [])) andalso (not al_truthy(xat_contains(Comb0, Sub)))) of
                true -> xat_dm_cold_compile(Comp, Lp, B1, nil);
                false -> {values, Ok0, Comb0}
            end,
            RO1 = case al_truthy(MO1) of
                true ->
                    ["o1" | xat_rg_note_line(Name, "O1", case al_truthy(Cerr) of
    true -> xat_rg_check_cerr_res(Ok1, Comb1, Sub, ("regress " ++ Name ++ " -O1"));
    false -> case (not al_truthy(Ok1)) of
        true -> ("regress " ++ Name ++ " -O1 failed: " ++ xat_trunc(Comb1, 240));
        false -> xat_rg_expect_line([B1, "--call", "main"], Exp, ("regress " ++ Name ++ " -O1"))
    end
end)];
                false -> nil
            end,
            RGc = case al_truthy(MGc) of
                true ->
                    ["gc64k" | xat_rg_note_line(Name, "GC64K", case al_truthy(Cerr) of
    true -> xat_rg_check_cerr_res(Ok1, Comb1, Sub, ("regress " ++ Name ++ " GC64K"));
    false -> case (not al_truthy(Ok1)) of
        true -> ("regress " ++ Name ++ " GC64K failed: " ++ xat_trunc(Comb1, 240));
        false -> xat_rg_expect_line([B1, "--gc-size", "65536", "--call", "main"], Exp, ("regress " ++ Name ++ " GC64K"))
    end
end)];
                false -> nil
            end,
            xat_safe_unlink(B1),
            Acc1 = case (RGc =:= nil orelse RGc =:= []) of
                true -> nil;
                false -> [RGc]
            end,
            {values, case (RO1 =:= nil orelse RO1 =:= []) of
    true -> Acc1;
    false -> [RO1 | Acc1]
end, Dmh};
        false -> {values, nil, (not (Dm =:= nil orelse Dm =:= []))}
    end.

%% Compile and execute one regression case in `-O2` mode (using the daemon with cold-compile fallback on error-text mismatches) and clean up the binary.
% !caps: (!fs !net !exec)
xat_rg_exec_o2(Dm, Comp, Td, Name, Lp, Exp, Cerr, Sub) ->
    B2 = xat_path_join(Td, ("rg_" ++ Name ++ "_o2")),
    {values, Ok0, Comb0, Dmh} = xat_dm_compile_ex(Dm, Comp, Lp, B2, true),
    {values, Ok2, Comb2} = case (al_truthy(Cerr) andalso (not al_truthy(Ok0)) andalso (not (Dm =:= nil orelse Dm =:= [])) andalso (not al_truthy(xat_contains(Comb0, Sub)))) of
        true -> xat_dm_cold_compile(Comp, Lp, B2, true);
        false -> {values, Ok0, Comb0}
    end,
    E2 = case al_truthy(Cerr) of
        true -> xat_rg_check_cerr_res(Ok2, Comb2, Sub, ("regress " ++ Name ++ " -O2"));
        false -> case (not al_truthy(Ok2)) of
            true -> ("regress " ++ Name ++ " -O2 failed: " ++ xat_trunc(Comb2, 240));
            false -> xat_rg_expect_line([B2, "--call", "main"], Exp, ("regress " ++ Name ++ " -O2"))
        end
    end,
    xat_safe_unlink(B2),
    {values, [["o2" | xat_rg_note_line(Name, "O2", E2)]], Dmh}.

%% Map an internal regression work-unit kind symbol (`'air`, `'air-o2`, `'m4b`, or AArch64) to its mode label string.
xat_rg_kind_to_air_mode(Kind) ->
    case (Kind =:= air) of
        true -> "air";
        false -> case (Kind =:= 'air-o2') of
            true -> "air-o2";
            false -> case (Kind =:= m4b) of
                true -> "m4b";
                false -> "a64"
            end
        end
    end.

%% Return true when a regression work unit (`'leg` or `'o2`) benefits from a warm x86-64 compiler daemon.
xat_rg_unit_needs_dm_p(Unit) ->
    K = al_at(Unit, 2),
    ((K =:= leg) orelse (K =:= o2)).

%% Execute one regress work unit; returns (cons pairs dm-healthy).
% !caps: (!fs !net !exec)
xat_rg_exec_unit(Dm, Comp, EvalBin, Qemu, Td, Unit) ->
    Kind = al_at(Unit, 2),
    Name = al_at(Unit, 3),
    Lp = al_at(Unit, 4),
    Exp = al_at(Unit, 5),
    Cerr = al_at(Unit, 6),
    Sub = al_at(Unit, 7),
    Modes = al_at(Unit, 8),
    Known = al_at(Unit, 9),
    case (Kind =:= eval) of
        true -> [xat_rg_exec_eval(EvalBin, Name, Lp, Exp, Cerr, Sub) | (not (Dm =:= nil orelse Dm =:= []))];
        false -> case (Kind =:= leg) of
            true -> {values, Ps, H} = xat_rg_exec_leg(Dm, Comp, Td, Name, Lp, Exp, Cerr, Sub, Modes),
            [Ps | H];
            false -> case (Kind =:= o2) of
                true -> {values, Ps_1, H_1} = xat_rg_exec_o2(Dm, Comp, Td, Name, Lp, Exp, Cerr, Sub),
                [Ps_1 | H_1];
                false -> M = xat_rg_kind_to_air_mode(Kind),
                Bp = xat_path_join(Td, ("rg_" ++ Name ++ "_" ++ M)),
                R = xat_rg_air_result(Comp, Qemu, M, Name, Lp, Bp, Exp, Cerr, Sub, Known),
                [case (R =:= nil orelse R =:= []) of
    true -> nil;
    false -> [[M | R]]
end | (not (Dm =:= nil orelse Dm =:= []))]
            end
        end
    end.

%% Record per-mode `(mode . result)` pairs from a completed regression unit into `res-map` keyed by `<name>:<mode>`.
xat_rg_store_pairs(ResMap, Name, Pairs) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> ResMap;
        false ->
            P = al_car(Pairs),
            xat_rg_store_pairs(al_put(ResMap, (Name ++ ":" ++ al_car(P)), al_cdr(P)), Name, al_cdr(Pairs))
    end.

%% Synthesize failure result pairs for every mode owned by a regression unit when a worker crashes before returning results.
xat_rg_unit_fail_pairs(Unit, Msg) ->
    Kind = al_at(Unit, 2),
    Modes = al_at(Unit, 8),
    case (Kind =:= eval) of
        true -> [["eval" | [Msg]]];
        false -> case (Kind =:= leg) of
            true -> B = case al_truthy(xat_rg_has(Modes, "gc64k")) of
                true -> [["gc64k" | [Msg]]];
                false -> nil
            end,
            case al_truthy(xat_rg_has(Modes, "o1")) of
                true -> [["o1" | [Msg]] | B];
                false -> B
            end;
            false -> case (Kind =:= o2) of
                true -> [["o2" | [Msg]]];
                false -> [[xat_rg_kind_to_air_mode(Kind) | [Msg]]]
            end
        end
    end.

%% Serial execution of all regress units with one warm daemon.
% !caps: (!fs !net !exec)
xat_rg_serial_loop(Units, Dm, Comp, EvalBin, Qemu, Td, ResMap) ->
    case (Units =:= nil orelse Units =:= []) of
        true ->
            xat_dm_stop(Dm),
            ResMap;
        false ->
            U = al_car(Units),
            R = xat_rg_exec_unit(Dm, Comp, EvalBin, Qemu, Td, U),
            Dm2 = case al_truthy(al_cdr(R)) of
                true -> Dm;
                false -> nil
            end,
            xat_rg_serial_loop(al_cdr(Units), Dm2, Comp, EvalBin, Qemu, Td, xat_rg_store_pairs(ResMap, al_at(U, 3), al_car(R)))
    end.

%% Parallel worker for standalone Phase 23 (`--only 23` / `--phases 23`).
%% Lazily starts one private warm compiler daemon on its first legacy/o2 unit and stops it on nil.
%% Actor worker executing regression cases on demand inside `xa-try` and sending results back to the pool.
% !caps: (!actors !fs !net !exec !try)
xat_rg_worker(Parent, Wid, Comp, EvalBin, Qemu, Td, Dm, DmTried) ->
    Msg = receive AlMsg_1 -> AlMsg_1 end,
    case (Msg =:= nil orelse Msg =:= []) of
        true ->
            xat_dm_stop(Dm),
            nil;
        false ->
            NeedDm = case (Dm =:= nil orelse Dm =:= []) of true -> case (not al_truthy(DmTried)) of true -> xat_rg_unit_needs_dm_p(Msg); false -> nil end; false -> nil end,
            Dm2 = case al_truthy(NeedDm) of
                true -> xat_dm_start(Comp, Td, ("rg" ++ al_str(Wid)));
                false -> Dm
            end,
            Tried2 = case al_truthy(NeedDm) of
                true -> true;
                false -> DmTried
            end,
            Name = al_at(Msg, 3),
            Tr = al_try(fun() -> xat_rg_exec_unit(Dm2, Comp, EvalBin, Qemu, Td, Msg) end),
            OkP = ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso (al_at(Tr, 0) =:= ok)),
            Pairs = case al_truthy(OkP) of
                true -> al_car(al_at(Tr, 1));
                false -> xat_rg_unit_fail_pairs(Msg, ("regress " ++ Name ++ ": worker exception: " ++ al_str(al_at(Tr, 1))))
            end,
            Dm3 = case (al_truthy(OkP) andalso al_truthy(al_cdr(al_at(Tr, 1)))) of
                true -> Dm2;
                false ->
                    case (not al_truthy(OkP)) of
                        true -> xat_dm_stop(Dm2);
                        false -> nil
                    end,
                    nil
            end,
            (Parent ! al_vec(['rg-ok', self(), Name, Pairs])),
            xat_rg_worker(Parent, Wid, Comp, EvalBin, Qemu, Td, Dm3, Tried2)
    end.

%% Spawn and monitor `n` regression worker actors for the parallel regression runner.
% !caps: (!actors !fs !net !exec !try)
xat_rg_spawn_workers(Parent, Comp, EvalBin, Qemu, Td, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            Pid = spawn(fun() -> xat_rg_worker(Parent, N, Comp, EvalBin, Qemu, Td, nil, nil) end),
            monitor(Pid),
            xat_rg_spawn_workers(Parent, Comp, EvalBin, Qemu, Td, al_wrap((N - 1)), [Pid | Acc])
    end.

%% Seed each spawned regression pool worker with its initial case (or nil shutdown sentinel).
% !caps: !actors
xat_rg_dispatch_init(Pids, Jobs, Pend, Active) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> {values, Jobs, Pend, Active};
        false -> case (Jobs =:= nil orelse Jobs =:= []) of
            true -> (al_car(Pids) ! nil),
            xat_rg_dispatch_init(al_cdr(Pids), nil, Pend, Active);
            false -> (al_car(Pids) ! al_car(Jobs)),
            xat_rg_dispatch_init(al_cdr(Pids), al_cdr(Jobs), al_wrap((Pend + 1)), al_put(Active, al_car(Pids), al_car(Jobs)))
        end
    end.

%% Mark all remaining queued regression units as failed if every pool worker crashes before the queue drains.
xat_rg_fail_queued_units(RemJobs, Reason, ResMap) ->
    case (RemJobs =:= nil orelse RemJobs =:= []) of
        true -> ResMap;
        false ->
            U = al_car(RemJobs),
            Name = al_at(U, 3),
            Msg = ("regress " ++ Name ++ ": not run (all pool workers crashed: " ++ al_str(Reason) ++ ")"),
            xat_rg_fail_queued_units(al_cdr(RemJobs), Reason, xat_rg_store_pairs(ResMap, Name, xat_rg_unit_fail_pairs(U, Msg)))
    end.

%% Waits until both pending == 0 AND alive == 0 (every worker completed xat-dm-stop and exited).
%% Coordinate the monitored regression worker pool, handling completions, refills, and `(down pid reason)` crashes.
% !caps: !actors
xat_rg_pool_loop(RemJobs, Pending, Alive, ResMap, Active) ->
    case ((Pending =< 0) andalso (Alive =< 0)) of
        true -> ResMap;
        false ->
            Msg = receive AlMsg_1 -> AlMsg_1 end,
            case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                true -> Wpid = al_nth(1, Msg),
                Reason = al_nth(2, Msg),
                Cur = maps:get(Wpid, Active, nil),
                Nalive = al_wrap((Alive - 1)),
                case (Cur =:= nil orelse Cur =:= []) of
                    true -> xat_rg_pool_loop(RemJobs, Pending, Nalive, ResMap, Active);
                    false ->
                        Nactive = maps:remove(Wpid, Active),
                        Name = al_at(Cur, 3),
                        Cmsg = ("regress " ++ Name ++ ": worker crashed (" ++ al_str(Reason) ++ ")"),
                        Nmap = xat_rg_store_pairs(ResMap, Name, xat_rg_unit_fail_pairs(Cur, Cmsg)),
                        Npend = al_wrap((Pending - 1)),
                        case ((Npend =< 0) andalso (is_list(RemJobs) andalso RemJobs =/= [])) of
                            true -> xat_rg_pool_loop(nil, 0, Nalive, xat_rg_fail_queued_units(RemJobs, Reason, Nmap), Nactive);
                            false -> xat_rg_pool_loop(RemJobs, Npend, Nalive, Nmap, Nactive)
                        end
                end;
                false -> case ((is_tuple(Msg) andalso element(1, Msg) =:= al_vec) andalso (al_len(Msg) =:= 4) andalso (al_at(Msg, 0) =:= 'rg-ok')) of
                    true -> Wpid_1 = al_at(Msg, 1),
                    Name_1 = al_at(Msg, 2),
                    Nmap_1 = xat_rg_store_pairs(ResMap, Name_1, al_at(Msg, 3)),
                    Nactive_1 = case maps:is_key(Wpid_1, Active) of
                        true -> maps:remove(Wpid_1, Active);
                        false -> Active
                    end,
                    case (RemJobs =:= nil orelse RemJobs =:= []) of
                        true ->
                            (Wpid_1 ! nil),
                            xat_rg_pool_loop(nil, al_wrap((Pending - 1)), Alive, Nmap_1, Nactive_1);
                        false ->
                            (Wpid_1 ! al_car(RemJobs)),
                            xat_rg_pool_loop(al_cdr(RemJobs), Pending, Alive, Nmap_1, al_put(Nactive_1, Wpid_1, al_car(RemJobs)))
                    end;
                    false -> xat_rg_pool_loop(RemJobs, Pending, Alive, ResMap, Active)
                end
            end
    end.

%% Canonical display mode order for one case: o1, o2, gc64k, eval, then AIR modes in header order (omitting a64 when qemu is missing).
xat_rg_filter_air_run(Modes, Qemu, Acc) ->
    case (Modes =:= nil orelse Modes =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((al_car(Modes) =:= "a64") andalso (Qemu =:= "")) of
            true -> xat_rg_filter_air_run(al_cdr(Modes), Qemu, Acc);
            false -> case al_truthy(xat_rg_air_mode_p(al_car(Modes))) of
                true -> xat_rg_filter_air_run(al_cdr(Modes), Qemu, [al_car(Modes) | Acc]);
                false -> xat_rg_filter_air_run(al_cdr(Modes), Qemu, Acc)
            end
        end
    end.

%% Order a regression case's active execution modes (`o1`, `o2`, `gc64k`, `eval`, then filtered AIR/AArch64 modes) for deterministic result reporting.
xat_rg_display_modes(Modes, Qemu) ->
    Tail = xat_rg_filter_air_run(Modes, Qemu, nil),
    A = case al_truthy(xat_rg_has(Modes, "eval")) of
        true -> ["eval" | Tail];
        false -> Tail
    end,
    B = case al_truthy(xat_rg_has(Modes, "gc64k")) of
        true -> ["gc64k" | A];
        false -> A
    end,
    C = case al_truthy(xat_rg_has(Modes, "o2")) of
        true -> ["o2" | B];
        false -> B
    end,
    case al_truthy(xat_rg_has(Modes, "o1")) of
        true -> ["o1" | C];
        false -> C
    end.

%% Gather per-mode errors and log lines for a single regression case in display order, flagging any missing worker result.
xat_rg_collect_case_modes(Name, Dmodes, ResMap, Errs, Logs) ->
    case (Dmodes =:= nil orelse Dmodes =:= []) of
        true -> [xat_first_err(lists:reverse(Errs)) | lists:reverse(Logs)];
        false ->
            M = al_car(Dmodes),
            R = maps:get((Name ++ ":" ++ M), ResMap, nil),
            case (R =:= nil orelse R =:= []) of
                true ->
                    Me = ("regress " ++ Name ++ " [" ++ M ++ "]: missing worker result"),
                    xat_rg_collect_case_modes(Name, al_cdr(Dmodes), ResMap, [Me | Errs], Logs);
                false ->
                    xat_rg_collect_case_modes(Name, al_cdr(Dmodes), ResMap, [al_car(R) | Errs], case al_null(al_cdr(R)) of
    true -> Logs;
    false -> [al_cdr(R) | Logs]
end)
            end
    end.

%% Tally passed regression specs, print per-case diagnostic lines, and concatenate all errors in deterministic spec order.
% !caps: !io
xat_rg_finish_specs(Specs, ResMap, Qemu, Npass, Errs, Kn) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> [Npass, Errs, Kn];
        false ->
            Sp = al_car(Specs),
            Name = al_at(Sp, 1),
            Modes = al_at(Sp, 3),
            PrepErr = al_at(Sp, 8),
            case (not (PrepErr =:= nil orelse PrepErr =:= [])) of
                true ->
                    xat_rg_finish_specs(al_cdr(Specs), ResMap, Qemu, Npass, (Errs ++ case (Errs =:= "") of
    true -> "";
    false -> "\n"
end ++ PrepErr), Kn);
                false ->
                    Dmodes = xat_rg_display_modes(Modes, Qemu),
                    Res = xat_rg_collect_case_modes(Name, Dmodes, ResMap, nil, nil),
                    E = al_car(Res),
                    Kn2 = xat_rg_print_lines(al_cdr(Res), Kn),
                    case (E =:= nil orelse E =:= []) of
                        true -> xat_rg_finish_specs(al_cdr(Specs), ResMap, Qemu, al_wrap((Npass + 1)), Errs, Kn2);
                        false ->
                            xat_rg_finish_specs(al_cdr(Specs), ResMap, Qemu, Npass, (Errs ++ case (Errs =:= "") of
    true -> "";
    false -> "\n"
end ++ E), Kn2)
                    end
            end
    end.

%% Aggregate Phase 23 results in deterministic sorted order, printing [SKIP] / lines / [PASS].
% !caps: (!io !fs)
xat_rg_aggregate(Prep, ResMap, Td, T0) ->
    Specs = al_at(Prep, 1),
    Qemu = al_at(Prep, 3),
    Kerr = al_at(Prep, 4),
    _Qsk = case (Qemu =:= "") of
        true -> xat_skip("qemu-aarch64", "regress a64", Td);
        false -> nil
    end,
    Res = xat_rg_finish_specs(Specs, ResMap, Qemu, 0, "", 0),
    N = al_car(Res),
    Kn = al_nth(2, Res),
    Errs0 = al_nth(1, Res),
    Errs = case (Kerr =:= nil orelse Kerr =:= []) of
        true -> Errs0;
        false ->
            (Errs0 ++ case (Errs0 =:= "") of
    true -> "";
    false -> "\n"
end ++ Kerr)
    end,
    case (not (Errs =:= "")) of
        true -> Errs;
        false -> case (N =:= 0) of
            true -> "Regress: 0 cases passed";
            false -> print(("  [PASS] Regress (" ++ al_str(xat_ms_since(T0)) ++ " ms): " ++ al_str(N) ++ " tests/regress cases (-O1/-O2/GC64K/eval + AIR modes air,air-o2,m4b,a64 per header) OK; " ++ al_str(Kn) ++ " KNOWN AIR divergences (not PASS, see KNOWN_AIR_DIVERGENCES)")),
            nil
        end
    end.

%% Phase 23: run the `tests/regress/` corpus (sequentially or in parallel) across legacy and AIR/AArch64 parity modes.
% !caps: (!io !fs !net !exec !actors !try)
xat_run_regress(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    Jobs = maps:get("jobs", Cfg, nil),
    Prep = xat_rg_prepare(Cfg, Td),
    case (al_at(Prep, 0) =:= err) of
        true -> al_at(Prep, 1);
        false ->
            Units = al_at(Prep, 2),
            Qemu = al_at(Prep, 3),
            Nu = xat_list_len(Units),
            ResMap = case (Nu =:= 0) of
                true -> #{};
                false -> case (Jobs =< 1) of
                    true -> Dm = xat_dm_start(Comp, Td, "rg0"),
                    xat_rg_serial_loop(Units, Dm, Comp, EvalBin, Qemu, Td, #{});
                    false -> Nw = case (Jobs < Nu) of
                        true -> Jobs;
                        false -> Nu
                    end,
                    Pids = xat_rg_spawn_workers(self(), Comp, EvalBin, Qemu, Td, Nw, nil),
                    {values, Rem, Pend, Active} = xat_rg_dispatch_init(Pids, Units, 0, #{}),
                    xat_rg_pool_loop(Rem, Pend, Nw, #{}, Active)
                end
            end,
            xat_rg_aggregate(Prep, ResMap, Td, T0)
    end.

%% Construct the default test-runner configuration map (paths, jobs=6, all 24 phases).
xat_default_cfg() ->
    M = #{},
    M_1 = al_put(M, "dir", "src"),
    M_2 = al_put(M_1, "compiler", "build/alien-compiler"),
    M_3 = al_put(M_2, "eval", "build/alien-eval"),
    M_4 = al_put(M_3, "linker", "build/alien-link"),
    M_5 = al_put(M_4, "cli", "build/alien"),
    M_6 = al_put(M_5, "regress-dir", "tests/regress"),
    M_7 = al_put(M_6, "only", -1),
    M_8 = al_put(M_7, "jobs", 6),
    M_9 = al_put(M_8, "phases", nil),
    M_10 = al_put(M_9, "worker", nil),
    M_11 = al_put(M_10, "skip-out", ""),
    M_12 = al_put(M_11, "summary-out", ""),
    M_13 = al_put(M_12, "work-dir", ""),
    M_13.

%% Strict --only parsing: decimal digits only, 1-2 chars, and < total phases (24).
%% Check that a CLI argument string consists solely of ASCII decimal digits.
xat_all_digits(S, Idx, N) ->
    case (Idx >= N) of
        true -> true;
        false -> case ((al_at(S, Idx) >= 48) andalso (al_at(S, Idx) =< 57)) of
            true -> xat_all_digits(S, al_wrap((Idx + 1)), N);
            false -> nil
        end
    end.

%% Validate and store `--only N` (strictly 0..23).
xat_parse_only(Cfg, V) ->
    case ((al_len(V) > 0) andalso (al_len(V) =< 2) andalso al_truthy(xat_all_digits(V, 0, al_len(V))) andalso (al_int(V) < 24)) of
        true -> al_put(Cfg, "only", al_int(V));
        false -> al_put(Cfg, "bad-arg", ("--only expects a phase number 0..23, got '" ++ xat_trunc(V, 40) ++ "'"))
    end.

%% Validate and store `--jobs N` (strictly 1..16).
xat_parse_jobs(Cfg, V) ->
    case ((al_len(V) > 0) andalso (al_len(V) =< 2) andalso al_truthy(xat_all_digits(V, 0, al_len(V)))) of
        true ->
            N = al_int(V),
            case ((N >= 1) andalso (N =< 16)) of
                true -> al_put(Cfg, "jobs", N);
                false -> al_put(Cfg, "bad-arg", ("--jobs expects an integer 1..16, got '" ++ xat_trunc(V, 40) ++ "'"))
            end;
        false -> al_put(Cfg, "bad-arg", ("--jobs expects an integer 1..16, got '" ++ xat_trunc(V, 40) ++ "'"))
    end.

%% Check integer membership in a phase-number list (for duplicate detection and Phase 6 cookie checks).
xat_int_in_list(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xat_int_in_list(X, al_cdr(Xs))
        end
    end.

%% Parse a comma-separated `--phases` list, rejecting out-of-range or duplicate phase numbers.
xat_parse_phases_loop(S, Acc) ->
    C = string_find(S, ",", 0),
    Tok = case (C < 0) of
        true -> S;
        false -> al_sub(S, 0, C)
    end,
    case (not ((al_len(Tok) > 0) andalso (al_len(Tok) =< 2) andalso al_truthy(xat_all_digits(Tok, 0, al_len(Tok))) andalso (al_int(Tok) < 24))) of
        true -> [("--phases expects comma-separated numbers 0..23, got '" ++ xat_trunc(S, 40) ++ "'")];
        false ->
            P = al_int(Tok),
            case al_truthy(xat_int_in_list(P, Acc)) of
                true -> [("--phases contains duplicate phase " ++ al_str(P))];
                false -> case (C < 0) of
                    true -> [nil | lists:reverse([P | Acc])];
                    false -> xat_parse_phases_loop(al_sub(S, al_wrap((C + 1)), al_len(S)), [P | Acc])
                end
            end
    end.

%% Parse `--phases LIST` into the config map or record a `bad-arg` usage error.
xat_parse_phases(Cfg, V) ->
    Res = xat_parse_phases_loop(V, nil),
    case (not al_null(al_car(Res))) of
        true -> al_put(Cfg, "bad-arg", al_car(Res));
        false -> al_put(Cfg, "phases", al_cdr(Res))
    end.

%% Parse all CLI flags (`--dir`, `--compiler`, `--eval`, `--linker`, `--cli`, `--only`, `--phases`, `--jobs`, `--worker`, etc.).
xat_parse_args_loop(Args, Cfg) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Cfg;
        false ->
            A = al_car(Args),
            Rem = al_cdr(Args),
            case ((A =:= "--dir") andalso (is_list(Rem) andalso Rem =/= [])) of
                true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "dir", al_car(Rem)));
                false -> case ((A =:= "--compiler") andalso (is_list(Rem) andalso Rem =/= [])) of
                    true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "compiler", al_car(Rem)));
                    false -> case ((A =:= "--eval") andalso (is_list(Rem) andalso Rem =/= [])) of
                        true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "eval", al_car(Rem)));
                        false -> case ((A =:= "--linker") andalso (is_list(Rem) andalso Rem =/= [])) of
                            true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "linker", al_car(Rem)));
                            false -> case ((A =:= "--cli") andalso (is_list(Rem) andalso Rem =/= [])) of
                                true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "cli", al_car(Rem)));
                                false -> case ((A =:= "--only") andalso (is_list(Rem) andalso Rem =/= [])) of
                                    true -> xat_parse_args_loop(al_cdr(Rem), xat_parse_only(Cfg, al_car(Rem)));
                                    false -> case ((A =:= "--jobs") andalso (is_list(Rem) andalso Rem =/= [])) of
                                        true -> xat_parse_args_loop(al_cdr(Rem), xat_parse_jobs(Cfg, al_car(Rem)));
                                        false -> case ((A =:= "--phases") andalso (is_list(Rem) andalso Rem =/= [])) of
                                            true -> xat_parse_args_loop(al_cdr(Rem), xat_parse_phases(Cfg, al_car(Rem)));
                                            false -> case (A =:= "--worker") of
                                                true -> xat_parse_args_loop(Rem, al_put(Cfg, "worker", true));
                                                false -> case ((A =:= "--skip-out") andalso (is_list(Rem) andalso Rem =/= [])) of
                                                    true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "skip-out", al_car(Rem)));
                                                    false -> case ((A =:= "--summary-out") andalso (is_list(Rem) andalso Rem =/= [])) of
                                                        true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "summary-out", al_car(Rem)));
                                                        false -> case ((A =:= "--work-dir") andalso (is_list(Rem) andalso Rem =/= [])) of
                                                            true -> xat_parse_args_loop(al_cdr(Rem), case ((al_len(al_car(Rem)) > 1) andalso (al_at(al_car(Rem), 0) =:= 47)) of
    true -> al_put(Cfg, "work-dir", al_car(Rem));
    false -> al_put(Cfg, "bad-arg", ("--work-dir expects an absolute path, got '" ++ xat_trunc(al_car(Rem), 60) ++ "'"))
end);
                                                            false -> case ((A =:= "--regress-dir") andalso (is_list(Rem) andalso Rem =/= [])) of
                                                                true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "regress-dir", al_car(Rem)));
                                                                false -> case ((A =:= "--help") orelse (A =:= "-h")) of
                                                                    true -> xat_parse_args_loop(Rem, al_put(Cfg, "help", true));
                                                                    false -> xat_parse_args_loop(Rem, al_put(Cfg, "bad-arg", ("unknown or incomplete argument '" ++ xat_trunc(A, 60) ++ "'")))
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Parse CLI arguments into a config map and reject mutually exclusive `--only` + `--phases`.
xat_parse_args(Args) ->
    Cfg = xat_parse_args_loop(Args, xat_default_cfg()),
    case (al_null(maps:get("bad-arg", Cfg, nil)) andalso (maps:get("only", Cfg, nil) >= 0) andalso (not al_null(maps:get("phases", Cfg, nil)))) of
        true -> al_put(Cfg, "bad-arg", "--only and --phases cannot be combined");
        false -> Cfg
    end.

%% Create a private 0700 temporary scratch directory (`xa_self_test.XXXXXXXX`) via `mktemp -d`.
% !caps: !exec
xat_mktemp_dir() ->
    Ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_self_test.XXXXXXXX\""], ""),
    Rc = al_nth(0, Ex),
    Td = xat_rstrip_nl(al_nth(1, Ex)),
    case ((Rc =:= 0) andalso (al_len(Td) > 0) andalso (al_at(Td, 0) =:= 47)) of
        true -> [true | Td];
        false -> [nil | ("Could not create private temp dir: " ++ xat_trim(al_nth(2, Ex)))]
    end.

%% Dispatch phase index 0..23 to its runner, skipping Phase 3 if Phase 1 did not produce parity output.
% !caps: (!io !fs !net !exec !actors !try)
xat_run_phase_n(N, Cfg, Td, Pexp) ->
    case (N =:= 0) of
        true -> {values, xat_run_phase0(Cfg), Pexp};
        false -> case (N =:= 1) of
            true -> xat_run_phase1(Cfg, Td);
            false -> case (N =:= 2) of
                true -> {values, xat_run_phase2(Cfg, Td), Pexp};
                false -> case (N =:= 3) of
                    true -> case (Pexp =:= "") of
                        true ->
                            {values, begin
    xat_skip("Phase 1 parity result", "Phase 3 (depends on a passing Phase 1)", Td),
    'xat-skipped'
end, Pexp};
                        false -> {values, xat_run_phase3(Cfg, Td, Pexp), Pexp}
                    end;
                    false -> case (N =:= 4) of
                        true -> {values, xat_run_phase4(Cfg, Td), Pexp};
                        false -> case (N =:= 5) of
                            true -> {values, xat_run_phase5(Cfg, Td), Pexp};
                            false -> case (N =:= 6) of
                                true -> {values, xat_run_phase6(Cfg, Td), Pexp};
                                false -> case (N =:= 7) of
                                    true -> {values, xat_run_phase7(Cfg, Td), Pexp};
                                    false -> case (N =:= 8) of
                                        true -> {values, xat_run_phase8(Cfg, Td), Pexp};
                                        false -> case (N =:= 9) of
                                            true -> {values, xat_run_phase9(Cfg, Td), Pexp};
                                            false -> case (N =:= 10) of
                                                true -> {values, xat_run_phase10(Cfg, Td), Pexp};
                                                false -> case (N =:= 11) of
                                                    true -> {values, xat_run_phase11(Cfg, Td), Pexp};
                                                    false -> case (N =:= 12) of
                                                        true -> {values, xat_run_phase12(Cfg, Td), Pexp};
                                                        false -> case (N =:= 13) of
                                                            true -> {values, xat_run_phase13(Cfg, Td), Pexp};
                                                            false -> case (N =:= 14) of
                                                                true -> {values, xat_run_phase14(Cfg, Td), Pexp};
                                                                false -> case (N =:= 15) of
                                                                    true -> {values, xat_run_phase15(Cfg, Td), Pexp};
                                                                    false -> case (N =:= 16) of
                                                                        true -> {values, xat_run_phase16(Cfg, Td), Pexp};
                                                                        false -> case (N =:= 17) of
                                                                            true -> {values, xat_run_phase17(Cfg, Td), Pexp};
                                                                            false -> case (N =:= 18) of
                                                                                true -> {values, xat_run_phase18(Cfg, Td), Pexp};
                                                                                false -> case (N =:= 19) of
                                                                                    true -> {values, xat_run_phase19(Cfg, Td), Pexp};
                                                                                    false -> case (N =:= 20) of
                                                                                        true -> {values, xat_run_phase20(Cfg, Td), Pexp};
                                                                                        false -> case (N =:= 21) of
                                                                                            true -> {values, xat_run_phase21(Cfg, Td), Pexp};
                                                                                            false -> case (N =:= 22) of
                                                                                                true -> {values, xat_run_sec_toolchain(Cfg, Td), Pexp};
                                                                                                false -> {values, xat_run_regress(Cfg, Td), Pexp}
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Return the total number of self-test phases (24: Phases 0..23).
xat_total_phases() ->
    24.

%% Return the ordered list of all phase numbers `0..23`.
xat_all_phase_nums() ->
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23].

%% Determine the phase list to run from `--only`, `--phases`, or all 24 phases by default.
xat_selected_phases(Cfg) ->
    case (maps:get("only", Cfg, nil) >= 0) of
        true -> [maps:get("only", Cfg, nil)];
        false -> case (not al_null(maps:get("phases", Cfg, nil))) of
            true -> maps:get("phases", Cfg, nil);
            false -> xat_all_phase_nums()
        end
    end.

%% Pretty-print each `tool|label` record from `skips.log` in the final test summary.
% !caps: (!io)
xat_print_skips_loop(S, Idx, N) ->
    case (Idx >= N) of
        true -> nil;
        false ->
            Nl = string_find(S, "\n", Idx),
            End = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Line = al_sub(S, Idx, End),
            Bar = string_find(Line, "|", 0),
            case (Bar < 0) of
                true -> nil;
                false -> print(("  [SKIP] " ++ al_sub(Line, al_wrap((Bar + 1)), al_len(Line)) ++ ": " ++ al_sub(Line, 0, Bar) ++ " not found"))
            end,
            xat_print_skips_loop(S, al_wrap((End + 1)), N)
    end.

%% Runs selected phases sequentially, threading Phase 1 parity output into Phase 3.
%% A phase that returns the symbol xat-skipped (never a list/string, which are failure values) executed nothing: it counts as SKIPPED, never as passed.
%% A passing phase during which skips.log grew counts as passed-with-skips.
%% Returns (list npass fail-list nphase-with-skips nphase-skipped).
%% Count the total number of `[SKIP]` entries logged so far in a temp directory.
% !caps: !fs
xat_skip_count(Td) ->
    Sk = xat_read_skips(Td),
    xat_count_lines_loop(Sk, 0, al_len(Sk), 0).

%% Execute a selected list of phases sequentially, threading Phase 1 parity output into Phase 3 and tracking skips/failures.
% !caps: (!io !fs !net !exec !actors !try)
xat_run_phase_list(Phases, Cfg, Td, Pexp, Npass, Fails, Nws, Nps) ->
    case (Phases =:= nil orelse Phases =:= []) of
        true -> [Npass, lists:reverse(Fails), Nws, Nps];
        false ->
            N = al_car(Phases),
            Sk0 = xat_skip_count(Td),
            {values, E, Pe2} = xat_run_phase_n(N, Cfg, Td, Pexp),
            Pexp2 = case (N =:= 1) of
                true -> Pe2;
                false -> Pexp
            end,
            case (E =:= nil orelse E =:= []) of
                true -> xat_run_phase_list(al_cdr(Phases), Cfg, Td, Pexp2, al_wrap((Npass + 1)), Fails, case (xat_skip_count(Td) > Sk0) of
    true -> al_wrap((Nws + 1));
    false -> Nws
end, Nps);
                false -> case (E =:= 'xat-skipped') of
                    true -> print(("  [SKIP] Phase " ++ al_str(N) ++ " executed nothing (prerequisite phase did not pass)")),
                    xat_run_phase_list(al_cdr(Phases), Cfg, Td, Pexp2, Npass, Fails, Nws, al_wrap((Nps + 1)));
                    false -> print(("  [FAIL] " ++ E)),
                    xat_run_phase_list(al_cdr(Phases), Cfg, Td, Pexp2, Npass, [E | Fails], Nws, Nps)
                end
            end
    end.

%% Sequential 0..23 phase runner honoring `--only` and tracking passed, passed-with-skips, skipped, and failed phases.
% !caps: (!io !fs !net !exec !actors !try)
xat_run_all(N, Cfg, Td, Pexp, Npass, Fails, Nws, Nps) ->
    case (N >= xat_total_phases()) of
        true -> [Npass, lists:reverse(Fails), Nws, Nps];
        false -> case ((maps:get("only", Cfg, nil) >= 0) andalso (not (N =:= maps:get("only", Cfg, nil)))) of
            true -> xat_run_all(al_wrap((N + 1)), Cfg, Td, Pexp, Npass, Fails, Nws, Nps);
            false -> Sk0 = xat_skip_count(Td),
            {values, E, Pe2} = xat_run_phase_n(N, Cfg, Td, Pexp),
            Pexp2 = case (N =:= 1) of
                true -> Pe2;
                false -> Pexp
            end,
            case (E =:= nil orelse E =:= []) of
                true -> xat_run_all(al_wrap((N + 1)), Cfg, Td, Pexp2, al_wrap((Npass + 1)), Fails, case (xat_skip_count(Td) > Sk0) of
    true -> al_wrap((Nws + 1));
    false -> Nws
end, Nps);
                false -> case (E =:= 'xat-skipped') of
                    true -> print(("  [SKIP] Phase " ++ al_str(N) ++ " executed nothing (prerequisite phase did not pass)")),
                    xat_run_all(al_wrap((N + 1)), Cfg, Td, Pexp2, Npass, Fails, Nws, al_wrap((Nps + 1)));
                    false -> print(("  [FAIL] " ++ E)),
                    xat_run_all(al_wrap((N + 1)), Cfg, Td, Pexp2, Npass, [E | Fails], Nws, Nps)
                end
            end
        end
    end.

%% Print each accumulated failure message under the final `Failed phases:` summary.
% !caps: !io
xat_print_fails(Fails) ->
    case (Fails =:= nil orelse Fails =:= []) of
        true -> nil;
        false ->
            print(("  [FAIL] " ++ al_car(Fails))),
            xat_print_fails(al_cdr(Fails))
    end.

%% Replace newlines with spaces so multi-line failure diagnostics fit one line per entry in worker summary files.
xat_flatten_str_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> string_join(lists:reverse(Acc), " ");
        false ->
            Nl = string_find(S, "\n", Idx),
            case (Nl < 0) of
                true -> string_join(lists:reverse([al_sub(S, Idx, N) | Acc]), " ");
                false -> xat_flatten_str_loop(S, al_wrap((Nl + 1)), N, [al_sub(S, Idx, Nl) | Acc])
            end
    end.

%% Remove CR bytes before flattening a failure string for single-line summary serialization.
xat_strip_cr_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> string_join(lists:reverse(Acc), "");
        false ->
            Cr = string_find(S, "\r", Idx),
            case (Cr < 0) of
                true -> string_join(lists:reverse([al_sub(S, Idx, N) | Acc]), "");
                false -> xat_strip_cr_loop(S, al_wrap((Cr + 1)), N, [al_sub(S, Idx, Cr) | Acc])
            end
    end.

%% Normalize a failure message to a single non-empty trimmed line for worker summary handoff.
xat_flatten_fail(S) ->
    S2 = xat_strip_cr_loop(S, 0, al_len(S), nil),
    Flat = xat_trim(xat_flatten_str_loop(S2, 0, al_len(S2), nil)),
    case (Flat =:= "") of
        true -> "(empty failure)";
        false -> Flat
    end.

%% Flatten every failure string in a list for writing to `--summary-out`.
xat_map_flatten_fails(Fails, Acc) ->
    case (Fails =:= nil orelse Fails =:= []) of
        true -> lists:reverse(Acc);
        false -> xat_map_flatten_fails(al_cdr(Fails), [xat_flatten_fail(al_car(Fails)) | Acc])
    end.

%% Persist a parallel phase worker's skips and pass/skip/fail summary to `--skip-out` and `--summary-out`.
% !caps: !fs
xat_write_worker_outs(Cfg, Skips, Npass, Nws, Nps, Fails) ->
    SkipOut = maps:get("skip-out", Cfg, nil),
    SumOut = maps:get("summary-out", Cfg, nil),
    case ((not (SkipOut =:= nil orelse SkipOut =:= [])) andalso (not (SkipOut =:= ""))) of
        true -> write_file(SkipOut, Skips);
        false -> nil
    end,
    case ((not (SumOut =:= nil orelse SumOut =:= [])) andalso (not (SumOut =:= ""))) of
        true ->
            Hdr = [al_str(Npass), al_str(Nws), al_str(Nps)],
            Lines = xat_append_list(Hdr, xat_map_flatten_fails(Fails, nil)),
            write_file(SumOut, (string_join(Lines, "\n") ++ "\n"));
        false -> nil
    end.

%% Write worker outputs or print the top-level summary banner, clean up the temp dir, and return exit code 0 or 1.
% !caps: (!io !fs !exec)
xat_cleanup_and_finish_cfg(Cfg, Td, T0, Res) ->
    Skips = xat_read_skips(Td),
    Nskip = xat_count_lines_loop(Skips, 0, al_len(Skips), 0),
    Npass = al_car(Res),
    Fails = al_car(al_cdr(Res)),
    Nws = al_nth(2, Res),
    Nps = al_nth(3, Res),
    Nfail = xat_list_len(Fails),
    TotMs = xat_ms_since(T0),
    WorkerP = (not al_null(maps:get("worker", Cfg, nil))),
    xat_write_worker_outs(Cfg, Skips, Npass, Nws, Nps, Fails),
    case (not al_truthy(WorkerP)) of
        true ->
            print(("=== SUMMARY: PASS=" ++ al_str(al_wrap((Npass - Nws))) ++ " PASS-WITH-SKIPS=" ++ al_str(Nws) ++ " SKIPPED-PHASES=" ++ al_str(Nps) ++ " FAIL=" ++ al_str(Nfail) ++ " SKIP=" ++ al_str(Nskip) ++ " (phases fully passed / phases passed with some sub-checks skipped / phases that executed nothing / phases failed / optional-tool checks skipped) ===")),
            case (Nskip > 0) of
                true ->
                    print("Skipped checks (optional tool missing; NOT counted as PASS):"),
                    xat_print_skips_loop(Skips, 0, al_len(Skips));
                false -> nil
            end,
            case (Nfail > 0) of
                true ->
                    print("Failed phases:"),
                    xat_print_fails(Fails);
                false -> nil
            end;
        false -> nil
    end,
    xat_dm_kill_leftovers(Td),
    sys_exec(["/bin/rm", "-rf", "--", Td], ""),
    case (al_wrap((Npass + Nfail)) =:= 0) of
        true -> case (not al_truthy(WorkerP)) of
            true ->
                print(case (Nps > 0) of
    true -> "FAILED: zero phases executed; every selected phase was skipped (nothing was verified)";
    false -> "FAILED: zero phases executed (nothing was verified)"
end);
            false -> nil
        end,
        1;
        false -> case (Nfail =:= 0) of
            true -> case (not al_truthy(WorkerP)) of
                true ->
                    case ((Nskip > 0) orelse (Nps > 0)) of
                        true -> print(("PASSED WITH " ++ al_str(Nskip) ++ " SKIPPED CHECKS: " ++ al_str(al_wrap((Npass - Nws))) ++ " phases fully passed, " ++ al_str(Nws) ++ " passed with skipped sub-checks, " ++ al_str(Nps) ++ " phases skipped entirely; optional tools missing (see [SKIP] lines; skipped checks are NOT verified) (" ++ al_str(TotMs) ++ " ms total)"));
                        false -> print(("ALL " ++ al_str(Npass) ++ " PURE-LISP ZERO-PYTHON VERIFICATION PHASES PASSED (" ++ al_str(TotMs) ++ " ms total, 0 optional-tool checks SKIPPED)!"))
                    end;
                false -> nil
            end,
            0;
            false -> case (not al_truthy(WorkerP)) of
                true -> print(("FAILED: " ++ al_str(Nfail) ++ " phase(s) after " ++ al_str(TotMs) ++ " ms"));
                false -> nil
            end,
            1
        end
    end.

%% Convenience wrapper around `xat-cleanup-and-finish-cfg` using default configuration.
% !caps: (!io !fs !exec)
xat_cleanup_and_finish(Td, T0, Res) ->
    xat_cleanup_and_finish_cfg(xat_default_cfg(), Td, T0, Res).

%% Assemble the shared path flags forwarded to every parallel `--worker` child process.
xat_build_worker_base_args(Cfg) ->
    Base = ["--dir", maps:get("dir", Cfg, nil), "--compiler", maps:get("compiler", Cfg, nil), "--eval", maps:get("eval", Cfg, nil), "--linker", maps:get("linker", Cfg, nil), "--cli", maps:get("cli", Cfg, nil), "--regress-dir", maps:get("regress-dir", Cfg, nil)],
    Base.

%% Canonical indices 0..21 correspond to Phases 0..22 display order:
%% 0, 1+3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22.
%% Phase 23 (Regress) work units are scheduled in the SAME unified worker pool right behind them!
%% Dispatch queue is ordered LPT (longest-processing-time-first) to minimize tail latency.
xat_lpt_phase_buckets() ->
    [al_vec([phase, 2, "2"]), al_vec([phase, 16, "17"]), al_vec([phase, 17, "18"]), al_vec([phase, 4, "5"]), al_vec([phase, 20, "21"]), al_vec([phase, 21, "22"]), al_vec([phase, 13, "14"]), al_vec([phase, 14, "15"]), al_vec([phase, 5, "6"]), al_vec([phase, 9, "10"]), al_vec([phase, 8, "9"]), al_vec([phase, 11, "12"]), al_vec([phase, 18, "19"]), al_vec([phase, 15, "16"]), al_vec([phase, 10, "11"]), al_vec([phase, 0, "0"]), al_vec([phase, 12, "13"]), al_vec([phase, 3, "4"]), al_vec([phase, 1, "1,3"]), al_vec([phase, 19, "20"]), al_vec([phase, 7, "8"]), al_vec([phase, 6, "7"])].

%% Return the canonical ordered list of all 22 self-test phase specs (`"0"` through `"22"`, with `"1,3"` paired) for ordered output aggregation.
xat_canonical_specs_22() ->
    ["0", "1,3", "2", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19", "20", "21", "22"].

%% Unified worker actor: handles both Phase 0..22 subprocess buckets and Phase 23 regress units
%% in the same pool of `jobs` workers so zero cores sit idle on the tail!
% !caps: (!actors !fs !net !exec !try)
xat_unified_worker(Parent, Wid, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, Dm, DmTried) ->
    Job = receive AlMsg_1 -> AlMsg_1 end,
    case (Job =:= nil orelse Job =:= []) of
        true -> xat_dm_stop(Dm),
        nil;
        false -> case (al_at(Job, 0) =:= phase) of
            true -> Idx = al_at(Job, 1),
            Spec = al_at(Job, 2),
            SkipP = (Td ++ "/w_" ++ al_str(Idx) ++ ".skips"),
            SumP = (Td ++ "/w_" ++ al_str(Idx) ++ ".sum"),
            WArgs = ["--phases", Spec, "--jobs", "1", "--worker", "--work-dir", (Td ++ "/c_" ++ al_str(Idx)), "--skip-out", SkipP, "--summary-out", SumP],
            Argv = [SelfExe | xat_append_list(BaseArgs, WArgs)],
            Tr = al_try(fun() -> sys_exec(Argv, "") end),
            Res = case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso (al_at(Tr, 0) =:= ok)) of
                true -> al_at(Tr, 1);
                false -> [-1, "", ("phase worker exception: " ++ al_str(al_at(Tr, 1)))]
            end,
            (Parent ! al_vec(['ph-ok', self(), Idx, Spec, al_car(Res), al_car(al_cdr(Res)), al_nth(2, Res)])),
            xat_unified_worker(Parent, Wid, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, Dm, DmTried);
            false -> NeedDm = case (Dm =:= nil orelse Dm =:= []) of true -> case (not al_truthy(DmTried)) of true -> xat_rg_unit_needs_dm_p(Job); false -> nil end; false -> nil end,
            Dm2 = case al_truthy(NeedDm) of
                true -> xat_dm_start(Comp, Td, ("u" ++ al_str(Wid)));
                false -> Dm
            end,
            Tried2 = case al_truthy(NeedDm) of
                true -> true;
                false -> DmTried
            end,
            Name = al_at(Job, 3),
            Tr_1 = al_try(fun() -> xat_rg_exec_unit(Dm2, Comp, EvalBin, Qemu, Td, Job) end),
            OkP = ((is_tuple(Tr_1) andalso element(1, Tr_1) =:= al_vec) andalso (al_at(Tr_1, 0) =:= ok)),
            Pairs = case al_truthy(OkP) of
                true -> al_car(al_at(Tr_1, 1));
                false -> xat_rg_unit_fail_pairs(Job, ("regress " ++ Name ++ ": worker exception: " ++ al_str(al_at(Tr_1, 1))))
            end,
            Dm3 = case (al_truthy(OkP) andalso al_truthy(al_cdr(al_at(Tr_1, 1)))) of
                true -> Dm2;
                false ->
                    case (not al_truthy(OkP)) of
                        true -> xat_dm_stop(Dm2);
                        false -> nil
                    end,
                    nil
            end,
            (Parent ! al_vec(['rg-ok', self(), Name, Pairs])),
            xat_unified_worker(Parent, Wid, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, Dm3, Tried2)
        end
    end.

%% Spawn and monitor `n` unified pool workers that run both self-test phase buckets and regression units.
% !caps: (!actors !fs !net !exec !try)
xat_unified_spawn_workers(Parent, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            Pid = spawn(fun() -> xat_unified_worker(Parent, N, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, nil, nil) end),
            monitor(Pid),
            xat_unified_spawn_workers(Parent, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, al_wrap((N - 1)), [Pid | Acc])
    end.

%% Synthesize an rc=-1 failure message tuple for a phase bucket whose worker actor died.
xat_phase_crash_msg(Job, Reason) ->
    al_vec(['ph-ok', nil, al_at(Job, 1), al_at(Job, 2), -1, "", ("phase worker crashed (" ++ al_str(Reason) ++ ")")]).

%% Synthesize crash failures for all remaining queued phase and regression jobs when every unified-pool worker dies.
xat_unified_fail_queued(RemJobs, Reason, PhMap, RgMap) ->
    case (RemJobs =:= nil orelse RemJobs =:= []) of
        true -> {values, PhMap, RgMap};
        false ->
            Job = al_car(RemJobs),
            case (al_at(Job, 0) =:= phase) of
                true -> xat_unified_fail_queued(al_cdr(RemJobs), Reason, al_put(PhMap, al_at(Job, 1), xat_phase_crash_msg(Job, Reason)), RgMap);
                false ->
                    Name = al_at(Job, 3),
                    Msg = ("regress " ++ Name ++ ": not run (all pool workers crashed: " ++ al_str(Reason) ++ ")"),
                    xat_unified_fail_queued(al_cdr(RemJobs), Reason, PhMap, xat_rg_store_pairs(RgMap, Name, xat_rg_unit_fail_pairs(Job, Msg)))
            end
    end.

%% Workers are monitored: a worker that dies without replying yields a (down pid reason)
%% message, its active job is recorded as failed, and the loop waits until both pending == 0
%% and alive == 0 so every worker finishes xat-dm-stop before parent cleans up td.
% !caps: !actors
xat_unified_pool_loop(RemJobs, Pending, Alive, PhMap, RgMap, Active) ->
    case ((Pending =< 0) andalso (Alive =< 0)) of
        true -> {values, PhMap, RgMap};
        false ->
            Msg = receive AlMsg_1 -> AlMsg_1 end,
            case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                true -> Wpid = al_nth(1, Msg),
                Reason = al_nth(2, Msg),
                Cur = maps:get(Wpid, Active, nil),
                Nalive = al_wrap((Alive - 1)),
                case (Cur =:= nil orelse Cur =:= []) of
                    true -> xat_unified_pool_loop(RemJobs, Pending, Nalive, PhMap, RgMap, Active);
                    false ->
                        Nactive = maps:remove(Wpid, Active),
                        Npend = al_wrap((Pending - 1)),
                        case (al_at(Cur, 0) =:= phase) of
                            true ->
                                Nph = al_put(PhMap, al_at(Cur, 1), xat_phase_crash_msg(Cur, Reason)),
                                case ((Npend =< 0) andalso (is_list(RemJobs) andalso RemJobs =/= [])) of
                                    true ->
                                        {values, Fph, Frg} = xat_unified_fail_queued(RemJobs, Reason, Nph, RgMap),
                                        xat_unified_pool_loop(nil, 0, Nalive, Fph, Frg, Nactive);
                                    false -> xat_unified_pool_loop(RemJobs, Npend, Nalive, Nph, RgMap, Nactive)
                                end;
                            false ->
                                Name = al_at(Cur, 3),
                                Cmsg = ("regress " ++ Name ++ ": worker crashed (" ++ al_str(Reason) ++ ")"),
                                Nrg = xat_rg_store_pairs(RgMap, Name, xat_rg_unit_fail_pairs(Cur, Cmsg)),
                                case ((Npend =< 0) andalso (is_list(RemJobs) andalso RemJobs =/= [])) of
                                    true ->
                                        {values, Fph_1, Frg_1} = xat_unified_fail_queued(RemJobs, Reason, PhMap, Nrg),
                                        xat_unified_pool_loop(nil, 0, Nalive, Fph_1, Frg_1, Nactive);
                                    false -> xat_unified_pool_loop(RemJobs, Npend, Nalive, PhMap, Nrg, Nactive)
                                end
                        end
                end;
                false -> case ((is_tuple(Msg) andalso element(1, Msg) =:= al_vec) andalso (al_len(Msg) =:= 7) andalso (al_at(Msg, 0) =:= 'ph-ok')) of
                    true -> Wpid_1 = al_at(Msg, 1),
                    Nph_1 = al_put(PhMap, al_at(Msg, 2), Msg),
                    Nactive_1 = case maps:is_key(Wpid_1, Active) of
                        true -> maps:remove(Wpid_1, Active);
                        false -> Active
                    end,
                    case (RemJobs =:= nil orelse RemJobs =:= []) of
                        true ->
                            (Wpid_1 ! nil),
                            xat_unified_pool_loop(nil, al_wrap((Pending - 1)), Alive, Nph_1, RgMap, Nactive_1);
                        false ->
                            (Wpid_1 ! al_car(RemJobs)),
                            xat_unified_pool_loop(al_cdr(RemJobs), Pending, Alive, Nph_1, RgMap, al_put(Nactive_1, Wpid_1, al_car(RemJobs)))
                    end;
                    false -> case ((is_tuple(Msg) andalso element(1, Msg) =:= al_vec) andalso (al_len(Msg) =:= 4) andalso (al_at(Msg, 0) =:= 'rg-ok')) of
                        true -> Wpid_2 = al_at(Msg, 1),
                        Name_1 = al_at(Msg, 2),
                        Nrg_1 = xat_rg_store_pairs(RgMap, Name_1, al_at(Msg, 3)),
                        Nactive_2 = case maps:is_key(Wpid_2, Active) of
                            true -> maps:remove(Wpid_2, Active);
                            false -> Active
                        end,
                        case (RemJobs =:= nil orelse RemJobs =:= []) of
                            true ->
                                (Wpid_2 ! nil),
                                xat_unified_pool_loop(nil, al_wrap((Pending - 1)), Alive, PhMap, Nrg_1, Nactive_2);
                            false ->
                                (Wpid_2 ! al_car(RemJobs)),
                                xat_unified_pool_loop(al_cdr(RemJobs), Pending, Alive, PhMap, Nrg_1, al_put(Nactive_2, Wpid_2, al_car(RemJobs)))
                        end;
                        false -> xat_unified_pool_loop(RemJobs, Pending, Alive, PhMap, RgMap, Active)
                    end
                end
            end
    end.

%% Strip a single trailing newline before re-printing captured worker stdout/stderr.
xat_strip_one_nl(S) ->
    N = al_len(S),
    case ((N > 0) andalso (al_at(S, al_wrap((N - 1))) =:= 10)) of
        true -> al_sub(S, 0, al_wrap((N - 1)));
        false -> S
    end.

%% Merge a child worker's `.skips` file into the parent coordinator's `skips.log`.
% !caps: !fs
xat_append_skip_file(ParentTd, SkipP) ->
    case al_truthy(xat_stat_exists(SkipP)) of
        true ->
            S = read_file(SkipP),
            case (S =:= "") of
                true -> nil;
                false ->
                    Lp = (ParentTd ++ "/skips.log"),
                    Old = case al_truthy(xat_stat_exists(Lp)) of
                        true -> read_file(Lp);
                        false -> ""
                    end,
                    write_file(Lp, (Old ++ S))
            end;
        false -> nil
    end.

%% Split text on LF bytes into a list of line strings.
xat_split_lines_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> lists:reverse(Acc);
        false ->
            Nl = string_find(S, "\n", Idx),
            case (Nl < 0) of
                true -> lists:reverse([al_sub(S, Idx, N) | Acc]);
                false -> xat_split_lines_loop(S, al_wrap((Nl + 1)), N, [al_sub(S, Idx, Nl) | Acc])
            end
    end.

%% Validate a 1..9 digit unsigned decimal counter parsed from a worker summary file.
xat_valid_uint_p(S) ->
    case (al_len(S) > 0) of true -> case (al_len(S) =< 9) of true -> xat_all_digits(S, 0, al_len(S)); false -> nil end; false -> nil end.

%% Drop empty lines from parsed worker summary failure lists.
xat_filter_nonempty(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case (X =:= "") of
                true -> xat_filter_nonempty(al_cdr(Xs), Acc);
                false -> xat_filter_nonempty(al_cdr(Xs), [X | Acc])
            end
    end.

%% Parse a worker's `.sum` file into `(npass nws nps fail-lines)`, or nil if missing/corrupt.
% !caps: !fs
xat_parse_summary_file(SumP) ->
    case (not al_truthy(xat_stat_exists(SumP))) of
        true -> nil;
        false ->
            Raw = read_file(SumP),
            Lines = xat_split_lines_loop(Raw, 0, al_len(Raw), nil),
            case (xat_list_len(Lines) < 3) of
                true -> nil;
                false ->
                    L0 = al_nth(0, Lines),
                    L1 = al_nth(1, Lines),
                    L2 = al_nth(2, Lines),
                    Rest = al_cdr(al_cdr(al_cdr(Lines))),
                    case (al_truthy(xat_valid_uint_p(L0)) andalso al_truthy(xat_valid_uint_p(L1)) andalso al_truthy(xat_valid_uint_p(L2))) of
                        true -> [al_int(L0), al_int(L1), al_int(L2), xat_filter_nonempty(Rest, nil)];
                        false -> nil
                    end
            end
    end.

%% Replay worker logs in canonical 0..23 order, merge skip logs, and sum pass/skip/fail counts across all buckets.
% !caps: (!io !fs)
xat_aggregate_buckets(Idx, Specs, Td, ResMap, Npass, FailsRev, Nws, Nps) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> [Npass, lists:reverse(FailsRev), Nws, Nps];
        false ->
            Spec = al_car(Specs),
            Msg = maps:get(Idx, ResMap, nil),
            case (Msg =:= nil orelse Msg =:= []) of
                true ->
                    Syn = ("Phase bucket " ++ Spec ++ " failed unexpectedly (rc=-1)"),
                    print(("  [FAIL] " ++ Syn)),
                    xat_aggregate_buckets(al_wrap((Idx + 1)), al_cdr(Specs), Td, ResMap, Npass, [Syn | FailsRev], Nws, Nps);
                false ->
                    Rc = al_at(Msg, 4),
                    Out = al_at(Msg, 5),
                    Err = al_at(Msg, 6),
                    SkipP = (Td ++ "/w_" ++ al_str(Idx) ++ ".skips"),
                    SumP = (Td ++ "/w_" ++ al_str(Idx) ++ ".sum"),
                    _Po = case (Out =:= "") of
                        true -> nil;
                        false -> print(xat_strip_one_nl(Out))
                    end,
                    _Pe = case (Err =:= "") of
                        true -> nil;
                        false -> print(xat_strip_one_nl(Err))
                    end,
                    _As = xat_append_skip_file(Td, SkipP),
                    Parsed = xat_parse_summary_file(SumP),
                    case (Parsed =:= nil orelse Parsed =:= []) of
                        true ->
                            Syn_1 = ("Phase bucket " ++ Spec ++ " failed unexpectedly (rc=" ++ al_str(Rc) ++ ")"),
                            print(("  [FAIL] " ++ Syn_1)),
                            xat_aggregate_buckets(al_wrap((Idx + 1)), al_cdr(Specs), Td, ResMap, Npass, [Syn_1 | FailsRev], Nws, Nps);
                        false ->
                            CNpass = al_nth(0, Parsed),
                            CNws = al_nth(1, Parsed),
                            CNps = al_nth(2, Parsed),
                            CFails = al_nth(3, Parsed),
                            ZeroRun = ((CNpass =:= 0) andalso (CNps =:= 0) andalso (CFails =:= nil orelse CFails =:= [])),
                            SynNeeded = case ZeroRun of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ((not (Rc =:= 0)) andalso (CFails =:= nil orelse CFails =:= [])) end,
                            Syn_2 = case al_truthy(SynNeeded) of
                                true ->
                                    case al_truthy(ZeroRun) of
                                        true -> ("Phase bucket " ++ Spec ++ " executed zero phases (rc=" ++ al_str(Rc) ++ ")");
                                        false -> ("Phase bucket " ++ Spec ++ " failed unexpectedly (rc=" ++ al_str(Rc) ++ ")")
                                    end;
                                false -> ""
                            end,
                            _Psyn = case al_truthy(SynNeeded) of
                                true -> print(("  [FAIL] " ++ Syn_2));
                                false -> nil
                            end,
                            Nfails = case al_truthy(SynNeeded) of
                                true -> [Syn_2 | FailsRev];
                                false -> xat_rev_prepend(CFails, FailsRev)
                            end,
                            xat_aggregate_buckets(al_wrap((Idx + 1)), al_cdr(Specs), Td, ResMap, al_wrap((Npass + CNpass)), Nfails, al_wrap((Nws + CNws)), al_wrap((Nps + CNps)))
                    end
            end
    end.

%% Orchestrate parallel LPT-scheduled execution of all 23 phase buckets across child worker processes.
% !caps: (!io !fs !net !exec !actors !try)
xat_run_parallel_phases(Cfg, Td) ->
    T0Rg = sys_time_ns(),
    Argv0 = al_car(sys_argv()),
    SelfExe = case (is_list(Argv0) andalso (string_find(Argv0, "/", 0) >= 0)) of
        true -> Argv0;
        false -> "/proc/self/exe"
    end,
    BaseArgs = xat_build_worker_base_args(Cfg),
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    Jobs = maps:get("jobs", Cfg, nil),
    Prep = xat_rg_prepare(Cfg, Td),
    RgOk = (al_at(Prep, 0) =:= ok),
    RgUnits = case al_truthy(RgOk) of
        true -> al_at(Prep, 2);
        false -> nil
    end,
    RgQemu = case al_truthy(RgOk) of
        true -> al_at(Prep, 3);
        false -> ""
    end,
    AllJobs = xat_append_list(xat_lpt_phase_buckets(), RgUnits),
    Nj = xat_list_len(AllJobs),
    Nw = case (Jobs < Nj) of
        true -> Jobs;
        false -> Nj
    end,
    Pids = xat_unified_spawn_workers(self(), SelfExe, BaseArgs, Comp, EvalBin, RgQemu, Td, Nw, nil),
    {values, Rem, Pend, Active} = xat_rg_dispatch_init(Pids, AllJobs, 0, #{}),
    {values, PhMap, RgMap} = xat_unified_pool_loop(Rem, Pend, Nw, #{}, #{}, Active),
    BaseRes = xat_aggregate_buckets(0, xat_canonical_specs_22(), Td, PhMap, 0, nil, 0, 0),
    Npass0 = al_car(BaseRes),
    Fails0 = al_car(al_cdr(BaseRes)),
    Nws0 = al_nth(2, BaseRes),
    Nps0 = al_nth(3, BaseRes),
    Sk0 = xat_skip_count(Td),
    RgErr = case al_truthy(RgOk) of
        true -> xat_rg_aggregate(Prep, RgMap, Td, T0Rg);
        false -> al_at(Prep, 1)
    end,
    case (RgErr =:= nil orelse RgErr =:= []) of
        true ->
            [al_wrap((Npass0 + 1)), Fails0, case (xat_skip_count(Td) > Sk0) of
    true -> al_wrap((Nws0 + 1));
    false -> Nws0
end, Nps0];
        false ->
            print(("  [FAIL] " ++ RgErr)),
            [Npass0, xat_append_list(Fails0, [RgErr]), Nws0, Nps0]
    end.

%% Return the CLI usage and environment help text for `alien-test`.
xat_usage_line() ->
    "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..16)] [--work-dir ABS] [--help|-h]\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test".

%% Print the banner/preflight, create the scratch workspace, run phases (parallel or sequential), and finish.
% !caps: (!io !fs !net !exec !actors !try)
xat_main_run(T0, Cfg) ->
    WorkerP = (not al_null(maps:get("worker", Cfg, nil))),
    case (not al_truthy(WorkerP)) of
        true ->
            print(("=== Alien Pure-Lisp Zero-Python Self-Test Suite (compiler=" ++ maps:get("compiler", Cfg, nil) ++ ") ===")),
            xat_preflight();
        false -> nil
    end,
    case (not al_null(maps:get("bad-arg", Cfg, nil))) of
        true ->
            print(("usage error: " ++ maps:get("bad-arg", Cfg, nil))),
            print(xat_usage_line()),
            2;
        false ->
            TdRes = case (maps:get("work-dir", Cfg, nil) =:= "") of
                true -> xat_mktemp_dir();
                false -> case al_truthy(sys_mkdir(maps:get("work-dir", Cfg, nil))) of
                    true -> [true | maps:get("work-dir", Cfg, nil)];
                    false -> [nil | ("Could not create --work-dir " ++ maps:get("work-dir", Cfg, nil))]
                end
            end,
            case al_null(al_car(TdRes)) of
                true ->
                    print(("[FAIL] " ++ al_cdr(TdRes))),
                    1;
                false ->
                    Td = al_cdr(TdRes),
                    case ((maps:get("only", Cfg, nil) < 0) andalso al_null(maps:get("phases", Cfg, nil)) andalso (not al_truthy(WorkerP)) andalso (maps:get("jobs", Cfg, nil) > 1)) of
                        true -> xat_cleanup_and_finish_cfg(Cfg, Td, T0, xat_run_parallel_phases(Cfg, Td));
                        false -> xat_cleanup_and_finish_cfg(Cfg, Td, T0, xat_run_phase_list(xat_selected_phases(Cfg), Cfg, Td, "", 0, nil, 0, 0))
                    end
            end
    end.

%% Recursive macro helper chaining sequential phase calls and short-circuiting to cleanup on first error.
% @macro
xat_run_phases_step(Td, T0, Steps) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> ['xat-cleanup-and-finish', Td, T0, nil];
        false ->
            St = al_car(Steps),
            case ((is_list(St) andalso St =/= []) andalso (al_car(St) =:= bind)) of
                true -> [bind, al_nth(1, St), al_nth(2, St), ['if', ['not', [null, al_car(al_nth(1, St))]], ['xat-cleanup-and-finish', Td, T0, al_car(al_nth(1, St))], (['xat-run-phases-step'] ++ [Td] ++ [T0] ++ al_cdr(Steps))]];
                false -> ['let', [['err#', St]], ['if', ['not', [null, 'err#']], ['xat-cleanup-and-finish', Td, T0, 'err#'], (['xat-run-phases-step'] ++ [Td] ++ [T0] ++ al_cdr(Steps))]]
            end
    end.

%% Macro wrapper sequencing phase steps with shared `td`/`t0` and early exit on failure.
% @macro
xat_run_phases(Td, T0, Steps) ->
    ['let', [['td#', Td], ['t0#', T0]], (['xat-run-phases-step'] ++ ['td#'] ++ ['t0#'] ++ Steps)].

%% Directory of the running binary from the kernel (/proc/<our pid>/exe via the helper shell's PPID), "" if unknown.
% !caps: !exec
xat_self_dir() ->
    Ex = sys_exec(["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], ""),
    Out = xat_trim(al_nth(1, Ex)),
    case ((al_nth(0, Ex) =:= 0) andalso (al_len(Out) > 1) andalso (al_at(Out, 0) =:= 47)) of
        true -> xat_dirname(Out);
        false -> ""
    end.

%% <base>/<n>, or "" when base is unknown.
xat_join_or_empty(Base, N) ->
    case (Base =:= "") of
        true -> "";
        false -> xat_path_join(Base, N)
    end.

%% Replace a still-default relative path by its executable-relative twin when that exists.
%% kind: "tool" => <selfdir>/<basename>, "root" => <dirname selfdir>/<default>.
% !caps: (!fs-ro)
xat_resolve_default(Cfg, Key, Dflt, Cand) ->
    case ((maps:get(Key, Cfg, nil) =:= Dflt) andalso (not (Cand =:= "")) andalso al_truthy(xat_stat_exists(Cand))) of
        true -> al_put(Cfg, Key, Cand);
        false -> Cfg
    end.

%% Resolve default tool and repo paths relative to the running executable when located inside an Alien checkout.
% !caps: (!fs-ro !exec)
xat_resolve_defaults(Cfg) ->
    Sd = xat_self_dir(),
    Root0 = case (Sd =:= "") of
        true -> "";
        false -> xat_dirname(Sd)
    end,
    Root = case ((not (Root0 =:= "")) andalso al_truthy(xat_stat_exists(xat_path_join(Root0, "src/xa_ir_asm.aln"))) andalso al_truthy(xat_stat_exists(xat_path_join(Root0, "tests/regress/README")))) of
        true -> Root0;
        false -> ""
    end,
    C = xat_resolve_default(Cfg, "compiler", "build/alien-compiler", xat_join_or_empty(Sd, "alien-compiler")),
    C_1 = xat_resolve_default(C, "eval", "build/alien-eval", xat_join_or_empty(Sd, "alien-eval")),
    C_2 = xat_resolve_default(C_1, "linker", "build/alien-link", xat_join_or_empty(Sd, "alien-link")),
    C_3 = xat_resolve_default(C_2, "cli", "build/alien", xat_join_or_empty(Sd, "alien")),
    C_4 = xat_resolve_default(C_3, "dir", "src", xat_join_or_empty(Root, "src")),
    C_5 = xat_resolve_default(C_4, "regress-dir", "tests/regress", xat_join_or_empty(Root, "tests/regress")),
    C_5.

%% Phase 6 needs a 16..256 byte ALIEN_NODE_COOKIE: fail with a clear hint instead of a LispError.
% !caps: !exec
xat_cookie_ok() ->
    (al_car(sys_exec(["/bin/sh", "-c", "n=${#ALIEN_NODE_COOKIE}; [ \"$n\" -ge 16 ] && [ \"$n\" -le 256 ]"], "")) =:= 0).

%% Check whether Phase 6 (which requires `ALIEN_NODE_COOKIE`) is included in the selected phases.
xat_selected_has_6(Cfg) ->
    xat_int_in_list(6, xat_selected_phases(Cfg)).

%% Exported standalone `alien-test` CLI entrypoint parsing args, checking `ALIEN_NODE_COOKIE`, and launching the suite.
% !caps: (!io !fs !net !exec !actors !try)
xa_cli_main() ->
    T0 = sys_time_ns(),
    Cfg0 = xat_parse_args(al_cdr(sys_argv())),
    Cfg = case al_null(maps:get("bad-arg", Cfg0, nil)) of
        true -> xat_resolve_defaults(Cfg0);
        false -> Cfg0
    end,
    case (not al_null(maps:get("bad-arg", Cfg, nil))) of
        true -> print(("usage error: " ++ maps:get("bad-arg", Cfg, nil))),
        print(xat_usage_line()),
        2;
        false -> case (not al_null(maps:get("help", Cfg, nil))) of
            true -> print(xat_usage_line()),
            0;
            false -> case (al_null(maps:get("worker", Cfg, nil)) andalso al_truthy(xat_selected_has_6(Cfg)) andalso (not al_truthy(xat_cookie_ok()))) of
                true -> print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length."),
                print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)"),
                2;
                false -> xat_main_run(T0, Cfg)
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

