% [Alien pure view (erlang) | 293 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_rt_data_cstr/3, xa_rt_data_q/3, xa_rt_data_hs_slots_onto/2, xa_rt_emit_extra_scalars_onto/1, xa_rt_emit_data_scalars_onto/1, xa_rt_emit_data_msgs_onto/1, xa_rt_emit_sandbox_data_onto/1, xa_rt_emit_sec_helpers_onto/1, xa_rt_emit_cpu_detect_onto/1, xa_rt_emit_wall_ok_chk_onto/1, xa_rt_emit_wall_res_chk_onto/1, xa_rt_emit_sys_helpers_onto/1, xa_rt_emit_pa_got_onto/1, xa_rt_emit_pa_unlock_onto/1, xa_rt_emit_pg_mmap_chk_onto/1, xa_rt_emit_perm_alloc_onto/1, xa_rt_emit_alloc_chk_onto/1, xa_rt_emit_mmap_chk_onto/1, xa_rt_emit_gc_mmap_chk_onto/1, xa_rt_emit_arena_write_chk_onto/1, xa_rt_emit_gc_alloc_onto/1, xa_rt_emit_gc_copy_onto/1, xa_rt_emit_gc_main_part1_onto/1, xa_rt_emit_gc_grow_cap_onto/1, xa_rt_emit_gc_main_part2_onto/1, xa_rt_emit_gc_jchain_onto/1, xa_rt_emit_gc_nursery_grow_onto/1, xa_rt_emit_slot8_branches_onto/2, xa_rt_emit_gc_main_part3_onto/1, xa_rt_emit_itt_rlim_inf_onto/2, xa_rt_emit_itt_nursery_map_onto/1, xa_rt_emit_init_onto/1, xa_rt_emit_freeze_multicore_onto/1, xa_rt_emit_init_sec_onto/1, xa_rt_emit_fnv_init_onto/1, xa_rt_emit_sym_lock_mark_onto/1, xa_rt_emit_sym_unlock_onto/1, xa_rt_emit_remote_symbol_budget_onto/1, xa_rt_emit_int_sb_chk_onto/1, xa_rt_emit_symtab_base_onto/2, xa_rt_emit_hash_lower_step_onto/2, xa_rt_emit_hash_lower_swar_onto/2, xa_rt_emit_hash_lower_bchunk_onto/2, xa_rt_emit_hash_lower_tail_onto/2, xa_rt_emit_hash_sb_chk_onto/2, xa_rt_emit_hash_final_onto/1, xa_rt_emit_hash_lower_body_onto/2, xa_rt_emit_hash_lower_onto/1, xa_rt_emit_int_fast_cmp_onto/1, xa_rt_emit_symbols_onto/1, xa_rt_emit_strings_onto/1, xa_rt_emit_chk_str_reg_onto/2, xa_rt_emit_chk_fix_reg_onto/2, xa_rt_emit_check_string_onto/1, xa_rt_emit_cc_body_onto/1, xa_rt_emit_sref_chk_onto/1, xa_rt_emit_sref_oob_onto/1, xa_rt_emit_sym_chk_onto/1, xa_rt_emit_sa2_cap_onto/1, xa_rt_emit_bsa_item_chk_onto/1, xa_rt_emit_wsym_arena_chk_onto/1, xa_rt_emit_string_builtins_onto/1, xa_rt_emit_str_fuel_onto/4, xa_rt_emit_str_fuel_bytes_onto/4, xa_rt_emit_string_alloc_ops_onto/1, xa_rt_emit_string_downcase_append_onto/1, xa_rt_emit_seqa_fuel_onto/1, xa_rt_emit_cca_idx_chk_onto/1, xa_rt_chk_str_onto/2, xa_rt_chk_fix_onto/2, xa_rt_emit_string_ext_onto/1, xa_rt_emit_sj_entry_onto/1, xa_rt_emit_sj_elem_chk_onto/1, xa_rt_emit_sj_add_chk_onto/1, xa_rt_emit_sj_mul_chk_onto/1, xa_rt_emit_sj_tot_chk_onto/1, xa_rt_emit_rf_argchk_onto/1, xa_rt_emit_rf_lseek_chk_onto/1, xa_rt_emit_rf_sb_chk_onto/1, xa_rt_emit_rf_alloc_call_onto/1, xa_rt_emit_rf_rdchk_onto/1, xa_rt_emit_rf_rderr_onto/1, xa_rt_emit_rf_fstat_onto/1, xa_rt_emit_rf_fstat2_onto/1, xa_rt_emit_rf_stream3_onto/1, xa_rt_emit_rf_stream4_onto/1, xa_rt_emit_rf_stream5_onto/1, xa_rt_emit_rf_sunmap_onto/1, xa_rt_emit_file_io_onto/1, xa_rt_emit_mmap_file_onto/1, xa_rt_emit_wcf_mode_prep_onto/1, xa_rt_emit_wcf_finish_onto/1, xa_rt_emit_wcf_retchk_onto/1, xa_rt_emit_wf_argchk_onto/1, xa_rt_emit_unpack_chunks_onto/1, xa_rt_emit_write_chk_unmap_onto/1, xa_rt_emit_write_elf_raw_impl_onto/1, xa_rt_emit_write_io_onto/1, xa_rt_emit_write_elf_raw_onto/1, xa_rt_emit_rl_rdchk_onto/1, xa_rt_emit_fs_clo_chk_onto/1, xa_rt_emit_fs_unkbox_onto/1, xa_rt_emit_fs_tagcnt_hdr_onto/3, xa_rt_emit_fs_stkchk_onto/2, xa_rt_emit_fsv_enter_onto/1, xa_rt_emit_fsv_exit_onto/1, xa_rt_emit_rl_grow_onto/1, xa_rt_emit_console_io_onto/1, xa_rt_emit_std_hooks_onto/1, xa_rt_emit_fs_f64s_onto/1, xa_rt_emit_fs_i64s_onto/1, xa_rt_emit_print_entry_onto/1, xa_rt_emit_print_pro_onto/1, xa_rt_emit_print_error_onto/1, xa_rt_emit_env_telemetry_onto/1, xa_rt_emit_main_stk_onto/1, xa_rt_emit_main_stk2_onto/1, xa_rt_emit_main_stk3_onto/1, xa_rt_emit_vcf_chain_onto/3, xa_rt_emit_vcf_write_onto/3, xa_rt_emit_vcf_data_onto/1, xa_rt_emit_vcf_onto/1, xa_rt_emit_vcf_body_onto/1, xa_rt_emit_vcf_tail_onto/1, xa_rt_emit_vcf_val_onto/1, xa_rt_emit_vcf_num_onto/1, xa_rt_emit_vcf_num2_onto/1, xa_rt_emit_vcf_bad_onto/1, xa_rt_emit_vcf_int_onto/1, xa_rt_emit_vcf_fin_onto/1, xa_rt_emit_start_cli_onto/1, xa_rt_emit_sbworker_pre_onto/1, xa_rt_emit_sbworker_chk_onto/1, xa_rt_emit_sbworker_flag_onto/1, xa_rt_emit_sbworker_disp_onto/1, xa_rt_emit_jit_unmap_oom_onto/1, xa_rt_emit_ps_parse_onto/1, xa_rt_emit_cli_helpers_part1_onto/1, xa_rt_emit_cli_flags_onto/1, xa_rt_emit_cli_flags_part2_onto/1, xa_rt_emit_cli_flags_part3_onto/1, xa_rt_emit_cli_dispatch_onto/1, xa_rt_emit_cli_output_onto/1, xa_rt_emit_manifest_repl_part1_onto/1, xa_rt_emit_manifest_repl_part2_onto/1, xa_rt_emit_manifest_repl_part3_onto/1, xa_rt_emit_unpack_jit32_onto/1, xa_rt_pl_bar_disp/1, xa_rt_emit_pl_bar_onto/1, xa_rt_emit_pl_bar2_onto/1, xa_rt_emit_pl_bar3_onto/1, xa_rt_emit_pl_bar4_onto/1, xa_rt_emit_pl_argchk_onto/1, xa_rt_emit_pl_vrem_onto/1, xa_rt_emit_fast_parser_part1_onto/1, xa_rt_emit_fast_parser_part2_onto/1, xa_rt_emit_pl_fdig_onto/2, xa_rt_emit_pl_fchk_onto/1, xa_rt_emit_pl_fchk_exp_onto/1, xa_rt_emit_pl_fchk_fin_onto/1, xa_rt_emit_sb_clear_mv_onto/1, xa_rt_emit_jitc_evac_stash_onto/1, xa_rt_emit_jev_alloc_rdi_onto/1, xa_rt_emit_jev_cons_charge_onto/1, xa_rt_emit_jev_str_charge_onto/1, xa_rt_emit_jev_charge_fn_onto/1, xa_rt_emit_jev_memo_end_onto/1, xa_rt_emit_jev_memo_sync_onto/1, xa_rt_emit_jev_memo_get_onto/1, xa_rt_emit_jev_memo_put_grow_onto/1, xa_rt_emit_jev_memo_put_onto/1, xa_rt_emit_jev_memo_onto/1, xa_rt_emit_jev_helpers_onto/1, xa_rt_emit_jev_boxes_onto/1, xa_rt_emit_jev_dispatch_onto/1, xa_rt_emit_jev_tag5_ext_onto/1, xa_rt_emit_jev_pro_inc_onto/3, xa_rt_emit_jev_epi_dec_onto/1, xa_rt_emit_jev_call_reset_onto/1, xa_rt_emit_jev_call_capped_onto/1, xa_rt_emit_jev_pair_clean_onto/1, xa_rt_emit_jev_pair_dirty_onto/1, xa_rt_emit_jev_pair_body_onto/1, xa_rt_emit_jitc_save480_onto/1, xa_rt_emit_jitc_rst480_onto/1, xa_rt_emit_jit_set_gs400_onto/1, xa_rt_emit_jit_store_arena_g_onto/2, xa_rt_emit_jit_rst_gs400_onto/1, xa_rt_emit_jev_bud_chk_onto/1, xa_rt_emit_jitc_fnchk_onto/1, xa_rt_emit_jitc_fn_nonul_onto/1, xa_rt_emit_jev_map_onto/1, xa_rt_emit_jev_vh_onto/1, xa_rt_emit_jit_call_onto/1, xa_rt_emit_profile_daemon_onto/1, xa_rt_emit_alloc_slow_norm_onto/1, xa_rt_emit_arena_grow_onto/1, xa_rt_emit_gc_nursery_shrink_onto/2, xa_rt_emit_alloc_slow_stkchk_onto/1, xa_rt_emit_alloc_slow_onto/1, xa_rt_tls_errbuf_off/0, xa_rt_tls_efw_off/0, xa_rt_tls_sortkeys_off/0, xa_rt_tls_layout_ok/0, xa_rt_tls_size/0, xa_rt_emit_fatal_entry_onto/1, xa_rt_emit_error_entry_onto/1, xa_rt_emit_sb_close_fd_onto/1, xa_rt_emit_sbl_pool_bit_onto/4, xa_rt_emit_sb_unlock_locks_onto/1, xa_rt_emit_sb_guards_onto/1, xa_rt_emit_sb_cap_tok_onto/1, xa_rt_emit_sb_cap_tok2_onto/1, xa_rt_emit_sb_is_all_onto/1, xa_rt_emit_sb_parse_caps_onto/1, xa_rt_emit_sandbox_unwind_onto/1, xa_rt_emit_sb_chkfix_sar_onto/1, xa_rt_emit_sb_init_modes_onto/1, xa_rt_emit_sb_set_captured_onto/1, xa_rt_emit_sb_catch_stats_chk_onto/1, xa_rt_emit_sb_now_chk_onto/1, xa_rt_emit_sb_mirror480_onto/1, xa_rt_emit_clamp_floor_onto/2, xa_rt_emit_sb_save400_onto/1, xa_rt_emit_sb_rst_stash_onto/1, xa_rt_emit_sb_link400_onto/1, xa_rt_emit_sb_enter_guards_onto/1, xa_rt_emit_sb_exit_guards_onto/1, xa_rt_emit_sb_rst400_onto/1, xa_rt_emit_sb_rst480_onto/1, xa_rt_emit_sb_validate_args_onto/1, xa_rt_emit_sandbox_part1_onto/1, xa_rt_emit_sandbox_part2_onto/1, xa_rt_emit_sandbox_part3_onto/1, xa_rt_emit_sb_catch_jstart_onto/1, xa_rt_emit_sb_catch_munmap_jmp_onto/1, xa_rt_emit_sandbox_catch_onto/1, xa_rt_emit_sandbox_stats_helpers_onto/1, xa_rt_emit_try_save_jit_onto/1, xa_rt_emit_try_catch_jit_onto/1, xa_rt_emit_xa_try_onto/1, xa_rt_emit_sandbox_all_onto/1, xa_rt_emit_sb_stack_data_onto/1, xa_rt_emit_sb_stack_onto/1, xa_rt_emit_sb_stack_helpers_onto/1, xa_rt_emit_sb_stack_setup_onto/1, xa_rt_emit_sb_norm_rel_onto/1, xa_rt_emit_sb_unw_pick_stk_onto/1, xa_rt_emit_jc_sb_chk_onto/1, xa_rt_emit_ux_fd_helpers_onto/1, xa_rt_emit_ux_sock_store_chk_onto/1, xa_rt_emit_uxc_syscall_onto/1, xa_rt_emit_uxa_syscall_onto/1, xa_rt_emit_ux_listen_onto/1, xa_rt_emit_unix_sockets_onto/1, xa_rt_emit_ux_accept_onto/1, xa_rt_emit_ux_read_line_onto/1, xa_rt_emit_ux_read_bytes_onto/1, xa_rt_emit_ux_finish_read_onto/1, xa_rt_emit_ux_deadline_onto/1, xa_rt_emit_unix_sockets_rw_onto/1, xa_rt_emit_sys_p2_onto/1, xa_rt_emit_proc_spawn_child_onto/1, xa_rt_emit_proc_spawn_onto/1, xa_rt_emit_proc_io_wait_onto/1, xa_rt_emit_os_builtins_onto/1, xa_rt_emit_sb_unwind_arena_onto/1, xa_rt_emit_sb_catch_arena_onto/1, xa_rt_emit_sb_norm_arena_onto/1, xa_rt_emit_gc_sync_arenas_onto/1, xa_rt_emit_old_alloc_onto/1, xa_rt_emit_arena_enter_onto/1, xa_rt_emit_arena_unwind_depth_onto/1, xa_rt_emit_arena_unwind_onto/1, xa_rt_emit_arena_exit_shrink_onto/4, xa_rt_emit_arena_reset_onto/1, xa_rt_emit_arena_evac_onto/1, xa_rt_emit_arena_scan_onto/1, xa_rt_emit_arena_exit_mv_onto/1, xa_rt_emit_arena_exit_onto/1, xa_rt_emit_arena_evac_main_onto/1, xa_rt_emit_arena_cheney_onto/1, xa_rt_emit_arena_onto/1, xa_rt_emit_gcio_all_onto/1, xa_rt_sb_nb_flag/2, xa_rt_rf_clamp/1, xa_rt_wcf_nbchk/1, xa_rt_itt_chk/1, xa_rt_emit_init_oom_onto/1, xa_rt_pl_dotmark/1, xa_rt_pl_flagupd/1, xa_rt_pl_errdata/1, xa_rt_pl_errmsgs/1]).

%% Emit a NUL-terminated 8-byte-aligned C string literal into .data under label lbl.
xa_rt_data_cstr(Lbl, Text, Acc) ->
    xa_asm(Acc, label(Lbl), ascii(Text), zero_bytes(1), align8()).

%% Emit a labeled 64-bit integer scalar word into .data.
xa_rt_data_q(Lbl, Val, Acc) ->
    Buf = xa_asm(Acc, label(Lbl)),
    xa_asm(Buf, quad_data(Val)).

%% Emit n zero-initialized 64-bit .data words (used for rt_hs_slots and rt_conn_pend tables).
xa_rt_data_hs_slots_onto(N, Acc) ->
    case (N =:= 0) of
        true -> Acc;
        false -> xa_rt_data_hs_slots_onto((N - 1), xa_op1("quad-data", 0, Acc))
    end.

%% Emit .data globals for randomized hashing, AVX2/FMA detection, TCP backpressure/handshake tables, monitor freelist,
%% Unix fd registry, and the main-thread nursery reservation bounds used for with-arena region growth (0 = none).
xa_rt_emit_extra_scalars_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_data_q("rt_hash_seed", 0, _Th1),
    _Th3 = xa_rt_data_q("rt_has_avx2_fma", 0, _Th2),
    _Th4 = xa_rt_data_q("rt_has_sha_ni", 0, _Th3),
    _Th5 = xa_rt_data_q("rt_tcp_conn_cnt", 0, _Th4),
    _Th6 = xa_rt_data_q("rt_cpend_next", 0, _Th5),
    _Th7 = xa_rt_data_q("rt_hs_next", 0, _Th6),
    _Th8 = xa_op1("label", "rt_hs_slots", _Th7),
    _Th9 = xa_rt_data_hs_slots_onto(32, _Th8),
    _Th10 = xa_op1("label", "rt_conn_pend", _Th9),
    _Th11 = xa_rt_data_hs_slots_onto(256, _Th10),
    _Th12 = xa_rt_data_q("rt_mon_freelist", 0, _Th11),
    _Th13 = xa_rt_data_q("rt_mon_fl_lock", 0, _Th12),
    _Th14 = xa_rt_data_q("rt_ux_fd_lock", 0, _Th13),
    _Th15 = xa_rt_data_q("rt_ux_fd_generation", 0, _Th14),
    _Th16 = xa_rt_data_q("rt_proc_lock", 0, _Th15),
    _Th17 = xa_rt_data_q("rt_proc_generation", 0, _Th16),
    _Th18 = xa_rt_data_q("rt_flag_pure_binary", 0, _Th17),
    _Th19 = xa_rt_data_q("rt_nur_rsv_base", 0, _Th18),
    xa_rt_data_q("rt_nur_rsv_end", 0, _Th19).

%% Emit core runtime .data globals, static GC root range, Unix fd table, and pre-allocated static empty map/strings/t symbol.
xa_rt_emit_data_scalars_onto(Acc) ->
    xa_asm(Acc, xa_rt_data_q("rt_val_t", 0), xa_rt_data_q("rt_val_empty_str", 0), xa_rt_data_q("rt_val_nil_str", 0), xa_rt_data_q("rt_val_empty_map", 0), xa_rt_data_q("rt_semi_size", 33554432), xa_rt_data_q("rt_perm_ptr", 0), xa_rt_data_q("rt_perm_end", 0), xa_rt_data_q("rt_perm_lock", 0), xa_rt_data_q("rt_remote_symbol_bytes", 0), xa_rt_data_q("rt_sym_lock", 0), xa_rt_data_q("rt_const_frozen", 0), xa_rt_data_q("rt_multicore_active", 0), xa_rt_data_q("rt_node_id", 0), xa_rt_data_q("rt_next_local_id", 2), xa_rt_data_q("rt_actor_lock", 0), xa_rt_data_q("rt_peer_lock", 0), xa_rt_data_q("rt_listen_fd", -1), xa_rt_data_q("rt_listen_port", 0), xa_rt_data_q("rt_cli_argc", 0), xa_rt_data_q("rt_cli_argv", 0), xa_rt_data_q("rt_cli_envp", 0), xa_rt_data_q("rt_main_stk_limit", 0), xa_rt_data_q("rt_opt_bench", 0), xa_rt_data_q("rt_opt_raw", 0), xa_rt_data_q("rt_opt_fmtprog", 0), xa_rt_data_q("rt_opt_gcstats", 0), xa_rt_data_q("rt_opt_call_cstr", 0), xa_rt_data_q("rt_opt_out_cstr", 0), xa_rt_data_q("rt_opt_outelf_cstr", 0), xa_rt_data_q("rt_opt_outelfraw_cstr", 0), xa_rt_data_q("rt_opt_jitlisp_cstr", 0), xa_rt_data_q("rt_opt_repl_init", 0), xa_rt_data_q("rt_opt_repl_step", 0), xa_rt_data_q("rt_opt_repl_reply", 0), xa_rt_data_q("rt_opt_turn_sep", 0), xa_rt_data_q("rt_opt_script_file", 0), xa_rt_data_q("rt_opt_profile", 0), xa_rt_data_q("rt_opt_profjson", 0), xa_rt_data_q("rt_opt_comp_daemon", 0), xa_rt_data_q("rt_opt_sbworker", 0), fun xa_rt_emit_extra_scalars_onto/1, label("rt_unix_fd_tab"), zero_bytes(32768), align8(), label("rt_proc_tab"), zero_bytes(2048), align8(), label("rt_static_roots_start"), xa_rt_data_q("rt_user_cli_list", 7), xa_rt_data_q("rt_cli_call_args", 7), label("rt_static_roots_end"), label("rt_map_empty"), quad_data(6312), quad_data(0), quad_data(7), label("rt_str_empty"), quad_data(6160), quad_data(0), zero_bytes(8), label("rt_str_nil"), quad_data(6160), quad_data(3), ascii("nil"), zero_bytes(5), label("rt_str_t"), quad_data(6160), quad_data(1), ascii("t"), zero_bytes(7), label("rt_sym_t"), quad_data(8216), quad_data(0), quad_data(0), quad_data(0), fun xa_rt_emit_data_msgs_onto/1).

%% Emit runtime diagnostic strings, CLI option names, backtrace/profile/REPL templates, type prefixes, and reader symbol literals.
xa_rt_emit_data_msgs_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_data_cstr("rt_msg_no_popcnt", "Alien requires a CPU with POPCNT\n", _Th1),
    _Th3 = xa_rt_data_cstr("rt_msg_not_num", "Expected integer\n", _Th2),
    _Th4 = xa_rt_data_cstr("rt_msg_div_zero", "Division by zero\n", _Th3),
    _Th5 = xa_rt_data_cstr("rt_msg_not_pair", "Expected pair\n", _Th4),
    _Th6 = xa_rt_data_cstr("rt_msg_not_str", "Expected string\n", _Th5),
    _Th7 = xa_rt_data_cstr("rt_msg_not_fn", "Not callable\n", _Th6),
    _Th8 = xa_rt_data_cstr("rt_msg_arity", "Arity mismatch\n", _Th7),
    _Th9 = xa_rt_data_cstr("rt_msg_oob", "Index out of bounds\n", _Th8),
    _Th10 = xa_rt_data_cstr("rt_msg_i32_rng", "i32 element out of range (expected -2147483648..2147483647)\n", _Th9),
    _Th11 = xa_rt_data_cstr("rt_msg_u8_rng", "u8 element out of range (expected 0..255)\n", _Th10),
    _Th12 = xa_rt_data_cstr("rt_msg_f64_int", "f64->int: value is NaN, infinite, or outside the 64-bit integer range\n", _Th11),
    _Th13 = xa_rt_data_cstr("rt_msg_i32add_len", "i32-vec-add length mismatch\n", _Th12),
    _Th14 = xa_rt_data_cstr("rt_msg_f32add_len", "f32-vec-add length mismatch\n", _Th13),
    _Th15 = xa_rt_data_cstr("rt_msg_io", "File I/O error\n", _Th14),
    _Th16 = xa_rt_data_cstr("rt_msg_heap_oom", "Out of memory: heap size limit exceeded or cannot map more heap\n", _Th15),
    _Th17 = xa_rt_data_cstr("rt_msg_bad_call", "Unknown exported function\n", _Th16),
    _Th18 = xa_rt_data_cstr("rt_msg_err_pfx", "LispError: ", _Th17),
    _Th19 = xa_rt_data_cstr("rt_msg_bench_pfx", "BENCH_MS=", _Th18),
    _Th20 = xa_rt_data_cstr("rt_msg_gc_pfx", "GC_COLLECTIONS=", _Th19),
    _Th21 = xa_rt_data_cstr("rt_msg_gc_peak", " PEAK_LIVE=", _Th20),
    _Th22 = xa_rt_data_cstr("rt_msg_gc_alloc", " ALLOC_BYTES=", _Th21),
    _Th23 = xa_rt_data_cstr("rt_msg_gc_minor", " MINOR=", _Th22),
    _Th24 = xa_rt_data_cstr("rt_msg_gc_major", " MAJOR=", _Th23),
    _Th25 = xa_rt_data_cstr("rt_msg_gc_wswept", " WEAK_SWEPT=", _Th24),
    _Th26 = xa_rt_data_cstr("rt_msg_nl", "\n", _Th25),
    _Th27 = xa_rt_data_cstr("rt_msg_sp", " ", _Th26),
    _Th28 = xa_rt_data_cstr("rt_msg_dot", ".", _Th27),
    _Th29 = xa_rt_data_cstr("rt_fl_call", "--call", _Th28),
    _Th30 = xa_rt_data_cstr("rt_fl_args", "--args", _Th29),
    _Th31 = xa_rt_data_cstr("rt_msg_cli_args", "invalid --args: expected exactly one proper list\n", _Th30),
    _Th32 = xa_rt_data_cstr("rt_fl_arg", "--arg", _Th31),
    _Th33 = xa_rt_data_cstr("rt_fl_intarg", "--int-arg", _Th32),
    _Th34 = xa_rt_data_cstr("rt_fl_filearg", "--file-arg", _Th33),
    _Th35 = xa_rt_data_cstr("rt_fl_filearg2", "--file-arg2", _Th34),
    _Th36 = xa_rt_data_cstr("rt_fl_lisparg", "--aln-file-arg", _Th35),
    _Th37 = xa_rt_data_cstr("rt_fl_out", "--out", _Th36),
    _Th38 = xa_rt_data_cstr("rt_fl_outelf", "--out-elf-hex", _Th37),
    _Th39 = xa_rt_data_cstr("rt_fl_outelfraw", "--out-elf", _Th38),
    _Th40 = xa_rt_data_cstr("rt_fl_raw", "--raw", _Th39),
    _Th41 = xa_rt_data_cstr("rt_fl_fmtprog", "--format-program", _Th40),
    _Th42 = xa_rt_data_cstr("rt_fl_bench", "--bench", _Th41),
    _Th43 = xa_rt_data_cstr("rt_fl_gcstats", "--gc-stats", _Th42),
    _Th44 = xa_rt_data_cstr("rt_fl_gcsize", "--gc-size", _Th43),
    _Th45 = xa_rt_data_cstr("rt_fl_gcthresh", "--gc-thresh", _Th44),
    _Th46 = xa_rt_data_cstr("rt_fl_jitlisp", "--jit-aln", _Th45),
    _Th47 = xa_rt_data_cstr("rt_fl_lispman", "--aln-manifest", _Th46),
    _Th48 = xa_rt_data_cstr("rt_fl_rinit", "--repl-init", _Th47),
    _Th49 = xa_rt_data_cstr("rt_fl_rstep", "--repl-step", _Th48),
    _Th50 = xa_rt_data_cstr("rt_fl_rreply", "--repl-reply", _Th49),
    _Th51 = xa_rt_data_cstr("rt_fl_tsep", "--turn-sep", _Th50),
    _Th52 = xa_rt_data_cstr("rt_fl_sfile", "--script-file", _Th51),
    _Th53 = xa_rt_data_cstr("rt_msg_bt_hdr", "Backtrace:\n", _Th52),
    _Th54 = xa_rt_data_cstr("rt_msg_bt_at", "  at ", _Th53),
    _Th55 = xa_rt_data_cstr("rt_msg_bt_top", "<top-level>", _Th54),
    _Th56 = xa_rt_data_cstr("rt_msg_turn_h1", "===TURN ", _Th55),
    _Th57 = xa_rt_data_cstr("rt_msg_turn_h2", "===\n", _Th56),
    _Th58 = xa_rt_data_cstr("rt_msg_turn_e1", "\n===END_TURN ", _Th57),
    _Th59 = xa_rt_data_cstr("rt_name_jit_comp", "xa-jit-compile", _Th58),
    _Th60 = xa_rt_data_cstr("rt_name_pfx_build", "xa-rt-stream-prefix", _Th59),
    _Th61 = xa_rt_data_cstr("rt_name_comp_pfx", "xa-stream-compile-pfx", _Th60),
    _Th62 = xa_rt_data_cstr("rt_msg_jit_oom", "JIT mmap/mprotect failed or overflow\n", _Th61),
    _Th63 = xa_rt_data_cstr("rt_fl_profile", "--profile", _Th62),
    _Th64 = xa_rt_data_cstr("rt_fl_profjson", "--profile-json", _Th63),
    _Th65 = xa_rt_data_cstr("rt_fl_compd", "--compile-daemon", _Th64),
    _Th66 = xa_rt_data_cstr("rt_fl_sbworker", "--sandbox-worker", _Th65),
    _Th67 = xa_rt_data_cstr("rt_fl_notypecheck", "--no-typecheck", _Th66),
    _Th68 = xa_rt_data_cstr("rt_msg_prof_hdr", "PROFILE_TOP:\n", _Th67),
    _Th69 = xa_rt_data_cstr("rt_msg_prof_calls", " calls=", _Th68),
    _Th70 = xa_rt_data_cstr("rt_msg_prof_cyc", " cycles=", _Th69),
    _Th71 = xa_rt_data_cstr("rt_msg_profj_hdr", "{\"profile\":[", _Th70),
    _Th72 = xa_rt_data_cstr("rt_msg_profj_fn", "{\"fn\":\"", _Th71),
    _Th73 = xa_rt_data_cstr("rt_msg_profj_calls", "\",\"calls\":", _Th72),
    _Th74 = xa_rt_data_cstr("rt_msg_profj_cyc", ",\"cycles\":", _Th73),
    _Th75 = xa_rt_data_cstr("rt_msg_profj_rbrace", "}", _Th74),
    _Th76 = xa_rt_data_cstr("rt_msg_profj_comma", ",", _Th75),
    _Th77 = xa_rt_data_cstr("rt_msg_profj_end", "]}\n", _Th76),
    _Th78 = xa_rt_data_cstr("rt_msg_profj_esc_q", "\\\"", _Th77),
    _Th79 = xa_rt_data_cstr("rt_msg_profj_esc_bs", "\\\\", _Th78),
    _Th80 = xa_rt_data_cstr("rt_msg_profj_qmark", "?", _Th79),
    _Th81 = xa_rt_data_q("rt_msg_vec_open", 10275, _Th80),
    _Th82 = xa_rt_data_q("rt_msg_vec_close", 41, _Th81),
    _Th83 = xa_rt_data_cstr("rt_msg_map_pfx", "#<map:", _Th82),
    _Th84 = xa_rt_data_cstr("rt_msg_pid_pfx", "#<pid:", _Th83),
    _Th85 = xa_rt_data_cstr("rt_msg_i64v_pfx", "#<i64-vec:", _Th84),
    _Th86 = xa_rt_data_cstr("rt_msg_f32v_pfx", "#<f32-vec:", _Th85),
    _Th87 = xa_rt_data_cstr("rt_msg_i32v_pfx", "#<i32-vec:", _Th86),
    _Th88 = xa_rt_data_cstr("rt_msg_f64v_pfx", "#<f64-vec:", _Th87),
    _Th89 = xa_rt_data_cstr("rt_msg_u8v_pfx", "#<u8-vec:", _Th88),
    _Th90 = xa_rt_data_cstr("rt_msg_gt", ">", _Th89),
    _Th91 = xa_rt_data_cstr("rt_msg_not_map", "Expected map\n", _Th90),
    _Th92 = xa_rt_data_cstr("rt_msg_not_pid", "Expected pid\n", _Th91),
    _Th93 = xa_rt_data_cstr("rt_msg_clone_err", "Actor clone failed\n", _Th92),
    _Th94 = xa_rt_data_cstr("rt_msg_net_err", "Network syscall error\n", _Th93),
    _Th95 = xa_rt_data_cstr("rt_msg_msg_err", "Unserializable message value\n", _Th94),
    _Th96 = xa_rt_data_cstr("rt_sym_down_cstr", "down", _Th95),
    _Th97 = xa_rt_data_cstr("rt_sym_normal_cstr", "normal", _Th96),
    _Th98 = xa_rt_data_cstr("rt_sym_timeout_cstr", "timeout", _Th97),
    _Th99 = xa_rt_data_cstr("rt_sym_ok_cstr", "ok", _Th98),
    _Th100 = xa_rt_data_cstr("rt_sym_error_cstr", "error", _Th99),
    _Th101 = xa_rt_data_cstr("rt_sym_noproc_cstr", "noproc", _Th100),
    _Th102 = xa_rt_pl_errdata(_Th101),
    _Th103 = xa_rt_data_cstr("rt_msg_parse_vdot", "Dotted pair syntax not allowed inside vector literal\n", _Th102),
    _Th104 = xa_rt_data_cstr("rt_msg_parse_err", "Lisp parse error\n", _Th103),
    _Th105 = xa_rt_data_cstr("rt_msg_ok_pfx", "OK ", _Th104),
    _Th106 = xa_rt_data_cstr("rt_sym_quote_cstr", "quote", _Th105),
    _Th107 = xa_rt_data_cstr("rt_sym_qq_cstr", "quasiquote", _Th106),
    _Th108 = xa_rt_data_cstr("rt_sym_unq_cstr", "unquote", _Th107),
    _Th109 = xa_rt_data_cstr("rt_sym_unqs_cstr", "unquote-splicing", _Th108),
    _Th110 = xa_rt_data_cstr("rt_sym_dot_cstr", ".", _Th109),
    _Th111 = xa_rt_data_cstr("rt_sym_veclit_cstr", "__xa_vec_lit", _Th110),
    _Th112 = xa_rt_data_cstr("rt_fl_dashdash", "--", _Th111),
    _Th113 = xa_rt_data_cstr("rt_cstr_xa_cli_main", "xa-cli-main", _Th112),
    _Th114 = xa_rt_data_cstr("rt_cstr_pfx_usrbin", "/usr/bin/", _Th113),
    _Th115 = xa_rt_data_cstr("rt_cstr_pfx_bin", "/bin/", _Th114),
    _Th116 = xa_rt_data_cstr("rt_cstr_pfx_usrlocbin", "/usr/local/bin/", _Th115),
    _Th117 = xa_rt_data_cstr("rt_env_profjson", "ALIEN_PROFILE_JSON=", _Th116),
    _Th118 = xa_rt_data_cstr("rt_env_gcstats", "ALIEN_GC_STATS=", _Th117),
    _Th119 = xa_rt_data_cstr("rt_env_no_shani", "ALIEN_NO_SHA_NI=", _Th118),
    xa_rt_emit_sandbox_data_onto(_Th119).

%% Emit sandbox, capability, stack-overflow, file-I/O, and sys-exec error message C strings in .data.
xa_rt_emit_sandbox_data_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_sb_stack_data_onto(_Th1),
    _Th3 = xa_rt_data_cstr("rt_name_jit_sb", "xa-jit-compile-sandbox", _Th2),
    _Th4 = xa_rt_data_cstr("rt_sym_err_cstr", "err", _Th3),
    _Th5 = xa_rt_data_cstr("rt_msg_sb_fuel", "Sandbox fuel limit exceeded", _Th4),
    _Th6 = xa_rt_data_cstr("rt_msg_sb_mem", "Sandbox memory limit exceeded", _Th5),
    _Th7 = xa_rt_data_cstr("rt_msg_sb_arity", "xa-jit-sandbox expects 6 arguments", _Th6),
    _Th8 = xa_rt_data_cstr("rt_msg_sb_err", "Sandbox runtime error", _Th7),
    _Th9 = xa_rt_data_cstr("rt_msg_type", "Runtime type error\n", _Th8),
    _Th10 = xa_rt_data_cstr("rt_msg_clo_jit", "Cannot return closure from JIT/sandbox\n", _Th9),
    _Th11 = xa_rt_data_cstr("rt_msg_bad_ret", "return-val outside catch-return\n", _Th10),
    _Th12 = xa_rt_data_cstr("rt_msg_clo_str", "#<fn>", _Th11),
    _Th13 = xa_rt_data_cstr("rt_msg_task_enc_err", "Task runtime/encoding error", _Th12),
    _Th14 = xa_rt_data_cstr("rt_msg_fut_enc_err", "Future runtime/encoding error", _Th13),
    _Th15 = xa_rt_data_cstr("rt_msg_sb_ext_fut", "Sandbox error: cannot force external pending future", _Th14),
    _Th16 = xa_rt_data_cstr("rt_msg_not_fut", "Expected future\n", _Th15),
    _Th17 = xa_rt_data_cstr("rt_msg_fut_str", "#<future>", _Th16),
    _Th18 = xa_rt_data_cstr("rt_msg_obj_str", "#<obj>", _Th17),
    _Th19 = xa_rt_data_cstr("rt_msg_depth", "Maximum recursion depth exceeded\n", _Th18),
    _Th20 = xa_rt_data_cstr("rt_msg_catch_depth", "Catch-return nesting depth exceeded", _Th19),
    _Th21 = xa_rt_data_cstr("rt_msg_arena_depth", "with-arena nesting depth exceeded", _Th20),
    _Th22 = xa_rt_data_cstr("rt_msg_sb_mmap", "mmap-file not allowed in sandbox", _Th21),
    _Th23 = xa_rt_emit_vcf_data_onto(_Th22),
    _Th24 = xa_rt_data_cstr("rt_msg_sb_stack", "Sandbox stack limit exceeded", _Th23),
    _Th25 = xa_rt_data_cstr("rt_msg_stack_overflow", "Stack overflow\n", _Th24),
    _Th26 = xa_rt_data_cstr("rt_msg_mmf_notreg", "mmap-file: not a regular file\n", _Th25),
    _Th27 = xa_rt_data_cstr("rt_msg_rf_toolarge", "read-file: input exceeds the 67108864-byte limit for non-regular or unsized files\n", _Th26),
    _Th28 = xa_rt_data_cstr("rt_msg_sb_cap", "Capability violation", _Th27),
    _Th29 = xa_rt_data_cstr("rt_msg_bad_try", "xa-try expects a 0-arg function\n", _Th28),
    _Th30 = xa_rt_data_cstr("rt_msg_ellipsis", "...", _Th29),
    _Th31 = xa_rt_data_cstr("rt_msg_sb_lim", "Sandbox invalid limits", _Th30),
    _Th32 = xa_rt_data_cstr("rt_msg_unbound", "Unbound variable\n", _Th31),
    _Th33 = xa_rt_data_cstr("rt_msg_sexec_post", "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)\n", _Th32),
    _Th34 = xa_rt_data_cstr("rt_msg_sexec_post2", "'\n", _Th33),
    _Th35 = xa_rt_data_cstr("rt_msg_sexec_pre", "sys-exec: cannot execute '", _Th34),
    _Th36 = xa_rt_data_cstr("rt_msg_pspawn_pre", "proc-spawn: cannot execute '", _Th35),
    _Th37 = xa_rt_data_cstr("rt_msg_rl_toolarge", "read-line exceeded 16 MiB limit\n", _Th36),
    _Th38 = xa_rt_data_cstr("rt_msg_proc_handle", "proc: invalid or closed handle\n", _Th37),
    xa_rt_data_cstr("rt_msg_proc_full", "proc-spawn: process table full\n", _Th38).

%% Emit runtime error-trampoline labels (type/unbound/bad-ret/depth) and rt_check_no_nul rejecting embedded NUL bytes in OS paths.
xa_rt_emit_sec_helpers_onto(Acc) ->
    xa_asm(Acc, label("rt_err_type"), lea_rip(7, "rt_msg_type"), jmp("rt_fatal"), label("rt_err_unbound"), lea_rip(7, "rt_msg_unbound"), jmp("rt_fatal"), label("rt_bad_ret"), lea_rip(7, "rt_msg_bad_ret"), jmp("rt_fatal"), label("rt_err_depth"), lea_rip(7, "rt_msg_depth"), jmp("rt_fatal"), label("rt_err_catch_depth"), lea_rip(7, "rt_msg_catch_depth"), jmp("rt_fatal"), label("rt_err_arena_depth"), lea_rip(7, "rt_msg_arena_depth"), jmp("rt_fatal"), label("rt_check_no_nul"), mov_rm(8, 7, 6), lea_rm(9, 7, 14), mov_ri(1, 0), label("rt_cnul_loop"), cmp_rr(1, 8), jcc("ae", "rt_cnul_ok"), movzx_rx8(0, 9, 1), cmp_ri(0, 0), jcc("e", "rt_io_err"), add_ri(1, 1), jmp("rt_cnul_loop"), label("rt_cnul_ok"), ret()).

%% Emit rt_detect_cpu_features: require POPCNT, gate AVX2+FMA into rt_has_avx2_fma, and gate SSSE3+SSE4.1+SHA-NI (unless ALIEN_NO_SHA_NI=1) into rt_has_sha_ni.
xa_rt_emit_cpu_detect_onto(Acc) ->
    xa_asm(Acc, label("rt_detect_cpu_features"), push(3), mov_ri(0, 0), mov_ripr("rt_has_avx2_fma", 0), mov_ripr("rt_has_sha_ni", 0), cpuid(), mov_rr(8, 0), cmp_ri(8, 1), jcc("b", "rt_cpu_no_popcnt"), mov_ri(0, 1), cpuid(), mov_rr(9, 1), test_ri(9, 8388608), jcc("e", "rt_cpu_no_popcnt"), cmp_ri(8, 7), jcc("b", "rt_cpu_done"), mov_rr(10, 9), and_ri(10, 402657280), cmp_ri(10, 402657280), jcc("ne", "rt_cpu_chk_shani"), xor_rr(1, 1), xgetbv(), and_ri(0, 6), cmp_ri(0, 6), jcc("ne", "rt_cpu_chk_shani"), mov_ri(0, 7), xor_rr(1, 1), cpuid(), test_ri(3, 32), jcc("e", "rt_cpu_chk_shani"), mov_ri(0, 1), mov_ripr("rt_has_avx2_fma", 0), label("rt_cpu_chk_shani"), mov_rr(10, 9), and_ri(10, 524800), cmp_ri(10, 524800), jcc("ne", "rt_cpu_done"), mov_ri(0, 7), xor_rr(1, 1), cpuid(), test_ri(3, 536870912), jcc("e", "rt_cpu_done"), lea_rip(7, "rt_env_no_shani"), mov_ri(6, 16), call("rt_nsec_env_get"), cmp_ri(0, 0), jcc("e", "rt_cpu_set_shani"), cmp_ri(2, 1), jcc("ne", "rt_cpu_set_shani"), movzx_rm8(0, 0, 0), cmp_ri(0, 49), jcc("e", "rt_cpu_done"), label("rt_cpu_set_shani"), mov_ri(0, 1), mov_ripr("rt_has_sha_ni", 0), label("rt_cpu_done"), pop(3), ret(), label("rt_cpu_no_popcnt"), pop(3), lea_rip(7, "rt_msg_no_popcnt"), jmp("rt_fatal")).

%% Short-circuit rt_write_all with status 0 once remaining byte count reaches <= 0.
xa_rt_emit_wall_ok_chk_onto(Acc) ->
    xa_asm(Acc, jcc("g", "rt_wall_go"), mov_ri(0, 0), jmp("rt_wall_done"), label("rt_wall_go")).

%% Retry write(2) on EINTR (-4) and return -1 on write errors or zero-byte writes in rt_write_all.
xa_rt_emit_wall_res_chk_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, -4), jcc("e", "rt_wall_loop"), cmp_ri(0, 0), jcc("g", "rt_wall_adv"), mov_ri(0, -1), jmp("rt_wall_done"), label("rt_wall_adv")).

%% Emit zero-libc syscall utilities: rt_write_all, rt_cstr_len, rt_cstr_eq, rt_write_cstr, rt_fatal, backtrace symbolizer, and rt_write_u64.
xa_rt_emit_sys_helpers_onto(Acc) ->
    xa_asm(xa_rt_emit_sec_helpers_onto(Acc), label("rt_write_all"), push(7), push(6), push(2), label("rt_wall_loop"), cmp_ri(2, 0), fun xa_rt_emit_wall_ok_chk_onto/1, mov_ri(0, 1), syscall(), cmp_ri(0, 0), fun xa_rt_emit_wall_res_chk_onto/1, add_rr(6, 0), sub_rr(2, 0), jmp("rt_wall_loop"), label("rt_wall_done"), pop(2), pop(6), pop(7), ret(), label("rt_cstr_len"), mov_ri(0, 0), label("rt_csl_loop"), movzx_rx8(1, 7, 0), cmp_ri(1, 0), jcc("e", "rt_csl_done"), add_ri(0, 1), jmp("rt_csl_loop"), label("rt_csl_done"), ret(), label("rt_cstr_eq"), mov_ri(1, 0), label("rt_cse_loop"), movzx_rx8(0, 7, 1), movzx_rx8(2, 6, 1), cmp_rr(0, 2), jcc("ne", "rt_cse_no"), cmp_ri(0, 0), jcc("e", "rt_cse_yes"), add_ri(1, 1), jmp("rt_cse_loop"), label("rt_cse_yes"), mov_ri(0, 1), ret(), label("rt_cse_no"), mov_ri(0, 0), ret(), label("rt_write_cstr"), push(7), push(6), mov_rr(7, 6), call("rt_cstr_len"), mov_rr(2, 0), pop(6), pop(7), jmp("rt_write_all"), fun xa_rt_emit_fatal_entry_onto/1, push(5), mov_rr(5, 4), push(7), mov_ri(7, 2), lea_rip(6, "rt_msg_err_pfx"), call("rt_write_cstr"), mov_rm(6, 5, -8), mov_ri(7, 2), call("rt_write_cstr"), pop(7), call("rt_cstr_len"), cmp_ri(0, 0), jcc("e", "rt_fatal_nl_emit"), sub_ri(0, 1), movzx_rx8(1, 7, 0), cmp_ri(1, 10), jcc("e", "rt_fatal_bt"), label("rt_fatal_nl_emit"), mov_ri(7, 2), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), label("rt_fatal_bt"), call("rt_print_backtrace"), mov_ri(0, 231), mov_ri(7, 1), syscall(), label("rt_bt_scan_tbl"), cmp_ri(6, 0), jcc("e", "rt_btst_ret"), cmp_rr(7, 2), jcc("ae", "rt_btst_ret"), label("rt_btst_loop"), mov_rm(10, 6, 0), cmp_ri(10, 0), jcc("e", "rt_btst_ret"), mov_rm(11, 6, 8), mov_rm(11, 11, 8), cmp_rr(11, 7), jcc("a", "rt_btst_next"), cmp_rr(11, 8), jcc("be", "rt_btst_next"), mov_rr(8, 11), mov_rr(9, 10), label("rt_btst_next"), add_ri(6, 24), jmp("rt_btst_loop"), label("rt_btst_ret"), ret(), label("rt_bt_scan_any"), cmp_ri(6, 0), jcc("e", "rt_btst_ret"), mov_rr(1, 6), label("rt_bta_end"), mov_rm(10, 6, 0), cmp_ri(10, 0), jcc("e", "rt_bta_term"), add_ri(6, 24), jmp("rt_bta_end"), label("rt_bta_term"), mov_rm(11, 6, 8), mov_ri(10, 1112817986), cmp_rr(11, 10), jcc("ne", "rt_bta_orig"), add_ri(6, 24), jmp("rt_bt_scan_tbl"), label("rt_bta_orig"), mov_rr(6, 1), jmp("rt_bt_scan_tbl"), label("rt_print_backtrace"), push(3), push(14), push(15), mov_rr(3, 5), mov_ri(14, 0), mov_ri(15, 0), label("rt_bt_loop"), cmp_ri(3, 4096), jcc("b", "rt_bt_done"), cmp_ri(14, 24), jcc("ae", "rt_bt_done"), mov_rm(7, 3, 8), mov_ri(8, 0), mov_ri(9, 0), lea_rip(6, "xa_exports_table"), lea_rip(2, "xa_init_program"), call("rt_bt_scan_any"), mov_rgs(6, 296), mov_rgs(2, 304), call("rt_bt_scan_any"), cmp_ri(9, 0), jcc("e", "rt_bt_next"), cmp_ri(15, 0), jcc("ne", "rt_bt_prfr"), mov_ri(15, 1), push(9), mov_ri(7, 2), lea_rip(6, "rt_msg_bt_hdr"), call("rt_write_cstr"), pop(9), label("rt_bt_prfr"), push(9), mov_ri(7, 2), lea_rip(6, "rt_msg_bt_at"), call("rt_write_cstr"), pop(6), mov_ri(7, 2), call("rt_write_cstr"), mov_ri(7, 2), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), add_ri(14, 1), label("rt_bt_next"), mov_rm(0, 3, 0), cmp_rr(0, 3), jcc("be", "rt_bt_done"), mov_rr(3, 0), jmp("rt_bt_loop"), label("rt_bt_done"), pop(15), pop(14), pop(3), ret(), label("rt_write_u64"), push(5), mov_rr(5, 4), sub_ri(4, 48), mov_mr(5, -8, 7), lea_rm(8, 5, -16), mov_rr(0, 6), mov_rr(9, 2), mov_ri(1, 10), mov_ri(10, 0), label("rt_wu_loop"), mov_ri(2, 0), div_r(1), add_ri(2, 48), sub_ri(8, 1), mov_mr8(8, 0, 2), add_ri(10, 1), cmp_ri(0, 0), jcc("ne", "rt_wu_loop"), cmp_rr(10, 9), jcc("l", "rt_wu_loop"), mov_rm(7, 5, -8), mov_rr(6, 8), mov_rr(2, 10), call("rt_write_all"), mov_rr(4, 5), pop(5), ret()).

%% Mark rt_perm_lock held in TLS[432] bit 0 and enforce the 512 MiB permanent-allocation size cap.
xa_rt_emit_pa_got_onto(Acc) ->
    xa_asm(Acc, label("rt_pa_got"), mov_rgs(9, 432), or_ri(9, 1), mov_gsr(432, 9), cmp_ri(7, 536870912), jcc("be", "rt_pa_szok"), mov_ri(9, 0), mov_mr(8, 0, 9), mov_rgs(9, 432), and_ri(9, -2), mov_gsr(432, 9), jmp("rt_prim_oob"), label("rt_pa_szok")).

%% Release rt_perm_lock and clear its unwind-tracking bit 0 in TLS[432].
xa_rt_emit_pa_unlock_onto(Acc) ->
    xa_asm(Acc, mov_mr(8, 0, 9), mov_rgs(9, 432), and_ri(9, -2), mov_gsr(432, 9)).

%% Verify rt_perm_grow's anonymous mmap succeeded, releasing rt_perm_lock before jumping to rt_io_err on failure.
xa_rt_emit_pg_mmap_chk_onto(Acc) ->
    xa_asm(Acc, syscall(), cmp_ri(0, 0), jcc("g", "rt_pg_ok"), pop(6), pop(7), lea_rip(8, "rt_perm_lock"), mov_ri(9, 0), fun xa_rt_emit_pa_unlock_onto/1, jmp("rt_io_err"), label("rt_pg_ok")).

%% Emit rt_perm_alloc: spinlock-serialized bump allocator for immortal non-GC'd runtime objects (grows in >=8 MiB chunks).
xa_rt_emit_perm_alloc_onto(Acc) ->
    xa_asm(Acc, label("rt_perm_alloc"), lea_rip(8, "rt_perm_lock"), label("rt_pa_spin"), mov_ri(9, 1), lock_xchg_mr(8, 0, 9), cmp_ri(9, 0), jcc("e", "rt_pa_got"), pause(), jmp("rt_pa_spin"), fun xa_rt_emit_pa_got_onto/1, mov_rrip(0, "rt_perm_ptr"), mov_rr(1, 0), add_rr(1, 7), mov_rrip(2, "rt_perm_end"), cmp_rr(1, 2), jcc("a", "rt_perm_grow"), mov_ripr("rt_perm_ptr", 1), mov_ri(9, 0), fun xa_rt_emit_pa_unlock_onto/1, ret(), label("rt_perm_grow"), push(7), mov_ri(6, 8388608), cmp_rr(7, 6), jcc("b", "rt_pg_mm"), mov_rr(6, 7), add_ri(6, 4096), label("rt_pg_mm"), push(6), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_emit_pg_mmap_chk_onto/1, pop(6), pop(7), add_rr(6, 0), mov_ripr("rt_perm_end", 6), mov_rr(1, 0), add_rr(1, 7), mov_ripr("rt_perm_ptr", 1), lea_rip(8, "rt_perm_lock"), mov_ri(9, 0), fun xa_rt_emit_pa_unlock_onto/1, ret()).

%% Entry guard for rt_alloc rejecting single-object heap requests above 512 MiB.
xa_rt_emit_alloc_chk_onto(Acc) ->
    xa_asm(Acc, label("rt_alloc"), cmp_ri(7, 536870912), jcc("a", "rt_prim_oob")).

%% Execute an mmap syscall and abort via rt_io_err on negative/zero return.
xa_rt_emit_mmap_chk_onto(Acc) ->
    xa_asm(Acc, syscall(), cmp_ri(0, 0), jcc("le", "rt_io_err")).

%% Execute a GC semispace/remset mmap syscall and raise rt_gc_oom on failure.
xa_rt_emit_gc_mmap_chk_onto(Acc) ->
    xa_asm(Acc, syscall(), cmp_ri(0, 0), jcc("le", "rt_gc_oom")).

%% Mark the active with-arena frame dirty (bit 0 of flags) if a write stores a nursery pointer outside the current arena.
xa_rt_emit_arena_write_chk_onto(Acc) ->
    xa_asm(Acc, mov_rgs(10, 65496), cmp_ri(10, 0), jcc("e", "rt_cs_noarena"), mov_rgs(11, 63424), cmp_rr(2, 11), jcc("b", "rt_cs_noarena"), cmp_rr(2, 12), jcc("ae", "rt_cs_noarena"), mov_rgs(11, 65488), cmp_rr(7, 11), jcc("b", "rt_cs_dirty"), cmp_rr(7, 12), jcc("b", "rt_cs_noarena"), label("rt_cs_dirty"), sub_ri(10, 1), shl_ri(10, 5), mov_rgs(11, 0), lea_rm(11, 11, 63424), add_rr(11, 10), mov_rm(10, 11, 16), or_ri(10, 1), mov_mr(11, 16, 10), label("rt_cs_noarena")).

%% Emit fast bump allocator rt_alloc (r12/r13) and generational write barriers rt_cell_set / rt_rem_slot with dynamic remembered-set growth.
xa_rt_emit_gc_alloc_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_alloc_chk_onto/1, mov_rr(0, 12), add_rr(0, 7), cmp_rr(0, 13), jcc("a", "rt_alloc_slow"), mov_rr(1, 12), mov_rr(12, 0), mov_rr(0, 1), ret(), fun xa_rt_emit_alloc_slow_onto/1, label("rt_cell_set"), add_ri(7, 3), label("rt_rem_slot"), mov_mr(7, 0, 6), mov_rr(0, 6), test_ri(6, 7), jcc("e", "rt_cs_ret"), mov_rr(1, 6), and_ri(1, 7), cmp_ri(1, 7), jcc("e", "rt_cs_ret"), mov_rr(2, 6), and_ri(2, -8), mov_rgs(8, 16), cmp_rr(2, 8), jcc("b", "rt_cs_ret"), mov_rgs(9, 24), cmp_rr(2, 9), jcc("ae", "rt_cs_ret"), fun xa_rt_emit_arena_write_chk_onto/1, mov_rr(1, 7), cmp_rr(1, 8), jcc("b", "rt_cs_rec"), cmp_rr(1, 9), jcc("b", "rt_cs_ret"), label("rt_cs_rec"), mov_rgs(10, 128), mov_rgs(11, 136), cmp_rr(10, 11), jcc("b", "rt_cs_store"), push(0), push(1), shl_ri(11, 1), push(11), mov_rr(6, 11), shl_ri(6, 3), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_emit_gc_mmap_chk_onto/1, mov_rr(8, 0), mov_rr(7, 0), mov_rgs(6, 120), mov_rgs(1, 128), rep_movsq(), push(8), mov_rgs(7, 120), mov_rgs(6, 136), shl_ri(6, 3), mov_ri(0, 11), syscall(), pop(8), pop(11), mov_gsr(120, 8), mov_gsr(136, 11), pop(1), pop(0), mov_rgs(10, 128), label("rt_cs_store"), mov_rgs(8, 120), mov_xr64(8, 10, 1), add_ri(10, 1), mov_gsr(128, 10), label("rt_cs_ret"), ret(), fun xa_rt_emit_gc_copy_onto/1).

%% Emit the Cheney forwarding-pointer copier for minor and major GC, preserving r11 for the scan cursor.
xa_rt_emit_gc_copy_onto(Acc) ->
    xa_asm(Acc, label("rt_gc_copy"), mov_rr(0, 7), test_ri(7, 7), jcc("e", "rt_gcc_ret"), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 7), jcc("e", "rt_gcc_ret"), mov_rr(6, 7), and_ri(6, -8), cmp_rr(6, 14), jcc("b", "rt_gcc_chkold"), cmp_rr(6, 15), jcc("b", "rt_gcc_in"), label("rt_gcc_chkold"), mov_rgs(10, 96), cmp_ri(10, 0), jcc("e", "rt_gcc_ret"), mov_rgs(10, 40), cmp_rr(6, 10), jcc("b", "rt_gcc_ret"), mov_rgs(10, 48), cmp_rr(6, 10), jcc("ae", "rt_gcc_ret"), label("rt_gcc_in"), mov_rm(2, 6, 0), test_ri(2, 7), jcc("e", "rt_gcc_move"), mov_rr(0, 2), ret(), label("rt_gcc_move"), mov_rr(9, 6), mov_rr(0, 3), or_rr(0, 1), mov_rr(1, 2), shr_ri(1, 11), cmp_ri(1, 3), jcc("ne", "rt_gcc_bulk"), mov_rm(8, 6, 8), mov_rm(10, 6, 16), mov_mr(3, 0, 2), mov_mr(3, 8, 8), mov_mr(3, 16, 10), add_ri(3, 24), mov_mr(9, 0, 0), ret(), label("rt_gcc_bulk"), mov_rr(7, 3), rep_movsq(), mov_rr(3, 7), mov_mr(9, 0, 0), label("rt_gcc_ret"), ret(), fun xa_rt_emit_gc_main_part1_onto/1).

%% Emit rt_gc entry: record allocation bytes and choose minor (promote young->old) vs major (grow+mmap new old to-space) collection.
xa_rt_emit_gc_main_part1_onto(Acc) ->
    xa_asm(Acc, label("rt_gc"), push(5), mov_rr(5, 4), mov_ri(0, 0), push(0), push(3), push(14), push(15), sub_ri(4, 64), mov_mr(5, -40, 7), mov_rgs(14, 16), mov_rgs(15, 24), mov_rr(0, 12), sub_rr(0, 14), mov_rgs(1, 176), add_rr(1, 0), mov_gsr(176, 1), cmp_ri(7, -1), jcc("ne", "rt_gc_chkmin"), mov_ri(7, 0), mov_mr(5, -40, 7), jmp("rt_gc_major"), label("rt_gc_chkmin"), mov_rgs(1, 32), shr_ri(1, 1), cmp_rr(7, 1), jcc("a", "rt_gc_major"), mov_rgs(1, 56), add_rr(1, 0), mov_rgs(2, 48), cmp_rr(1, 2), jcc("a", "rt_gc_major"), mov_ri(1, 0), mov_gsr(96, 1), mov_rgs(3, 56), mov_mr(5, -64, 3), mov_rgs(8, 40), mov_mr(5, -48, 8), jmp("rt_gc_scan_roots"), label("rt_gc_major"), mov_ri(1, 1), mov_gsr(96, 1), mov_rgs(8, 56), mov_rgs(9, 40), sub_rr(8, 9), add_rr(8, 0), add_rr(8, 7), add_ri(8, 4096), mov_rr(9, 7), shl_ri(9, 2), cmp_rr(9, 8), jcc("be", "rt_gc_msz"), mov_rr(8, 9), label("rt_gc_msz"), mov_rgs(6, 80), mov_rgs(9, 32), add_rr(6, 9), label("rt_gc_growloop"), cmp_rr(6, 8), jcc("ae", "rt_gc_mmap"), fun xa_rt_emit_gc_grow_cap_onto/1, jmp("rt_gc_growloop"), label("rt_gc_mmap"), mov_mr(5, -56, 6), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_emit_gc_mmap_chk_onto/1, mov_mr(5, -48, 0), mov_mr(5, -64, 0), mov_rr(3, 0), fun xa_rt_emit_gc_main_part2_onto/1).

%% Double major-GC to-space size while enforcing the 4 GiB hard heap ceiling (rt_gc_oom).
xa_rt_emit_gc_grow_cap_onto(Acc) ->
    xa_asm(Acc, shl_ri(6, 1), mov_ri(10, 4294967296), cmp_rr(6, 10), jcc("a", "rt_gc_oom")).

%% Emit rt_gc root scanning: walk GC-tagged stack frames, TLS roots, JIT global chains, static/mutable/unfrozen-const globals, and remembered set.
xa_rt_emit_gc_main_part2_onto(Acc) ->
    xa_asm(Acc, label("rt_gc_scan_roots"), mov_rm(0, 5, 0), mov_mr(5, -72, 0), label("rt_gc_frloop"), mov_rm(0, 5, -72), cmp_ri(0, 0), jcc("e", "rt_gc_roots_static"), mov_rm(1, 0, -8), mov_mr(5, -88, 1), mov_ri(2, 1), mov_mr(5, -80, 2), label("rt_gc_slloop"), mov_rm(2, 5, -80), mov_rm(1, 5, -88), cmp_rr(2, 1), jcc("g", "rt_gc_frnext"), mov_rm(11, 5, -72), mov_rr(0, 2), add_ri(0, 1), shl_ri(0, 3), sub_rr(11, 0), mov_rm(7, 11, 0), call("rt_gc_copy"), mov_mr(11, 0, 0), mov_rm(2, 5, -80), add_ri(2, 1), mov_mr(5, -80, 2), jmp("rt_gc_slloop"), label("rt_gc_frnext"), mov_rm(0, 5, -72), mov_rm(0, 0, 0), mov_mr(5, -72, 0), jmp("rt_gc_frloop"), label("rt_gc_roots_static"), mov_rgs(11, 0), add_ri(11, 232), lea_rm(10, 11, 32), call("rt_gc_scan_range"), mov_rgs(11, 0), add_ri(11, 65480), lea_rm(10, 11, 8), call("rt_gc_scan_range"), mov_rgs(11, 0), add_ri(11, 69648), lea_rm(10, 11, 8), call("rt_gc_scan_range"), mov_rgs(11, 280), mov_rgs(10, 288), cmp_rr(11, 10), jcc("ae", "rt_gc_nojit"), call("rt_gc_scan_range"), label("rt_gc_nojit"), mov_rgs(11, 480), mov_rgs(10, 488), cmp_rr(11, 10), jcc("ae", "rt_gc_nojit2"), call("rt_gc_scan_range"), label("rt_gc_nojit2"), fun xa_rt_emit_gc_jchain_onto/1, mov_rgs(10, 200), cmp_ri(10, 0), jcc("le", "rt_gc_chkmain"), mov_rgs(11, 0), add_ri(11, 512), shl_ri(10, 3), add_rr(10, 11), call("rt_gc_scan_range"), label("rt_gc_chkmain"), mov_rgs(0, 272), cmp_ri(0, 0), jcc("ne", "rt_gc_remscan"), lea_rip(11, "rt_static_roots_start"), lea_rip(10, "rt_static_roots_end"), call("rt_gc_scan_range"), lea_rip(11, "xa_mut_globals_start"), lea_rip(10, "xa_mut_globals_end"), call("rt_gc_scan_range"), mov_rrip(0, "rt_const_frozen"), cmp_ri(0, 0), jcc("ne", "rt_gc_remscan"), lea_rip(11, "xa_const_globals_start"), lea_rip(10, "xa_const_globals_end"), call("rt_gc_scan_range"), label("rt_gc_remscan"), mov_rgs(0, 96), cmp_ri(0, 0), jcc("ne", "rt_gc_cheney"), mov_rgs(10, 128), cmp_ri(10, 0), jcc("le", "rt_gc_cheney"), mov_rgs(11, 120), shl_ri(10, 3), add_rr(10, 11), label("rt_gc_remloop"), cmp_rr(11, 10), jcc("ae", "rt_gc_cheney"), mov_rm(8, 11, 0), push(10), push(8), mov_rm(7, 8, 0), call("rt_gc_copy"), pop(8), pop(10), mov_mr(8, 0, 0), add_ri(11, 8), jmp("rt_gc_remloop"), fun xa_rt_emit_gc_main_part3_onto/1).

%% Walk the per-thread linked list of active 32 MiB JIT arenas (TLS[400]) and scan each arena's live globals range.
xa_rt_emit_gc_jchain_onto(Acc) ->
    xa_asm(Acc, mov_rgs(8, 400), label("rt_gc_jchain_loop"), cmp_ri(8, 0), jcc("e", "rt_gc_jchain_done"), mov_rm(11, 8, 33554408), mov_rm(10, 8, 33554416), cmp_rr(11, 10), jcc("ae", "rt_gc_jchain_next"), mov_rgs(9, 280), cmp_rr(11, 9), jcc("e", "rt_gc_jchain_next"), mov_rgs(9, 480), cmp_rr(11, 9), jcc("e", "rt_gc_jchain_next"), push(8), push(8), call("rt_gc_scan_range"), pop(8), pop(8), label("rt_gc_jchain_next"), mov_rm(8, 8, 33554424), jmp("rt_gc_jchain_loop"), label("rt_gc_jchain_done")).

%% Adaptively double the young nursery (up to 32 MiB main / 16 MiB pool) after minor GC when live survival exceeds 25% of nursery.
%% Moving the reserved main nursery unmaps its whole with-arena reservation and disables region growth (rt_nur_rsv_* = 0).
xa_rt_emit_gc_nursery_grow_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 272), cmp_ri(0, 1), jcc("e", "rt_gc_ng_skip"), mov_ri(1, 33554432), cmp_ri(0, 0), jcc("e", "rt_gc_ng_cap"), mov_ri(1, 16777216), label("rt_gc_ng_cap"), mov_rgs(2, 80), cmp_rr(1, 2), jcc("be", "rt_gc_ng_chk"), mov_rr(1, 2), label("rt_gc_ng_chk"), mov_rgs(6, 32), cmp_rr(6, 1), jcc("ae", "rt_gc_ng_skip"), mov_rr(7, 6), shr_ri(7, 2), mov_rgs(8, 184), cmp_rr(8, 7), jcc("be", "rt_gc_ng_skip"), shl_ri(6, 1), cmp_rr(6, 1), jcc("be", "rt_gc_ng_mmap"), mov_rr(6, 1), label("rt_gc_ng_mmap"), mov_mr(5, -96, 6), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, -4096), jcc("a", "rt_gc_ng_skip"), mov_rr(14, 0), mov_rgs(7, 16), mov_rgs(6, 32), mov_rrip(0, "rt_nur_rsv_base"), cmp_rr(0, 7), jcc("ne", "rt_gc_ng_unmap"), mov_rrip(6, "rt_nur_rsv_end"), sub_rr(6, 7), mov_ri(0, 0), mov_ripr("rt_nur_rsv_base", 0), mov_ripr("rt_nur_rsv_end", 0), label("rt_gc_ng_unmap"), mov_ri(0, 11), syscall(), mov_rm(1, 5, -96), mov_rr(15, 14), add_rr(15, 1), mov_gsr(16, 14), mov_gsr(24, 15), mov_gsr(32, 1), label("rt_gc_ng_skip")).

%% Emit header-subtag comparisons for single-root-at-offset-8 objects (cell 40, sym 24, slice 200, f64s 120, i64s 152, future 176).
xa_rt_emit_slot8_branches_onto(Target, Acc) ->
    xa_asm(Acc, cmp_ri(0, 40), jcc("e", Target), cmp_ri(0, 24), jcc("e", Target), cmp_ri(0, 200), jcc("e", Target), cmp_ri(0, 120), jcc("e", Target), cmp_ri(0, 152), jcc("e", Target), cmp_ri(0, 176), jcc("e", Target)).

%% Emit Cheney BFS heap scan, weak-symbol table sweeping (rt_gc_sweep_weak_syms), stats update, major semispace swap, and rt_gc_scan_range.
xa_rt_emit_gc_main_part3_onto(Acc) ->
    xa_asm(Acc, label("rt_gc_cheney"), mov_rm(11, 5, -64), cmp_rr(11, 3), jcc("ae", "rt_gc_finish"), mov_rm(0, 11, 0), mov_rr(1, 0), shr_ri(1, 8), add_rr(1, 11), mov_mr(5, -64, 1), and_ri(0, 248), cmp_ri(0, 8), jcc("e", "rt_gc_ch_pair"), xa_rt_emit_slot8_branches_onto("rt_gc_ch_cell"), cmp_ri(0, 32), jcc("e", "rt_gc_ch_clo"), cmp_ri(0, 104), jcc("e", "rt_gc_ch_vec"), cmp_ri(0, 168), jcc("e", "rt_gc_ch_s16"), cmp_ri(0, 232), jcc("e", "rt_gc_ch_hnode"), jmp("rt_gc_cheney"), label("rt_gc_ch_hnode"), mov_rm(10, 5, -64), add_ri(11, 16), call("rt_gc_scan_range"), jmp("rt_gc_cheney"), label("rt_gc_ch_vec"), mov_rm(10, 11, 8), shl_ri(10, 3), add_ri(11, 16), add_rr(10, 11), call("rt_gc_scan_range"), jmp("rt_gc_cheney"), label("rt_gc_ch_s16"), mov_rm(7, 11, 16), call("rt_gc_copy"), mov_mr(11, 16, 0), jmp("rt_gc_cheney"), label("rt_gc_ch_pair"), mov_rm(7, 11, 8), call("rt_gc_copy"), mov_mr(11, 8, 0), mov_rm(7, 11, 16), call("rt_gc_copy"), mov_mr(11, 16, 0), jmp("rt_gc_cheney"), label("rt_gc_ch_cell"), mov_rm(7, 11, 8), call("rt_gc_copy"), mov_mr(11, 8, 0), jmp("rt_gc_cheney"), label("rt_gc_ch_clo"), mov_rm(10, 11, 24), add_ri(10, 1), shl_ri(10, 3), add_ri(11, 32), add_rr(10, 11), call("rt_gc_scan_range"), jmp("rt_gc_cheney"), label("rt_gc_finish"), mov_rrip(0, "rt_multicore_active"), cmp_ri(0, 0), jcc("ne", "rt_gc_stats_up"), mov_rgs(0, 104), mov_rgs(1, 96), cmp_ri(1, 0), jcc("e", "rt_gc_chkws"), mov_rgs(2, 112), or_rr(0, 2), label("rt_gc_chkws"), cmp_ri(0, 0), jcc("e", "rt_gc_stats_up"), call("rt_gc_sweep_weak_syms"), label("rt_gc_stats_up"), mov_ri(0, 0), mov_gsr(128, 0), mov_rm(8, 5, -48), mov_rr(0, 3), sub_rr(0, 8), mov_gsr(184, 0), mov_rgs(1, 192), cmp_rr(0, 1), jcc("be", "rt_gc_nopk"), mov_gsr(192, 0), label("rt_gc_nopk"), mov_rgs(1, 144), add_ri(1, 1), mov_gsr(144, 1), mov_rgs(0, 96), cmp_ri(0, 0), jcc("ne", "rt_gc_fin_major"), mov_rgs(1, 152), add_ri(1, 1), mov_gsr(152, 1), mov_gsr(56, 3), fun xa_rt_emit_gc_nursery_grow_onto/1, xa_rt_emit_gc_nursery_shrink_onto("rt_gc_nshr_mn"), call("rt_gc_sync_arenas"), mov_rr(12, 14), mov_rr(13, 15), 'xa-rt-epi-onto', label("rt_gc_fin_major"), mov_rgs(1, 160), add_ri(1, 1), mov_gsr(160, 1), mov_rgs(7, 40), cmp_ri(7, 0), jcc("e", "rt_gc_swap"), mov_rgs(6, 48), sub_rr(6, 7), mov_ri(0, 11), syscall(), label("rt_gc_swap"), mov_rm(8, 5, -48), mov_rm(9, 5, -56), mov_gsr(40, 8), mov_gsr(64, 8), add_rr(8, 9), mov_gsr(48, 8), mov_gsr(72, 8), mov_gsr(56, 3), mov_rgs(0, 184), shl_ri(0, 1), mov_rgs(1, 80), label("rt_gc_semiup"), cmp_rr(0, 1), jcc("b", "rt_gc_semidn"), shl_ri(1, 1), jmp("rt_gc_semiup"), label("rt_gc_semidn"), mov_gsr(80, 1), xa_rt_emit_gc_nursery_shrink_onto("rt_gc_nshr_mj"), call("rt_gc_sync_arenas"), mov_rr(12, 14), mov_rr(13, 15), 'xa-rt-epi-onto', label("rt_gc_sweep_weak_syms"), mov_ri(9, 0), xa_rt_emit_symtab_base_onto(11), mov_ri(1, 0), mov_rgs(7, 40), mov_rgs(6, 48), label("rt_ws_bkt"), cmp_ri(1, 16384), jcc("ae", "rt_ws_done"), mov_rr(8, 11), mov_rm(0, 8, 0), label("rt_ws_walk"), cmp_ri(0, 0), jcc("e", "rt_ws_bnext"), mov_rm(2, 0, 24), cmp_rr(0, 14), jcc("b", "rt_ws_chkold"), cmp_rr(0, 15), jcc("b", "rt_ws_incol"), label("rt_ws_chkold"), mov_rgs(10, 96), cmp_ri(10, 0), jcc("e", "rt_ws_keep"), cmp_rr(0, 7), jcc("b", "rt_ws_keep"), cmp_rr(0, 6), jcc("ae", "rt_ws_keep"), label("rt_ws_incol"), mov_rm(10, 0, 0), test_ri(10, 7), jcc("e", "rt_ws_dead"), and_ri(10, -8), mov_mr(8, 0, 10), mov_mr(10, 24, 2), lea_rm(8, 10, 24), mov_ri(9, 1), mov_rr(0, 2), jmp("rt_ws_walk"), label("rt_ws_dead"), mov_mr(8, 0, 2), mov_rgs(10, 168), add_ri(10, 1), mov_gsr(168, 10), mov_rr(0, 2), jmp("rt_ws_walk"), label("rt_ws_keep"), lea_rm(8, 0, 24), mov_rr(0, 2), jmp("rt_ws_walk"), label("rt_ws_bnext"), add_ri(11, 8), add_ri(1, 1), jmp("rt_ws_bkt"), label("rt_ws_done"), mov_ri(10, 0), mov_gsr(104, 10), mov_rgs(10, 96), cmp_ri(10, 0), jcc("ne", "rt_ws_setold"), cmp_ri(9, 0), jcc("e", "rt_ws_ret"), label("rt_ws_setold"), mov_gsr(112, 9), label("rt_ws_ret"), ret(), label("rt_gc_scan_range"), label("rt_gcsr_loop"), cmp_rr(11, 10), jcc("ae", "rt_gcsr_done"), push(10), mov_rm(7, 11, 0), call("rt_gc_copy"), pop(10), mov_mr(11, 0, 0), add_ri(11, 8), jmp("rt_gcsr_loop"), label("rt_gcsr_done"), ret()).

%% Skip the nursery reservation (jump to rt_itt_nmap1) unless getrlimit(res) succeeds with an unlimited soft limit:
%% a finite RLIMIT_AS (9) or RLIMIT_DATA (2, which counts private anonymous mappings) must not be eaten by it.
xa_rt_emit_itt_rlim_inf_onto(Res, Acc) ->
    xa_asm(Acc, sub_ri(4, 16), lea_rm(6, 5, -64), mov_ri(7, Res), mov_ri(0, 97), syscall(), mov_rm(6, 5, -64), add_ri(4, 16), cmp_ri(0, 0), jcc("ne", "rt_itt_nmap1"), cmp_ri(6, -1), jcc("ne", "rt_itt_nmap1")).

%% Map the thread nursery of soft size [rbp-40]; rax = base. The main thread (kind [rbp-16] = 0) first tries to reserve
%% 4x that size as demand-paged MAP_NORESERVE memory and records it in rt_nur_rsv_base/end, so a with-arena scope that
%% outgrows the nursery keeps bump-allocating there (xa-rt-emit-arena-grow-onto) instead of copying its live
%% temporaries in a minor GC. Isolated sandbox workers (rt_opt_sbworker != 0, whose RLIMIT_AS is installed later and
%% whose region growth is disabled), finite RLIMIT_AS/RLIMIT_DATA, or mapping failure fall back to mapping just the
%% nursery with no growth.
xa_rt_emit_itt_nursery_map_onto(Acc) ->
    xa_asm(Acc, mov_rm(2, 5, -16), cmp_ri(2, 0), jcc("ne", "rt_itt_nmap1"), mov_rrip(2, "rt_opt_sbworker"), cmp_ri(2, 0), jcc("ne", "rt_itt_nmap1"), xa_rt_emit_itt_rlim_inf_onto(9), xa_rt_emit_itt_rlim_inf_onto(2), mov_rm(6, 5, -40), shl_ri(6, 2), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 16418), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, -4096), jcc("a", "rt_itt_nmap1"), mov_ripr("rt_nur_rsv_base", 0), mov_rm(6, 5, -40), shl_ri(6, 2), add_rr(6, 0), mov_ripr("rt_nur_rsv_end", 6), jmp("rt_itt_nrsv"), label("rt_itt_nmap1"), mov_rm(6, 5, -40), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), fun xa_rt_itt_chk/1, label("rt_itt_nrsv")).

%% Emit rt_init_thread_tls (map TLS, nursery, old space, remset; set GS) and rt_init (bootstrap static values, t symbol, and 256 1-byte cached strings).
xa_rt_emit_init_onto(Acc) ->
    xa_asm(Acc, label("rt_init_thread_tls"), push(5), mov_rr(5, 4), sub_ri(4, 48), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_mr(5, -24, 2), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, xa_rt_tls_size()), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), fun xa_rt_itt_chk/1, mov_mr(5, -32, 0), mov_rr(6, 0), mov_ri(7, 4097), mov_ri(0, 158), syscall(), mov_rm(0, 5, -32), mov_gsr(0, 0), mov_rm(0, 5, -24), mov_gsr(8, 0), mov_rm(0, 5, -16), mov_gsr(272, 0), mov_ri(1, 7), mov_gsr(232, 1), mov_gsr(240, 1), mov_gsr(248, 1), mov_gsr(256, 1), mov_gsr(65480, 1), mov_gsr(69648, 1), mov_rm(6, 5, -8), mov_gsr(80, 6), mov_ri(1, 33554432), mov_rm(2, 5, -16), cmp_ri(2, 0), jcc("e", "rt_itt_nsz"), mov_ri(1, 8388608), cmp_ri(2, 2), jcc("e", "rt_itt_nsz"), mov_ri(1, 262144), label("rt_itt_nsz"), cmp_rr(6, 1), jcc("ae", "rt_itt_nmm"), mov_rr(1, 6), label("rt_itt_nmm"), mov_mr(5, -40, 1), mov_gsr(32, 1), fun xa_rt_emit_itt_nursery_map_onto/1, mov_rr(12, 0), mov_gsr(16, 0), mov_rm(6, 5, -40), add_rr(0, 6), mov_rr(13, 0), mov_gsr(24, 0), mov_rm(6, 5, -8), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), fun xa_rt_itt_chk/1, mov_gsr(40, 0), mov_gsr(56, 0), mov_gsr(64, 0), mov_rm(6, 5, -8), add_rr(0, 6), mov_gsr(48, 0), mov_gsr(72, 0), mov_ri(6, 65536), mov_ri(11, 8192), mov_rm(2, 5, -16), cmp_ri(2, 0), jcc("e", "rt_itt_rmm"), mov_ri(6, 16384), mov_ri(11, 2048), cmp_ri(2, 2), jcc("e", "rt_itt_rmm"), mov_ri(6, 4096), mov_ri(11, 512), label("rt_itt_rmm"), push(11), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), fun xa_rt_itt_chk/1, pop(11), mov_gsr(120, 0), mov_gsr(136, 11), mov_ri(0, 0), mov_gsr(128, 0), mov_gsr(480, 0), mov_gsr(488, 0), mov_gsr(88, 0), mov_gsr(216, 0), mov_gsr(312, 0), mov_gsr(496, 0), mov_gsr(504, 0), mov_gsr(65472, 0), mov_gsr(65488, 0), mov_gsr(65496, 0), mov_gsr(65504, 0), mov_gsr(65512, 0), mov_gsr(65520, 0), mov_gsr(65528, 0), mov_gsr(69632, 0), mov_gsr(69640, 0), mov_rm(0, 5, -32), mov_rr(4, 5), pop(5), ret(), label("rt_init"), xa_rt_pro_with(3, 64), mov_rrip(7, "rt_semi_size"), mov_ri(6, 0), mov_ri(2, 1), fun xa_rt_emit_init_sec_onto/1, lea_rip(0, "rt_map_empty"), add_ri(0, 5), mov_ripr("rt_val_empty_map", 0), lea_rip(0, "rt_str_empty"), add_ri(0, 2), mov_ripr("rt_val_empty_str", 0), lea_rip(0, "rt_str_nil"), add_ri(0, 2), mov_ripr("rt_val_nil_str", 0), lea_rip(0, "rt_str_t"), add_ri(0, 2), lea_rip(1, "rt_sym_t"), mov_mr(1, 8, 0), lea_rip(7, "rt_str_t"), add_ri(7, 16), mov_ri(6, 1), call("rt_hash_lower"), lea_rip(1, "rt_sym_t"), mov_mr(1, 16, 0), and_ri(0, 16383), xa_rt_emit_symtab_base_onto(2), mov_xr64(2, 0, 1), add_ri(1, 3), mov_ripr("rt_val_t", 1), mov_ri(7, 6144), call("rt_perm_alloc"), lea_rip(8, "xa_bss_base"), add_ri(8, 33280), mov_ri(1, 0), label("rt_init_csloop"), cmp_ri(1, 256), jcc("ge", "rt_init_done"), mov_ri(2, 6160), mov_mr(0, 0, 2), mov_ri(2, 1), mov_mr(0, 8, 2), mov_mr8(0, 16, 1), mov_ri(2, 0), mov_mr8(0, 17, 2), mov_rr(9, 0), add_ri(9, 2), mov_xr64(8, 1, 9), add_ri(0, 24), add_ri(1, 1), jmp("rt_init_csloop"), label("rt_init_done"), 'xa-rt-epi-onto', fun xa_rt_emit_freeze_multicore_onto/1).

%% Emit rt_freeze_val (copy graphs to perm heap), rt_freeze_const_globals, and rt_enter_multicore (promote weak symbols to perm before spawning threads).
xa_rt_emit_freeze_multicore_onto(Acc) ->
    xa_asm(Acc, label("rt_freeze_val"), mov_rr(0, 7), test_ri(7, 7), jcc("e", "rt_fv_ret"), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 7), jcc("e", "rt_fv_ret"), mov_rr(6, 7), and_ri(6, -8), mov_rgs(8, 16), cmp_rr(6, 8), jcc("b", "rt_fv_chkold"), mov_rgs(8, 24), cmp_rr(6, 8), jcc("b", "rt_fv_do"), label("rt_fv_chkold"), mov_rgs(8, 40), cmp_rr(6, 8), jcc("b", "rt_fv_ret"), mov_rgs(8, 48), cmp_rr(6, 8), jcc("ae", "rt_fv_ret"), label("rt_fv_do"), call("rt_sb_stkchk"), push(5), mov_rr(5, 4), sub_ri(4, 48), mov_mr(5, -8, 6), mov_mr(5, -16, 1), mov_rm(7, 6, 0), shr_ri(7, 8), mov_mr(5, -32, 7), call("rt_perm_alloc"), mov_mr(5, -24, 0), mov_rr(7, 0), mov_rm(6, 5, -8), mov_rm(1, 5, -32), shr_ri(1, 3), rep_movsq(), mov_rm(1, 5, -16), cmp_ri(1, 1), jcc("e", "rt_fv_pair"), mov_rm(8, 5, -24), mov_rm(0, 8, 0), and_ri(0, 248), cmp_ri(0, 104), jcc("e", "rt_fv_slots"), cmp_ri(0, 232), jcc("e", "rt_fv_slots"), cmp_ri(0, 168), jcc("e", "rt_fv_s16"), xa_rt_emit_slot8_branches_onto("rt_fv_slot8"), cmp_ri(0, 32), jcc("e", "rt_fv_closure"), jmp("rt_fv_done"), label("rt_fv_slot8"), mov_rm(7, 8, 8), call("rt_freeze_val"), mov_rm(8, 5, -24), mov_mr(8, 8, 0), jmp("rt_fv_done"), label("rt_fv_s16"), mov_rm(7, 8, 16), call("rt_freeze_val"), mov_rm(8, 5, -24), mov_mr(8, 16, 0), jmp("rt_fv_done"), label("rt_fv_pair"), mov_rm(8, 5, -24), mov_rm(7, 8, 8), call("rt_freeze_val"), mov_rm(8, 5, -24), mov_mr(8, 8, 0), mov_rm(7, 8, 16), call("rt_freeze_val"), mov_rm(8, 5, -24), mov_mr(8, 16, 0), jmp("rt_fv_done"), label("rt_fv_closure"), mov_ri(0, 40), jmp("rt_fv_slots_setup"), label("rt_fv_slots"), mov_ri(0, 16), label("rt_fv_slots_setup"), mov_mr(5, -40, 0), label("rt_fv_sloop"), mov_rm(0, 5, -40), mov_rm(1, 5, -32), cmp_rr(0, 1), jcc("ae", "rt_fv_done"), mov_rm(8, 5, -24), add_rr(8, 0), mov_rm(7, 8, 0), call("rt_freeze_val"), mov_rm(8, 5, -24), mov_rm(1, 5, -40), add_rr(8, 1), mov_mr(8, 0, 0), add_ri(1, 8), mov_mr(5, -40, 1), jmp("rt_fv_sloop"), label("rt_fv_done"), mov_rm(0, 5, -24), mov_rm(1, 5, -16), or_rr(0, 1), mov_rr(4, 5), pop(5), label("rt_fv_ret"), ret(), label("rt_freeze_const_globals"), mov_rrip(0, "rt_const_frozen"), cmp_ri(0, 0), jcc("ne", "rt_fcg_ret"), push(5), mov_rr(5, 4), sub_ri(4, 16), lea_rip(0, "xa_const_globals_start"), lea_rip(1, "xa_const_globals_end"), mov_mr(5, -8, 0), mov_mr(5, -16, 1), label("rt_fcg_loop"), mov_rm(8, 5, -8), mov_rm(9, 5, -16), cmp_rr(8, 9), jcc("ae", "rt_fcg_done"), mov_rm(7, 8, 0), call("rt_freeze_val"), mov_rm(8, 5, -8), mov_mr(8, 0, 0), add_ri(8, 8), mov_mr(5, -8, 8), jmp("rt_fcg_loop"), label("rt_fcg_done"), mov_ri(0, 1), mov_ripr("rt_const_frozen", 0), mov_rr(4, 5), pop(5), label("rt_fcg_ret"), ret(), label("rt_enter_multicore"), mov_rrip(0, "rt_multicore_active"), cmp_ri(0, 0), jcc("ne", "rt_em_fastret"), mov_rgs(0, 104), mov_rgs(1, 112), or_rr(0, 1), cmp_ri(0, 0), jcc("e", "rt_em_mark"), xa_rt_pro_with(3, 48), mov_ri(7, -1), call("rt_gc"), mov_ri(0, 0), mov_mr(5, -40, 0), label("rt_em_bkt"), mov_rm(1, 5, -40), cmp_ri(1, 16384), jcc("ae", "rt_em_rewrite"), xa_rt_emit_symtab_base_onto(8), shl_ri(1, 3), add_rr(8, 1), mov_mr(5, -48, 8), mov_rm(0, 8, 0), mov_mr(5, -56, 0), label("rt_em_walk"), mov_rm(9, 5, -56), cmp_ri(9, 0), jcc("e", "rt_em_bnext"), mov_rm(10, 9, 24), mov_mr(5, -64, 10), mov_rgs(11, 40), cmp_rr(9, 11), jcc("b", "rt_em_keep"), mov_rgs(11, 48), cmp_rr(9, 11), jcc("ae", "rt_em_keep"), mov_rm(7, 9, 8), call("rt_freeze_val"), mov_mr(5, -72, 0), mov_ri(7, 32), call("rt_perm_alloc"), mov_rm(9, 5, -56), mov_ri(2, 8216), mov_mr(0, 0, 2), mov_rm(2, 5, -72), mov_mr(0, 8, 2), mov_rm(2, 9, 16), mov_mr(0, 16, 2), mov_rm(10, 5, -64), mov_mr(0, 24, 10), mov_rm(8, 5, -48), mov_mr(8, 0, 0), mov_rr(2, 0), add_ri(2, 3), mov_mr(9, 0, 2), lea_rm(8, 0, 24), mov_mr(5, -48, 8), mov_mr(5, -56, 10), jmp("rt_em_walk"), label("rt_em_keep"), lea_rm(8, 9, 24), mov_mr(5, -48, 8), mov_rm(10, 5, -64), mov_mr(5, -56, 10), jmp("rt_em_walk"), label("rt_em_bnext"), mov_rm(1, 5, -40), add_ri(1, 1), mov_mr(5, -40, 1), jmp("rt_em_bkt"), label("rt_em_rewrite"), mov_ri(0, 0), mov_gsr(104, 0), mov_gsr(112, 0), mov_ri(7, -1), call("rt_gc"), mov_ri(0, 1), mov_ripr("rt_multicore_active", 0), 'xa-rt-epi-onto', label("rt_em_mark"), mov_ri(0, 1), mov_ripr("rt_multicore_active", 0), label("rt_em_fastret"), ret()).

%% Initialize main-thread TLS, ignore SIGPIPE via rt_sigaction(13), and seed rt_hash_seed from getrandom(318).
xa_rt_emit_init_sec_onto(Acc) ->
    xa_asm(Acc, call("rt_init_thread_tls"), mov_ri(0, 1), mov_mr(5, -80, 0), mov_ri(0, 0), mov_mr(5, -72, 0), mov_mr(5, -64, 0), mov_mr(5, -56, 0), mov_ri(7, 13), lea_rm(6, 5, -80), mov_ri(2, 0), mov_ri(10, 8), mov_ri(0, 13), syscall(), mov_ri(0, -7046029254386353131), mov_mr(5, -48, 0), lea_rm(7, 5, -48), mov_ri(6, 8), mov_ri(2, 0), mov_ri(0, 318), syscall(), mov_rm(0, 5, -48), mov_ripr("rt_hash_seed", 0)).

%% Initialize the 64-bit FNV-1a offset basis XORed with per-process randomized rt_hash_seed.
xa_rt_emit_fnv_init_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, -3750763034362895579), mov_rrip(8, "rt_hash_seed"), xor_rr(0, 8)).

%% Record rt_sym_lock ownership in TLS[432] bit 1 before re-probing the intern table under multicore.
xa_rt_emit_sym_lock_mark_onto(Acc) ->
    xa_asm(Acc, label("rt_int_recheck"), mov_rgs(9, 432), or_ri(9, 2), mov_gsr(432, 9)).

%% Release rt_sym_lock and clear its unwind-tracking bit 1 in TLS[432].
xa_rt_emit_sym_unlock_onto(Acc) ->
    xa_asm(Acc, mov_mr(8, 0, 9), mov_rgs(9, 432), and_ri(9, -3), mov_gsr(432, 9)).

%% Charge new remote symbols under the existing symbol-table lock.
xa_rt_emit_remote_symbol_budget_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 65512), cmp_ri(0, 0), jcc("e", "rt_int_remote_ok"), mov_rr(2, 7), add_ri(2, 24), and_ri(2, -8), add_ri(2, 32), mov_rrip(1, "rt_remote_symbol_bytes"), add_rr(2, 1), cmp_ri(2, 8388608), jcc("be", "rt_int_remote_charge"), lea_rip(8, "rt_sym_lock"), mov_ri(9, 0), fun xa_rt_emit_sym_unlock_onto/1, jmp("rt_act_err_msg"), label("rt_int_remote_charge"), mov_ripr("rt_remote_symbol_bytes", 2), label("rt_int_remote_ok")).

%% Enforce symbol length (<=16 MiB), remote symbol budget, and sandbox 1 KiB / 16x-weighted memory quota before allocating a new symbol.
xa_rt_emit_int_sb_chk_onto(Acc) ->
    xa_asm(Acc, label("rt_int_new"), mov_rm(7, 5, -48), cmp_ri(7, 16777216), jcc("be", "rt_int_sb_lenok"), mov_rm(1, 5, -72), cmp_ri(1, 0), jcc("e", "rt_prim_oob"), lea_rip(8, "rt_sym_lock"), mov_ri(9, 0), fun xa_rt_emit_sym_unlock_onto/1, jmp("rt_prim_oob"), label("rt_int_sb_lenok"), fun xa_rt_emit_remote_symbol_budget_onto/1, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_int_sb_ok"), cmp_ri(7, 1024), jcc("a", "rt_int_sb_fail"), add_ri(7, 24), and_ri(7, -8), add_ri(7, 32), shl_ri(7, 4), mov_rr(10, 12), mov_rgs(11, 408), sub_rr(10, 11), mov_rgs(2, 336), cmp_rr(10, 2), jcc("a", "rt_int_sb_fail"), mov_rr(11, 2), sub_rr(11, 10), cmp_rr(7, 11), jcc("a", "rt_int_sb_fail"), sub_rr(2, 7), mov_gsr(336, 2), mov_rgs(10, 408), add_rr(10, 2), cmp_rr(10, 13), jcc("ae", "rt_int_sb_ok"), mov_rr(13, 10), jmp("rt_int_sb_ok"), label("rt_int_sb_fail"), mov_rm(1, 5, -72), cmp_ri(1, 0), jcc("e", "rt_sandbox_mem_err"), lea_rip(8, "rt_sym_lock"), mov_ri(9, 0), fun xa_rt_emit_sym_unlock_onto/1, jmp("rt_sandbox_mem_err"), label("rt_int_sb_ok")).

%% Load the base address of the 16,384-bucket global symbol hash table at xa_bss_base + 49152.
xa_rt_emit_symtab_base_onto(Reg, Acc) ->
    xa_asm(Acc, lea_rip(Reg, "xa_bss_base"), add_ri(Reg, 49152)).

%% Fold one ASCII-lowercased byte into the FNV-1a hash accumulator in rax.
xa_rt_emit_hash_lower_step_onto(MixLbl, Acc) ->
    xa_asm(Acc, movzx_rx8(2, 7, 1), mov_rr(9, 2), sub_ri(9, 65), cmp_ri(9, 26), jcc("ae", MixLbl), add_ri(2, 32), label(MixLbl), xor_rr(0, 2), imul_rr(0, 8), add_ri(1, 1)).

%% Hash 8 pure-ASCII bytes per iteration using branchless SWAR A-Z lowercasing (falls back to byte loop if high bit set).
xa_rt_emit_hash_lower_swar_onto(Pfx, Acc) ->
    Qloop = (Pfx ++ "_qloop"),
    xa_asm(Acc, label(Qloop), mov_rr(9, 6), sub_rr(9, 1), cmp_ri(9, 8), jcc("b", (Pfx ++ "_loop")), mov_rr(2, 7), add_rr(2, 1), mov_rm(2, 2, 0), test_rr(2, 10), jcc("ne", (Pfx ++ "_bchunk")), mov_ri(9, 4557430888798830399), add_rr(9, 2), mov_ri(11, 2676586395008836901), add_rr(11, 2), xor_rr(9, 11), and_rr(9, 10), shr_ri(9, 2), or_rr(2, 9), xor_rr(0, 2), imul_rr(0, 8), add_ri(1, 8), jmp(Qloop)).

%% Byte-by-byte fallback for an 8-byte chunk containing non-ASCII bytes (>=0x80) during case-insensitive symbol hashing.
xa_rt_emit_hash_lower_bchunk_onto(Pfx, Acc) ->
    Bcloop = (Pfx ++ "_bcloop"),
    xa_asm(Acc, label((Pfx ++ "_bchunk")), lea_rm(11, 1, 8), label(Bcloop), xa_rt_emit_hash_lower_step_onto((Pfx ++ "_bcmix")), cmp_rr(1, 11), jcc("b", Bcloop), jmp((Pfx ++ "_qloop"))).

%% Hash the trailing <8 bytes of a symbol name case-insensitively.
xa_rt_emit_hash_lower_tail_onto(Pfx, Acc) ->
    LoopLbl = (Pfx ++ "_loop"),
    DoneLbl = (Pfx ++ "_done"),
    xa_asm(Acc, label(LoopLbl), cmp_rr(1, 6), jcc("ae", DoneLbl), xa_rt_emit_hash_lower_step_onto((Pfx ++ "_mix")), jmp(LoopLbl), label(DoneLbl)).

%% Enforce sandbox 1 KiB symbol-hash length cap and charge 1 fuel unit per 64 bytes hashed.
xa_rt_emit_hash_sb_chk_onto(Pfx, Acc) ->
    Oklbl = (Pfx ++ "_sbok"),
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", Oklbl), cmp_ri(6, 1024), jcc("a", "rt_sandbox_mem_err"), mov_rr(8, 6), shr_ri(8, 6), add_ri(8, 1), mov_rgs(0, 328), sub_rr(0, 8), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label(Oklbl)).

%% Avalanche-finalize the FNV-1a hash so low bucket-index bits mix all 8-byte SWAR lanes.
xa_rt_emit_hash_final_onto(Acc) ->
    xa_asm(Acc, mov_rr(2, 0), shr_ri(2, 32), xor_rr(0, 2), mov_ri(8, -4658895280553007687), imul_rr(0, 8), mov_rr(2, 0), shr_ri(2, 29), xor_rr(0, 2)).

%% Emit the complete sandbox-checked, seeded, SWAR-accelerated case-insensitive hash pipeline.
xa_rt_emit_hash_lower_body_onto(Pfx, Acc) ->
    xa_asm(xa_rt_emit_hash_sb_chk_onto(Pfx, Acc), fun xa_rt_emit_fnv_init_onto/1, mov_ri(8, 1099511628211), mov_ri(1, 0), mov_ri(10, -9187201950435737472), xa_rt_emit_hash_lower_swar_onto(Pfx), xa_rt_emit_hash_lower_bchunk_onto(Pfx), xa_rt_emit_hash_lower_tail_onto(Pfx), fun xa_rt_emit_hash_final_onto/1).

%% Emit rt_hash_lower: callable case-insensitive string hash routine for symbol interning.
xa_rt_emit_hash_lower_onto(Acc) ->
    xa_asm(Acc, label("rt_hash_lower"), xa_rt_emit_hash_lower_body_onto("rt_hl"), ret()).

%% Compare candidate symbol bytes against interned lowercase string using 8-byte qword fast path plus ASCII-case byte fallback.
xa_rt_emit_int_fast_cmp_onto(Acc) ->
    xa_asm(Acc, label("rt_int_fast_qloop"), mov_rr(0, 11), sub_rr(0, 1), cmp_ri(0, 8), jcc("b", "rt_int_fast_cmp"), mov_rr(0, 7), add_rr(0, 1), mov_rm(0, 0, 0), mov_rr(2, 6), add_rr(2, 1), mov_rm(2, 2, 0), cmp_rr(0, 2), jcc("ne", "rt_int_fast_cmp"), add_ri(1, 8), jmp("rt_int_fast_qloop"), label("rt_int_fast_cmp"), cmp_rr(1, 11), jcc("ae", "rt_int_fast_found"), movzx_rx8(0, 7, 1), movzx_rx8(2, 6, 1), cmp_rr(0, 2), jcc("e", "rt_int_fast_cnext"), sub_ri(0, 65), cmp_ri(0, 26), jcc("ae", "rt_int_fast_next"), add_ri(0, 97), cmp_rr(0, 2), jcc("ne", "rt_int_fast_next"), label("rt_int_fast_cnext"), add_ri(1, 1), jmp("rt_int_fast_cmp")).

%% Emit rt_intern_buf: lock-free read fast path over the 16,384-bucket symbol table with spinlock-serialized permanent insertion on miss.
xa_rt_emit_symbols_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_hash_lower_onto/1, label("rt_intern_buf"), xa_rt_emit_hash_lower_body_onto("rt_ib_hl"), mov_rr(11, 6), mov_rr(10, 0), mov_rr(9, 0), and_ri(9, 16383), xa_rt_emit_symtab_base_onto(2), mov_rx64(8, 2, 9), label("rt_int_fast_walk"), cmp_ri(8, 0), jcc("e", "rt_int_miss_slow"), mov_rm(0, 8, 16), cmp_rr(0, 10), jcc("ne", "rt_int_fast_next"), mov_rm(2, 8, 8), mov_rm(0, 2, 6), cmp_rr(0, 11), jcc("ne", "rt_int_fast_next"), lea_rm(6, 2, 14), mov_ri(1, 0), fun xa_rt_emit_int_fast_cmp_onto/1, label("rt_int_fast_found"), mov_rr(0, 8), add_ri(0, 3), ret(), label("rt_int_fast_next"), call("rt_sandbox_tick"), mov_rm(8, 8, 24), jmp("rt_int_fast_walk"), label("rt_int_miss_slow"), xa_rt_pro_with(3, 48), mov_mr(5, -40, 7), mov_mr(5, -48, 11), mov_mr(5, -56, 10), mov_mr(5, -64, 9), mov_rrip(0, "rt_multicore_active"), mov_mr(5, -72, 0), cmp_ri(0, 0), jcc("e", "rt_int_new"), lea_rip(8, "rt_sym_lock"), label("rt_int_spin"), mov_ri(9, 1), lock_xchg_mr(8, 0, 9), cmp_ri(9, 0), jcc("e", "rt_int_recheck"), pause(), jmp("rt_int_spin"), fun xa_rt_emit_sym_lock_mark_onto/1, xa_rt_emit_symtab_base_onto(2), mov_rm(1, 5, -64), mov_rx64(8, 2, 1), label("rt_int_walk"), cmp_ri(8, 0), jcc("e", "rt_int_new"), mov_rm(9, 8, 16), mov_rm(10, 5, -56), cmp_rr(9, 10), jcc("ne", "rt_int_next"), mov_rm(9, 8, 8), mov_rm(10, 9, 6), mov_rm(11, 5, -48), cmp_rr(10, 11), jcc("ne", "rt_int_next"), mov_rm(7, 5, -40), lea_rm(6, 9, 14), mov_ri(1, 0), label("rt_int_cmp"), cmp_rr(1, 11), jcc("ae", "rt_int_found"), movzx_rx8(0, 7, 1), cmp_ri(0, 65), jcc("b", "rt_int_c2"), cmp_ri(0, 90), jcc("a", "rt_int_c2"), add_ri(0, 32), label("rt_int_c2"), movzx_rx8(2, 6, 1), cmp_rr(0, 2), jcc("ne", "rt_int_next"), add_ri(1, 1), jmp("rt_int_cmp"), label("rt_int_found"), mov_rr(0, 8), add_ri(0, 3), jmp("rt_int_ret"), label("rt_int_next"), call("rt_sandbox_tick"), mov_rm(8, 8, 24), jmp("rt_int_walk"), fun xa_rt_emit_int_sb_chk_onto/1, mov_rm(7, 5, -48), add_ri(7, 24), and_ri(7, -8), push(7), call("rt_perm_alloc"), pop(2), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(11, 5, -48), mov_mr(0, 8, 11), mov_rm(7, 5, -40), lea_rm(6, 0, 16), mov_ri(1, 0), label("rt_int_cpl"), cmp_rr(1, 11), jcc("ae", "rt_int_cpend"), movzx_rx8(2, 7, 1), cmp_ri(2, 65), jcc("b", "rt_int_cps"), cmp_ri(2, 90), jcc("a", "rt_int_cps"), add_ri(2, 32), label("rt_int_cps"), mov_xr8(6, 1, 2), add_ri(1, 1), jmp("rt_int_cpl"), label("rt_int_cpend"), mov_ri(2, 0), mov_xr8(6, 11, 2), add_ri(0, 2), push(0), mov_ri(7, 32), call("rt_perm_alloc"), pop(9), mov_ri(2, 8216), mov_mr(0, 0, 2), mov_mr(0, 8, 9), mov_rm(2, 5, -56), mov_mr(0, 16, 2), xa_rt_emit_symtab_base_onto(2), mov_rm(1, 5, -64), mov_rx64(8, 2, 1), mov_mr(0, 24, 8), mov_xr64(2, 1, 0), add_ri(0, 3), label("rt_int_ret"), mov_rm(1, 5, -72), cmp_ri(1, 0), jcc("e", "rt_int_ep"), lea_rip(8, "rt_sym_lock"), mov_ri(9, 0), fun xa_rt_emit_sym_unlock_onto/1, label("rt_int_ep"), 'xa-rt-epi-onto').

%% Emit rt_memcpy_fast (rep movsq/movsb for >=64B, unrolled qword/byte for small copies), rt_str_from_buf (cached 0/1-byte strings), and rt_str_from_cstr.
xa_rt_emit_strings_onto(Acc) ->
    xa_asm(Acc, label("rt_memcpy_fast"), cmp_ri(1, 64), jcc("b", "rt_mcp_q"), mov_rr(2, 1), and_ri(2, 7), shr_ri(1, 3), rep_movsq(), mov_rr(1, 2), rep_movsb(), ret(), label("rt_mcp_q"), cmp_ri(1, 8), jcc("b", "rt_mcp_b"), mov_rm(2, 6, 0), mov_mr(7, 0, 2), add_ri(6, 8), add_ri(7, 8), sub_ri(1, 8), jmp("rt_mcp_q"), label("rt_mcp_b"), cmp_ri(1, 0), jcc("e", "rt_mcp_done"), movzx_rm8(2, 6, 0), mov_mr8(7, 0, 2), add_ri(6, 1), add_ri(7, 1), sub_ri(1, 1), jmp("rt_mcp_b"), label("rt_mcp_done"), ret(), label("rt_str_from_buf"), cmp_ri(6, 0), jcc("ne", "rt_sfb_chk1"), mov_rrip(0, "rt_val_empty_str"), ret(), label("rt_sfb_chk1"), cmp_ri(6, 1), jcc("ne", "rt_sfb_alloc"), movzx_rm8(1, 7, 0), lea_rip(2, "xa_bss_base"), add_ri(2, 33280), mov_rx64(0, 2, 1), ret(), label("rt_sfb_alloc"), xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_rr(7, 6), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -56, 7), call("rt_alloc"), mov_rm(2, 5, -56), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(1, 5, -48), mov_mr(0, 8, 1), lea_rm(7, 0, 16), mov_rm(6, 5, -40), call("rt_memcpy_fast"), mov_ri(2, 0), mov_mr8(7, 0, 2), add_ri(0, 2), 'xa-rt-epi-onto', label("rt_str_from_cstr"), push(7), call("rt_cstr_len"), pop(7), mov_rr(6, 0), jmp("rt_str_from_buf"), fun xa_rt_emit_string_builtins_onto/1).

%% Verify register holds a tag-2 string or abort via rt_cca_notstr.
xa_rt_emit_chk_str_reg_onto(Reg, Acc) ->
    xa_asm(Acc, mov_rr(0, Reg), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_cca_notstr")).

%% Verify register holds a tag-0 fixnum or abort via rt_ux_notnum.
xa_rt_emit_chk_fix_reg_onto(Reg, Acc) ->
    Buf = xa_asm(Acc, test_ri(Reg, 7)),
    xa_asm(Buf, jcc("ne", "rt_ux_notnum")).

%% Emit callable rt_check_string helper validating tag-2 string in rdi (else rt_os_notstr).
xa_rt_emit_check_string_onto(Acc) ->
    xa_asm(Acc, label("rt_check_string"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), ret()).

%% Emit rt_b_char_code: return first byte of string as fixnum, or 0 for empty string.
xa_rt_emit_cc_body_onto(Acc) ->
    xa_asm(Acc, label("rt_b_char_code"), xa_rt_emit_chk_str_reg_onto(7), mov_rm(0, 7, 6), cmp_ri(0, 0), jcc("le", "rt_cc_empty"), movzx_rm8(0, 7, 14), shl_ri(0, 3), ret(), label("rt_cc_empty"), mov_ri(0, 0)).

%% Emit rt_b_string_ref entry type guards validating string rdi and fixnum index rsi.
xa_rt_emit_sref_chk_onto(Acc) ->
    Buf = xa_rt_emit_chk_str_reg_onto(7, xa_asm(Acc, label("rt_b_string_ref"))),
    xa_rt_emit_chk_fix_reg_onto(6, Buf).

%% Bounds-check resolved string index against [0, len) or abort via rt_cca_oob.
xa_rt_emit_sref_oob_onto(Acc) ->
    xa_asm(Acc, label("rt_sref_pos"), cmp_ri(6, 0), jcc("l", "rt_cca_oob"), cmp_rr(6, 1), jcc("ge", "rt_cca_oob")).

%% Validate tag-3 symbol in rdi for rt_b_symbol_to_string (else rt_err_type).
xa_rt_emit_sym_chk_onto(Acc) ->
    xa_asm(Acc, label("rt_sym2s_ok"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 3), jcc("ne", "rt_err_type")).

%% Enforce the 64 MiB combined string-length limit in rt_str_append2 before allocation.
xa_rt_emit_sa2_cap_onto(Acc) ->
    xa_asm(Acc, label("rt_sa2_go"), cmp_ri(1, 67108864), jcc("a", "rt_err_str_big"), cmp_ri(2, 67108864), jcc("a", "rt_err_str_big"), add_rr(1, 2), cmp_ri(1, 67108864), jcc("a", "rt_err_str_big")).

%% Validate each string argument and accumulate total length under the 64 MiB cap in rt_b_string_append.
xa_rt_emit_bsa_item_chk_onto(Acc) ->
    xa_asm(Acc, mov_rx64(8, 6, 1), xa_rt_emit_chk_str_reg_onto(8), mov_rm(9, 8, 6), cmp_ri(9, 67108864), jcc("a", "rt_err_str_big"), add_rr(2, 9), cmp_ri(2, 67108864), jcc("a", "rt_err_str_big")).

%% Route string->symbol to permanent interning when multicore or a with-arena frame is active (avoiding weak-sym arena dangling refs).
xa_rt_emit_wsym_arena_chk_onto(Acc) ->
    xa_asm(Acc, jcc("ne", "rt_wsym_perm"), mov_rgs(0, 65496), cmp_ri(0, 0), jcc("e", "rt_wsym_st"), label("rt_wsym_perm")).

%% Emit string-length, char-code, string-ref, string->symbol (with single-threaded GC-collectible weak symbols), and symbol->string.
xa_rt_emit_string_builtins_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_check_string_onto/1, label("rt_b_string_length"), xa_rt_emit_chk_str_reg_onto(7), mov_rm(0, 7, 6), shl_ri(0, 3), ret(), fun xa_rt_emit_cc_body_onto/1, ret(), fun xa_rt_emit_sref_chk_onto/1, sar_ri(6, 3), mov_rm(1, 7, 6), cmp_ri(6, 0), jcc("ge", "rt_sref_pos"), add_rr(6, 1), fun xa_rt_emit_sref_oob_onto/1, lea_rm(2, 7, 14), movzx_rx8(1, 2, 6), lea_rip(2, "xa_bss_base"), add_ri(2, 33280), mov_rx64(0, 2, 1), ret(), label("rt_b_string_to_symbol"), xa_rt_emit_chk_str_reg_onto(7), mov_rrip(0, "rt_multicore_active"), cmp_ri(0, 0), fun xa_rt_emit_wsym_arena_chk_onto/1, mov_rm(6, 7, 6), lea_rm(7, 7, 14), jmp("rt_intern_buf"), label("rt_wsym_st"), xa_rt_pro_with(5, 32), mov_mr(5, -40, 7), mov_rm(6, 7, 6), lea_rm(7, 7, 14), call("rt_hash_lower"), mov_mr(5, -56, 0), mov_rr(1, 0), and_ri(1, 16383), mov_mr(5, -64, 1), xa_rt_emit_symtab_base_onto(2), mov_rx64(8, 2, 1), label("rt_wsym_walk"), cmp_ri(8, 0), jcc("e", "rt_wsym_new"), mov_rm(9, 8, 16), mov_rm(10, 5, -56), cmp_rr(9, 10), jcc("ne", "rt_wsym_next"), mov_rm(9, 8, 8), mov_rm(10, 9, 6), mov_rm(7, 5, -40), mov_rm(11, 7, 6), cmp_rr(10, 11), jcc("ne", "rt_wsym_next"), lea_rm(7, 7, 14), lea_rm(6, 9, 14), mov_ri(1, 0), label("rt_wsym_cmp"), cmp_rr(1, 11), jcc("ae", "rt_wsym_found"), movzx_rx8(0, 7, 1), cmp_ri(0, 65), jcc("b", "rt_wsym_c2"), cmp_ri(0, 90), jcc("a", "rt_wsym_c2"), add_ri(0, 32), label("rt_wsym_c2"), movzx_rx8(2, 6, 1), cmp_rr(0, 2), jcc("ne", "rt_wsym_next"), add_ri(1, 1), jmp("rt_wsym_cmp"), label("rt_wsym_found"), mov_rr(0, 8), add_ri(0, 3), 'xa-rt-epi-onto', label("rt_wsym_next"), call("rt_sandbox_tick"), mov_rm(8, 8, 24), jmp("rt_wsym_walk"), label("rt_wsym_new"), mov_rm(8, 5, -40), mov_rm(7, 8, 6), cmp_ri(7, 0), jcc("ne", "rt_wsym_allocs"), mov_rrip(0, "rt_val_empty_str"), mov_mr(5, -48, 0), jmp("rt_wsym_mknode"), label("rt_wsym_allocs"), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -72, 7), call("rt_alloc"), mov_rm(2, 5, -72), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(8, 5, -40), mov_rm(11, 8, 6), mov_mr(0, 8, 11), lea_rm(7, 8, 14), lea_rm(6, 0, 16), mov_ri(1, 0), label("rt_wsym_cpl"), cmp_rr(1, 11), jcc("ae", "rt_wsym_cpend"), movzx_rx8(2, 7, 1), cmp_ri(2, 65), jcc("b", "rt_wsym_cps"), cmp_ri(2, 90), jcc("a", "rt_wsym_cps"), add_ri(2, 32), label("rt_wsym_cps"), mov_xr8(6, 1, 2), add_ri(1, 1), jmp("rt_wsym_cpl"), label("rt_wsym_cpend"), mov_ri(2, 0), mov_xr8(6, 11, 2), add_ri(0, 2), mov_mr(5, -48, 0), label("rt_wsym_mknode"), mov_ri(7, 32), call("rt_alloc"), mov_ri(2, 8216), mov_mr(0, 0, 2), mov_rm(9, 5, -48), mov_mr(0, 8, 9), mov_rm(2, 5, -56), mov_mr(0, 16, 2), xa_rt_emit_symtab_base_onto(2), mov_rm(1, 5, -64), mov_rx64(8, 2, 1), mov_mr(0, 24, 8), mov_xr64(2, 1, 0), mov_ri(2, 1), mov_gsr(104, 2), add_ri(0, 3), 'xa-rt-epi-onto', label("rt_b_symbol_to_string"), cmp_ri(7, 7), jcc("ne", "rt_sym2s_ok"), mov_rrip(0, "rt_val_nil_str"), ret(), fun xa_rt_emit_sym_chk_onto/1, mov_rm(0, 7, 5), ret(), fun xa_rt_emit_string_alloc_ops_onto/1).

%% Emit inline sandbox fuel charge of (lreg >> 6) + 1 (clobbering rax and sreg), trapping when fuel < 0.
xa_rt_emit_str_fuel_onto(Lreg, Sreg, Oklbl, Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", Oklbl), mov_rr(Sreg, Lreg), shr_ri(Sreg, 6), add_ri(Sreg, 1), mov_rgs(0, 328), sub_rr(0, Sreg), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label(Oklbl)).

%% Emit inline sandbox fuel charge of (lreg >> 6) (clobbering rax and sreg), trapping when fuel < 0.
xa_rt_emit_str_fuel_bytes_onto(Lreg, Sreg, Oklbl, Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", Oklbl), mov_rr(Sreg, Lreg), shr_ri(Sreg, 6), mov_rgs(0, 328), sub_rr(0, Sreg), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label(Oklbl)).

%% Emit rt_b_substring with Python-style negative/clamped bounds and 0/1-byte singleton cache fast paths.
xa_rt_emit_string_alloc_ops_onto(Acc) ->
    xa_asm(xa_rt_emit_chk_fix_reg_onto(6, xa_rt_emit_chk_str_reg_onto(7, xa_asm(Acc, label("rt_b_substring")))), xa_rt_emit_chk_fix_reg_onto(2), xa_rt_pro_with(4, 32), mov_mr(5, -40, 7), mov_rm(8, 7, 6), sar_ri(6, 3), sar_ri(2, 3), cmp_ri(6, 0), jcc("ge", "rt_sub_s1"), add_rr(6, 8), cmp_ri(6, 0), jcc("ge", "rt_sub_s1"), mov_ri(6, 0), label("rt_sub_s1"), cmp_rr(6, 8), jcc("le", "rt_sub_e0"), mov_rr(6, 8), label("rt_sub_e0"), cmp_ri(2, 0), jcc("ge", "rt_sub_e1"), add_rr(2, 8), cmp_ri(2, 0), jcc("ge", "rt_sub_e1"), mov_ri(2, 0), label("rt_sub_e1"), cmp_rr(2, 8), jcc("le", "rt_sub_len"), mov_rr(2, 8), label("rt_sub_len"), sub_rr(2, 6), cmp_ri(2, 0), jcc("g", "rt_sub_chk1"), call("rt_sandbox_tick"), mov_rrip(0, "rt_val_empty_str"), 'xa-rt-epi-onto', label("rt_sub_chk1"), cmp_ri(2, 1), jcc("ne", "rt_sub_alloc"), call("rt_sandbox_tick"), lea_rm(8, 7, 14), movzx_rx8(1, 8, 6), lea_rip(2, "xa_bss_base"), add_ri(2, 33280), mov_rx64(0, 2, 1), 'xa-rt-epi-onto', label("rt_sub_alloc"), xa_rt_emit_str_fuel_onto(2, 9, "rt_sub_sbok"), mov_mr(5, -48, 6), mov_mr(5, -56, 2), mov_rr(7, 2), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(1, 5, -56), mov_mr(0, 8, 1), lea_rm(7, 0, 16), mov_rm(6, 5, -40), lea_rm(6, 6, 14), mov_rm(8, 5, -48), add_rr(6, 8), call("rt_memcpy_fast"), mov_ri(2, 0), mov_mr8(7, 0, 2), add_ri(0, 2), 'xa-rt-epi-onto', fun xa_rt_emit_string_downcase_append_onto/1).

%% Emit rt_b_string_downcase (ASCII A-Z), binary rt_str_append2, and variadic rt_b_string_append.
xa_rt_emit_string_downcase_append_onto(Acc) ->
    xa_asm(Acc, label("rt_b_string_downcase"), xa_rt_emit_chk_str_reg_onto(7), mov_rm(1, 7, 6), xa_rt_emit_str_fuel_onto(1, 8, "rt_sdc_sbok"), cmp_ri(1, 0), jcc("ne", "rt_sdc_go"), mov_rrip(0, "rt_val_empty_str"), ret(), label("rt_sdc_go"), xa_rt_pro_with(4, 16), mov_mr(5, -40, 7), mov_rr(7, 1), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -48, 7), call("rt_alloc"), mov_rm(2, 5, -48), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(7, 5, -40), mov_rm(8, 7, 6), mov_mr(0, 8, 8), lea_rm(6, 7, 14), lea_rm(9, 0, 16), mov_ri(1, 0), label("rt_sdc_loop"), cmp_rr(1, 8), jcc("ae", "rt_sdc_done"), movzx_rx8(2, 6, 1), cmp_ri(2, 65), jcc("b", "rt_sdc_st"), cmp_ri(2, 90), jcc("a", "rt_sdc_st"), add_ri(2, 32), label("rt_sdc_st"), mov_xr8(9, 1, 2), add_ri(1, 1), jmp("rt_sdc_loop"), label("rt_sdc_done"), mov_ri(2, 0), mov_xr8(9, 8, 2), add_ri(0, 2), 'xa-rt-epi-onto', label("rt_str_append2"), xa_rt_emit_chk_str_reg_onto(7), xa_rt_emit_chk_str_reg_onto(6), xa_rt_pro_with(5, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_rm(1, 7, 6), cmp_ri(1, 0), jcc("ne", "rt_sa2_c2"), call("rt_sandbox_tick"), mov_rr(0, 6), 'xa-rt-epi-onto', label("rt_sa2_c2"), mov_rm(2, 6, 6), cmp_ri(2, 0), jcc("ne", "rt_sa2_go"), call("rt_sandbox_tick"), mov_rr(0, 7), 'xa-rt-epi-onto', fun xa_rt_emit_sa2_cap_onto/1, xa_rt_emit_str_fuel_onto(1, 8, "rt_sa2_sbok"), mov_mr(5, -56, 1), mov_rr(7, 1), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(2, 5, -56), mov_mr(0, 8, 2), lea_rm(7, 0, 16), mov_rm(8, 5, -40), mov_rm(1, 8, 6), lea_rm(6, 8, 14), call("rt_memcpy_fast"), mov_rm(8, 5, -48), mov_rm(1, 8, 6), lea_rm(6, 8, 14), call("rt_memcpy_fast"), mov_ri(2, 0), mov_mr8(7, 0, 2), add_ri(0, 2), 'xa-rt-epi-onto', label("rt_b_string_append"), xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_bsa_sb1"), mov_rr(8, 7), add_ri(8, 1), mov_rgs(0, 328), sub_rr(0, 8), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_bsa_sb1"), mov_ri(1, 0), mov_ri(2, 0), label("rt_bsa_sum"), cmp_rr(1, 7), jcc("ge", "rt_bsa_alloc"), fun xa_rt_emit_bsa_item_chk_onto/1, add_ri(1, 1), jmp("rt_bsa_sum"), label("rt_bsa_alloc"), cmp_ri(2, 0), jcc("ne", "rt_bsa_do"), mov_rrip(0, "rt_val_empty_str"), 'xa-rt-epi-onto', label("rt_bsa_do"), xa_rt_emit_str_fuel_bytes_onto(2, 8, "rt_bsa_sb2"), mov_mr(5, -56, 2), mov_rr(7, 2), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(2, 5, -56), mov_mr(0, 8, 2), lea_rm(7, 0, 16), mov_rm(8, 5, -40), mov_rm(9, 5, -48), mov_ri(10, 0), label("rt_bsa_cp"), cmp_rr(10, 8), jcc("ge", "rt_bsa_end"), mov_rx64(11, 9, 10), mov_rm(1, 11, 6), lea_rm(6, 11, 14), call("rt_memcpy_fast"), add_ri(10, 1), jmp("rt_bsa_cp"), label("rt_bsa_end"), mov_ri(2, 0), mov_mr8(7, 0, 2), add_ri(0, 2), 'xa-rt-epi-onto').

%% Charge sandbox fuel (1 unit per 64 bytes) for string-eq-at comparisons.
xa_rt_emit_seqa_fuel_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_seqa_sbok"), mov_rr(10, 9), shr_ri(10, 6), add_ri(10, 1), mov_rgs(0, 328), sub_rr(0, 10), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_seqa_sbok")).

%% Validate and untag fixnum index in rsi for rt_b_char_code_at.
xa_rt_emit_cca_idx_chk_onto(Acc) ->
    xa_asm(Acc, test_ri(6, 7), jcc("ne", "rt_ux_notnum"), sar_ri(6, 3)).

%% D1 type guards for the string-family builtins: rax-scratch tag==2 (string) check and fixnum check.
xa_rt_chk_str_onto(Reg, Buf) ->
    xa_asm(Buf, mov_rr(0, Reg), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_bytes_notstr")).

%% Inline tag-0 fixnum type guard aborting via rt_ux_notnum.
xa_rt_chk_fix_onto(Reg, Buf) ->
    B1 = xa_asm(Buf, test_ri(Reg, 7)),
    xa_asm(B1, jcc("ne", "rt_ux_notnum")).

%% Emit char-code-at (negative-index aware), qword-accelerated string-eq-at, sandbox-ticked string-find, and 64 MiB-capped string-join.
xa_rt_emit_string_ext_onto(Acc) ->
    xa_asm(Acc, label("rt_b_char_code_at"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_cca_notstr"), fun xa_rt_emit_cca_idx_chk_onto/1, mov_rm(1, 7, 6), cmp_ri(6, 0), jcc("ge", "rt_cca_chk"), add_rr(6, 1), label("rt_cca_chk"), cmp_ri(6, 0), jcc("l", "rt_cca_oob"), cmp_rr(6, 1), jcc("ge", "rt_cca_oob"), lea_rm(2, 7, 14), movzx_rx8(0, 2, 6), shl_ri(0, 3), ret(), label("rt_cca_notstr"), lea_rip(7, "rt_msg_not_str"), jmp("rt_fatal"), label("rt_cca_oob"), lea_rip(7, "rt_msg_oob"), jmp("rt_fatal"), label("rt_b_string_eq_at"), xa_rt_emit_chk_str_reg_onto(7), xa_rt_emit_chk_str_reg_onto(2), xa_rt_emit_chk_fix_reg_onto(6), sar_ri(6, 3), cmp_ri(6, 0), jcc("l", "rt_ret_nil"), mov_rm(8, 7, 6), mov_rm(9, 2, 6), mov_rr(10, 6), add_rr(10, 9), cmp_rr(10, 8), jcc("a", "rt_ret_nil"), fun xa_rt_emit_seqa_fuel_onto/1, lea_rm(7, 7, 14), add_rr(7, 6), lea_rm(6, 2, 14), mov_rr(8, 9), cmp_rr(7, 6), jcc("e", "rt_ret_t"), jmp("rt_sleq_cmp_bytes"), label("rt_b_string_find"), xa_rt_emit_chk_str_reg_onto(7), xa_rt_emit_chk_str_reg_onto(6), xa_rt_emit_chk_fix_reg_onto(2), sar_ri(2, 3), cmp_ri(2, 0), jcc("ge", "rt_sfind_s0"), mov_ri(2, 0), label("rt_sfind_s0"), mov_rm(8, 7, 6), mov_rm(9, 6, 6), cmp_ri(9, 0), jcc("ne", "rt_sfind_ne"), cmp_rr(2, 8), jcc("a", "rt_sfind_miss_sb"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_sfind_ret_s"), call("rt_sandbox_tick"), label("rt_sfind_ret_s"), mov_rr(0, 2), shl_ri(0, 3), ret(), label("rt_sfind_ne"), mov_rr(10, 8), sub_rr(10, 9), cmp_rr(2, 10), jcc("g", "rt_sfind_miss_sb"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_sfind_sb"), lea_rm(7, 7, 14), lea_rm(6, 6, 14), cmp_ri(9, 1), jcc("ne", "rt_sfind_n2"), movzx_rm8(0, 6, 0), mov_rr(6, 2), mov_rr(2, 0), cmp_ri(8, 16), jcc("l", "rt_bfb_tail"), sub_ri(4, 40), movupd_mx(4, 0, 0), movupd_mx(4, 16, 1), call("rt_bfb_unsb_go"), movupd_xm(0, 4, 0), movupd_xm(1, 4, 16), add_ri(4, 40), ret(), label("rt_sfind_n2"), mov_rr(8, 7), add_rr(8, 10), mov_rr(10, 7), add_rr(10, 2), lea_rm(11, 9, -1), add_rr(11, 10), mov_rr(0, 8), sub_rr(0, 10), cmp_ri(0, 15), jcc("l", "rt_sfind_tail"), sub_ri(4, 96), movupd_mx(4, 0, 0), movupd_mx(4, 16, 1), movupd_mx(4, 32, 2), movupd_mx(4, 48, 3), mov_ri(2, 72340172838076673), movzx_rm8(0, 6, 0), imul_rr(0, 2), movq_xr(1, 0), punpcklqdq_xx(1, 1), lea_rm(1, 9, -1), movzx_rx8(0, 6, 1), imul_rr(0, 2), movq_xr(2, 0), punpcklqdq_xx(2, 2), sub_ri(8, 15), label("rt_sfind_sse"), cmp_rr(10, 8), jcc("a", "rt_sfind_sse_end"), movdqu_xm(0, 10, 0), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), movdqu_xm(3, 11, 0), pcmpeqb_xx(3, 2), pmovmskb_rx(1, 3), and_rr(0, 1), jcc("ne", "rt_sfind_sse_hit"), add_ri(10, 16), add_ri(11, 16), jmp("rt_sfind_sse"), label("rt_sfind_sse_hit"), cmp_ri(9, 2), jcc("ne", "rt_sfind_vinit"), bsf_rr(1, 0), add_rr(10, 1), sub_rr(10, 7), mov_rr(0, 10), shl_ri(0, 3), jmp("rt_sfind_sse_ret"), label("rt_sfind_vinit"), mov_mr(4, 72, 8), mov_mr(4, 88, 11), label("rt_sfind_blp"), bsf_rr(1, 0), mov_mr(4, 80, 1), lea_rm(2, 0, -1), and_rr(0, 2), mov_mr(4, 64, 0), lea_rm(2, 10, 1), add_rr(2, 1), lea_rm(1, 6, 1), lea_rm(8, 9, -2), label("rt_sfind_v16"), cmp_ri(8, 16), jcc("b", "rt_sfind_v8"), movdqu_xm(0, 2, 0), movdqu_xm(3, 1, 0), pcmpeqb_xx(0, 3), pmovmskb_rx(0, 0), cmp_ri(0, 65535), jcc("ne", "rt_sfind_bnxt"), add_ri(2, 16), add_ri(1, 16), sub_ri(8, 16), jmp("rt_sfind_v16"), label("rt_sfind_v8"), cmp_ri(8, 8), jcc("b", "rt_sfind_v4"), mov_rm(0, 2, 0), mov_rm(11, 1, 0), cmp_rr(0, 11), jcc("ne", "rt_sfind_bnxt"), add_ri(2, 8), add_ri(1, 8), sub_ri(8, 8), label("rt_sfind_v4"), cmp_ri(8, 4), jcc("b", "rt_sfind_v1"), mov_rm32(0, 2, 0), mov_rm32(11, 1, 0), cmp_rr(0, 11), jcc("ne", "rt_sfind_bnxt"), add_ri(2, 4), add_ri(1, 4), sub_ri(8, 4), label("rt_sfind_v1"), cmp_ri(8, 0), jcc("e", "rt_sfind_vhit"), movzx_rm8(0, 2, 0), movzx_rm8(11, 1, 0), cmp_rr(0, 11), jcc("ne", "rt_sfind_bnxt"), add_ri(2, 1), add_ri(1, 1), sub_ri(8, 1), jmp("rt_sfind_v1"), label("rt_sfind_vhit"), mov_rm(1, 4, 80), add_rr(10, 1), sub_rr(10, 7), mov_rr(0, 10), shl_ri(0, 3), label("rt_sfind_sse_ret"), movupd_xm(0, 4, 0), movupd_xm(1, 4, 16), movupd_xm(2, 4, 32), movupd_xm(3, 4, 48), add_ri(4, 96), ret(), label("rt_sfind_bnxt"), mov_rm(0, 4, 64), cmp_ri(0, 0), jcc("ne", "rt_sfind_blp"), mov_rm(8, 4, 72), mov_rm(11, 4, 88), add_ri(10, 16), add_ri(11, 16), jmp("rt_sfind_sse"), label("rt_sfind_sse_end"), movupd_xm(0, 4, 0), movupd_xm(1, 4, 16), movupd_xm(2, 4, 32), movupd_xm(3, 4, 48), add_ri(4, 96), add_ri(8, 15), label("rt_sfind_tail"), label("rt_sfind_tlp"), cmp_rr(10, 8), jcc("a", "rt_sfind_miss"), movzx_rm8(0, 10, 0), movzx_rm8(2, 6, 0), cmp_rr(0, 2), jcc("ne", "rt_sfind_tnxt"), lea_rm(1, 9, -1), movzx_rm8(0, 11, 0), movzx_rx8(2, 6, 1), cmp_rr(0, 2), jcc("ne", "rt_sfind_tnxt"), cmp_ri(9, 2), jcc("e", "rt_sfind_thit"), mov_ri(1, 1), label("rt_sfind_tv1"), mov_rr(0, 9), sub_ri(0, 1), cmp_rr(1, 0), jcc("ae", "rt_sfind_thit"), movzx_rx8(0, 10, 1), movzx_rx8(2, 6, 1), cmp_rr(0, 2), jcc("ne", "rt_sfind_tnxt"), add_ri(1, 1), jmp("rt_sfind_tv1"), label("rt_sfind_tnxt"), add_ri(10, 1), add_ri(11, 1), jmp("rt_sfind_tlp"), label("rt_sfind_thit"), mov_rr(0, 10), sub_rr(0, 7), shl_ri(0, 3), ret(), label("rt_sfind_sb"), lea_rm(7, 7, 14), lea_rm(6, 6, 14), mov_rr(8, 7), add_rr(8, 2), add_rr(10, 7), mov_rr(2, 7), movzx_rm8(11, 6, 0), call("rt_sandbox_tick"), label("rt_sfind_out"), cmp_rr(8, 10), jcc("a", "rt_sfind_miss"), movzx_rm8(0, 8, 0), cmp_rr(0, 11), jcc("ne", "rt_sfind_nxt"), mov_ri(1, 1), label("rt_sfind_in"), cmp_rr(1, 9), jcc("ae", "rt_sfind_hit"), test_ri(1, 63), jcc("ne", "rt_sfind_itok"), call("rt_sandbox_tick"), label("rt_sfind_itok"), movzx_rx8(0, 8, 1), movzx_rx8(7, 6, 1), cmp_rr(0, 7), jcc("ne", "rt_sfind_in_fail"), add_ri(1, 1), jmp("rt_sfind_in"), label("rt_sfind_in_fail"), call("rt_sandbox_tick"), add_ri(8, 1), jmp("rt_sfind_out"), label("rt_sfind_nxt"), add_ri(8, 1), mov_rr(0, 8), sub_rr(0, 2), test_ri(0, 63), jcc("ne", "rt_sfind_out"), call("rt_sandbox_tick"), jmp("rt_sfind_out"), label("rt_sfind_hit"), mov_rr(0, 8), sub_rr(0, 2), shl_ri(0, 3), ret(), label("rt_sfind_miss_sb"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_sfind_miss"), call("rt_sandbox_tick"), label("rt_sfind_miss"), mov_ri(0, -8), ret(), label("rt_b_string_join"), fun xa_rt_emit_sj_entry_onto/1, mov_mr(5, -40, 7), mov_mr(5, -48, 6), call("rt_sandbox_tick"), mov_ri(8, 0), mov_ri(9, 0), mov_rr(10, 7), label("rt_sj_sum"), mov_rr(1, 10), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_sj_chk"), fun xa_rt_emit_sj_elem_chk_onto/1, mov_rm(2, 11, 6), fun xa_rt_emit_sj_add_chk_onto/1, add_ri(9, 1), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_sj_el_sbok"), mov_rgs(0, 328), sub_ri(0, 1), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_sj_el_sbok"), mov_rm(10, 10, 15), jmp("rt_sj_sum"), label("rt_sj_chk"), cmp_ri(10, 7), jcc("ne", "rt_err_pair"), cmp_ri(9, 0), jcc("ne", "rt_sj_chk1"), mov_rrip(0, "rt_val_empty_str"), 'xa-rt-epi-onto', label("rt_sj_chk1"), cmp_ri(9, 1), jcc("ne", "rt_sj_calc"), mov_rm(10, 5, -40), mov_rm(0, 10, 7), 'xa-rt-epi-onto', label("rt_sj_calc"), sub_ri(9, 1), mov_rm(6, 5, -48), mov_rm(2, 6, 6), fun xa_rt_emit_sj_mul_chk_onto/1, fun xa_rt_emit_sj_tot_chk_onto/1, cmp_ri(8, 0), jcc("ne", "rt_sj_alloc"), mov_rrip(0, "rt_val_empty_str"), 'xa-rt-epi-onto', label("rt_sj_alloc"), xa_rt_emit_str_fuel_bytes_onto(8, 9, "rt_sj_tot_sbok"), mov_mr(5, -56, 8), mov_rr(7, 8), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -72, 7), call("rt_alloc"), mov_rm(2, 5, -72), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(2, 5, -56), mov_mr(0, 8, 2), lea_rm(7, 0, 16), mov_rm(8, 5, -40), mov_ri(9, 0), label("rt_sj_cp"), mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_sj_done"), cmp_ri(9, 0), jcc("e", "rt_sj_cpitem"), mov_rm(11, 5, -48), mov_rm(1, 11, 6), lea_rm(6, 11, 14), call("rt_memcpy_fast"), label("rt_sj_cpitem"), mov_ri(9, 1), mov_rm(11, 8, 7), mov_rm(1, 11, 6), lea_rm(6, 11, 14), call("rt_memcpy_fast"), mov_rm(8, 8, 15), jmp("rt_sj_cp"), label("rt_sj_done"), mov_ri(2, 0), mov_mr8(7, 0, 2), add_ri(0, 2), 'xa-rt-epi-onto').

%% Validate string-join separator is tag-2 string and open its GC-scannable frame.
xa_rt_emit_sj_entry_onto(Acc) ->
    xa_asm(Acc, mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), xa_rt_pro_with(5, 32)).

%% Validate each list element in string-join is a tag-2 string.
xa_rt_emit_sj_elem_chk_onto(Acc) ->
    xa_asm(Acc, mov_rm(11, 10, 7), mov_rr(0, 11), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr")).

%% Accumulate element byte lengths in string-join while enforcing the 64 MiB total cap.
xa_rt_emit_sj_add_chk_onto(Acc) ->
    xa_asm(Acc, add_rr(8, 2), cmp_ri(8, 67108864), jcc("a", "rt_err_str_big")).

%% Compute (count-1) * sep_len in string-join with overflow protection under the 64 MiB cap.
xa_rt_emit_sj_mul_chk_onto(Acc) ->
    xa_asm(Acc, cmp_ri(9, 67108864), jcc("a", "rt_err_str_big"), cmp_ri(2, 67108864), jcc("a", "rt_err_str_big"), imul_rr(9, 2), cmp_ri(9, 67108864), jcc("a", "rt_err_str_big")).

%% Add separator bytes to total string-join length under the 64 MiB cap.
xa_rt_emit_sj_tot_chk_onto(Acc) ->
    xa_asm(Acc, add_rr(8, 9), cmp_ri(8, 67108864), jcc("a", "rt_err_str_big")).

%% Validate read-file path is a NUL-free tag-2 string and point rdi at its C-string bytes.
xa_rt_emit_rf_argchk_onto(Acc) ->
    xa_asm(Acc, mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), call("rt_check_no_nul"), lea_rm(7, 7, 14)).

%% Cap lseek-sized regular-file reads at 256 MiB, closing the fd on overflow.
xa_rt_emit_rf_lseek_chk_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, 268435456), jcc("be", "rt_rf_sz_ok"), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), jmp("rt_io_err"), label("rt_rf_sz_ok")).

%% Pre-check sandbox memory quota before allocating a file-content string, closing the fd on OOM.
xa_rt_emit_rf_sb_chk_onto(Acc) ->
    xa_asm(Acc, mov_mr(5, -64, 7), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_rf_sb_ok"), mov_rr(1, 12), mov_rgs(8, 408), sub_rr(1, 8), mov_rgs(2, 336), cmp_rr(1, 2), jcc("a", "rt_rf_sb_oom"), sub_rr(2, 1), cmp_rr(7, 2), jcc("be", "rt_rf_sb_ok"), label("rt_rf_sb_oom"), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), jmp("rt_sandbox_mem_err"), label("rt_rf_sb_ok")).

%% Track open file fd+1 in TLS[65520] across rt_alloc so a sandbox unwind closes the fd without leaking.
xa_rt_emit_rf_alloc_call_onto(Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -48), add_ri(8, 1), mov_gsr(65520, 8), call("rt_alloc"), mov_ri(8, 0), mov_gsr(65520, 8)).

%% Handle EINTR retry, read error, and early EOF inside rt_read_cstr_file's read loop.
xa_rt_emit_rf_rdchk_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, -4), jcc("e", "rt_rf_rloop"), cmp_ri(0, 0), jcc("l", "rt_rf_rderr"), jcc("e", "rt_rf_done")).

%% Clear tracked fd slot, close the open file descriptor, and jump to rt_io_err on read failure.
xa_rt_emit_rf_rderr_onto(Acc) ->
    xa_asm(Acc, label("rt_rf_rderr"), mov_ri(8, 0), mov_gsr(65520, 8), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), jmp("rt_io_err")).

%% read-file / mmap-file on files whose st_size cannot be trusted (pipes, devices, /proc, empty regular files):
%% read until EOF into an anonymous scratch mapping (64 MiB cap, +1 page to detect overflow), then build the string.
%% Entered with the fd in [rbp-48] from the read-file / mmap-file frames (192 raw bytes: [rbp-80] = mapping, [rbp-56] = length).
xa_rt_emit_rf_fstat_onto(Acc) ->
    xa_asm(Acc, mov_rm(7, 5, -48), lea_rm(6, 5, -232), mov_ri(0, 5), syscall(), cmp_ri(0, 0), jcc("l", "rt_rf_close_ioerr"), mov_rm(1, 5, -208), and_ri(1, 61440), cmp_ri(1, 16384), jcc("e", "rt_rf_close_ioerr"), mov_rgs(2, 320), fun xa_rt_emit_rf_fstat2_onto/1).

%% Route sized regular files to exact-size lseek/read, empty/non-regular files to streaming read (or reject non-regular in sandbox).
xa_rt_emit_rf_fstat2_onto(Acc) ->
    xa_asm(Acc, cmp_ri(1, 32768), jcc("ne", "rt_rf_fs_nonreg"), mov_rm(0, 5, -184), cmp_ri(0, 0), jcc("ne", "rt_rf_fs_sized"), cmp_ri(2, 2), jcc("e", "rt_rf_empty"), jmp("rt_rf_stream"), label("rt_rf_fs_nonreg"), cmp_ri(2, 2), jcc("e", "rt_rf_close_ioerr"), jmp("rt_rf_stream"), label("rt_rf_fs_sized"), mov_rm(0, 5, -48)).

%% Map a 64 MiB + 4 KiB MAP_NORESERVE scratch buffer for streaming reads of pipes, /proc files, or unsized files.
xa_rt_emit_rf_stream3_onto(Acc) ->
    xa_asm(Acc, label("rt_rf_close_ioerr"), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), jmp("rt_io_err"), label("rt_rf_stream"), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 67112960), mov_ri(2, 3), mov_ri(10, 16418), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_rf_close_ioerr"), mov_mr(5, -80, 0), mov_ri(1, 0), mov_mr(5, -56, 1), fun xa_rt_emit_rf_stream4_onto/1).

%% Read chunks up to 64 KiB into the streaming scratch buffer until EOF or the 64 MiB cap is exceeded.
xa_rt_emit_rf_stream4_onto(Acc) ->
    xa_asm(Acc, label("rt_rf_sloop"), mov_rm(1, 5, -56), mov_ri(2, 67108865), sub_rr(2, 1), fun xa_rt_rf_clamp/1, mov_rm(6, 5, -80), add_rr(6, 1), mov_rm(7, 5, -48), mov_ri(0, 0), syscall(), cmp_ri(0, -4), jcc("e", "rt_rf_sloop"), cmp_ri(0, 0), jcc("l", "rt_rf_srderr"), jcc("e", "rt_rf_sdone"), mov_rm(1, 5, -56), add_rr(1, 0), mov_mr(5, -56, 1), cmp_ri(1, 67108864), jcc("a", "rt_rf_stoolarge"), jmp("rt_rf_sloop"), fun xa_rt_emit_rf_stream5_onto/1).

%% Close fd, materialize streaming scratch into a heap string, unmap scratch, and emit overflow/non-regular error exits.
xa_rt_emit_rf_stream5_onto(Acc) ->
    xa_asm(Acc, label("rt_rf_sdone"), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), mov_rm(7, 5, -80), mov_rm(6, 5, -56), call("rt_str_from_buf"), mov_mr(5, -40, 0), fun xa_rt_emit_rf_sunmap_onto/1, mov_rm(0, 5, -40), 'xa-rt-epi-onto', label("rt_rf_srderr"), fun xa_rt_emit_rf_sunmap_onto/1, jmp("rt_rf_close_ioerr"), label("rt_rf_stoolarge"), fun xa_rt_emit_rf_sunmap_onto/1, mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), lea_rip(7, "rt_msg_rf_toolarge"), jmp("rt_fatal"), label("rt_mmf_notreg"), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), lea_rip(7, "rt_msg_mmf_notreg"), jmp("rt_fatal")).

%% Unmap the 64 MiB + 4 KiB streaming read scratch buffer.
xa_rt_emit_rf_sunmap_onto(Acc) ->
    xa_asm(Acc, mov_rm(7, 5, -80), mov_ri(6, 67112960), mov_ri(0, 11), syscall()).

%% Emit rt_b_read_file / rt_read_cstr_file (cap-checked, fstat-dispatched, fd-leak-safe) plus rt_io_err and rt_gc_oom stubs.
xa_rt_emit_file_io_onto(Acc) ->
    xa_asm(Acc, label("rt_b_read_file"), mov_ri(1, 2), call("rt_sb_chk_cap"), fun xa_rt_emit_rf_argchk_onto/1, label("rt_read_cstr_file"), xa_rt_pro_with(4, 192), mov_ri(0, 2), xa_rt_sb_nb_flag(524288), mov_ri(2, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_io_err"), mov_mr(5, -48, 0), fun xa_rt_emit_rf_fstat_onto/1, mov_rr(7, 0), mov_ri(6, 0), mov_ri(2, 2), mov_ri(0, 8), syscall(), cmp_ri(0, 0), fun xa_rt_emit_rf_lseek_chk_onto/1, mov_mr(5, -56, 0), mov_rm(7, 5, -48), mov_ri(6, 0), mov_ri(2, 0), mov_ri(0, 8), syscall(), mov_rm(7, 5, -56), cmp_ri(7, 0), jcc("ne", "rt_rf_alloc"), label("rt_rf_empty"), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), mov_rrip(0, "rt_val_empty_str"), 'xa-rt-epi-onto', label("rt_rf_alloc"), add_ri(7, 24), and_ri(7, -8), fun xa_rt_emit_rf_sb_chk_onto/1, fun xa_rt_emit_rf_alloc_call_onto/1, mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(1, 5, -56), mov_mr(0, 8, 1), add_ri(0, 2), mov_mr(5, -40, 0), mov_ri(0, 0), mov_mr(5, -72, 0), label("rt_rf_rloop"), mov_rm(1, 5, -72), mov_rm(2, 5, -56), sub_rr(2, 1), cmp_ri(2, 0), jcc("le", "rt_rf_done"), mov_rm(6, 5, -40), lea_rm(6, 6, 14), add_rr(6, 1), mov_rm(7, 5, -48), mov_ri(0, 0), syscall(), fun xa_rt_emit_rf_rdchk_onto/1, mov_rm(1, 5, -72), add_rr(1, 0), mov_mr(5, -72, 1), jmp("rt_rf_rloop"), label("rt_rf_done"), mov_rm(8, 5, -40), mov_rm(1, 5, -72), mov_mr(8, 6, 1), lea_rm(6, 8, 14), mov_ri(2, 0), mov_xr8(6, 1, 2), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), mov_rm(0, 5, -40), 'xa-rt-epi-onto', fun xa_rt_emit_rf_rderr_onto/1, label("rt_io_err"), lea_rip(7, "rt_msg_io"), jmp("rt_fatal"), label("rt_gc_oom"), lea_rip(7, "rt_msg_heap_oom"), jmp("rt_fatal"), fun xa_rt_emit_mmap_file_onto/1, fun xa_rt_emit_write_io_onto/1).

%% Emit rt_b_mmap_file: refuse inside sandbox, open regular files up to 512 MiB, and load contents via exact or streaming read.
xa_rt_emit_mmap_file_onto(Acc) ->
    xa_asm(xa_rt_emit_rf_stream3_onto(Acc), label("rt_b_mmap_file"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_mmf_sb_forbid"), call("rt_check_string"), call("rt_check_no_nul"), lea_rm(7, 7, 14), xa_rt_pro_with(4, 192), mov_ri(6, 526336), mov_ri(2, 0), mov_ri(0, 2), syscall(), cmp_ri(0, 0), jcc("l", "rt_io_err"), mov_mr(5, -48, 0), mov_rr(7, 0), lea_rm(6, 5, -232), mov_ri(0, 5), syscall(), cmp_ri(0, 0), jcc("l", "rt_mmf_err_close"), mov_rm(1, 5, -208), and_ri(1, 61440), cmp_ri(1, 32768), jcc("ne", "rt_mmf_notreg"), mov_rm(7, 5, -184), cmp_ri(7, 536870888), jcc("a", "rt_mmf_err_close"), mov_mr(5, -56, 7), cmp_ri(7, 0), jcc("e", "rt_rf_stream"), jmp("rt_rf_alloc"), label("rt_mmf_err_close"), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), jmp("rt_io_err"), label("rt_mmf_sb_forbid"), lea_rip(7, "rt_msg_sb_mmap"), jmp("rt_sb_unwind_cstr")).

%% Save mode/fchmod flags for rt_write_cstr_file_chk and mask the 12-bit Unix permission mode.
xa_rt_emit_wcf_mode_prep_onto(Acc) ->
    xa_asm(Acc, mov_mr(5, -64, 1), mov_rr(2, 1), and_ri(2, 4095)).

%% Write full buffer via rt_write_all and optionally apply fchmod(91) (e.g., 0755 for emitted ELF binaries).
xa_rt_emit_wcf_finish_onto(Acc) ->
    xa_asm(Acc, call("rt_write_all"), mov_mr(5, -72, 0), mov_rm(6, 5, -64), test_ri(6, 65536), jcc("e", "rt_wcf_nofch"), and_ri(6, 4095), mov_rm(7, 5, -56), mov_ri(0, 91), syscall(), label("rt_wcf_nofch")).

%% Return 0 on write success or -1 on error from rt_write_cstr_file_chk.
xa_rt_emit_wcf_retchk_onto(Acc) ->
    xa_asm(Acc, mov_rm(0, 5, -72), cmp_ri(0, 0), jcc("l", "rt_wcfc_err"), mov_ri(0, 0), 'xa-rt-epi-onto', label("rt_wcfc_err"), mov_ri(0, -1), 'xa-rt-epi-onto').

%% Validate both path and content arguments to write-file are tag-2 strings with no NUL in path.
xa_rt_emit_wf_argchk_onto(Acc) ->
    xa_asm(Acc, mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), call("rt_check_no_nul"), mov_rm(2, 6, 6)).

%% Emit rt_unpack_chunks: bounds-checked unpacker expanding packed fixnums, zero-runs, strings, and XAO relocation vectors into a raw byte buffer.
xa_rt_emit_unpack_chunks_onto(Acc) ->
    xa_asm(Acc, label("rt_unpack_chunks"), mov_rr(8, 7), mov_rr(11, 6), label("rt_raw_loop"), mov_rr(1, 11), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_raw_done"), mov_rm(10, 11, 7), mov_rm(11, 11, 15), test_ri(10, 7), jcc("ne", "rt_raw_str"), sar_ri(10, 3), cmp_ri(10, 0), jcc("l", "rt_raw_zskip"), mov_rr(9, 10), shr_ri(9, 56), cmp_ri(9, 7), jcc("a", "rt_raw_err"), mov_rr(0, 2), sub_rr(0, 8), cmp_rr(9, 0), jcc("a", "rt_raw_err"), cmp_ri(9, 0), jcc("e", "rt_raw_loop"), mov_rr(1, 9), shl_ri(1, 3), mov_ri(0, 64), sub_rr(0, 1), mov_rr(1, 0), shl_rcl(10), shr_rcl(10), mov_rr(0, 2), sub_rr(0, 8), cmp_ri(0, 8), jcc("b", "rt_raw_bloop"), mov_mr(8, 0, 10), add_rr(8, 9), jmp("rt_raw_loop"), label("rt_raw_bloop"), cmp_ri(9, 0), jcc("e", "rt_raw_loop"), mov_mr8(8, 0, 10), shr_ri(10, 8), add_ri(8, 1), sub_ri(9, 1), jmp("rt_raw_bloop"), label("rt_raw_zskip"), neg_r(10), mov_rr(0, 2), sub_rr(0, 8), cmp_rr(10, 0), jcc("a", "rt_raw_err"), add_rr(8, 10), jmp("rt_raw_loop"), label("rt_raw_str"), mov_rr(0, 10), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_raw_chkvec"), mov_rm(1, 10, 6), mov_rr(0, 2), sub_rr(0, 8), cmp_rr(1, 0), jcc("a", "rt_raw_err"), lea_rm(6, 10, 14), mov_rr(7, 8), rep_movsb(), mov_rr(8, 7), jmp("rt_raw_loop"), label("rt_raw_chkvec"), cmp_ri(0, 5), jcc("ne", "rt_raw_err"), mov_rm(0, 10, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("ne", "rt_raw_err"), mov_rm(0, 10, 3), cmp_ri(0, 2), jcc("ne", "rt_raw_err"), mov_rm(6, 10, 11), mov_rm(7, 10, 19), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_raw_err"), mov_rm(0, 6, -5), and_ri(0, 248), cmp_ri(0, 136), jcc("ne", "rt_raw_err"), mov_rm(9, 6, 3), cmp_ri(9, 0), jcc("l", "rt_raw_err"), cmp_ri(9, 67108864), jcc("a", "rt_raw_err"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_raw_err"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 136), jcc("ne", "rt_raw_err"), mov_rm(10, 7, 3), cmp_ri(10, 0), jcc("l", "rt_raw_err"), test_ri(10, 1), jcc("ne", "rt_raw_err"), cmp_ri(10, 67108864), jcc("a", "rt_raw_err"), push(11), push(12), push(13), lea_rm(12, 6, 11), mov_rr(13, 9), lea_rm(6, 7, 11), shl_ri(10, 3), mov_rr(7, 6), add_rr(7, 10), mov_ri(11, 0), label("rt_raw_vloop"), cmp_rr(11, 13), jcc("ae", "rt_raw_vdone"), cmp_rr(6, 7), jcc("ae", "rt_raw_vp_from_pvec"), mov_rm(10, 6, 0), cmp_rr(11, 10), jcc("ne", "rt_raw_vp_from_pvec"), mov_rm(10, 6, 8), add_ri(6, 16), jmp("rt_raw_vhave_el"), label("rt_raw_vp_from_pvec"), mov_rx64(10, 12, 11), label("rt_raw_vhave_el"), add_ri(11, 1), cmp_ri(10, 0), jcc("l", "rt_raw_vzskip"), mov_rr(9, 10), shr_ri(9, 56), cmp_ri(9, 7), jcc("a", "rt_raw_verr"), mov_rr(0, 2), sub_rr(0, 8), cmp_rr(9, 0), jcc("a", "rt_raw_verr"), cmp_ri(9, 0), jcc("e", "rt_raw_vloop"), mov_rr(1, 9), shl_ri(1, 3), mov_ri(0, 64), sub_rr(0, 1), mov_rr(1, 0), shl_rcl(10), shr_rcl(10), mov_rr(0, 2), sub_rr(0, 8), cmp_ri(0, 8), jcc("b", "rt_raw_vbloop"), mov_mr(8, 0, 10), add_rr(8, 9), jmp("rt_raw_vloop"), label("rt_raw_vbloop"), cmp_ri(9, 0), jcc("e", "rt_raw_vloop"), mov_mr8(8, 0, 10), shr_ri(10, 8), add_ri(8, 1), sub_ri(9, 1), jmp("rt_raw_vbloop"), label("rt_raw_vzskip"), neg_r(10), mov_rr(0, 2), sub_rr(0, 8), cmp_rr(10, 0), jcc("a", "rt_raw_verr"), add_rr(8, 10), jmp("rt_raw_vloop"), label("rt_raw_vdone"), cmp_rr(6, 7), jcc("ne", "rt_raw_verr"), pop(13), pop(12), pop(11), jmp("rt_raw_loop"), label("rt_raw_verr"), pop(13), pop(12), pop(11), jmp("rt_raw_err"), label("rt_raw_done"), cmp_ri(11, 7), jcc("ne", "rt_raw_err"), mov_ri(0, 0), ret(), label("rt_raw_err"), mov_ri(0, -1), ret()).

%% Write unpacked ELF buffer to disk, unmap the scratch mapping, and abort via rt_io_err on write failure.
xa_rt_emit_write_chk_unmap_onto(Acc) ->
    xa_asm(Acc, call("rt_write_cstr_file_chk"), mov_mr(5, -48, 0), mov_ri(0, 11), mov_rm(7, 5, -72), mov_rm(6, 5, -64), syscall(), mov_rm(0, 5, -48), cmp_ri(0, 0), jcc("l", "rt_io_err"), 'xa-rt-epi-onto').

%% Emit rt_write_elf_raw: unpack (totbytes . chunks) into a temporary mmap (<=256 MiB) and write an executable 0755 ELF file.
xa_rt_emit_write_elf_raw_impl_onto(Acc) ->
    xa_asm(Acc, label("rt_write_elf_raw"), xa_rt_pro_with(4, 32), mov_mr(5, -40, 6), mov_mr(5, -48, 7), mov_rm(8, 6, 7), test_ri(8, 7), jcc("ne", "rt_ux_notnum"), sar_ri(8, 3), cmp_ri(8, 268435456), jcc("a", "rt_prim_oob"), mov_mr(5, -56, 8), mov_rr(6, 8), add_ri(6, 4096), mov_mr(5, -64, 6), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_emit_mmap_chk_onto/1, mov_mr(5, -72, 0), mov_rr(7, 0), mov_rm(2, 5, -56), add_rr(2, 7), mov_rm(6, 5, -40), mov_rm(6, 6, 15), call("rt_unpack_chunks"), cmp_ri(0, 0), jcc("e", "rt_wer_ok"), mov_ri(0, 11), mov_rm(7, 5, -72), mov_rm(6, 5, -64), syscall(), jmp("rt_io_err"), label("rt_wer_ok"), mov_rm(7, 5, -48), mov_rm(6, 5, -72), mov_rm(2, 5, -56), mov_ri(1, 66029), fun xa_rt_emit_write_chk_unmap_onto/1).

%% Emit rt_write_cstr_file, rt_write_cstr_file_chk, rt_b_write_file, rt_write_elf_hex (hex->bin 0755 writer), and rt_hex_nib.
xa_rt_emit_write_io_onto(Acc) ->
    xa_asm(Acc, label("rt_write_cstr_file"), call("rt_write_cstr_file_chk"), cmp_ri(0, 0), jcc("l", "rt_io_err"), mov_rrip(0, "rt_val_t"), ret(), label("rt_write_cstr_file_chk"), xa_rt_pro_with(3, 192), mov_mr(5, -40, 6), mov_mr(5, -48, 2), fun xa_rt_emit_wcf_mode_prep_onto/1, xa_rt_sb_nb_flag(524865), mov_ri(0, 2), syscall(), cmp_ri(0, 0), jcc("l", "rt_wcfc_err"), mov_mr(5, -56, 0), fun xa_rt_wcf_nbchk/1, mov_rr(7, 0), mov_rm(6, 5, -40), mov_rm(2, 5, -48), fun xa_rt_emit_wcf_finish_onto/1, mov_rm(7, 5, -56), mov_ri(0, 3), syscall(), fun xa_rt_emit_wcf_retchk_onto/1, label("rt_b_write_file"), mov_ri(1, 4), call("rt_sb_chk_cap"), fun xa_rt_emit_wf_argchk_onto/1, lea_rm(6, 6, 14), lea_rm(7, 7, 14), mov_ri(1, 420), jmp("rt_write_cstr_file"), label("rt_append_cstr_file"), call("rt_append_cstr_file_chk"), cmp_ri(0, 0), jcc("l", "rt_io_err"), mov_rrip(0, "rt_val_t"), ret(), label("rt_append_cstr_file_chk"), xa_rt_pro_with(3, 192), mov_mr(5, -40, 6), mov_mr(5, -48, 2), mov_rr(2, 1), and_ri(2, 4095), mov_ri(6, 656449), mov_rgs(1, 320), cmp_ri(1, 2), jcc("ne", "rt_anbf_656449"), or_ri(6, 2048), label("rt_anbf_656449"), mov_ri(0, 2), syscall(), cmp_ri(0, 0), jcc("l", "rt_acfc_err"), mov_mr(5, -56, 0), mov_rgs(1, 320), cmp_ri(1, 2), jcc("ne", "rt_acf_nb_ok"), mov_rr(7, 0), lea_rm(6, 5, -216), mov_ri(0, 5), syscall(), cmp_ri(0, 0), jcc("l", "rt_acf_nb_bad"), mov_rm(1, 5, -192), and_ri(1, 61440), cmp_ri(1, 32768), jcc("e", "rt_acf_nb_ok"), label("rt_acf_nb_bad"), mov_rm(7, 5, -56), mov_ri(0, 3), syscall(), jmp("rt_acfc_err"), label("rt_acf_nb_ok"), mov_rm(7, 5, -56), mov_rm(6, 5, -40), mov_rm(2, 5, -48), call("rt_write_all"), mov_mr(5, -72, 0), mov_rm(7, 5, -56), mov_ri(0, 3), syscall(), mov_rm(0, 5, -72), cmp_ri(0, 0), jcc("l", "rt_acfc_err"), mov_ri(0, 0), 'xa-rt-epi-onto', label("rt_acfc_err"), mov_ri(0, -1), 'xa-rt-epi-onto', label("rt_b_append_file"), mov_ri(1, 4), call("rt_sb_chk_cap"), fun xa_rt_emit_wf_argchk_onto/1, lea_rm(6, 6, 14), lea_rm(7, 7, 14), mov_ri(1, 420), jmp("rt_append_cstr_file"), label("rt_write_elf_hex"), mov_ri(1, 4), call("rt_sb_chk_cap"), xa_rt_pro_with(4, 32), mov_mr(5, -40, 6), mov_mr(5, -48, 7), mov_rm(8, 6, 6), shr_ri(8, 1), mov_mr(5, -56, 8), mov_rr(6, 8), add_ri(6, 4096), mov_mr(5, -64, 6), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_emit_mmap_chk_onto/1, mov_mr(5, -72, 0), mov_rm(7, 5, -40), lea_rm(7, 7, 14), mov_rm(8, 5, -56), mov_ri(1, 0), label("rt_hex_dloop"), cmp_rr(1, 8), jcc("ae", "rt_hex_write"), mov_rr(9, 1), shl_ri(9, 1), movzx_rx8(2, 7, 9), call("rt_hex_nib"), shl_ri(2, 4), mov_rr(10, 2), add_ri(9, 1), movzx_rx8(2, 7, 9), call("rt_hex_nib"), or_rr(10, 2), mov_xr8(0, 1, 10), add_ri(1, 1), jmp("rt_hex_dloop"), label("rt_hex_write"), mov_rm(7, 5, -48), mov_rm(6, 5, -72), mov_rm(2, 5, -56), mov_ri(1, 66029), fun xa_rt_emit_write_chk_unmap_onto/1, fun xa_rt_emit_unpack_chunks_onto/1, fun xa_rt_emit_write_elf_raw_impl_onto/1, label("rt_hex_nib"), cmp_ri(2, 57), jcc("a", "rt_hn_alpha"), sub_ri(2, 48), ret(), label("rt_hn_alpha"), or_ri(2, 32), sub_ri(2, 87), ret()).

%% Emit rt_b_write_elf_raw builtin wrapper validating FS-write cap, NUL-free path string, and packed-chunk pair.
xa_rt_emit_write_elf_raw_onto(Acc) ->
    xa_asm(xa_asm(Acc, label("rt_b_write_elf_raw"), mov_ri(1, 4)), call("rt_sb_chk_cap"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_err_pair"), call("rt_check_no_nul"), lea_rm(7, 7, 14), call("rt_write_elf_raw"), mov_rrip(0, "rt_val_t"), ret()).

%% Handle EINTR retry, EOF, and read errors inside rt_fd_read_line's byte-at-a-time loop.
xa_rt_emit_rl_rdchk_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, -4), jcc("e", "rt_rl_do_read"), cmp_ri(0, 0), jcc("e", "rt_rl_done"), cmp_ri(0, 0), jcc("g", "rt_rl_got"), mov_ri(8, 0), mov_mr(5, -56, 8), jmp("rt_rl_done"), label("rt_rl_got")).

%% Format tag-4 closures as "#<fn>" inside rt_b_format_sexp before checking tag-5 boxes.
xa_rt_emit_fs_clo_chk_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, 4), jcc("ne", "rt_fs_notclo"), lea_rip(7, "rt_msg_clo_str"), jmp("rt_str_from_cstr"), label("rt_fs_notclo"), cmp_ri(0, 5)).

%% Dispatch extended tag-5 subtypes (i64s, f32/i32/u8/f64 vecs, futures, or generic #<obj>) in rt_b_format_sexp.
xa_rt_emit_fs_unkbox_onto(Acc) ->
    xa_asm(Acc, jcc("e", "rt_fs_i64s"), cmp_ri(0, 88), jcc("e", "rt_fs_f32v"), cmp_ri(0, 184), jcc("e", "rt_fs_i32v"), cmp_ri(0, 248), jcc("e", "rt_fs_u8v"), cmp_ri(0, 176), jcc("e", "rt_fs_future"), cmp_ri(0, 56), jcc("e", "rt_fs_f64v"), lea_rip(7, "rt_msg_obj_str"), jmp("rt_str_from_cstr"), label("rt_fs_future"), lea_rip(7, "rt_msg_fut_str"), jmp("rt_str_from_cstr")).

%% Emit a formatting trampoline printing a typed collection as "#<type:len>" via rt_fs_tagcnt.
xa_rt_emit_fs_tagcnt_hdr_onto(Lbl, MsgLbl, Acc) ->
    xa_asm(Acc, label(Lbl), lea_rip(6, MsgLbl), jmp("rt_fs_tagcnt")).

%% Check the thread stack limit TLS[504] before recursing in S-expression formatting.
xa_rt_emit_fs_stkchk_onto(Oklbl, Acc) ->
    xa_asm(Acc, mov_rgs(0, 504), cmp_ri(0, 0), jcc("e", Oklbl), cmp_rr(4, 0), jcc("be", "rt_sb_stack_err"), label(Oklbl)).

%% Track vector formatting nesting depth in TLS[448] and reject depth >= 256 inside a sandbox.
xa_rt_emit_fsv_enter_onto(Acc) ->
    xa_asm(Acc, xa_rt_emit_fs_stkchk_onto("rt_fsv_stkok"), mov_rgs(0, 448), cmp_ri(0, 256), jcc("b", "rt_fsv_dok"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_sb_stack_err"), label("rt_fsv_dok"), add_ri(0, 1), mov_gsr(448, 0)).

%% Decrement vector formatting nesting depth in TLS[448] upon returning from rt_fs_vec.
xa_rt_emit_fsv_exit_onto(Acc) ->
    xa_asm(Acc, mov_rgs(1, 448), cmp_ri(1, 0), jcc("le", "rt_fsv_ddec_ok"), sub_ri(1, 1), mov_gsr(448, 1), label("rt_fsv_ddec_ok")).

%% Double the active rt_fd_read_line scratch mmap (up to 16 MiB), enforcing Tier-1 sandbox memory budget
%% and updating TLS[88]/TLS[312] before unmapping the old buffer.
xa_rt_emit_rl_grow_onto(Acc) ->
    xa_asm(Acc, cmp_ri(2, 16777216), jcc("ae", "rt_rl_too_large"), shl_ri(2, 1), mov_mr(5, -88, 2), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_rl_grow_sbok"), mov_rr(10, 12), mov_rgs(11, 408), sub_rr(10, 11), mov_rgs(11, 336), cmp_rr(10, 11), jcc("a", "rt_rl_grow_sbmem"), sub_rr(11, 10), mov_rm(0, 5, -64), add_rr(0, 2), cmp_rr(0, 11), jcc("a", "rt_rl_grow_sbmem"), label("rt_rl_grow_sbok"), mov_ri(0, 9), mov_ri(7, 0), mov_rr(6, 2), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_rl_grow_fail"), mov_mr(5, -80, 0), mov_rr(7, 0), mov_rm(6, 5, -40), mov_rm(1, 5, -48), rep_movsb(), mov_rm(8, 5, -80), mov_rm(9, 5, -88), mov_gsr(88, 8), mov_gsr(312, 9), mov_ri(0, 11), mov_rm(7, 5, -40), mov_rm(6, 5, -64), syscall(), mov_rm(8, 5, -80), mov_rm(9, 5, -88), mov_mr(5, -40, 8), mov_mr(5, -64, 9)).

%% Emit rt_b_read_line, shared rt_fd_read_line (dynamic 64 KiB..16 MiB growth), rt_b_cli_args, and rt_b_format_sexp.
xa_rt_emit_console_io_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_write_elf_raw_onto/1, label("rt_b_read_line"), mov_ri(1, 1), call("rt_sb_chk_cap"), mov_ri(7, 0), label("rt_fd_read_line"), xa_rt_pro_with(3, 64), mov_mr(5, -72, 7), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_rl_init_sbok"), mov_rr(10, 12), mov_rgs(11, 408), sub_rr(10, 11), mov_rgs(11, 336), cmp_rr(10, 11), jcc("a", "rt_sandbox_mem_err"), sub_rr(11, 10), mov_ri(0, 65536), cmp_rr(0, 11), jcc("a", "rt_sandbox_mem_err"), label("rt_rl_init_sbok"), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 65536), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_emit_mmap_chk_onto/1, mov_mr(5, -40, 0), mov_ri(8, 65536), mov_mr(5, -64, 8), mov_gsr(88, 0), mov_gsr(312, 8), mov_ri(1, 0), mov_mr(5, -48, 1), mov_mr(5, -56, 1), label("rt_rl_loop"), mov_rm(1, 5, -48), mov_rm(2, 5, -64), cmp_rr(1, 2), jcc("b", "rt_rl_do_read"), fun xa_rt_emit_rl_grow_onto/1, label("rt_rl_do_read"), mov_rm(1, 5, -48), mov_rm(6, 5, -40), add_rr(6, 1), mov_rm(7, 5, -72), mov_ri(2, 1), mov_ri(0, 0), syscall(), cmp_ri(0, 0), fun xa_rt_emit_rl_rdchk_onto/1, mov_ri(8, 1), mov_mr(5, -56, 8), mov_rm(1, 5, -48), mov_rm(6, 5, -40), movzx_rx8(2, 6, 1), cmp_ri(2, 10), jcc("e", "rt_rl_done"), add_ri(1, 1), mov_mr(5, -48, 1), jmp("rt_rl_loop"), label("rt_rl_grow_fail"), mov_ri(8, 0), mov_gsr(88, 8), mov_gsr(312, 8), mov_ri(0, 11), mov_rm(7, 5, -40), mov_rm(6, 5, -64), syscall(), jmp("rt_io_err"), label("rt_rl_grow_sbmem"), mov_ri(8, 0), mov_gsr(88, 8), mov_gsr(312, 8), mov_ri(0, 11), mov_rm(7, 5, -40), mov_rm(6, 5, -64), syscall(), jmp("rt_sandbox_mem_err"), label("rt_rl_too_large"), mov_ri(8, 0), mov_gsr(88, 8), mov_gsr(312, 8), mov_ri(0, 11), mov_rm(7, 5, -40), mov_rm(6, 5, -64), syscall(), lea_rip(7, "rt_msg_rl_toolarge"), jmp("rt_fatal"), label("rt_rl_done"), mov_rm(8, 5, -56), cmp_ri(8, 0), jcc("ne", "rt_rl_strip"), mov_ri(8, 0), mov_gsr(88, 8), mov_gsr(312, 8), mov_ri(0, 11), mov_rm(7, 5, -40), mov_rm(6, 5, -64), syscall(), mov_ri(0, 7), 'xa-rt-epi-onto', label("rt_rl_strip"), mov_rm(1, 5, -48), mov_rm(7, 5, -40), cmp_ri(1, 0), jcc("le", "rt_rl_mk"), mov_rr(2, 1), sub_ri(2, 1), movzx_rx8(9, 7, 2), cmp_ri(9, 13), jcc("ne", "rt_rl_mk"), mov_rr(1, 2), label("rt_rl_mk"), mov_rr(6, 1), call("rt_str_from_buf"), mov_rr(14, 0), mov_ri(8, 0), mov_gsr(88, 8), mov_gsr(312, 8), mov_ri(0, 11), mov_rm(7, 5, -40), mov_rm(6, 5, -64), syscall(), mov_rr(0, 14), 'xa-rt-epi-onto', label("rt_b_cli_args"), mov_ri(1, 1), call("rt_sb_chk_cap"), mov_rrip(0, "rt_user_cli_list"), ret(), label("rt_b_format_sexp"), xa_rt_emit_fs_stkchk_onto("rt_fs_stkok"), mov_rr(0, 7), and_ri(0, 7), fun xa_rt_emit_fs_clo_chk_onto/1, jcc("ne", "rt_fs_std"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("e", "rt_fs_vec"), cmp_ri(0, 168), jcc("e", "rt_fs_map"), cmp_ri(0, 72), jcc("e", "rt_fs_pid"), cmp_ri(0, 216), jcc("e", "rt_b_f64_to_str"), cmp_ri(0, 200), jcc("e", "rt_fs_slice"), cmp_ri(0, 120), jcc("e", "rt_fs_f64s"), cmp_ri(0, 136), jcc("e", "rt_fs_i64v"), cmp_ri(0, 152), fun xa_rt_emit_fs_unkbox_onto/1, label("rt_fs_std"), jmp("xfn___xa_format_sexp"), label("rt_fs_slice"), call("rt_b_slice_to_string"), mov_rr(7, 0), jmp("xfn___xa_format_sexp"), xa_rt_emit_fs_tagcnt_hdr_onto("rt_fs_u8v", "rt_msg_u8v_pfx"), xa_rt_emit_fs_tagcnt_hdr_onto("rt_fs_i32v", "rt_msg_i32v_pfx"), xa_rt_emit_fs_tagcnt_hdr_onto("rt_fs_f32v", "rt_msg_f32v_pfx"), xa_rt_emit_fs_tagcnt_hdr_onto("rt_fs_f64v", "rt_msg_f64v_pfx"), label("rt_fs_i64v"), lea_rip(6, "rt_msg_i64v_pfx"), jmp("rt_fs_tagcnt"), label("rt_fs_map"), lea_rip(6, "rt_msg_map_pfx"), label("rt_fs_tagcnt"), xa_rt_pro_with(5, 16), mov_rm(0, 7, 3), mov_mr(5, -56, 0), mov_rr(7, 6), call("rt_str_from_cstr"), mov_mr(5, -40, 0), mov_rm(7, 5, -56), shl_ri(7, 3), call("rt_b_number_to_string"), mov_rr(6, 0), mov_rm(7, 5, -40), call("rt_str_append2"), mov_rr(7, 0), lea_rip(8, "xa_bss_base"), add_ri(8, 33776), mov_rm(6, 8, 0), call("rt_str_append2"), 'xa-rt-epi-onto', label("rt_fs_pid"), xa_rt_pro_with(5, 16), mov_rm(0, 7, 3), mov_rr(1, 0), shr_ri(1, 32), mov_mr(5, -56, 1), shl_ri(0, 32), shr_ri(0, 32), mov_mr(5, -64, 0), lea_rip(7, "rt_msg_pid_pfx"), call("rt_str_from_cstr"), mov_mr(5, -40, 0), mov_rm(7, 5, -56), shl_ri(7, 3), call("rt_b_number_to_string"), mov_rr(6, 0), mov_rm(7, 5, -40), call("rt_str_append2"), mov_rr(7, 0), lea_rip(8, "xa_bss_base"), add_ri(8, 33648), mov_rm(6, 8, 0), call("rt_str_append2"), mov_mr(5, -40, 0), mov_rm(7, 5, -64), shl_ri(7, 3), call("rt_b_number_to_string"), mov_rr(6, 0), mov_rm(7, 5, -40), call("rt_str_append2"), mov_rr(7, 0), lea_rip(8, "xa_bss_base"), add_ri(8, 33776), mov_rm(6, 8, 0), call("rt_str_append2"), 'xa-rt-epi-onto', label("rt_fs_vec"), call("rt_sb_stkchk"), fun xa_rt_emit_fsv_enter_onto/1, xa_rt_pro_with(6, 16), mov_mr(5, -40, 7), mov_ri(0, 7), mov_mr(5, -48, 0), mov_rm(1, 7, 3), mov_mr(5, -72, 1), mov_ri(0, 0), mov_mr(5, -64, 0), label("rt_fsv_loop"), call("rt_sandbox_tick"), mov_rm(1, 5, -64), mov_rm(2, 5, -72), cmp_rr(1, 2), jcc("ae", "rt_fsv_join"), mov_rm(8, 5, -40), lea_rm(8, 8, 11), mov_rx64(7, 8, 1), call("rt_b_format_sexp"), mov_rr(7, 0), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), mov_rm(1, 5, -64), add_ri(1, 1), mov_mr(5, -64, 1), jmp("rt_fsv_loop"), label("rt_fsv_join"), mov_rm(7, 5, -48), call("rt_b_reverse"), mov_rr(7, 0), lea_rip(8, "xa_bss_base"), add_ri(8, 33536), mov_rm(6, 8, 0), call("rt_b_string_join"), mov_mr(5, -56, 0), lea_rip(7, "rt_msg_vec_open"), call("rt_str_from_cstr"), mov_rr(7, 0), mov_rm(6, 5, -56), call("rt_str_append2"), mov_rr(7, 0), lea_rip(8, "xa_bss_base"), add_ri(8, 33608), mov_rm(6, 8, 0), call("rt_str_append2"), fun xa_rt_emit_fsv_exit_onto/1, 'xa-rt-epi-onto', fun xa_rt_emit_fs_f64s_onto/1, fun xa_rt_emit_fs_i64s_onto/1, fun xa_rt_emit_std_hooks_onto/1, fun xa_rt_emit_print_error_onto/1).

%% Emit sandbox-fuel- and stack-checked entry wrappers for stdlib hooks rt_b_format_program and rt_b_parse_lisp.
xa_rt_emit_std_hooks_onto(Acc) ->
    xa_asm(Acc, label("rt_b_format_program"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_fp_go"), mov_rgs(0, 504), cmp_ri(0, 0), jcc("e", "rt_fp_stkok"), cmp_rr(4, 0), jcc("be", "rt_sb_stack_err"), label("rt_fp_stkok"), mov_rr(8, 7), mov_rgs(0, 328), sub_ri(0, 1), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_fp_sbl"), mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_fp_go"), mov_rgs(0, 328), sub_ri(0, 1), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), mov_rm(8, 8, 15), jmp("rt_fp_sbl"), label("rt_fp_go"), jmp("xfn___xa_format_program"), label("rt_b_parse_lisp"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_pl_go"), mov_rgs(0, 504), cmp_ri(0, 0), jcc("e", "rt_pl_stkok"), cmp_rr(4, 0), jcc("be", "rt_sb_stack_err"), label("rt_pl_stkok"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_pl_go"), mov_rm(8, 7, 6), add_ri(8, 1), mov_rgs(0, 328), sub_rr(0, 8), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_pl_go"), jmp("xfn___xa_parse_lisp")).

%% Emit rt_fs_f64s: format an unboxed f64 struct record as #(descriptor f0 f1 ...) via Ryu f64->str.
xa_rt_emit_fs_f64s_onto(Acc) ->
    xa_asm(Acc, label("rt_fs_f64s"), xa_rt_pro_with(7, 16), mov_mr(5, -40, 7), mov_ri(0, 7), mov_mr(5, -48, 0), mov_rm(1, 7, -5), shr_ri(1, 8), sub_ri(1, 16), shr_ri(1, 3), mov_mr(5, -72, 1), mov_ri(0, 0), mov_mr(5, -80, 0), mov_rm(7, 7, 3), call("rt_b_format_sexp"), mov_rr(7, 0), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), label("rt_fsf_loop"), mov_rm(1, 5, -80), mov_rm(2, 5, -72), cmp_rr(1, 2), jcc("ae", "rt_fsf_join"), mov_rm(8, 5, -40), lea_rm(8, 8, 11), mov_rx64(2, 8, 1), call("rt_f64vec_box_r2"), mov_rr(7, 0), call("rt_b_f64_to_str"), mov_rr(7, 0), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), mov_rm(1, 5, -80), add_ri(1, 1), mov_mr(5, -80, 1), jmp("rt_fsf_loop"), label("rt_fsf_join"), mov_rm(7, 5, -48), call("rt_b_reverse"), mov_rr(7, 0), lea_rip(8, "xa_bss_base"), add_ri(8, 33536), mov_rm(6, 8, 0), call("rt_b_string_join"), mov_mr(5, -56, 0), lea_rip(7, "rt_msg_vec_open"), call("rt_str_from_cstr"), mov_rr(7, 0), mov_rm(6, 5, -56), call("rt_str_append2"), mov_rr(7, 0), lea_rip(8, "xa_bss_base"), add_ri(8, 33608), mov_rm(6, 8, 0), call("rt_str_append2"), 'xa-rt-epi-onto').

%% Emit rt_fs_i64s: format an unboxed i64 struct record as #(descriptor i0 i1 ...) via rt_i64_to_val.
xa_rt_emit_fs_i64s_onto(Acc) ->
    xa_asm(Acc, label("rt_fs_i64s"), xa_rt_pro_with(7, 16), mov_mr(5, -40, 7), mov_ri(0, 7), mov_mr(5, -48, 0), mov_rm(1, 7, -5), shr_ri(1, 8), sub_ri(1, 16), shr_ri(1, 3), mov_mr(5, -72, 1), mov_ri(0, 0), mov_mr(5, -80, 0), mov_rm(7, 7, 3), call("rt_b_format_sexp"), mov_rr(7, 0), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), label("rt_fsi_loop"), mov_rm(1, 5, -80), mov_rm(2, 5, -72), cmp_rr(1, 2), jcc("ae", "rt_fsf_join"), mov_rm(8, 5, -40), lea_rm(8, 8, 11), mov_rx64(7, 8, 1), call("rt_i64_to_val"), mov_rr(7, 0), call("rt_b_format_sexp"), mov_rr(7, 0), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), mov_rm(1, 5, -80), add_ri(1, 1), mov_mr(5, -80, 1), jmp("rt_fsi_loop")).

%% Define rt_b_print (stdout fd 1) and rt_b_print_err (stderr fd 2) entry points with IO capability checks.
xa_rt_emit_print_entry_onto(Acc) ->
    xa_asm(Acc, label("rt_b_print"), mov_ri(10, 1), jmp("rt_print_fd"), label("rt_b_print_err"), mov_ri(10, 2), label("rt_print_fd"), mov_ri(1, 1), call("rt_sb_chk_cap")).

%% Open the GC-scannable print frame and stash the target file descriptor (1 or 2) at [rbp-72].
xa_rt_emit_print_pro_onto(Acc) ->
    Buf = xa_rt_pro_with(4, 40, Acc),
    xa_asm(Buf, mov_mr(5, -72, 10)).

%% Emit variadic print/print-err (space-separated, newline-terminated) and rt_b_error (prints LispError + backtrace, exits 1).
xa_rt_emit_print_error_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_print_entry_onto/1, fun xa_rt_emit_print_pro_onto/1, mov_mr(5, -48, 7), mov_mr(5, -56, 6), mov_ri(0, 7), mov_mr(5, -40, 0), mov_ri(1, 0), mov_mr(5, -64, 1), label("rt_pr_loop"), mov_rm(1, 5, -64), mov_rm(2, 5, -48), cmp_rr(1, 2), jcc("ge", "rt_pr_done"), cmp_ri(1, 0), jcc("e", "rt_pr_item"), mov_rm(7, 5, -72), lea_rip(6, "rt_msg_sp"), call("rt_write_cstr"), label("rt_pr_item"), mov_rm(1, 5, -64), mov_rm(8, 5, -56), mov_rx64(7, 8, 1), mov_mr(5, -40, 7), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("e", "rt_pr_wstr"), call("rt_b_format_sexp"), mov_rr(7, 0), label("rt_pr_wstr"), mov_rm(2, 7, 6), lea_rm(6, 7, 14), mov_rm(7, 5, -72), call("rt_write_all"), mov_rm(1, 5, -64), add_ri(1, 1), mov_mr(5, -64, 1), jmp("rt_pr_loop"), label("rt_pr_done"), mov_rm(7, 5, -72), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', fun xa_rt_emit_error_entry_onto/1, xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_ri(7, 2), lea_rip(6, "rt_msg_err_pfx"), call("rt_write_cstr"), mov_ri(1, 0), mov_mr(5, -56, 1), label("rt_er_loop"), mov_rm(1, 5, -56), mov_rm(2, 5, -40), cmp_rr(1, 2), jcc("ge", "rt_er_done"), cmp_ri(1, 0), jcc("e", "rt_er_item"), mov_ri(7, 2), lea_rip(6, "rt_msg_sp"), call("rt_write_cstr"), label("rt_er_item"), mov_rm(1, 5, -56), mov_rm(8, 5, -48), mov_rx64(7, 8, 1), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("e", "rt_er_wstr"), call("rt_b_format_sexp"), mov_rr(7, 0), label("rt_er_wstr"), mov_rm(2, 7, 6), lea_rm(6, 7, 14), mov_ri(7, 2), call("rt_write_all"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), jmp("rt_er_loop"), label("rt_er_done"), mov_ri(7, 2), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), call("rt_print_backtrace"), mov_ri(0, 231), mov_ri(7, 1), syscall()).

%% Emit rt_init_env_telemetry: enable GC stats or JSON profiling when ALIEN_GC_STATS=1 or ALIEN_PROFILE_JSON=1.
xa_rt_emit_env_telemetry_onto(Acc) ->
    xa_asm(Acc, label("rt_init_env_telemetry"), push(5), mov_rr(5, 4), lea_rip(7, "rt_env_gcstats"), mov_ri(6, 15), call("rt_nsec_env_get"), cmp_ri(0, 0), jcc("e", "rt_iet_pchk"), cmp_ri(2, 1), jcc("ne", "rt_iet_pchk"), movzx_rm8(0, 0, 0), cmp_ri(0, 49), jcc("ne", "rt_iet_pchk"), mov_ri(0, 1), mov_ripr("rt_opt_gcstats", 0), label("rt_iet_pchk"), lea_rip(7, "rt_env_profjson"), mov_ri(6, 19), call("rt_nsec_env_get"), cmp_ri(0, 0), jcc("e", "rt_iet_done"), cmp_ri(2, 1), jcc("ne", "rt_iet_done"), movzx_rm8(0, 0, 0), cmp_ri(0, 49), jcc("ne", "rt_iet_done"), mov_ri(0, 1), mov_ripr("rt_opt_profile", 0), mov_ripr("rt_opt_profjson", 0), label("rt_iet_done"), pop(5), ret()).

%% Main-thread stack limit: gs:[504] (checked by every function prologue, rt_alloc_slow and the printer)
%% = (top of the initial stack mapping) - min(RLIMIT_STACK, 1 GiB) + reserve; reserve = 256 KiB (size/4 when
%% the stack is < 1 MiB) for runtime routines and the error path. The top comes from AT_EXECFN (the highest
%% string of the initial stack), page-rounded up. Left 0 (unchecked) if getrlimit fails or the limit would
%% lie above the initial rsp. Published in rt_main_stk_limit so sbworker mode can restore it.
xa_rt_emit_main_stk_onto(Acc) ->
    xa_asm(Acc, label("rt_init_main_stk"), push(5), mov_rr(5, 4), sub_ri(4, 16), mov_ri(0, 97), mov_ri(7, 3), lea_rm(6, 5, -16), syscall(), cmp_ri(0, 0), jcc("ne", "rt_ims_done"), mov_rm(8, 5, -16), mov_ri(9, 1073741824), cmp_rr(8, 9), jcc("be", "rt_ims_szok"), mov_rr(8, 9), label("rt_ims_szok"), fun xa_rt_emit_main_stk2_onto/1).

%% Walk envp and Linux auxv to locate AT_EXECFN (or estimate from argv) as the top of the initial main-thread stack.
xa_rt_emit_main_stk2_onto(Acc) ->
    xa_asm(Acc, mov_rrip(0, "rt_cli_envp"), label("rt_ims_env"), mov_rm(1, 0, 0), add_ri(0, 8), cmp_ri(1, 0), jcc("ne", "rt_ims_env"), label("rt_ims_aux"), mov_rm(1, 0, 0), mov_rm(2, 0, 8), add_ri(0, 16), cmp_ri(1, 31), jcc("e", "rt_ims_exe"), cmp_ri(1, 0), jcc("ne", "rt_ims_aux"), mov_rrip(0, "rt_cli_argv"), mov_rr(10, 8), shr_ri(10, 2), add_rr(0, 10), add_ri(0, 16384), jmp("rt_ims_top"), label("rt_ims_exe"), label("rt_ims_len"), movzx_rm8(1, 2, 0), add_ri(2, 1), cmp_ri(1, 0), jcc("ne", "rt_ims_len"), mov_rr(0, 2), label("rt_ims_top"), fun xa_rt_emit_main_stk3_onto/1).

%% Compute main-thread stack floor (top - rlimit + reserve) and store it in rt_main_stk_limit, TLS[504], and TLS[65504].
xa_rt_emit_main_stk3_onto(Acc) ->
    xa_asm(Acc, add_ri(0, 4103), and_ri(0, -4096), sub_rr(0, 8), mov_ri(10, 262144), cmp_ri(8, 1048576), jcc("ae", "rt_ims_rsv"), mov_rr(10, 8), shr_ri(10, 2), label("rt_ims_rsv"), add_rr(0, 10), mov_rrip(1, "rt_cli_argv"), sub_ri(1, 8), cmp_rr(0, 1), jcc("ae", "rt_ims_done"), mov_ripr("rt_main_stk_limit", 0), mov_gsr(504, 0), mov_gsr(65504, 0), label("rt_ims_done"), mov_rr(4, 5), pop(5), ret(), fun xa_rt_emit_vcf_onto/1).

%% Runtime command-line validation for programs without xa_cli_main (run before rt_parse_cli_flags).
%% Scans argv[1..] up to "--": value flags need a following argument, --gc-size/--gc-thresh/--bench values must be
%% plain decimal integers within range, anything else is an unknown option. Errors go to stderr, exit status 2.
%% Compare current argv token against a list of CLI flag C-strings, jumping to tgt on the first match.
xa_rt_emit_vcf_chain_onto(Flags, Tgt, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> Acc;
        false -> xa_rt_emit_vcf_chain_onto(al_cdr(Flags), Tgt, xa_asm(Acc, mov_rm(7, 5, -16), lea_rip(6, al_car(Flags)), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("ne", Tgt)))
    end.

%% Write a CLI validation error fragment (static label or argv slot) to stderr (fd 2).
xa_rt_emit_vcf_write_onto(RegOrLbl, Isreg, Acc) ->
    Buf = xa_asm(Acc, mov_ri(7, 2)),
    Buf_1 = case al_truthy(Isreg) of
        true -> xa_asm(Buf, mov_rm(6, 5, RegOrLbl));
        false -> xa_asm(Buf, lea_rip(6, RegOrLbl))
    end,
    xa_asm(Buf_1, call("rt_write_cstr")).

%% Emit .data error and usage strings for runtime CLI flag validation.
xa_rt_emit_vcf_data_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_data_cstr("rt_msg_vcf_err", "error: ", _Th1),
    _Th3 = xa_rt_data_cstr("rt_msg_vcf_unk", "unknown option '", _Th2),
    _Th4 = xa_rt_data_cstr("rt_msg_vcf_unk2", "'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n", _Th3),
    _Th5 = xa_rt_data_cstr("rt_msg_vcf_miss", "missing value for '", _Th4),
    _Th6 = xa_rt_data_cstr("rt_msg_vcf_miss2", "'\n", _Th5),
    _Th7 = xa_rt_data_cstr("rt_msg_vcf_inv", "invalid value '", _Th6),
    _Th8 = xa_rt_data_cstr("rt_msg_vcf_inv2", "' for '", _Th7),
    _Th9 = xa_rt_data_cstr("rt_msg_vcf_invgc", "': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n", _Th8),
    _Th10 = xa_rt_data_cstr("rt_msg_vcf_invint", "': expected an optional sign followed by decimal digits (e.g. -42)\n", _Th9),
    xa_rt_data_cstr("rt_msg_vcf_invb", "': expected a decimal integer from 0 to 4294967295\n", _Th10).

%% Emit rt_validate_cli_flags loop scanning argv[1..] up to '--' before rt_parse_cli_flags.
xa_rt_emit_vcf_onto(Acc) ->
    xa_asm(Acc, label("rt_validate_cli_flags"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_ri(0, 1), mov_mr(5, -8, 0), label("rt_vcf_loop"), mov_rm(0, 5, -8), mov_rrip(1, "rt_cli_argc"), cmp_rr(0, 1), jcc("ge", "rt_vcf_done"), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 0), mov_mr(5, -16, 7), mov_mr(5, -24, 7), lea_rip(6, "rt_fl_dashdash"), fun xa_rt_emit_vcf_body_onto/1).

%% Classify each runtime CLI flag into gc/bench/int/value/boolean buckets or report unknown option and exit 2.
xa_rt_emit_vcf_body_onto(Acc) ->
    xa_asm(Acc, call("rt_cstr_eq"), cmp_ri(0, 0), jcc("ne", "rt_vcf_done"), xa_rt_emit_vcf_chain_onto(["rt_fl_gcsize", "rt_fl_gcthresh"], "rt_vcf_gc"), xa_rt_emit_vcf_chain_onto(["rt_fl_bench"], "rt_vcf_bench"), xa_rt_emit_vcf_chain_onto(["rt_fl_intarg"], "rt_vcf_int"), xa_rt_emit_vcf_chain_onto(["rt_fl_call", "rt_fl_arg", "rt_fl_args", "rt_fl_filearg", "rt_fl_filearg2", "rt_fl_lisparg", "rt_fl_lispman", "rt_fl_out", "rt_fl_outelf", "rt_fl_outelfraw", "rt_fl_jitlisp", "rt_fl_rinit", "rt_fl_rstep", "rt_fl_rreply", "rt_fl_tsep", "rt_fl_sfile"], "rt_vcf_val"), xa_rt_emit_vcf_chain_onto(["rt_fl_raw", "rt_fl_fmtprog", "rt_fl_gcstats", "rt_fl_profile", "rt_fl_profjson", "rt_fl_sbworker", "rt_fl_compd", "rt_fl_notypecheck"], "rt_vcf_next"), label("rt_vcf_unknown"), xa_rt_emit_vcf_write_onto("rt_msg_vcf_err", nil), xa_rt_emit_vcf_write_onto("rt_msg_vcf_unk", nil), xa_rt_emit_vcf_write_onto(-24, true), xa_rt_emit_vcf_write_onto("rt_msg_vcf_unk2", nil), fun xa_rt_emit_vcf_tail_onto/1).

%% Emit the exit_group(2) failure exit for invalid runtime CLI flags.
xa_rt_emit_vcf_tail_onto(Acc) ->
    xa_asm(Acc, jmp("rt_vcf_exit"), label("rt_vcf_exit"), mov_ri(0, 231), mov_ri(7, 2), syscall(), fun xa_rt_emit_vcf_val_onto/1).

%% value flag: argv[i+1] must exist; skip it
xa_rt_emit_vcf_val_onto(Acc) ->
    xa_asm(Acc, label("rt_vcf_val"), mov_rm(0, 5, -8), add_ri(0, 1), mov_rrip(1, "rt_cli_argc"), cmp_rr(0, 1), jcc("ge", "rt_vcf_missing"), mov_mr(5, -8, 0), jmp("rt_vcf_next"), label("rt_vcf_missing"), xa_rt_emit_vcf_write_onto("rt_msg_vcf_err", nil), xa_rt_emit_vcf_write_onto("rt_msg_vcf_miss", nil), xa_rt_emit_vcf_write_onto(-24, true), xa_rt_emit_vcf_write_onto("rt_msg_vcf_miss2", nil), jmp("rt_vcf_exit"), fun xa_rt_emit_vcf_num_onto/1).

%% numeric flags: r10 = max, rsi/rdi preserved through the parse; --gc-size/--gc-thresh max 2^32 (4294967296), --bench max 2^32-1
xa_rt_emit_vcf_num_onto(Acc) ->
    xa_asm(Acc, label("rt_vcf_gc"), mov_ri(10, 4294967296), mov_ri(11, 0), jmp("rt_vcf_num"), label("rt_vcf_bench"), mov_ri(10, 4294967295), mov_ri(11, 1), label("rt_vcf_num"), mov_mr(5, -32, 11), mov_rm(0, 5, -8), add_ri(0, 1), mov_rrip(1, "rt_cli_argc"), cmp_rr(0, 1), jcc("ge", "rt_vcf_missing"), mov_mr(5, -8, 0), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 0), mov_mr(5, -16, 7), fun xa_rt_emit_vcf_num2_onto/1).

%% Parse up to 18 decimal digits and verify the numeric CLI value is non-empty and <= upper bound r10.
xa_rt_emit_vcf_num2_onto(Acc) ->
    xa_asm(Acc, mov_ri(8, 0), mov_ri(9, 0), label("rt_vcf_dl"), movzx_rx8(0, 7, 9), cmp_ri(0, 0), jcc("e", "rt_vcf_dend"), sub_ri(0, 48), cmp_ri(0, 9), jcc("a", "rt_vcf_bad"), add_ri(9, 1), cmp_ri(9, 18), jcc("a", "rt_vcf_bad"), mov_ri(11, 10), imul_rr(8, 11), add_rr(8, 0), jmp("rt_vcf_dl"), label("rt_vcf_dend"), cmp_ri(9, 0), jcc("e", "rt_vcf_bad"), cmp_rr(8, 10), jcc("a", "rt_vcf_bad"), fun xa_rt_emit_vcf_bad_onto/1).

%% Report out-of-range or non-numeric --gc-size/--gc-thresh/--bench flag values to stderr and exit 2.
xa_rt_emit_vcf_bad_onto(Acc) ->
    xa_asm(Acc, jmp("rt_vcf_next"), label("rt_vcf_bad"), xa_rt_emit_vcf_write_onto("rt_msg_vcf_err", nil), xa_rt_emit_vcf_write_onto("rt_msg_vcf_inv", nil), xa_rt_emit_vcf_write_onto(-16, true), xa_rt_emit_vcf_write_onto("rt_msg_vcf_inv2", nil), xa_rt_emit_vcf_write_onto(-24, true), mov_rm(0, 5, -32), cmp_ri(0, 0), jcc("ne", "rt_vcf_bbad"), xa_rt_emit_vcf_write_onto("rt_msg_vcf_invgc", nil), jmp("rt_vcf_exit"), label("rt_vcf_bbad"), xa_rt_emit_vcf_write_onto("rt_msg_vcf_invb", nil), jmp("rt_vcf_exit"), fun xa_rt_emit_vcf_fin_onto/1, fun xa_rt_emit_vcf_int_onto/1).

%% --int-arg value: optional +/- sign then one or more decimal digits (any length: bigints are parsed later by rt_cstr_to_num)
xa_rt_emit_vcf_int_onto(Acc) ->
    xa_asm(Acc, label("rt_vcf_int"), mov_rm(0, 5, -8), add_ri(0, 1), mov_rrip(1, "rt_cli_argc"), cmp_rr(0, 1), jcc("ge", "rt_vcf_missing"), mov_mr(5, -8, 0), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 0), mov_mr(5, -16, 7), mov_ri(9, 0), movzx_rx8(0, 7, 9), cmp_ri(0, 45), jcc("e", "rt_vcf_isgn"), cmp_ri(0, 43), jcc("ne", "rt_vcf_idg"), label("rt_vcf_isgn"), add_ri(9, 1), label("rt_vcf_idg"), mov_rr(8, 9), label("rt_vcf_il"), movzx_rx8(0, 7, 9), cmp_ri(0, 0), jcc("e", "rt_vcf_iend"), sub_ri(0, 48), cmp_ri(0, 9), jcc("a", "rt_vcf_ibad"), add_ri(9, 1), jmp("rt_vcf_il"), label("rt_vcf_iend"), cmp_rr(9, 8), jcc("ne", "rt_vcf_next"), label("rt_vcf_ibad"), xa_rt_emit_vcf_write_onto("rt_msg_vcf_err", nil), xa_rt_emit_vcf_write_onto("rt_msg_vcf_inv", nil), xa_rt_emit_vcf_write_onto(-16, true), xa_rt_emit_vcf_write_onto("rt_msg_vcf_inv2", nil), xa_rt_emit_vcf_write_onto(-24, true), xa_rt_emit_vcf_write_onto("rt_msg_vcf_invint", nil), jmp("rt_vcf_exit")).

%% Advance the CLI validation loop index and return cleanly when all runtime flags pass.
xa_rt_emit_vcf_fin_onto(Acc) ->
    xa_asm(Acc, label("rt_vcf_next"), mov_rm(0, 5, -8), add_ri(0, 1), mov_mr(5, -8, 0), jmp("rt_vcf_loop"), label("rt_vcf_done"), mov_rr(4, 5), pop(5), ret()).

%% Emit Linux ELF _start entry: capture argc/argv/envp, init GC/stack/CPU/CLI, run xa_init_program, freeze consts, dispatch CLI/REPL/daemon, emit stats, exit.
xa_rt_emit_start_cli_onto(Acc) ->
    xa_asm(Acc, label("_start"), mov_rm(7, 4, 0), lea_rm(6, 4, 8), mov_ripr("rt_cli_argc", 7), mov_ripr("rt_cli_argv", 6), mov_rr(2, 7), add_ri(2, 1), shl_ri(2, 3), add_rr(2, 6), mov_ripr("rt_cli_envp", 2), and_ri(4, -16), mov_ri(5, 0), mov_ri(3, 7), mov_ri(14, 7), mov_ri(15, 7), call("rt_prescan_gc_flag"), fun xa_rt_emit_sbworker_pre_onto/1, call("rt_init"), call("rt_init_main_stk"), call("rt_init_env_telemetry"), call("rt_detect_cpu_features"), call("rt_parse_cli_dashdash"), call("xa_init_program"), call("rt_freeze_const_globals"), fun xa_rt_emit_sbworker_chk_onto/1, lea_rip(7, "xa_exports_table"), lea_rip(6, "rt_cstr_xa_cli_main"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_start_nocli"), mov_rr(7, 0), mov_ri(6, 0), mov_rr(2, 4), call("rt_call_clo"), mov_rr(14, 0), jmp("rt_start_stats"), label("rt_start_nocli"), call("rt_validate_cli_flags"), call("rt_parse_cli_flags"), fun xa_rt_emit_sbworker_disp_onto/1, mov_rrip(0, "rt_opt_comp_daemon"), cmp_ri(0, 0), jcc("e", "rt_start_chkrepl"), call("rt_run_comp_daemon"), jmp("rt_start_stats"), label("rt_start_chkrepl"), mov_rrip(0, "rt_opt_repl_init"), cmp_ri(0, 0), jcc("e", "rt_start_call"), call("rt_run_repl"), jmp("rt_start_stats"), label("rt_start_call"), call("rt_run_cli_call"), label("rt_start_stats"), mov_rrip(0, "rt_opt_profile"), mov_rrip(1, "rt_opt_profjson"), or_rr(0, 1), cmp_ri(0, 0), jcc("e", "rt_start_gcst"), call("rt_print_profile"), label("rt_start_gcst"), mov_rrip(0, "rt_opt_gcstats"), cmp_ri(0, 0), jcc("e", "rt_start_exit"), call("rt_print_gc_stats"), label("rt_start_exit"), mov_ri(7, 0), test_ri(14, 7), jcc("ne", "rt_start_do_exit"), mov_rr(7, 14), sar_ri(7, 3), label("rt_start_do_exit"), mov_ri(0, 231), syscall(), fun xa_rt_emit_env_telemetry_onto/1, fun xa_rt_emit_main_stk_onto/1, fun xa_rt_emit_cli_helpers_part1_onto/1).

%% Detect '--sandbox-worker' in argv[1] early before running user program CLI dispatch.
xa_rt_emit_sbworker_pre_onto(Acc) ->
    xa_asm(Acc, mov_rrip(8, "rt_cli_argc"), cmp_ri(8, 2), jcc("l", "rt_start_pre_nosbw"), mov_rrip(9, "rt_cli_argv"), mov_rm(7, 9, 8), cmp_ri(7, 0), jcc("e", "rt_start_pre_nosbw"), lea_rip(6, "rt_fl_sbworker"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_start_pre_nosbw"), mov_ri(0, 1), mov_ripr("rt_opt_sbworker", 0), label("rt_start_pre_nosbw")).

%% Jump directly into rt_sandbox_worker_main after program init when launched as an isolated sandbox worker.
xa_rt_emit_sbworker_chk_onto(Acc) ->
    xa_asm(Acc, mov_rrip(0, "rt_opt_sbworker"), cmp_ri(0, 0), jcc("e", "rt_start_chkcli"), jmp("rt_sandbox_worker_main"), label("rt_start_chkcli")).

%% Recognize '--sandbox-worker' inside rt_parse_cli_flags and set rt_opt_sbworker.
xa_rt_emit_sbworker_flag_onto(Acc) ->
    xa_asm(Acc, label("rt_cf_sbworker"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_sbworker"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_skipgc"), mov_ri(0, 1), mov_ripr("rt_opt_sbworker", 0), jmp("rt_cf_next")).

%% Dispatch to rt_sandbox_worker_main if '--sandbox-worker' was parsed by rt_parse_cli_flags.
xa_rt_emit_sbworker_disp_onto(Acc) ->
    xa_asm(Acc, mov_rrip(0, "rt_opt_sbworker"), cmp_ri(0, 0), jcc("e", "rt_start_chkcd"), jmp("rt_sandbox_worker_main"), label("rt_start_chkcd")).

%% Unmap a 32 MiB JIT arena that landed above the 2 GiB RIP-relative window before aborting with JIT OOM.
xa_rt_emit_jit_unmap_oom_onto(Acc) ->
    xa_asm(Acc, label("rt_rc_jit_unmap_oom"), mov_rr(7, 0), mov_ri(6, 33554432), mov_ri(0, 11), syscall(), jmp("rt_rc_jit_oom")).

%% Strict decimal parser for --gc-size/--gc-thresh during pre-init prescan (<=4 GiB, ignoring invalid tokens for later validator).
xa_rt_emit_ps_parse_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, 0), mov_ri(1, 0), label("rt_ps_dl"), movzx_rx8(2, 7, 1), cmp_ri(2, 0), jcc("e", "rt_ps_dend"), sub_ri(2, 48), cmp_ri(2, 9), jcc("a", "rt_ps_next"), add_ri(1, 1), cmp_ri(1, 18), jcc("a", "rt_ps_next"), mov_ri(11, 10), imul_rr(0, 11), add_rr(0, 2), jmp("rt_ps_dl"), label("rt_ps_dend"), cmp_ri(1, 0), jcc("e", "rt_ps_next"), mov_ri(11, 4294967296), cmp_rr(0, 11), jcc("a", "rt_ps_next")).

%% Emit rt_cstr_u64, rt_prescan_gc_flag (pre-init heap sizing), and rt_parse_cli_dashdash (capture user args after '--').
xa_rt_emit_cli_helpers_part1_onto(Acc) ->
    xa_asm(Acc, label("rt_cstr_u64"), mov_ri(0, 0), mov_ri(1, 0), label("rt_cu_loop"), movzx_rx8(2, 7, 1), sub_ri(2, 48), cmp_ri(2, 9), jcc("a", "rt_cu_done"), mov_ri(11, 10), imul_rr(0, 11), add_rr(0, 2), add_ri(1, 1), jmp("rt_cu_loop"), label("rt_cu_done"), ret(), label("rt_prescan_gc_flag"), mov_rrip(8, "rt_cli_argc"), mov_rrip(9, "rt_cli_argv"), mov_ri(10, 1), label("rt_ps_loop"), cmp_rr(10, 8), jcc("ge", "rt_ps_done"), mov_rx64(7, 9, 10), lea_rip(6, "rt_fl_dashdash"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("ne", "rt_ps_done"), mov_rx64(7, 9, 10), lea_rip(6, "rt_fl_gcsize"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("ne", "rt_ps_hit"), mov_rx64(7, 9, 10), lea_rip(6, "rt_fl_gcthresh"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_ps_next"), label("rt_ps_hit"), add_ri(10, 1), cmp_rr(10, 8), jcc("ge", "rt_ps_done"), mov_rx64(7, 9, 10), fun xa_rt_emit_ps_parse_onto/1, cmp_ri(0, 65536), jcc("ae", "rt_ps_set"), mov_ri(0, 65536), label("rt_ps_set"), add_ri(0, 4095), and_ri(0, -4096), mov_ripr("rt_semi_size", 0), label("rt_ps_next"), add_ri(10, 1), jmp("rt_ps_loop"), label("rt_ps_done"), ret(), label("rt_parse_cli_dashdash"), xa_rt_pro_with(4, 16), mov_rrip(8, "rt_cli_argc"), mov_rrip(9, "rt_cli_argv"), mov_ri(10, 1), label("rt_dd_find"), cmp_rr(10, 8), jcc("ge", "rt_dd_done"), mov_rx64(7, 9, 10), lea_rip(6, "rt_fl_dashdash"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("ne", "rt_dd_build"), add_ri(10, 1), jmp("rt_dd_find"), label("rt_dd_build"), add_ri(10, 1), mov_mr(5, -48, 10), mov_rr(1, 8), sub_ri(1, 1), mov_mr(5, -56, 1), mov_ri(0, 7), mov_mr(5, -40, 0), label("rt_dd_bloop"), mov_rm(1, 5, -56), mov_rm(2, 5, -48), cmp_rr(1, 2), jcc("l", "rt_dd_store"), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), call("rt_str_from_cstr"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), mov_rm(1, 5, -56), sub_ri(1, 1), mov_mr(5, -56, 1), jmp("rt_dd_bloop"), label("rt_dd_store"), mov_rm(0, 5, -40), mov_ripr("rt_user_cli_list", 0), label("rt_dd_done"), 'xa-rt-epi-onto', fun xa_rt_emit_cli_flags_onto/1).

%% Emit rt_parse_cli_flags handling --call, --arg, and --int-arg.
xa_rt_emit_cli_flags_onto(Acc) ->
    xa_asm(Acc, label("rt_parse_cli_flags"), xa_rt_pro_with(5, 16), mov_ri(0, 7), mov_mr(5, -40, 0), mov_ri(1, 1), mov_mr(5, -56, 1), label("rt_cf_loop"), mov_rm(1, 5, -56), mov_rrip(8, "rt_cli_argc"), cmp_rr(1, 8), jcc("ge", "rt_cf_done"), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_dashdash"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("ne", "rt_cf_done"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_call"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_arg"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_call_cstr", 0), jmp("rt_cf_next"), label("rt_cf_arg"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_arg"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_intarg"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), call("rt_str_from_cstr"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), jmp("rt_cf_next"), label("rt_cf_intarg"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_intarg"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_args"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), push(7), call("rt_cstr_len"), pop(7), mov_rr(6, 0), call("rt_cstr_to_num"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), jmp("rt_cf_next"), fun xa_rt_emit_cli_flags_part2_onto/1).

%% Continue rt_parse_cli_flags handling --args, --file-arg/--file-arg2, --aln-file-arg, and --aln-manifest.
xa_rt_emit_cli_flags_part2_onto(Acc) ->
    xa_asm(Acc, label("rt_cf_args"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_args"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_filearg"), mov_rm(1, 5, -56), add_ri(1, 1), mov_rrip(8, "rt_cli_argc"), cmp_rr(1, 8), jcc("ge", "rt_cfa_bad"), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), call("rt_str_from_cstr"), mov_rr(7, 0), call("rt_parse_lisp_val"), cmp_ri(0, 7), jcc("e", "rt_cf_next"), mov_rm(1, 0, 15), cmp_ri(1, 7), jcc("ne", "rt_cfa_bad"), mov_rm(0, 0, 7), mov_mr(5, -48, 0), label("rt_cfa_loop"), mov_rm(0, 5, -48), cmp_ri(0, 7), jcc("e", "rt_cf_next"), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_cfa_bad"), mov_rm(7, 0, 7), mov_rm(2, 0, 15), mov_mr(5, -48, 2), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), jmp("rt_cfa_loop"), label("rt_cfa_bad"), lea_rip(7, "rt_msg_cli_args"), jmp("rt_fatal"), label("rt_cf_filearg"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_filearg"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("ne", "rt_cf_fado"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_filearg2"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_lisparg"), label("rt_cf_fado"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), call("rt_read_cstr_file"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), jmp("rt_cf_next"), label("rt_cf_lisparg"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_lisparg"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_lispman"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), call("rt_read_cstr_file"), mov_rr(7, 0), call("rt_parse_lisp"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), jmp("rt_cf_next"), label("rt_cf_lispman"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_lispman"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_out"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), call("rt_load_lisp_manifest"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), jmp("rt_cf_next"), fun xa_rt_emit_cli_flags_part3_onto/1).

%% Complete rt_parse_cli_flags handling --out*, --jit-aln, --repl-*, --script-file, --raw, --format-program, --bench, --gc-stats, --profile, and --compile-daemon.
xa_rt_emit_cli_flags_part3_onto(Acc) ->
    xa_asm(Acc, label("rt_cf_out"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_out"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_outelf"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_out_cstr", 0), jmp("rt_cf_next"), label("rt_cf_outelf"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_outelf"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_outelfraw"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_outelf_cstr", 0), jmp("rt_cf_next"), label("rt_cf_outelfraw"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_outelfraw"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_jitlisp"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_outelfraw_cstr", 0), jmp("rt_cf_next"), label("rt_cf_jitlisp"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_jitlisp"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_rinit"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_jitlisp_cstr", 0), jmp("rt_cf_next"), label("rt_cf_rinit"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_rinit"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_rstep"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_repl_init", 0), jmp("rt_cf_next"), label("rt_cf_rstep"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_rstep"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_rreply"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_repl_step", 0), jmp("rt_cf_next"), label("rt_cf_rreply"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_rreply"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_tsep"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_repl_reply", 0), jmp("rt_cf_next"), label("rt_cf_tsep"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_tsep"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_sfile"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_turn_sep", 0), jmp("rt_cf_next"), label("rt_cf_sfile"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_sfile"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_raw"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(0, 9, 1), mov_ripr("rt_opt_script_file", 0), jmp("rt_cf_next"), label("rt_cf_raw"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_raw"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_fmtp"), mov_ri(0, 1), mov_ripr("rt_opt_raw", 0), jmp("rt_cf_next"), label("rt_cf_fmtp"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_fmtprog"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_bench"), mov_ri(0, 1), mov_ripr("rt_opt_fmtprog", 0), jmp("rt_cf_next"), label("rt_cf_bench"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_bench"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_gcs"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), call("rt_cstr_u64"), mov_ripr("rt_opt_bench", 0), jmp("rt_cf_next"), label("rt_cf_gcs"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_gcstats"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_prof"), mov_ri(0, 1), mov_ripr("rt_opt_gcstats", 0), jmp("rt_cf_next"), label("rt_cf_prof"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_profile"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_profjson"), mov_ri(0, 1), mov_ripr("rt_opt_profile", 0), jmp("rt_cf_next"), label("rt_cf_compd"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_compd"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_sbworker"), mov_ri(0, 1), mov_ripr("rt_opt_comp_daemon", 0), jmp("rt_cf_next"), fun xa_rt_emit_sbworker_flag_onto/1, label("rt_cf_skipgc"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_gcsize"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("ne", "rt_cf_skip1"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_gcthresh"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_next"), label("rt_cf_skip1"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), label("rt_cf_next"), mov_rm(1, 5, -56), add_ri(1, 1), mov_mr(5, -56, 1), jmp("rt_cf_loop"), label("rt_cf_done"), mov_rm(7, 5, -40), call("rt_b_reverse"), mov_ripr("rt_cli_call_args", 0), 'xa-rt-epi-onto', fun xa_rt_emit_cli_dispatch_onto/1).

%% Emit --profile-json flag, rt_find_export, rt_build_jit_symalist, and rt_run_cli_call (direct or --jit-aln W^X JIT execution with --bench timing).
xa_rt_emit_cli_dispatch_onto(Acc) ->
    xa_asm(Acc, label("rt_cf_profjson"), mov_rm(1, 5, -56), mov_rrip(9, "rt_cli_argv"), mov_rx64(7, 9, 1), lea_rip(6, "rt_fl_profjson"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_cf_compd"), mov_ri(0, 1), mov_ripr("rt_opt_profile", 0), mov_ripr("rt_opt_profjson", 0), jmp("rt_cf_next"), label("rt_find_export"), mov_rr(8, 7), mov_rr(9, 6), label("rt_fe_loop"), mov_rm(7, 8, 0), cmp_ri(7, 0), jcc("e", "rt_fe_miss"), mov_rr(6, 9), push(8), push(9), call("rt_cstr_eq"), pop(9), pop(8), cmp_ri(0, 0), jcc("ne", "rt_fe_hit"), add_ri(8, 24), jmp("rt_fe_loop"), label("rt_fe_hit"), mov_rm(0, 8, 8), add_ri(0, 4), ret(), label("rt_fe_miss"), mov_ri(0, 0), ret(), label("rt_build_jit_symalist"), xa_rt_pro_with(5, 16), mov_ri(0, 7), mov_mr(5, -40, 0), mov_mr(5, -48, 0), lea_rip(1, "rt_jit_symtab"), mov_mr(5, -56, 1), label("rt_bjs_loop"), mov_rm(1, 5, -56), mov_rm(7, 1, 0), cmp_ri(7, 0), jcc("e", "rt_bjs_done"), call("rt_str_from_cstr"), mov_mr(5, -48, 0), mov_rm(1, 5, -56), mov_rm(6, 1, 8), shl_ri(6, 3), add_ri(1, 16), mov_mr(5, -56, 1), mov_rm(7, 5, -48), call("rt_b_cons"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), jmp("rt_bjs_loop"), label("rt_bjs_done"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', label("rt_run_cli_call"), mov_rrip(0, "rt_opt_call_cstr"), cmp_ri(0, 0), jcc("ne", "rt_rc_go"), ret(), label("rt_rc_go"), xa_rt_pro_with(9, 64), mov_ri(0, 0), mov_mr(5, -104, 0), mov_rrip(0, "rt_opt_jitlisp_cstr"), cmp_ri(0, 0), jcc("ne", "rt_rc_jit_setup"), lea_rip(7, "xa_exports_table"), mov_rrip(6, "rt_opt_call_cstr"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rc_notfound"), mov_mr(5, -40, 0), jmp("rt_rc_run_clo"), label("rt_rc_notfound"), lea_rip(7, "rt_msg_bad_call"), jmp("rt_fatal"), fun xa_rt_emit_jit_unmap_oom_onto/1, label("rt_rc_jit_oom"), lea_rip(7, "rt_msg_jit_oom"), jmp("rt_fatal"), label("rt_rc_jit_setup"), mov_rrip(7, "rt_opt_jitlisp_cstr"), call("rt_read_cstr_file"), mov_rr(7, 0), call("rt_parse_lisp"), mov_mr(5, -64, 0), label("rt_rc_jit_mmap"), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 33554432), mov_ri(2, 3), mov_ri(10, 98), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_rc_jit_oom"), mov_ri(1, 2147483648), cmp_rr(0, 1), jcc("ae", "rt_rc_jit_unmap_oom"), mov_mr(5, -104, 0), call("rt_build_jit_symalist"), mov_mr(5, -72, 0), mov_rm(7, 5, -104), shl_ri(7, 3), mov_ri(6, 7), call("rt_b_cons"), mov_mr(5, -80, 0), mov_rm(7, 5, -72), mov_rm(6, 5, -80), call("rt_b_cons"), mov_mr(5, -80, 0), mov_rm(7, 5, -64), mov_rm(6, 5, -80), call("rt_b_cons"), mov_mr(5, -80, 0), lea_rip(7, "xa_exports_table"), lea_rip(6, "rt_name_jit_comp"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rc_notfound"), mov_rr(7, 0), mov_rm(6, 5, -80), call("rt_apply_list"), mov_mr(5, -80, 0), mov_rr(11, 0), mov_rm(0, 11, 7), sar_ri(0, 3), cmp_ri(0, 33554408), jcc("a", "rt_rc_jit_oom"), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), mov_mr(5, -128, 0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), mov_mr(5, -120, 0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), mov_mr(5, -112, 0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), push(0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), push(0), mov_rm(11, 11, 15), mov_rm(6, 11, 7), mov_rm(7, 5, -104), fun xa_rt_emit_unpack_jit32_onto/1, mov_ri(0, 10), mov_rm(7, 5, -104), mov_rm(6, 5, -128), mov_ri(2, 5), syscall(), cmp_ri(0, 0), jcc("l", "rt_rc_jit_oom"), pop(1), pop(0), mov_gsr(280, 0), mov_gsr(288, 1), mov_rm(0, 5, -112), mov_gsr(296, 0), mov_rm(11, 5, -120), mov_gsr(304, 11), call_r(11), mov_rm(7, 5, -112), mov_rrip(6, "rt_opt_call_cstr"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rc_notfound"), mov_mr(5, -40, 0), label("rt_rc_run_clo"), mov_rrip(1, "rt_opt_bench"), cmp_ri(1, 0), jcc("g", "rt_rc_havei"), mov_ri(1, 1), label("rt_rc_havei"), mov_mr(5, -88, 1), mov_mr(5, -96, 1), mov_rrip(0, "rt_opt_bench"), cmp_ri(0, 0), jcc("le", "rt_rc_bloop"), mov_ri(0, 228), mov_ri(7, 1), lea_rip(6, "xa_bss_base"), add_ri(6, 35584), syscall(), label("rt_rc_bloop"), mov_rm(7, 5, -40), mov_rrip(6, "rt_cli_call_args"), call("rt_apply_list"), mov_mr(5, -48, 0), mov_rm(1, 5, -96), sub_ri(1, 1), mov_mr(5, -96, 1), cmp_ri(1, 0), jcc("g", "rt_rc_bloop"), mov_rrip(0, "rt_opt_bench"), cmp_ri(0, 0), jcc("le", "rt_rc_output"), mov_ri(0, 228), mov_ri(7, 1), lea_rip(6, "xa_bss_base"), add_ri(6, 35600), syscall(), lea_rip(8, "xa_bss_base"), add_ri(8, 35584), mov_rm(0, 8, 16), mov_rm(1, 8, 0), sub_rr(0, 1), mov_ri(2, 1000000000), imul_rr(0, 2), mov_rm(1, 8, 24), add_rr(0, 1), mov_rm(1, 8, 8), sub_rr(0, 1), mov_rm(1, 5, -88), mov_ri(2, 1000), imul_rr(1, 2), mov_ri(2, 0), div_r(1), mov_ri(1, 1000), mov_ri(2, 0), div_r(1), push(2), push(0), mov_ri(7, 2), lea_rip(6, "rt_msg_bench_pfx"), call("rt_write_cstr"), pop(6), mov_ri(7, 2), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_dot"), call("rt_write_cstr"), pop(6), mov_ri(7, 2), mov_ri(2, 3), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), fun xa_rt_emit_cli_output_onto/1).

%% Emit rt_run_cli_call output formatting (ELF raw/hex, program format, raw string, or S-exp to stdout/--out), JIT unmap, and rt_print_gc_stats.
xa_rt_emit_cli_output_onto(Acc) ->
    xa_asm(Acc, label("rt_rc_output"), mov_rrip(7, "rt_opt_outelfraw_cstr"), cmp_ri(7, 0), jcc("e", "rt_rc_chkhex"), mov_rm(6, 5, -48), call("rt_write_elf_raw"), jmp("rt_rc_exit"), label("rt_rc_chkhex"), mov_rrip(7, "rt_opt_outelf_cstr"), cmp_ri(7, 0), jcc("e", "rt_rc_fmt"), mov_rm(6, 5, -48), call("rt_write_elf_hex"), jmp("rt_rc_exit"), label("rt_rc_fmt"), mov_rrip(0, "rt_opt_fmtprog"), cmp_ri(0, 0), jcc("e", "rt_rc_chkraw"), mov_rm(7, 5, -48), call("xfn___xa_format_program"), mov_mr(5, -56, 0), jmp("rt_rc_emit_raw"), label("rt_rc_chkraw"), mov_rrip(0, "rt_opt_raw"), cmp_ri(0, 0), jcc("e", "rt_rc_sexp"), mov_rm(0, 5, -48), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 2), jcc("ne", "rt_rc_sexp"), mov_mr(5, -56, 0), jmp("rt_rc_emit_raw"), label("rt_rc_sexp"), mov_rm(7, 5, -48), call("rt_b_format_sexp"), mov_mr(5, -56, 0), mov_rrip(7, "rt_opt_out_cstr"), cmp_ri(7, 0), jcc("ne", "rt_rc_wfile"), mov_rm(8, 5, -56), mov_rm(2, 8, 6), lea_rm(6, 8, 14), mov_ri(7, 1), call("rt_write_all"), mov_ri(7, 1), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), jmp("rt_rc_exit"), label("rt_rc_emit_raw"), mov_rrip(7, "rt_opt_out_cstr"), cmp_ri(7, 0), jcc("ne", "rt_rc_wfile"), mov_rm(8, 5, -56), mov_rm(2, 8, 6), lea_rm(6, 8, 14), mov_ri(7, 1), call("rt_write_all"), jmp("rt_rc_exit"), label("rt_rc_wfile"), mov_rm(8, 5, -56), mov_rm(2, 8, 6), lea_rm(6, 8, 14), mov_ri(1, 420), call("rt_write_cstr_file"), label("rt_rc_exit"), mov_rm(7, 5, -104), cmp_ri(7, 0), jcc("e", "rt_rc_done_epi"), mov_ri(0, 0), mov_gsr(280, 0), mov_gsr(288, 0), mov_gsr(296, 0), mov_gsr(304, 0), mov_ri(0, 11), mov_ri(6, 33554432), syscall(), label("rt_rc_done_epi"), 'xa-rt-epi-onto', label("rt_print_gc_stats"), push(5), mov_rr(5, 4), mov_ri(7, 2), lea_rip(6, "rt_msg_gc_pfx"), call("rt_write_cstr"), mov_ri(7, 2), mov_rgs(6, 144), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_gc_peak"), call("rt_write_cstr"), mov_ri(7, 2), mov_rgs(6, 192), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_gc_alloc"), call("rt_write_cstr"), mov_ri(7, 2), mov_rgs(6, 176), mov_rr(0, 12), mov_rgs(1, 16), sub_rr(0, 1), add_rr(6, 0), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_gc_minor"), call("rt_write_cstr"), mov_ri(7, 2), mov_rgs(6, 152), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_gc_major"), call("rt_write_cstr"), mov_ri(7, 2), mov_rgs(6, 160), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_gc_wswept"), call("rt_write_cstr"), mov_ri(7, 2), mov_rgs(6, 168), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), pop(5), ret()).

%% Emit rt_load_lisp_manifest: read newline-delimited file paths (skipping blanks and '#' comments), parse each, and concatenate forms.
xa_rt_emit_manifest_repl_part1_onto(Acc) ->
    xa_asm(Acc, label("rt_load_lisp_manifest"), xa_rt_pro_with(7, 32), call("rt_read_cstr_file"), mov_mr(5, -40, 0), mov_rm(1, 0, 6), mov_mr(5, -80, 1), mov_ri(0, 0), mov_mr(5, -72, 0), label("rt_lm_loop"), mov_rm(1, 5, -72), mov_rm(2, 5, -80), cmp_rr(1, 2), jcc("ae", "rt_lm_done"), mov_mr(5, -88, 1), mov_rm(8, 5, -40), lea_rm(8, 8, 14), label("rt_lm_scan"), cmp_rr(1, 2), jcc("ae", "rt_lm_eol"), movzx_rx8(0, 8, 1), cmp_ri(0, 10), jcc("e", "rt_lm_eol"), add_ri(1, 1), jmp("rt_lm_scan"), label("rt_lm_eol"), mov_mr(5, -96, 1), cmp_rr(1, 2), jcc("ae", "rt_lm_stpos"), add_ri(1, 1), label("rt_lm_stpos"), mov_mr(5, -72, 1), mov_rm(9, 5, -88), mov_rm(10, 5, -96), label("rt_lm_tl"), cmp_rr(9, 10), jcc("ae", "rt_lm_loop"), movzx_rx8(0, 8, 9), cmp_ri(0, 32), jcc("e", "rt_lm_tli"), cmp_ri(0, 9), jcc("e", "rt_lm_tli"), cmp_ri(0, 13), jcc("ne", "rt_lm_tr"), label("rt_lm_tli"), add_ri(9, 1), jmp("rt_lm_tl"), label("rt_lm_tr"), cmp_rr(10, 9), jcc("be", "rt_lm_loop"), mov_rr(11, 10), sub_ri(11, 1), movzx_rx8(0, 8, 11), cmp_ri(0, 32), jcc("e", "rt_lm_trd"), cmp_ri(0, 9), jcc("e", "rt_lm_trd"), cmp_ri(0, 13), jcc("ne", "rt_lm_chk"), label("rt_lm_trd"), sub_ri(10, 1), jmp("rt_lm_tr"), label("rt_lm_chk"), movzx_rx8(0, 8, 9), cmp_ri(0, 35), jcc("e", "rt_lm_loop"), mov_rm(7, 5, -40), mov_rr(6, 9), shl_ri(6, 3), mov_rr(2, 10), shl_ri(2, 3), call("rt_b_substring"), mov_mr(5, -64, 0), mov_rr(7, 0), call("rt_b_read_file"), mov_rr(7, 0), call("rt_parse_lisp"), mov_mr(5, -56, 0), label("rt_lm_floop"), mov_rm(0, 5, -56), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_lm_loop"), mov_rm(7, 0, 7), mov_rm(2, 0, 15), mov_mr(5, -56, 2), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), jmp("rt_lm_floop"), label("rt_lm_done"), mov_rm(7, 5, -48), call("rt_b_reverse"), 'xa-rt-epi-onto', fun xa_rt_emit_manifest_repl_part2_onto/1).

%% Emit rt_run_repl setup, init-closure invocation, 64 KiB/1 MiB buffer mmaps, and single-line or --turn-sep multi-line reading.
xa_rt_emit_manifest_repl_part2_onto(Acc) ->
    xa_asm(Acc, label("rt_run_repl"), xa_rt_pro_with(9, 96), lea_rip(7, "xa_exports_table"), mov_rrip(6, "rt_opt_repl_init"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rp_badfn"), mov_mr(5, -80, 0), lea_rip(7, "xa_exports_table"), mov_rrip(6, "rt_opt_repl_step"), cmp_ri(6, 0), jcc("e", "rt_rp_badfn"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rp_badfn"), mov_mr(5, -48, 0), mov_rrip(6, "rt_opt_repl_reply"), cmp_ri(6, 0), jcc("e", "rt_rp_doinit"), lea_rip(7, "xa_exports_table"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rp_badfn"), mov_mr(5, -56, 0), label("rt_rp_doinit"), mov_rm(7, 5, -80), mov_ri(6, 7), call("rt_apply_list"), mov_mr(5, -40, 0), mov_ri(0, 0), mov_mr(5, -88, 0), mov_mr(5, -96, 0), mov_mr(5, -128, 0), mov_mr(5, -144, 0), mov_mr(5, -152, 0), mov_rrip(7, "rt_opt_script_file"), cmp_ri(7, 0), jcc("e", "rt_rp_mmaps"), mov_ri(0, 2), mov_ri(6, 0), mov_ri(2, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_io_err"), mov_mr(5, -88, 0), label("rt_rp_mmaps"), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 65536), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), mov_mr(5, -104, 0), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 1048576), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), mov_mr(5, -112, 0), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 65536), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), mov_mr(5, -136, 0), label("rt_rp_turn"), mov_ri(0, 0), mov_mr(5, -120, 0), mov_rrip(0, "rt_opt_turn_sep"), cmp_ri(0, 0), jcc("e", "rt_rp_single"), label("rt_rp_seploop"), call("rt_repl_readline"), cmp_ri(0, 0), jcc("ge", "rt_rp_chksep"), mov_ri(1, 1), mov_mr(5, -128, 1), mov_rm(1, 5, -120), cmp_ri(1, 0), jcc("e", "rt_rp_cleanup"), jmp("rt_rp_proc"), label("rt_rp_chksep"), push(0), mov_rm(7, 5, -104), mov_rrip(6, "rt_opt_turn_sep"), call("rt_cstr_eq"), pop(1), cmp_ri(0, 0), jcc("ne", "rt_rp_proc"), mov_rm(8, 5, -120), mov_rm(7, 5, -112), add_rr(7, 8), cmp_ri(8, 0), jcc("e", "rt_rp_cp"), cmp_ri(8, 1048570), jcc("ae", "rt_rp_seploop"), mov_ri(2, 10), mov_mr8(7, 0, 2), add_ri(7, 1), add_ri(8, 1), label("rt_rp_cp"), mov_rr(2, 8), add_rr(2, 1), cmp_ri(2, 1048570), jcc("ae", "rt_rp_seploop"), mov_rm(6, 5, -104), rep_movsb(), mov_mr(5, -120, 2), jmp("rt_rp_seploop"), label("rt_rp_single"), call("rt_repl_readline"), cmp_ri(0, 0), jcc("l", "rt_rp_cleanup"), mov_mr(5, -120, 0), mov_rr(1, 0), mov_rm(7, 5, -112), mov_rm(6, 5, -104), rep_movsb(), fun xa_rt_emit_manifest_repl_part3_onto/1).

%% Emit REPL whitespace trimming, quit/exit commands, step/reply dispatch, framed or raw turn emission, cleanup, and buffered rt_repl_getc/readline.
xa_rt_emit_manifest_repl_part3_onto(Acc) ->
    xa_asm(Acc, label("rt_rp_proc"), mov_rm(8, 5, -112), mov_ri(9, 0), mov_rm(10, 5, -120), label("rt_rp_tl"), cmp_rr(9, 10), jcc("ae", "rt_rp_empty"), movzx_rx8(0, 8, 9), cmp_ri(0, 32), jcc("e", "rt_rp_tli"), cmp_ri(0, 9), jcc("e", "rt_rp_tli"), cmp_ri(0, 10), jcc("e", "rt_rp_tli"), cmp_ri(0, 13), jcc("ne", "rt_rp_tr"), label("rt_rp_tli"), add_ri(9, 1), jmp("rt_rp_tl"), label("rt_rp_tr"), cmp_rr(10, 9), jcc("be", "rt_rp_empty"), mov_rr(11, 10), sub_ri(11, 1), movzx_rx8(0, 8, 11), cmp_ri(0, 32), jcc("e", "rt_rp_trd"), cmp_ri(0, 9), jcc("e", "rt_rp_trd"), cmp_ri(0, 10), jcc("e", "rt_rp_trd"), cmp_ri(0, 13), jcc("ne", "rt_rp_nonempty"), label("rt_rp_trd"), sub_ri(10, 1), jmp("rt_rp_tr"), label("rt_rp_empty"), mov_rm(0, 5, -128), cmp_ri(0, 0), jcc("ne", "rt_rp_cleanup"), jmp("rt_rp_turn"), label("rt_rp_nonempty"), sub_rr(10, 9), mov_mr(5, -160, 9), mov_mr(5, -168, 10), mov_rrip(0, "rt_opt_turn_sep"), cmp_ri(0, 0), jcc("ne", "rt_rp_chkquit"), movzx_rx8(0, 8, 9), cmp_ri(0, 35), jcc("e", "rt_rp_turn"), label("rt_rp_chkquit"), cmp_ri(10, 4), jcc("ne", "rt_rp_exec"), add_rr(8, 9), movzx_rm8(0, 8, 0), or_ri(0, 32), movzx_rm8(1, 8, 1), or_ri(1, 32), movzx_rm8(2, 8, 2), or_ri(2, 32), movzx_rm8(11, 8, 3), or_ri(11, 32), cmp_ri(2, 105), jcc("ne", "rt_rp_exec"), cmp_ri(11, 116), jcc("ne", "rt_rp_exec"), cmp_ri(0, 113), jcc("ne", "rt_rp_chkexit"), cmp_ri(1, 117), jcc("e", "rt_rp_cleanup"), label("rt_rp_chkexit"), cmp_ri(0, 101), jcc("ne", "rt_rp_exec"), cmp_ri(1, 120), jcc("e", "rt_rp_cleanup"), label("rt_rp_exec"), mov_rm(7, 5, -112), mov_rm(9, 5, -160), add_rr(7, 9), mov_rm(6, 5, -168), call("rt_str_from_buf"), mov_mr(5, -64, 0), mov_rm(7, 5, -40), mov_ri(6, 7), call("rt_b_cons"), mov_mr(5, -80, 0), mov_rm(7, 5, -64), mov_rm(6, 5, -80), call("rt_b_cons"), mov_mr(5, -80, 0), mov_rm(7, 5, -48), mov_rr(6, 0), call("rt_apply_list"), mov_mr(5, -40, 0), mov_rm(7, 5, -56), cmp_ri(7, 7), jcc("e", "rt_rp_noreply"), mov_rm(7, 5, -40), mov_ri(6, 7), call("rt_b_cons"), mov_mr(5, -80, 0), mov_rm(7, 5, -56), mov_rr(6, 0), call("rt_apply_list"), mov_mr(5, -72, 0), jmp("rt_rp_fmt"), label("rt_rp_noreply"), mov_rm(0, 5, -40), mov_mr(5, -72, 0), label("rt_rp_fmt"), mov_rm(0, 5, -72), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 2), jcc("e", "rt_rp_emit"), mov_rr(7, 0), call("rt_b_format_sexp"), mov_mr(5, -72, 0), label("rt_rp_emit"), mov_rm(0, 5, -96), add_ri(0, 1), mov_mr(5, -96, 0), mov_rrip(1, "rt_opt_raw"), cmp_ri(1, 0), jcc("ne", "rt_rp_emit_raw"), mov_ri(7, 1), lea_rip(6, "rt_msg_turn_h1"), call("rt_write_cstr"), mov_ri(7, 1), mov_rm(6, 5, -96), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 1), lea_rip(6, "rt_msg_turn_h2"), call("rt_write_cstr"), mov_rm(8, 5, -72), mov_rm(2, 8, 6), lea_rm(6, 8, 14), mov_ri(7, 1), call("rt_write_all"), mov_ri(7, 1), lea_rip(6, "rt_msg_turn_e1"), call("rt_write_cstr"), mov_ri(7, 1), mov_rm(6, 5, -96), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 1), lea_rip(6, "rt_msg_turn_h2"), call("rt_write_cstr"), jmp("rt_rp_after"), label("rt_rp_emit_raw"), mov_rm(8, 5, -72), mov_rm(2, 8, 6), lea_rm(6, 8, 14), mov_ri(7, 1), call("rt_write_all"), mov_ri(7, 1), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), label("rt_rp_after"), mov_rm(0, 5, -128), cmp_ri(0, 0), jcc("e", "rt_rp_turn"), label("rt_rp_cleanup"), mov_ri(0, 11), mov_rm(7, 5, -104), mov_ri(6, 65536), syscall(), mov_ri(0, 11), mov_rm(7, 5, -112), mov_ri(6, 1048576), syscall(), mov_ri(0, 11), mov_rm(7, 5, -136), mov_ri(6, 65536), syscall(), mov_rm(7, 5, -88), cmp_ri(7, 0), jcc("e", "rt_rp_exit"), mov_ri(0, 3), syscall(), label("rt_rp_exit"), 'xa-rt-epi-onto', label("rt_rp_badfn"), lea_rip(7, "rt_msg_bad_call"), jmp("rt_fatal"), label("rt_repl_getc"), mov_rm(1, 5, -144), mov_rm(2, 5, -152), cmp_rr(1, 2), jcc("b", "rt_rgc_have"), mov_rm(7, 5, -88), mov_rm(6, 5, -136), mov_ri(2, 65536), mov_ri(0, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_rgc_eof"), mov_mr(5, -152, 0), mov_ri(1, 0), mov_mr(5, -144, 1), label("rt_rgc_have"), mov_rm(6, 5, -136), movzx_rx8(0, 6, 1), add_ri(1, 1), mov_mr(5, -144, 1), ret(), label("rt_rgc_eof"), mov_ri(0, -1), ret(), label("rt_repl_readline"), mov_rm(8, 5, -104), mov_ri(9, 0), mov_ri(10, 0), label("rt_rrl_loop"), call("rt_repl_getc"), cmp_ri(0, 0), jcc("l", "rt_rrl_eof"), mov_ri(10, 1), cmp_ri(0, 10), jcc("e", "rt_rrl_end"), cmp_ri(9, 65534), jcc("ae", "rt_rrl_loop"), mov_xr8(8, 9, 0), add_ri(9, 1), jmp("rt_rrl_loop"), label("rt_rrl_eof"), cmp_ri(10, 0), jcc("ne", "rt_rrl_end"), mov_ri(0, -1), ret(), label("rt_rrl_end"), cmp_ri(9, 0), jcc("le", "rt_rrl_nul"), mov_rr(1, 9), sub_ri(1, 1), movzx_rx8(2, 8, 1), cmp_ri(2, 13), jcc("ne", "rt_rrl_nul"), mov_rr(9, 1), label("rt_rrl_nul"), mov_ri(2, 0), mov_xr8(8, 9, 2), mov_rr(0, 9), ret()).

%% Unpack compiled JIT chunks into a 32 MiB arena and fail via rt_rc_jit_oom on unpack error.
xa_rt_emit_unpack_jit32_onto(Acc) ->
    xa_asm(Acc, mov_rr(2, 7), add_ri(2, 33554432), call("rt_unpack_chunks"), cmp_ri(0, 0), jcc("ne", "rt_rc_jit_oom")).

%% |name| symbol literal (token start only): same escapes as a string literal, ended by an unescaped bar;
%% the unescaped bytes are interned exactly like (sym "name").
xa_rt_pl_bar_disp(Acc) ->
    Buf = xa_op2("cmp-ri", 0, 124, Acc),
    xa_op2("jcc", "e", "rt_pl_bar", Buf).

%% Scan a |...| escaped symbol token in rt_parse_lisp until the closing unescaped '|', flagging any backslash escapes.
xa_rt_emit_pl_bar_onto(Acc) ->
    xa_asm(Acc, label("rt_pl_bar"), add_ri(9, 1), mov_mr(5, -160, 9), mov_ri(11, 0), label("rt_pl_bsloop"), cmp_rr(9, 10), jcc("ae", "rt_pl_err_ubar"), movzx_rx8(0, 8, 9), cmp_ri(0, 124), jcc("e", "rt_pl_bsend"), cmp_ri(0, 92), jcc("ne", "rt_pl_bsinc"), mov_ri(11, 1), add_ri(9, 2), jmp("rt_pl_bsloop"), label("rt_pl_bsinc"), add_ri(9, 1), jmp("rt_pl_bsloop"), fun xa_rt_emit_pl_bar2_onto/1).

%% Fast-path slice an unescaped |...| symbol token via substring before interning.
xa_rt_emit_pl_bar2_onto(Acc) ->
    xa_asm(Acc, label("rt_pl_bsend"), mov_rr(2, 9), add_ri(9, 1), mov_mr(5, -152, 9), cmp_ri(11, 0), jcc("ne", "rt_pl_bsunesc"), mov_rm(7, 5, -40), mov_rm(6, 5, -160), shl_ri(6, 3), shl_ri(2, 3), call("rt_b_substring"), jmp("rt_pl_bsfin"), fun xa_rt_emit_pl_bar3_onto/1).

%% Allocate a string buffer for unescaping a |...| symbol token containing backslash sequences.
xa_rt_emit_pl_bar3_onto(Acc) ->
    xa_asm(Acc, label("rt_pl_bsunesc"), mov_rm(7, 5, -152), sub_ri(7, 1), mov_rm(6, 5, -160), sub_rr(7, 6), add_ri(7, 24), and_ri(7, -8), call("rt_alloc"), mov_rm(10, 5, -152), sub_ri(10, 1), mov_rm(9, 5, -160), mov_rr(2, 10), sub_rr(2, 9), add_ri(2, 24), and_ri(2, -8), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(8, 5, -40), lea_rm(8, 8, 14), lea_rm(7, 0, 16), mov_ri(1, 0), fun xa_rt_emit_pl_bar4_onto/1).

%% Decode \n/\t/\r/escaped bytes inside |...| symbol tokens, NUL-terminate, intern via string->symbol, and attach.
xa_rt_emit_pl_bar4_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_op1("label", "rt_pl_bsul", _Th1),
    _Th3 = xa_op2("cmp-rr", 9, 10, _Th2),
    _Th4 = xa_op2("jcc", "ae", "rt_pl_bsud", _Th3),
    _Th5 = xa_op3("movzx-rx8", 2, 8, 9, _Th4),
    _Th6 = xa_op2("add-ri", 9, 1, _Th5),
    _Th7 = xa_op2("cmp-ri", 2, 92, _Th6),
    _Th8 = xa_op2("jcc", "ne", "rt_pl_bsust", _Th7),
    _Th9 = xa_op3("movzx-rx8", 2, 8, 9, _Th8),
    _Th10 = xa_op2("add-ri", 9, 1, _Th9),
    _Th11 = xa_op2("cmp-ri", 2, 110, _Th10),
    _Th12 = xa_op2("jcc", "ne", "rt_pl_bsu1", _Th11),
    _Th13 = xa_op2("mov-ri", 2, 10, _Th12),
    _Th14 = xa_op1("jmp", "rt_pl_bsust", _Th13),
    _Th15 = xa_op1("label", "rt_pl_bsu1", _Th14),
    _Th16 = xa_op2("cmp-ri", 2, 116, _Th15),
    _Th17 = xa_op2("jcc", "ne", "rt_pl_bsu2", _Th16),
    _Th18 = xa_op2("mov-ri", 2, 9, _Th17),
    _Th19 = xa_op1("jmp", "rt_pl_bsust", _Th18),
    _Th20 = xa_op1("label", "rt_pl_bsu2", _Th19),
    _Th21 = xa_op2("cmp-ri", 2, 114, _Th20),
    _Th22 = xa_op2("jcc", "ne", "rt_pl_bsust", _Th21),
    _Th23 = xa_op2("mov-ri", 2, 13, _Th22),
    _Th24 = xa_op1("label", "rt_pl_bsust", _Th23),
    _Th25 = xa_op3("mov-xr8", 7, 1, 2, _Th24),
    _Th26 = xa_op2("add-ri", 1, 1, _Th25),
    _Th27 = xa_op1("jmp", "rt_pl_bsul", _Th26),
    _Th28 = xa_op1("label", "rt_pl_bsud", _Th27),
    _Th29 = xa_op3("mov-mr", 0, 8, 1, _Th28),
    _Th30 = xa_op2("mov-ri", 2, 0, _Th29),
    _Th31 = xa_op3("mov-xr8", 7, 1, 2, _Th30),
    _Th32 = xa_op2("add-ri", 0, 2, _Th31),
    _Th33 = xa_op3("mov-mr", 5, -88, 0, _Th32),
    _Th34 = xa_op1("label", "rt_pl_bsfin", _Th33),
    _Th35 = xa_op2("mov-rr", 7, 0, _Th34),
    _Th36 = xa_op1("call", "rt_b_string_to_symbol", _Th35),
    _Th37 = xa_op3("mov-mr", 5, -88, 0, _Th36),
    xa_op1("jmp", "rt_pl_attach", _Th37).

%% Define rt_parse_lisp_core entry validating that input source is a tag-2 string.
xa_rt_emit_pl_argchk_onto(Acc) ->
    xa_asm(Acc, label("rt_parse_lisp_core"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr")).

%% Run generational write-barrier check (rt_vec_rem_chk) on a freshly constructed literal vector in rt_parse_lisp_val.
xa_rt_emit_pl_vrem_onto(Acc) ->
    Buf = xa_asm(Acc, mov_rr(7, 0)),
    xa_asm(Buf, call("rt_vec_rem_chk")).

%% Emit rt_parse_lisp / rt_parse_lisp_val: iterative stack-machine S-expression reader handling whitespace, comments, quotes, lists, and #( vectors.
xa_rt_emit_fast_parser_part1_onto(Acc) ->
    xa_asm(Acc, label("rt_parse_lisp"), mov_ri(6, 0), jmp("rt_parse_lisp_core"), label("rt_parse_lisp_val"), mov_ri(6, 1), fun xa_rt_emit_pl_argchk_onto/1, xa_rt_pro_with(15, 48), mov_mr(5, -40, 7), mov_mr(5, -136, 6), mov_rm(0, 7, 6), mov_mr(5, -144, 0), mov_ri(0, 0), mov_mr(5, -152, 0), mov_mr(5, -168, 0), lea_rip(7, "rt_sym_quote_cstr"), mov_ri(6, 5), call("rt_intern_buf"), mov_mr(5, -64, 0), lea_rip(7, "rt_sym_dot_cstr"), mov_ri(6, 1), call("rt_intern_buf"), mov_mr(5, -72, 0), lea_rip(7, "rt_sym_veclit_cstr"), mov_ri(6, 12), call("rt_intern_buf"), mov_mr(5, -80, 0), lea_rip(7, "rt_sym_qq_cstr"), mov_ri(6, 10), call("rt_intern_buf"), mov_mr(5, -104, 0), lea_rip(7, "rt_sym_unq_cstr"), mov_ri(6, 7), call("rt_intern_buf"), mov_mr(5, -112, 0), lea_rip(7, "rt_sym_unqs_cstr"), mov_ri(6, 16), call("rt_intern_buf"), mov_mr(5, -120, 0), mov_rm(8, 5, -40), lea_rm(8, 8, 14), mov_rm(10, 5, -144), cmp_ri(10, 2), jcc("b", "rt_pl_loop"), movzx_rm8(0, 8, 0), cmp_ri(0, 35), jcc("ne", "rt_pl_loop"), movzx_rm8(0, 8, 1), cmp_ri(0, 33), jcc("ne", "rt_pl_loop"), mov_ri(9, 2), label("rt_pl_shebang"), cmp_rr(9, 10), jcc("ae", "rt_pl_shebang_done"), movzx_rx8(0, 8, 9), add_ri(9, 1), cmp_ri(0, 10), jcc("ne", "rt_pl_shebang"), label("rt_pl_shebang_done"), mov_mr(5, -152, 9), label("rt_pl_loop"), call("rt_sandbox_tick"), mov_rm(8, 5, -40), lea_rm(8, 8, 14), mov_rm(9, 5, -152), mov_rm(10, 5, -144), label("rt_pl_ws"), cmp_rr(9, 10), jcc("ae", "rt_pl_eof"), movzx_rx8(0, 8, 9), cmp_ri(0, 32), jcc("e", "rt_pl_ws_inc"), cmp_ri(0, 9), jcc("e", "rt_pl_ws_inc"), cmp_ri(0, 10), jcc("e", "rt_pl_ws_inc"), cmp_ri(0, 13), jcc("e", "rt_pl_ws_inc"), cmp_ri(0, 59), jcc("e", "rt_pl_cmt"), cmp_ri(0, 39), jcc("e", "rt_pl_quote"), cmp_ri(0, 96), jcc("e", "rt_pl_qq"), cmp_ri(0, 44), jcc("e", "rt_pl_unq"), cmp_ri(0, 40), jcc("e", "rt_pl_lparen"), cmp_ri(0, 41), jcc("e", "rt_pl_rparen"), cmp_ri(0, 34), jcc("e", "rt_pl_dquote"), fun xa_rt_pl_bar_disp/1, cmp_ri(0, 35), jcc("ne", "rt_pl_atom_go"), mov_rr(11, 9), add_ri(11, 1), cmp_rr(11, 10), jcc("ae", "rt_pl_atom_go"), movzx_rx8(2, 8, 11), cmp_ri(2, 40), jcc("ne", "rt_pl_atom_go"), add_ri(9, 2), mov_mr(5, -152, 9), mov_ri(11, 2), jmp("rt_pl_open"), label("rt_pl_ws_inc"), add_ri(9, 1), jmp("rt_pl_ws"), label("rt_pl_cmt"), add_ri(9, 1), cmp_rr(9, 10), jcc("ae", "rt_pl_eof"), movzx_rx8(0, 8, 9), cmp_ri(0, 10), jcc("ne", "rt_pl_cmt"), add_ri(9, 1), jmp("rt_pl_ws"), label("rt_pl_quote"), add_ri(9, 1), mov_mr(5, -152, 9), mov_rm(7, 5, -64), jmp("rt_pl_push_pfx"), label("rt_pl_qq"), add_ri(9, 1), mov_mr(5, -152, 9), mov_rm(7, 5, -104), jmp("rt_pl_push_pfx"), label("rt_pl_unq"), add_ri(9, 1), cmp_rr(9, 10), jcc("ae", "rt_pl_unq_plain"), movzx_rx8(2, 8, 9), cmp_ri(2, 64), jcc("ne", "rt_pl_unq_plain"), add_ri(9, 1), mov_mr(5, -152, 9), mov_rm(7, 5, -120), jmp("rt_pl_push_pfx"), label("rt_pl_unq_plain"), mov_mr(5, -152, 9), mov_rm(7, 5, -112), label("rt_pl_push_pfx"), mov_rm(6, 5, -128), call("rt_b_cons"), mov_mr(5, -128, 0), jmp("rt_pl_loop"), label("rt_pl_lparen"), add_ri(9, 1), mov_mr(5, -152, 9), mov_ri(11, 1), label("rt_pl_open"), mov_mr(5, -160, 11), mov_rm(7, 5, -168), shl_ri(7, 3), mov_rm(6, 5, -128), call("rt_b_cons"), mov_rr(6, 0), mov_rm(7, 5, -56), call("rt_b_cons"), mov_rr(7, 0), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), mov_ri(0, 7), mov_mr(5, -56, 0), mov_mr(5, -128, 0), mov_rm(11, 5, -160), mov_mr(5, -168, 11), jmp("rt_pl_loop"), fun xa_rt_emit_fast_parser_part2_onto/1).

%% Emit closing ')' (dotted pairs, vector literals), string literals with unescaping, atoms (t, nil, fixnum/BigInt, symbols), and quote-prefix attachment.
xa_rt_emit_fast_parser_part2_onto(Acc) ->
    xa_asm(Acc, label("rt_pl_rparen"), add_ri(9, 1), mov_mr(5, -152, 9), mov_rm(0, 5, -48), cmp_ri(0, 7), jcc("e", "rt_pl_err_unexp"), mov_rm(0, 5, -128), cmp_ri(0, 7), jcc("ne", "rt_pl_err_dang"), mov_rm(0, 5, -168), and_ri(0, 3), cmp_ri(0, 2), jcc("e", "rt_pl_clvec"), mov_rm(0, 5, -168), test_ri(0, 8), jcc("e", "rt_pl_clrev"), mov_rm(8, 5, -56), mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_pl_clrev"), mov_rm(9, 8, 15), mov_rr(1, 9), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_pl_clrev"), mov_rm(10, 9, 15), mov_rr(1, 10), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_pl_clrev"), mov_rm(11, 9, 7), mov_rm(2, 5, -72), cmp_rr(11, 2), jcc("ne", "rt_pl_clrev"), mov_rm(0, 8, 7), mov_mr(5, -88, 0), mov_mr(5, -96, 10), label("rt_pl_dotl"), mov_rm(8, 5, -96), mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_pl_popfr"), mov_rm(7, 8, 7), mov_rm(2, 8, 15), mov_mr(5, -96, 2), mov_rm(6, 5, -88), call("rt_b_cons"), mov_mr(5, -88, 0), jmp("rt_pl_dotl"), label("rt_pl_clrev"), mov_rm(7, 5, -56), call("rt_b_reverse"), mov_mr(5, -88, 0), jmp("rt_pl_popfr"), label("rt_pl_clvec"), mov_rm(0, 5, -168), test_ri(0, 8), jcc("ne", "rt_pl_vdoterr"), mov_rm(0, 5, -136), cmp_ri(0, 0), jcc("ne", "rt_pl_mkvec"), mov_rm(7, 5, -56), call("rt_b_reverse"), mov_rr(6, 0), mov_rm(7, 5, -80), call("rt_b_cons"), mov_mr(5, -88, 0), jmp("rt_pl_popfr"), label("rt_pl_mkvec"), mov_rm(8, 5, -56), mov_ri(9, 0), label("rt_pl_vcnt"), mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_pl_valloc"), add_ri(9, 1), mov_rm(8, 8, 15), jmp("rt_pl_vcnt"), label("rt_pl_valloc"), mov_mr(5, -160, 9), mov_rr(7, 9), shl_ri(7, 3), add_ri(7, 16), call("rt_alloc"), mov_rm(9, 5, -160), mov_rr(2, 9), shl_ri(2, 3), add_ri(2, 16), shl_ri(2, 8), or_ri(2, 104), mov_mr(0, 0, 2), mov_mr(0, 8, 9), mov_rm(8, 5, -56), lea_rm(10, 0, 16), label("rt_pl_vfill"), cmp_ri(9, 0), jcc("le", "rt_pl_vdone"), sub_ri(9, 1), mov_rm(11, 8, 7), mov_xr64(10, 9, 11), mov_rm(8, 8, 15), jmp("rt_pl_vfill"), label("rt_pl_vdone"), fun xa_rt_emit_pl_vrem_onto/1, mov_mr(5, -88, 0), label("rt_pl_popfr"), mov_rm(8, 5, -48), mov_rm(9, 8, 15), mov_mr(5, -48, 9), mov_rm(9, 8, 7), mov_rm(10, 9, 7), mov_mr(5, -56, 10), mov_rm(10, 9, 15), mov_rm(11, 10, 7), sar_ri(11, 3), mov_mr(5, -168, 11), mov_rm(11, 10, 15), mov_mr(5, -128, 11), jmp("rt_pl_attach"), label("rt_pl_dquote"), add_ri(9, 1), mov_mr(5, -160, 9), mov_ri(11, 0), label("rt_pl_sloop"), cmp_rr(9, 10), jcc("ae", "rt_pl_err_ustr"), movzx_rx8(0, 8, 9), cmp_ri(0, 34), jcc("e", "rt_pl_send"), cmp_ri(0, 92), jcc("ne", "rt_pl_sinc"), mov_ri(11, 1), add_ri(9, 2), jmp("rt_pl_sloop"), label("rt_pl_sinc"), add_ri(9, 1), jmp("rt_pl_sloop"), label("rt_pl_send"), mov_rr(2, 9), add_ri(9, 1), mov_mr(5, -152, 9), cmp_ri(11, 0), jcc("ne", "rt_pl_sunesc"), mov_rm(7, 5, -40), mov_rm(6, 5, -160), shl_ri(6, 3), shl_ri(2, 3), call("rt_b_substring"), mov_mr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_sunesc"), mov_rm(7, 5, -152), sub_ri(7, 1), mov_rm(6, 5, -160), sub_rr(7, 6), add_ri(7, 24), and_ri(7, -8), call("rt_alloc"), mov_rm(10, 5, -152), sub_ri(10, 1), mov_rm(9, 5, -160), mov_rr(2, 10), sub_rr(2, 9), add_ri(2, 24), and_ri(2, -8), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(8, 5, -40), lea_rm(8, 8, 14), lea_rm(7, 0, 16), mov_ri(1, 0), label("rt_pl_sul"), cmp_rr(9, 10), jcc("ae", "rt_pl_sud"), movzx_rx8(2, 8, 9), add_ri(9, 1), cmp_ri(2, 92), jcc("ne", "rt_pl_sust"), movzx_rx8(2, 8, 9), add_ri(9, 1), cmp_ri(2, 110), jcc("ne", "rt_pl_su1"), mov_ri(2, 10), jmp("rt_pl_sust"), label("rt_pl_su1"), cmp_ri(2, 116), jcc("ne", "rt_pl_su2"), mov_ri(2, 9), jmp("rt_pl_sust"), label("rt_pl_su2"), cmp_ri(2, 114), jcc("ne", "rt_pl_sust"), mov_ri(2, 13), label("rt_pl_sust"), mov_xr8(7, 1, 2), add_ri(1, 1), jmp("rt_pl_sul"), label("rt_pl_sud"), mov_mr(0, 8, 1), mov_ri(2, 0), mov_xr8(7, 1, 2), add_ri(0, 2), mov_mr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_atom_go"), mov_mr(5, -160, 9), label("rt_pl_aloop"), cmp_rr(9, 10), jcc("ae", "rt_pl_aend"), movzx_rx8(0, 8, 9), cmp_ri(0, 32), jcc("e", "rt_pl_aend"), cmp_ri(0, 9), jcc("e", "rt_pl_aend"), cmp_ri(0, 10), jcc("e", "rt_pl_aend"), cmp_ri(0, 13), jcc("e", "rt_pl_aend"), cmp_ri(0, 40), jcc("e", "rt_pl_aend"), cmp_ri(0, 41), jcc("e", "rt_pl_aend"), cmp_ri(0, 59), jcc("e", "rt_pl_aend"), cmp_ri(0, 34), jcc("e", "rt_pl_aend"), cmp_ri(0, 39), jcc("e", "rt_pl_aend"), cmp_ri(0, 44), jcc("e", "rt_pl_aend"), cmp_ri(0, 96), jcc("e", "rt_pl_aend"), add_ri(9, 1), jmp("rt_pl_aloop"), label("rt_pl_aend"), mov_mr(5, -152, 9), mov_rm(11, 5, -160), mov_rr(6, 9), sub_rr(6, 11), mov_rr(7, 8), add_rr(7, 11), cmp_ri(6, 1), jcc("ne", "rt_pl_chknil"), movzx_rm8(0, 7, 0), or_ri(0, 32), cmp_ri(0, 116), jcc("ne", "rt_pl_chknum"), mov_rrip(0, "rt_val_t"), mov_mr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_chknil"), cmp_ri(6, 3), jcc("ne", "rt_pl_chknum"), movzx_rm8(0, 7, 0), or_ri(0, 32), cmp_ri(0, 110), jcc("ne", "rt_pl_chknum"), movzx_rm8(0, 7, 1), or_ri(0, 32), cmp_ri(0, 105), jcc("ne", "rt_pl_chknum"), movzx_rm8(0, 7, 2), or_ri(0, 32), cmp_ri(0, 108), jcc("ne", "rt_pl_chknum"), mov_ri(0, 7), mov_mr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_chknum"), mov_ri(1, 0), mov_ri(11, 0), movzx_rm8(2, 7, 0), cmp_ri(2, 45), jcc("ne", "rt_pl_nloop0"), cmp_ri(6, 1), jcc("le", "rt_pl_sym"), mov_ri(11, 1), mov_ri(1, 1), label("rt_pl_nloop0"), mov_ri(0, 0), mov_ri(10, 10), label("rt_pl_nloop"), cmp_rr(1, 6), jcc("ae", "rt_pl_ndone"), movzx_rx8(2, 7, 1), sub_ri(2, 48), cmp_ri(2, 9), jcc("a", "rt_pl_fchk"), imul_rr(0, 10), add_rr(0, 2), add_ri(1, 1), jmp("rt_pl_nloop"), label("rt_pl_ndone"), cmp_ri(6, 18), jcc("a", "rt_pl_nbig"), cmp_ri(11, 0), jcc("e", "rt_pl_ntag"), neg_r(0), label("rt_pl_ntag"), shl_ri(0, 3), mov_mr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_nbig"), mov_rm(7, 5, -40), mov_rm(6, 5, -160), shl_ri(6, 3), mov_rm(2, 5, -152), shl_ri(2, 3), call("rt_b_substring"), mov_rr(7, 0), call("rt_b_string_to_number"), mov_mr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_sym"), fun xa_rt_pl_dotmark/1, call("rt_intern_buf"), mov_mr(5, -88, 0), label("rt_pl_attach"), mov_rm(1, 5, -128), cmp_ri(1, 7), jcc("e", "rt_pl_atpush"), mov_rm(0, 5, -168), and_ri(0, -33), mov_mr(5, -168, 0), mov_rm(7, 1, 7), mov_rm(2, 1, 15), mov_mr(5, -128, 2), mov_mr(5, -96, 7), mov_rm(7, 5, -88), mov_ri(6, 7), call("rt_b_cons"), mov_rr(6, 0), mov_rm(7, 5, -96), call("rt_b_cons"), mov_mr(5, -88, 0), mov_ri(0, 7), mov_mr(5, -96, 0), jmp("rt_pl_attach"), label("rt_pl_atpush"), fun xa_rt_pl_flagupd/1, mov_rm(7, 5, -88), mov_rm(6, 5, -56), call("rt_b_cons"), mov_mr(5, -56, 0), jmp("rt_pl_loop"), fun xa_rt_emit_pl_bar_onto/1, label("rt_pl_eof"), mov_rm(0, 5, -48), cmp_ri(0, 7), jcc("ne", "rt_pl_err_uncl"), mov_rm(0, 5, -128), cmp_ri(0, 7), jcc("ne", "rt_pl_err_uncl"), mov_rm(7, 5, -56), call("rt_b_reverse"), 'xa-rt-epi-onto', fun xa_rt_pl_errmsgs/1, label("rt_pl_vdoterr"), lea_rip(7, "rt_msg_parse_vdot"), jmp("rt_fatal"), label("rt_pl_err"), lea_rip(7, "rt_msg_parse_err"), jmp("rt_fatal"), fun xa_rt_emit_pl_fchk_onto/1).

%% f64 literal tokens: reached when the integer scan of an atom hits a non-digit. rdi = token ptr, rsi = token length.
%% Grammar [+-]? D+ ( "." D+ )? ( [eE] [+-]? D+ )? with a fraction or an exponent; a match becomes (f64 "<token>")
%% through rt_b_f64 (correctly rounded), anything else is interned as a symbol exactly as before.
%% Scan zero or more contiguous ASCII decimal digits in the native reader's f64 literal recognizer.
xa_rt_emit_pl_fdig_onto(Acc, Tag) ->
    Lp = ("rt_pl_fdl" ++ Tag),
    En = ("rt_pl_fde" ++ Tag),
    xa_asm(Acc, label(Lp), cmp_rr(1, 6), jcc("ae", En), movzx_rx8(2, 7, 1), sub_ri(2, 48), cmp_ri(2, 9), jcc("a", En), add_ri(1, 1), jmp(Lp), label(En)).

%% Validate the [+-]? D+ ('.' D+)? prefix of an f64 literal token in rt_parse_lisp before checking optional exponent.
xa_rt_emit_pl_fchk_onto(Acc) ->
    Buf = xa_asm(Acc, label("rt_pl_fchk"), mov_ri(1, 0), mov_ri(0, 0), movzx_rm8(2, 7, 0), cmp_ri(2, 45), jcc("e", "rt_pl_fsg"), cmp_ri(2, 43), jcc("ne", "rt_pl_fi"), label("rt_pl_fsg"), add_ri(1, 1), label("rt_pl_fi"), mov_rr(11, 1)),
    Buf_1 = xa_rt_emit_pl_fdig_onto(Buf, "a"),
    Buf_2 = xa_asm(Buf_1, cmp_rr(1, 11), jcc("e", "rt_pl_sym"), cmp_rr(1, 6), jcc("ae", "rt_pl_fe"), movzx_rx8(2, 7, 1), cmp_ri(2, 46), jcc("ne", "rt_pl_fe"), add_ri(1, 1), mov_rr(11, 1)),
    Buf_3 = xa_rt_emit_pl_fdig_onto(Buf_2, "b"),
    xa_asm(Buf_3, cmp_rr(1, 11), jcc("e", "rt_pl_sym"), mov_ri(0, 1), fun xa_rt_emit_pl_fchk_exp_onto/1).

%% Validate the optional [eE][+-]? D+ exponent suffix of an f64 literal token, falling back to symbol interning on mismatch.
xa_rt_emit_pl_fchk_exp_onto(Acc) ->
    Buf = xa_asm(Acc, label("rt_pl_fe"), cmp_rr(1, 6), jcc("ae", "rt_pl_fdone"), movzx_rx8(2, 7, 1), or_ri(2, 32), cmp_ri(2, 101), jcc("ne", "rt_pl_sym"), add_ri(1, 1), cmp_rr(1, 6), jcc("ae", "rt_pl_sym"), movzx_rx8(2, 7, 1), cmp_ri(2, 45), jcc("e", "rt_pl_fesg"), cmp_ri(2, 43), jcc("ne", "rt_pl_fed"), label("rt_pl_fesg"), add_ri(1, 1), label("rt_pl_fed"), mov_rr(11, 1)),
    Buf_1 = xa_rt_emit_pl_fdig_onto(Buf, "c"),
    xa_asm(Buf_1, cmp_rr(1, 11), jcc("e", "rt_pl_sym"), cmp_rr(1, 6), jcc("ne", "rt_pl_sym"), mov_ri(0, 1), fun xa_rt_emit_pl_fchk_fin_onto/1).

%% Convert a matched f64 literal token substring to a boxed f64 via rt_b_f64 and attach it to the active parser frame.
xa_rt_emit_pl_fchk_fin_onto(Acc) ->
    xa_asm(Acc, label("rt_pl_fdone"), cmp_ri(0, 0), jcc("e", "rt_pl_sym"), mov_rm(7, 5, -40), mov_rm(6, 5, -160), shl_ri(6, 3), mov_rm(2, 5, -152), shl_ri(2, 3), call("rt_b_substring"), mov_rr(7, 0), call("rt_b_f64"), mov_mr(5, -88, 0), jmp("rt_pl_attach")).

%% Clear multi-value return count (TLS[216]) and extra-value GC root slots (TLS[232..256]) across sandbox/JIT boundaries.
xa_rt_emit_sb_clear_mv_onto(Acc) ->
    xa_asm(Acc, mov_ri(8, 0), mov_gsr(216, 8), mov_ri(8, 7), mov_gsr(232, 8), mov_gsr(240, 8), mov_gsr(248, 8), mov_gsr(256, 8)).

%% Evacuate any actor selective-receive stash (TLS[65480]) pointing into an expiring 32 MiB JIT arena before unmapping it.
xa_rt_emit_jitc_evac_stash_onto(Acc) ->
    xa_asm(Acc, mov_rgs(7, 65480), cmp_ri(7, 7), jcc("e", "rt_jc_st_ok"), mov_rm(6, 5, -88), mov_rr(2, 6), add_ri(2, 33554432), fun xa_rt_emit_jev_call_reset_onto/1, mov_gsr(65480, 0), label("rt_jc_st_ok")).

%% Charge evacuation byte budget via rt_jev_charge_r11 before allocating a heap copy during JIT/sandbox result evacuation.
xa_rt_emit_jev_alloc_rdi_onto(Acc) ->
    xa_asm(Acc, mov_rr(11, 7), call("rt_jev_charge_r11"), call("rt_alloc")).

%% Charge 24 bytes against the evacuation memory budget before consing a copied pair.
xa_rt_emit_jev_cons_charge_onto(Acc) ->
    xa_asm(Acc, mov_ri(11, 24), call("rt_jev_charge_r11"), call("rt_b_cons")).

%% Charge aligned string object bytes against the evacuation memory budget before copying a JIT-arena string.
xa_rt_emit_jev_str_charge_onto(Acc) ->
    xa_asm(Acc, mov_rr(11, 6), add_ri(11, 24), and_ri(11, -8), call("rt_jev_charge_r11")).

%% Emit rt_jev_charge_r11: enforce the sandbox evacuation byte cap in TLS[65528] so hostile return DAGs cannot amplify memory.
xa_rt_emit_jev_charge_fn_onto(Acc) ->
    xa_asm(Acc, label("rt_jev_charge_r11"), mov_rgs(0, 65528), cmp_ri(0, 0), jcc("e", "rt_jev_chg_ok"), cmp_rr(11, 0), jcc("ae", "rt_jev_err"), sub_rr(0, 11), mov_gsr(65528, 0), label("rt_jev_chg_ok"), ret(), label("rt_jev_err"), jmp("rt_sandbox_mem_err")).

%% Emit rt_jev_memo_end: reset evacuation depth, unmap the open-addressed memo hash table (TLS[69632]), and clear its GC-rooted vector.
xa_rt_emit_jev_memo_end_onto(Acc) ->
    xa_asm(Acc, label("rt_jev_memo_end"), push(8), mov_ri(8, 0), mov_gsr(448, 8), mov_rgs(8, 69632), cmp_ri(8, 0), jcc("ne", "rt_jev_me_free"), pop(8), ret(), label("rt_jev_me_free"), push(0), push(1), push(2), push(6), push(7), push(9), push(10), push(11), mov_rr(7, 8), mov_rgs(6, 69640), mov_ri(0, 0), mov_gsr(69632, 0), mov_gsr(69640, 0), mov_ri(1, 7), mov_gsr(69648, 1), cmp_ri(6, 0), jcc("be", "rt_jev_me_pop"), mov_ri(0, 11), syscall(), label("rt_jev_me_pop"), pop(11), pop(10), pop(9), pop(7), pop(6), pop(2), pop(1), pop(0), pop(8), ret()).

%% Emit rt_jev_memo_sync: rebuild evacuation memo hash keys from the GC-rooted key/val vector whenever minor+major GC count advances.
xa_rt_emit_jev_memo_sync_onto(Acc) ->
    xa_asm(Acc, label("rt_jev_memo_sync"), mov_rgs(0, 152), mov_rgs(1, 160), add_rr(0, 1), mov_rm(2, 7, 32), cmp_rr(0, 2), jcc("e", "rt_jev_ms_ret"), mov_rr(11, 0), mov_rm(1, 7, 0), shl_ri(1, 1), lea_rm(8, 7, 48), mov_ri(9, 0), mov_ri(10, 0), label("rt_jev_ms_zloop"), cmp_rr(9, 1), jcc("ae", "rt_jev_ms_zdone"), mov_xr64(8, 9, 10), add_ri(9, 1), jmp("rt_jev_ms_zloop"), label("rt_jev_ms_zdone"), mov_rm(0, 7, 16), cmp_ri(0, 0), jcc("be", "rt_jev_ms_setep"), mov_rgs(6, 69648), lea_rm(6, 6, 11), mov_rm(10, 7, 0), sub_ri(10, 1), mov_ri(9, 0), label("rt_jev_ms_iloop"), mov_rm(0, 7, 16), cmp_rr(9, 0), jcc("ae", "rt_jev_ms_setep"), mov_rr(2, 9), shl_ri(2, 1), mov_rx64(2, 6, 2), mov_rr(0, 2), shr_ri(0, 3), mov_rr(1, 0), shr_ri(1, 30), xor_rr(0, 1), mov_ri(1, 11400714819323198485), imul_rr(0, 1), and_rr(0, 10), label("rt_jev_ms_probe"), mov_rr(1, 0), shl_ri(1, 1), mov_rx64(1, 8, 1), cmp_ri(1, 0), jcc("e", "rt_jev_ms_ins"), add_ri(0, 1), and_rr(0, 10), jmp("rt_jev_ms_probe"), label("rt_jev_ms_ins"), shl_ri(0, 1), mov_xr64(8, 0, 2), add_ri(0, 1), mov_rr(1, 9), add_ri(1, 1), mov_xr64(8, 0, 1), add_ri(9, 1), jmp("rt_jev_ms_iloop"), label("rt_jev_ms_setep"), mov_mr(7, 32, 11), label("rt_jev_ms_ret"), ret()).

%% Emit rt_jev_memo_get: look up a source pointer in the GC-epoch-synced evacuation memo table to preserve sharing and break cycles.
xa_rt_emit_jev_memo_get_onto(Acc) ->
    xa_asm(Acc, label("rt_jev_memo_get"), mov_rgs(8, 69632), cmp_ri(8, 0), jcc("ne", "rt_jev_mg_has"), mov_ri(0, 7), mov_ri(2, 0), ret(), label("rt_jev_mg_has"), mov_rgs(0, 152), mov_rgs(1, 160), add_rr(0, 1), mov_rm(2, 8, 32), cmp_rr(0, 2), jcc("e", "rt_jev_mg_sync"), push(7), mov_rr(7, 8), call("rt_jev_memo_sync"), pop(7), mov_rgs(8, 69632), label("rt_jev_mg_sync"), mov_rm(10, 8, 0), sub_ri(10, 1), lea_rm(8, 8, 48), mov_rr(0, 7), shr_ri(0, 3), mov_rr(1, 0), shr_ri(1, 30), xor_rr(0, 1), mov_ri(1, 11400714819323198485), imul_rr(0, 1), and_rr(0, 10), label("rt_jev_mg_probe"), mov_rr(1, 0), shl_ri(1, 1), mov_rx64(9, 8, 1), cmp_ri(9, 0), jcc("e", "rt_jev_mg_miss"), cmp_rr(9, 7), jcc("e", "rt_jev_mg_hit"), add_ri(0, 1), and_rr(0, 10), jmp("rt_jev_mg_probe"), label("rt_jev_mg_hit"), add_ri(1, 1), mov_rx64(0, 8, 1), sub_ri(0, 1), shl_ri(0, 1), add_ri(0, 1), mov_rgs(9, 69648), lea_rm(9, 9, 11), mov_rx64(0, 9, 0), mov_ri(2, 1), ret(), label("rt_jev_mg_miss"), mov_ri(0, 7), mov_ri(2, 0), ret()).

%% Grow the evacuation memo's GC-rooted pair vector and double/rehash the mmap'd hash table when load reaches 50%.
xa_rt_emit_jev_memo_put_grow_onto(Acc) ->
    xa_asm(Acc, mov_rgs(8, 69632), mov_rm(9, 8, 16), mov_rm(10, 8, 24), cmp_rr(9, 10), jcc("b", "rt_jev_mp_vvok"), shl_ri(10, 1), mov_mr(5, -56, 10), mov_rr(7, 10), shl_ri(7, 4), add_ri(7, 16), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(1, 5, -56), shl_ri(1, 1), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 104), mov_mr(0, 0, 2), mov_mr(0, 8, 1), mov_ri(8, 0), mov_ri(9, 7), lea_rm(10, 0, 16), label("rt_jev_mp_zg"), cmp_rr(8, 1), jcc("ae", "rt_jev_mp_zdg"), mov_xr64(10, 8, 9), add_ri(8, 1), jmp("rt_jev_mp_zg"), label("rt_jev_mp_zdg"), mov_mr(5, -64, 0), mov_rgs(8, 69632), mov_rm(9, 8, 16), shl_ri(9, 1), mov_mr(5, -80, 9), mov_ri(8, 0), mov_mr(5, -72, 8), label("rt_jev_mp_cp"), mov_rm(8, 5, -72), mov_rm(9, 5, -80), cmp_rr(8, 9), jcc("ae", "rt_jev_mp_cpd"), mov_rgs(10, 69648), lea_rm(10, 10, 11), mov_rx64(6, 10, 8), mov_rm(11, 5, -64), lea_rm(11, 11, 16), mov_rr(1, 8), shl_ri(1, 3), add_rr(11, 1), mov_rr(7, 11), call("rt_rem_slot"), mov_rm(8, 5, -72), add_ri(8, 1), mov_mr(5, -72, 8), jmp("rt_jev_mp_cp"), label("rt_jev_mp_cpd"), mov_rm(0, 5, -64), add_ri(0, 5), mov_gsr(69648, 0), mov_rgs(8, 69632), mov_rm(9, 5, -56), mov_mr(8, 24, 9), label("rt_jev_mp_vvok"), mov_rgs(7, 69632), call("rt_jev_memo_sync"), mov_rgs(8, 69632), mov_rm(9, 8, 0), mov_rm(10, 8, 8), shl_ri(10, 1), cmp_rr(10, 9), jcc("b", "rt_jev_mp_htok"), shl_ri(9, 1), mov_mr(5, -56, 9), mov_rgs(6, 69640), mov_mr(5, -64, 6), shl_ri(6, 1), mov_mr(5, -72, 6), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, -4096), jcc("a", "rt_gc_oom"), mov_rr(6, 0), mov_rgs(7, 69632), mov_rm(1, 5, -56), mov_mr(6, 0, 1), mov_rm(2, 7, 8), mov_mr(6, 8, 2), mov_rm(2, 7, 16), mov_mr(6, 16, 2), mov_rm(2, 7, 24), mov_mr(6, 24, 2), mov_rm(2, 7, 32), mov_mr(6, 32, 2), mov_ri(2, 0), mov_mr(6, 40, 2), lea_rm(8, 7, 48), lea_rm(9, 6, 48), mov_rr(10, 1), sub_ri(10, 1), mov_ri(11, 0), label("rt_jev_mp_rh"), mov_rm(0, 7, 0), cmp_rr(11, 0), jcc("ae", "rt_jev_mp_rhd"), mov_rr(2, 11), shl_ri(2, 1), mov_rx64(2, 8, 2), cmp_ri(2, 0), jcc("e", "rt_jev_mp_rhn"), mov_rr(0, 2), shr_ri(0, 3), mov_rr(1, 0), shr_ri(1, 30), xor_rr(0, 1), mov_ri(1, 11400714819323198485), imul_rr(0, 1), and_rr(0, 10), label("rt_jev_mp_rhp"), mov_rr(1, 0), shl_ri(1, 1), mov_rx64(1, 9, 1), cmp_ri(1, 0), jcc("e", "rt_jev_mp_rhi"), add_ri(0, 1), and_rr(0, 10), jmp("rt_jev_mp_rhp"), label("rt_jev_mp_rhi"), shl_ri(0, 1), mov_xr64(9, 0, 2), mov_rr(1, 11), shl_ri(1, 1), add_ri(1, 1), mov_rx64(1, 8, 1), add_ri(0, 1), mov_xr64(9, 0, 1), label("rt_jev_mp_rhn"), add_ri(11, 1), jmp("rt_jev_mp_rh"), label("rt_jev_mp_rhd"), push(6), mov_rm(6, 5, -64), mov_ri(0, 11), syscall(), pop(6), mov_gsr(69632, 6), mov_rm(1, 5, -72), mov_gsr(69640, 1)).

%% Emit rt_jev_memo_put: lazily allocate and update the GC-safe evacuation memo table (4 KiB mmap + rooted value vector).
xa_rt_emit_jev_memo_put_onto(Acc) ->
    xa_asm(Acc, label("rt_jev_memo_put"), xa_rt_pro_with(5, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_rgs(8, 69632), cmp_ri(8, 0), jcc("ne", "rt_jev_mp_have_ht"), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 4096), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, -4096), jcc("a", "rt_gc_oom"), mov_ri(1, 128), mov_mr(0, 0, 1), mov_ri(1, 0), mov_mr(0, 8, 1), mov_mr(0, 16, 1), mov_ri(1, 64), mov_mr(0, 24, 1), mov_rgs(1, 152), mov_rgs(2, 160), add_rr(1, 2), mov_mr(0, 32, 1), mov_ri(1, 0), mov_mr(0, 40, 1), mov_gsr(69632, 0), mov_ri(1, 4096), mov_gsr(69640, 1), mov_ri(7, 1040), call("rt_alloc"), mov_ri(2, 266344), mov_mr(0, 0, 2), mov_ri(1, 128), mov_mr(0, 8, 1), mov_ri(8, 0), mov_ri(9, 7), lea_rm(10, 0, 16), label("rt_jev_mp_z0"), cmp_rr(8, 1), jcc("ae", "rt_jev_mp_zd0"), mov_xr64(10, 8, 9), add_ri(8, 1), jmp("rt_jev_mp_z0"), label("rt_jev_mp_zd0"), add_ri(0, 5), mov_gsr(69648, 0), label("rt_jev_mp_have_ht"), fun xa_rt_emit_jev_memo_put_grow_onto/1, label("rt_jev_mp_htok"), mov_rm(7, 5, -40), mov_rgs(8, 69632), mov_rm(10, 8, 0), sub_ri(10, 1), lea_rm(9, 8, 48), mov_rr(0, 7), shr_ri(0, 3), mov_rr(1, 0), shr_ri(1, 30), xor_rr(0, 1), mov_ri(1, 11400714819323198485), imul_rr(0, 1), and_rr(0, 10), label("rt_jev_mp_pr"), mov_rr(1, 0), shl_ri(1, 1), mov_rx64(2, 9, 1), cmp_ri(2, 0), jcc("e", "rt_jev_mp_ins"), cmp_rr(2, 7), jcc("e", "rt_jev_mp_upd"), add_ri(0, 1), and_rr(0, 10), jmp("rt_jev_mp_pr"), label("rt_jev_mp_upd"), add_ri(1, 1), mov_rx64(0, 9, 1), sub_ri(0, 1), shl_ri(0, 1), add_ri(0, 1), shl_ri(0, 3), mov_rgs(8, 69648), lea_rm(8, 8, 11), add_rr(8, 0), mov_rr(7, 8), mov_rm(6, 5, -48), call("rt_rem_slot"), 'xa-rt-epi-onto', label("rt_jev_mp_ins"), mov_mr(5, -72, 0), mov_rm(9, 8, 16), mov_mr(5, -80, 9), mov_rgs(10, 69648), lea_rm(10, 10, 11), shl_ri(9, 4), add_rr(10, 9), mov_rr(7, 10), mov_rm(6, 5, -40), call("rt_rem_slot"), mov_rgs(10, 69648), lea_rm(10, 10, 19), mov_rm(9, 5, -80), shl_ri(9, 4), add_rr(10, 9), mov_rr(7, 10), mov_rm(6, 5, -48), call("rt_rem_slot"), mov_rgs(8, 69632), lea_rm(9, 8, 48), mov_rm(0, 5, -72), shl_ri(0, 1), mov_rm(7, 5, -40), mov_xr64(9, 0, 7), add_ri(0, 1), mov_rm(1, 5, -80), add_ri(1, 1), mov_xr64(9, 0, 1), mov_mr(8, 16, 1), mov_rm(2, 8, 8), add_ri(2, 1), mov_mr(8, 8, 2), 'xa-rt-epi-onto').

%% Assemble the GC-aware open-addressed memo table used by rt_jit_evacuate_val to evacuate DAGs and cycles safely.
xa_rt_emit_jev_memo_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_jev_memo_end_onto(_Th1),
    _Th3 = xa_rt_emit_jev_memo_sync_onto(_Th2),
    _Th4 = xa_rt_emit_jev_memo_get_onto(_Th3),
    xa_rt_emit_jev_memo_put_onto(_Th4).

%% Emit evacuation recursion depth guards (cap 256), closure rejection (rt_jev_clo), and BigInt evacuation (rt_jev_big).
xa_rt_emit_jev_helpers_onto(Acc) ->
    xa_asm(xa_rt_emit_jev_memo_onto(xa_rt_emit_jev_charge_fn_onto(Acc)), label("rt_jev_depth_inc"), mov_rgs(0, 448), add_ri(0, 1), cmp_ri(0, 256), jcc("be", "rt_jev_di_ok"), mov_ri(0, 0), mov_gsr(448, 0), call("rt_jev_memo_end"), jmp("rt_err_depth"), label("rt_jev_di_ok"), mov_gsr(448, 0), ret(), label("rt_jev_depth_dec"), mov_rgs(1, 448), cmp_ri(1, 0), jcc("le", "rt_jev_dd_ret"), sub_ri(1, 1), mov_gsr(448, 1), label("rt_jev_dd_ret"), ret(), label("rt_jev_clo"), lea_rip(7, "rt_msg_clo_jit"), jmp("rt_fatal"), label("rt_jev_big"), mov_rr(8, 7), sub_ri(8, 6), cmp_rr(8, 6), jcc("b", "rt_jev_same"), cmp_rr(8, 2), jcc("ae", "rt_jev_same"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmp_ri(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), xa_rt_pro_with(5, 16), mov_mr(5, -40, 7), mov_rm(7, 7, -6), shr_ri(7, 8), mov_mr(5, -56, 7), fun xa_rt_emit_jev_alloc_rdi_onto/1, mov_rm(6, 5, -40), sub_ri(6, 6), mov_rr(7, 0), mov_rm(1, 5, -56), shr_ri(1, 3), rep_movsq(), add_ri(0, 6), mov_mr(5, -48, 0), mov_rm(7, 5, -40), mov_rr(6, 0), call("rt_jev_memo_put"), mov_rm(0, 5, -48), 'xa-rt-epi-onto').

%% Emit JIT-arena evacuation for raw tag-5 boxes (f64, pid, typed vecs) and single-pointer tag-5 boxes (cells, slices, structs, futures).
xa_rt_emit_jev_boxes_onto(Acc) ->
    xa_asm(Acc, label("rt_jev_rawbox"), mov_rr(8, 7), sub_ri(8, 5), cmp_rr(8, 6), jcc("b", "rt_jev_same"), cmp_rr(8, 2), jcc("ae", "rt_jev_same"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmp_ri(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), xa_rt_pro_with(5, 16), mov_mr(5, -40, 7), mov_rm(7, 7, -5), shr_ri(7, 8), mov_mr(5, -56, 7), fun xa_rt_emit_jev_alloc_rdi_onto/1, mov_rm(6, 5, -40), sub_ri(6, 5), mov_rr(7, 0), mov_rm(1, 5, -56), shr_ri(1, 3), rep_movsq(), add_ri(0, 5), mov_mr(5, -48, 0), mov_rm(7, 5, -40), mov_rr(6, 0), call("rt_jev_memo_put"), mov_rm(0, 5, -48), 'xa-rt-epi-onto', label("rt_jev_tagbox"), xa_rt_emit_jev_pro_inc_onto(6, 40), mov_mr(5, -40, 7), mov_mr(5, -64, 6), mov_mr(5, -72, 2), mov_rr(8, 7), sub_ri(8, 5), cmp_rr(8, 6), jcc("b", "rt_jev_tb_gc"), cmp_rr(8, 2), jcc("ae", "rt_jev_tb_gc"), mov_rm(7, 7, -5), shr_ri(7, 8), mov_mr(5, -80, 7), fun xa_rt_emit_jev_alloc_rdi_onto/1, mov_rm(6, 5, -40), sub_ri(6, 5), mov_rr(7, 0), mov_rm(1, 5, -80), shr_ri(1, 3), rep_movsq(), mov_ri(1, 7), mov_mr(0, 8, 1), add_ri(0, 5), mov_mr(5, -48, 0), mov_rm(7, 5, -40), mov_rr(6, 0), call("rt_jev_memo_put"), mov_rm(8, 5, -40), mov_rm(7, 8, 3), mov_rm(6, 5, -64), mov_rm(2, 5, -72), call("rt_jev_rec"), mov_rm(7, 5, -48), add_ri(7, 3), mov_rr(6, 0), call("rt_rem_slot"), mov_rm(0, 5, -48), fun xa_rt_emit_jev_epi_dec_onto/1, label("rt_jev_tb_gc"), mov_rm(7, 7, 3), call("rt_jev_rec"), mov_mr(5, -56, 0), mov_rm(8, 5, -40), mov_rm(9, 8, 3), cmp_rr(0, 9), jcc("ne", "rt_jev_tb_copy"), mov_rr(7, 8), mov_rr(6, 8), call("rt_jev_memo_put"), mov_rm(0, 5, -40), fun xa_rt_emit_jev_epi_dec_onto/1, label("rt_jev_tb_copy"), mov_rm(7, 8, -5), shr_ri(7, 8), mov_mr(5, -80, 7), fun xa_rt_emit_jev_alloc_rdi_onto/1, mov_rm(6, 5, -40), sub_ri(6, 5), mov_rr(7, 0), mov_rm(1, 5, -80), shr_ri(1, 3), rep_movsq(), mov_ri(1, 7), mov_mr(0, 8, 1), add_ri(0, 5), mov_mr(5, -48, 0), lea_rm(7, 0, 3), mov_rm(6, 5, -56), call("rt_rem_slot"), mov_rm(7, 5, -40), mov_rm(6, 5, -48), call("rt_jev_memo_put"), mov_rm(0, 5, -48), fun xa_rt_emit_jev_epi_dec_onto/1).

%% Dispatch tag-5 boxes, tag-4 closures (forbidden), and tag-6 BigInts inside rt_jev_rec.
xa_rt_emit_jev_dispatch_onto(Acc) ->
    xa_asm(Acc, jcc("e", "rt_jev_tag5"), cmp_ri(0, 4), jcc("e", "rt_jev_clo"), cmp_ri(0, 6), jcc("e", "rt_jev_big")).

%% Route tag-5 subtypes to raw-box copy or memoized compound evacuation (vec, hnode, map, cell, raw structs, future, slice).
xa_rt_emit_jev_tag5_ext_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, 56), jcc("e", "rt_jev_rawbox"), cmp_ri(0, 72), jcc("e", "rt_jev_rawbox"), cmp_ri(0, 88), jcc("e", "rt_jev_rawbox"), cmp_ri(0, 136), jcc("e", "rt_jev_rawbox"), cmp_ri(0, 184), jcc("e", "rt_jev_rawbox"), cmp_ri(0, 216), jcc("e", "rt_jev_rawbox"), cmp_ri(0, 248), jcc("e", "rt_jev_rawbox"), cmp_ri(0, 104), jcc("e", "rt_jev_t5_memo"), cmp_ri(0, 232), jcc("e", "rt_jev_t5_memo"), cmp_ri(0, 168), jcc("e", "rt_jev_t5_memo"), cmp_ri(0, 40), jcc("e", "rt_jev_t5_memo"), cmp_ri(0, 120), jcc("e", "rt_jev_t5_memo"), cmp_ri(0, 152), jcc("e", "rt_jev_t5_memo"), cmp_ri(0, 176), jcc("e", "rt_jev_t5_memo"), cmp_ri(0, 200)).

%% Open a GC-scannable evacuation frame and increment the 256-deep evacuation recursion counter.
xa_rt_emit_jev_pro_inc_onto(Nslots, Raw, Acc) ->
    Buf = xa_rt_pro_with(Nslots, Raw, Acc),
    xa_asm(Buf, call("rt_jev_depth_inc")).

%% Decrement the evacuation recursion counter and return from an evacuation helper frame.
xa_rt_emit_jev_epi_dec_onto(Acc) ->
    Buf = xa_asm(Acc, call("rt_jev_depth_dec")),
    xa_rt_epi_onto(Buf).

%% Clear multi-value roots and evacuation caps/depth, then invoke rt_jit_evacuate_val for an unrestricted JIT call.
xa_rt_emit_jev_call_reset_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_sb_clear_mv_onto/1, mov_ri(0, 0), mov_gsr(448, 0), mov_gsr(472, 0), mov_gsr(65528, 0), call("rt_jit_evacuate_val")).

%% Set node-visit (64K..4M) and byte (<=16 MiB) evacuation budgets in TLS[472]/TLS[65528] for sandbox return evacuation.
xa_rt_emit_jev_call_capped_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, 0), mov_gsr(448, 0), mov_rm(0, 5, -120), shr_ri(0, 3), mov_ri(11, 65536), cmp_rr(0, 11), jcc("ae", "rt_jevc_bmin"), mov_rr(0, 11), label("rt_jevc_bmin"), mov_ri(11, 4194304), cmp_rr(0, 11), jcc("be", "rt_jevc_bmax"), mov_rr(0, 11), label("rt_jevc_bmax"), mov_gsr(472, 0), mov_rm(0, 5, -120), mov_ri(11, 16777216), cmp_rr(0, 11), jcc("be", "rt_jevc_bok"), mov_rr(0, 11), label("rt_jevc_bok"), add_ri(0, 1), mov_gsr(65528, 0), call("rt_jit_evacuate_val"), mov_ri(1, 0), mov_gsr(472, 1), mov_gsr(65528, 1)).

%% Optimistically walk cons-list spines without copying until a JIT-arena cell or modified car is encountered, memoizing clean prefixes.
xa_rt_emit_jev_pair_clean_onto(Acc) ->
    xa_asm(Acc, xa_rt_emit_jev_pro_inc_onto(10, 40), mov_mr(5, -40, 7), mov_mr(5, -48, 7), mov_mr(5, -96, 6), mov_mr(5, -104, 2), mov_ri(0, 0), mov_mr(5, -112, 0), mov_mr(5, -120, 0), label("rt_jevp_c_loop"), mov_rm(8, 5, -48), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_jevp_c_tail"), mov_rr(9, 8), sub_ri(9, 1), mov_rm(6, 5, -96), cmp_rr(9, 6), jcc("b", "rt_jevp_c_chk_memo"), mov_rm(2, 5, -104), cmp_rr(9, 2), jcc("b", "rt_jevp_dirty"), label("rt_jevp_c_chk_memo"), mov_rm(0, 5, -112), cmp_ri(0, 0), jcc("e", "rt_jevp_c_car"), mov_rr(7, 8), call("rt_jev_memo_get"), cmp_ri(2, 0), jcc("ne", "rt_jevp_c_mhit"), label("rt_jevp_c_car"), mov_rm(8, 5, -48), mov_rm(7, 8, 7), mov_rm(6, 5, -96), mov_rm(2, 5, -104), call("rt_jev_rec"), mov_rm(8, 5, -48), mov_rm(9, 8, 7), cmp_rr(0, 9), jcc("ne", "rt_jevp_c_car_dirty"), mov_rm(1, 5, -112), add_ri(1, 1), mov_mr(5, -112, 1), mov_rm(9, 8, 15), mov_mr(5, -48, 9), jmp("rt_jevp_c_loop"), label("rt_jevp_c_car_dirty"), mov_mr(5, -56, 0), mov_ri(1, 1), mov_mr(5, -120, 1), jmp("rt_jevp_dirty"), label("rt_jevp_c_mhit"), mov_mr(5, -56, 0), mov_rm(8, 5, -48), cmp_rr(0, 8), jcc("e", "rt_jevp_c_same_walk"), jmp("rt_jevp_c_copy_link"), label("rt_jevp_c_tail"), mov_rm(7, 5, -48), mov_rm(6, 5, -96), mov_rm(2, 5, -104), call("rt_jev_rec"), mov_mr(5, -56, 0), mov_rm(8, 5, -48), cmp_rr(0, 8), jcc("ne", "rt_jevp_c_copy_link"), label("rt_jevp_c_same_walk"), mov_rm(8, 5, -40), mov_mr(5, -80, 8), mov_ri(0, 0), mov_mr(5, -128, 0), label("rt_jevp_cs_lp"), mov_rm(0, 5, -128), mov_rm(1, 5, -112), cmp_rr(0, 1), jcc("ae", "rt_jevp_cs_ret"), mov_rm(7, 5, -80), mov_rr(6, 7), call("rt_jev_memo_put"), mov_rm(8, 5, -80), mov_rm(9, 8, 15), mov_mr(5, -80, 9), mov_rm(0, 5, -128), add_ri(0, 1), mov_mr(5, -128, 0), jmp("rt_jevp_cs_lp"), label("rt_jevp_cs_ret"), mov_rm(0, 5, -40), fun xa_rt_emit_jev_epi_dec_onto/1).

%% Clone clean prefix cells and iteratively evacuate remaining dirty cons-list spines with memoization and write barriers.
xa_rt_emit_jev_pair_dirty_onto(Acc) ->
    xa_asm(Acc, label("rt_jevp_c_copy_link"), mov_ri(0, 2), mov_mr(5, -120, 0), label("rt_jevp_dirty"), mov_rm(8, 5, -40), mov_mr(5, -80, 8), mov_ri(0, 0), mov_mr(5, -128, 0), label("rt_jevp_pf_lp"), mov_rm(0, 5, -128), mov_rm(1, 5, -112), cmp_rr(0, 1), jcc("ae", "rt_jevp_pf_done"), mov_ri(11, 24), call("rt_jev_charge_r11"), mov_rm(8, 5, -80), mov_rm(7, 8, 7), mov_ri(6, 7), call("rt_b_cons"), mov_mr(5, -88, 0), mov_rm(7, 5, -80), mov_rr(6, 0), call("rt_jev_memo_put"), mov_rm(0, 5, -88), mov_rm(8, 5, -72), cmp_ri(8, 7), jcc("ne", "rt_jevp_pf_link"), mov_mr(5, -64, 0), jmp("rt_jevp_pf_adv"), label("rt_jevp_pf_link"), lea_rm(7, 8, 15), mov_rr(6, 0), call("rt_rem_slot"), label("rt_jevp_pf_adv"), mov_rm(0, 5, -88), mov_mr(5, -72, 0), mov_rm(8, 5, -80), mov_rm(9, 8, 15), mov_mr(5, -80, 9), mov_rm(0, 5, -128), add_ri(0, 1), mov_mr(5, -128, 0), jmp("rt_jevp_pf_lp"), label("rt_jevp_pf_done"), mov_rm(0, 5, -120), cmp_ri(0, 2), jcc("e", "rt_jevp_link_ret"), cmp_ri(0, 0), jcc("e", "rt_jevp_d_loop"), mov_ri(11, 24), call("rt_jev_charge_r11"), mov_rm(7, 5, -56), mov_ri(6, 7), call("rt_b_cons"), mov_mr(5, -88, 0), mov_rm(7, 5, -48), mov_rr(6, 0), call("rt_jev_memo_put"), mov_rm(0, 5, -88), mov_rm(8, 5, -72), cmp_ri(8, 7), jcc("ne", "rt_jevp_de_link"), mov_mr(5, -64, 0), jmp("rt_jevp_de_adv"), label("rt_jevp_de_link"), lea_rm(7, 8, 15), mov_rr(6, 0), call("rt_rem_slot"), label("rt_jevp_de_adv"), mov_rm(0, 5, -88), mov_mr(5, -72, 0), mov_rm(8, 5, -48), mov_rm(9, 8, 15), mov_mr(5, -48, 9), label("rt_jevp_d_loop"), mov_rm(8, 5, -48), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_jevp_d_tail"), mov_rr(7, 8), call("rt_jev_memo_get"), cmp_ri(2, 0), jcc("e", "rt_jevp_d_miss"), mov_mr(5, -56, 0), jmp("rt_jevp_link_ret"), label("rt_jevp_d_miss"), mov_ri(11, 24), call("rt_jev_charge_r11"), mov_ri(7, 7), mov_ri(6, 7), call("rt_b_cons"), mov_mr(5, -88, 0), mov_rm(7, 5, -48), mov_rr(6, 0), call("rt_jev_memo_put"), mov_rm(0, 5, -88), mov_rm(8, 5, -72), cmp_ri(8, 7), jcc("ne", "rt_jevp_dm_link"), mov_mr(5, -64, 0), jmp("rt_jevp_dm_car"), label("rt_jevp_dm_link"), lea_rm(7, 8, 15), mov_rr(6, 0), call("rt_rem_slot"), label("rt_jevp_dm_car"), mov_rm(0, 5, -88), mov_mr(5, -72, 0), mov_rm(8, 5, -48), mov_rm(7, 8, 7), mov_rm(6, 5, -96), mov_rm(2, 5, -104), call("rt_jev_rec"), mov_rm(7, 5, -88), add_ri(7, 7), mov_rr(6, 0), call("rt_rem_slot"), mov_rm(8, 5, -48), mov_rm(9, 8, 15), mov_mr(5, -48, 9), jmp("rt_jevp_d_loop"), label("rt_jevp_d_tail"), mov_rm(7, 5, -48), mov_rm(6, 5, -96), mov_rm(2, 5, -104), call("rt_jev_rec"), mov_mr(5, -56, 0), label("rt_jevp_link_ret"), mov_rm(0, 5, -56), mov_rm(8, 5, -72), cmp_ri(8, 7), jcc("ne", "rt_jevp_lr_rem"), mov_mr(5, -64, 0), jmp("rt_jevp_lr_done"), label("rt_jevp_lr_rem"), lea_rm(7, 8, 15), mov_rr(6, 0), call("rt_rem_slot"), label("rt_jevp_lr_done"), mov_rm(0, 5, -64), fun xa_rt_emit_jev_epi_dec_onto/1).

%% Combine clean-spine fast path and dirty-spine cloning for iterative cons-list evacuation.
xa_rt_emit_jev_pair_body_onto(Acc) ->
    xa_rt_emit_jev_pair_dirty_onto(xa_rt_emit_jev_pair_clean_onto(Acc)).

%% Mirror the outer JIT globals range into TLS[480..488] on nested xa-jit-call so GC still scans outer globals.
xa_rt_emit_jitc_save480_onto(Acc) ->
    xa_asm(Acc, mov_ri(9, 0), mov_mr(5, -160, 9), mov_rgs(8, 480), cmp_ri(8, 0), jcc("ne", "rt_jitc_keep480"), mov_rm(8, 5, -120), mov_gsr(480, 8), mov_rm(8, 5, -128), mov_gsr(488, 8), mov_ri(9, 1), mov_mr(5, -160, 9), label("rt_jitc_keep480")).

%% Clear the secondary JIT globals root range TLS[480..488] if installed by the current xa-jit-call frame.
xa_rt_emit_jitc_rst480_onto(Acc) ->
    xa_asm(Acc, mov_rm(9, 5, -160), cmp_ri(9, 0), jcc("e", "rt_jitc_skipclr480"), mov_ri(9, 0), mov_gsr(480, 9), mov_gsr(488, 9), label("rt_jitc_skipclr480")).

%% Push a newly mmap'd 32 MiB JIT arena onto the per-thread TLS[400] arena chain for GC root scanning and error cleanup.
xa_rt_emit_jit_set_gs400_onto(Acc) ->
    xa_asm(Acc, mov_mr(5, -88, 0), mov_ri(8, 0), mov_mr(0, 33554408, 8), mov_mr(0, 33554416, 8), mov_rgs(8, 400), mov_mr(5, -152, 8), mov_mr(0, 33554424, 8), mov_gsr(400, 0)).

%% Record a JIT arena's user-globals [start, end) pointers in its trailer words (+33554408/+33554416) for GC scanning.
xa_rt_emit_jit_store_arena_g_onto(Off, Acc) ->
    xa_asm(Acc, mov_rm(8, 5, Off), mov_mr(8, 33554408, 0), mov_mr(8, 33554416, 1)).

%% Unmap the active 32 MiB JIT arena and pop it from the per-thread TLS[400] chain.
xa_rt_emit_jit_rst_gs400_onto(Acc) ->
    xa_asm(Acc, syscall(), mov_rm(8, 5, -152), mov_gsr(400, 8)).

%% Decrement the evacuation node-visit budget in TLS[472] and unwind with sandbox memory error if exhausted.
xa_rt_emit_jev_bud_chk_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 472), cmp_ri(0, 0), jcc("e", "rt_jev_bud_ok"), sub_ri(0, 1), cmp_ri(0, 0), jcc("le", "rt_sandbox_mem_err"), mov_gsr(472, 0), label("rt_jev_bud_ok")).

%% Verify the target export name argument to xa-jit-call is a tag-2 string.
xa_rt_emit_jitc_fnchk_onto(Acc) ->
    xa_asm(Acc, mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_sb_fn_notstr")).

%% Reject target function names containing embedded NUL bytes in xa-jit-call.
xa_rt_emit_jitc_fn_nonul_onto(Acc) ->
    Buf = xa_asm(Acc, mov_rm(7, 5, -48)),
    xa_asm(Buf, call("rt_check_no_nul")).

%% Evacuate a HAMT map wrapper and its root trie node out of an expiring JIT arena (copying lazily only if needed).
xa_rt_emit_jev_map_onto(Acc) ->
    xa_asm(Acc, xa_rt_emit_jev_pro_inc_onto(6, 24), mov_mr(5, -40, 7), mov_mr(5, -64, 6), mov_mr(5, -72, 2), mov_rr(8, 7), sub_ri(8, 5), cmp_rr(8, 6), jcc("b", "rt_jev_m_gc"), cmp_rr(8, 2), jcc("ae", "rt_jev_m_gc"), mov_ri(7, 24), fun xa_rt_emit_jev_alloc_rdi_onto/1, mov_ri(2, 6312), mov_mr(0, 0, 2), mov_rm(8, 5, -40), mov_rm(2, 8, 3), mov_mr(0, 8, 2), mov_ri(2, 7), mov_mr(0, 16, 2), add_ri(0, 5), mov_mr(5, -56, 0), mov_rm(7, 5, -40), mov_rr(6, 0), call("rt_jev_memo_put"), mov_rm(8, 5, -40), mov_rm(7, 8, 11), mov_rm(6, 5, -64), mov_rm(2, 5, -72), call("rt_jev_rec"), mov_rm(7, 5, -56), add_ri(7, 11), mov_rr(6, 0), call("rt_rem_slot"), mov_rm(0, 5, -56), fun xa_rt_emit_jev_epi_dec_onto/1, label("rt_jev_m_gc"), mov_rm(7, 7, 11), call("rt_jev_rec"), mov_mr(5, -48, 0), mov_rm(8, 5, -40), mov_rm(9, 8, 11), cmp_rr(0, 9), jcc("ne", "rt_jev_mnew"), mov_rr(7, 8), mov_rr(6, 8), call("rt_jev_memo_put"), mov_rm(0, 5, -40), fun xa_rt_emit_jev_epi_dec_onto/1, label("rt_jev_mnew"), mov_ri(7, 24), fun xa_rt_emit_jev_alloc_rdi_onto/1, mov_ri(2, 6312), mov_mr(0, 0, 2), mov_rm(8, 5, -40), mov_rm(2, 8, 3), mov_mr(0, 8, 2), mov_ri(2, 7), mov_mr(0, 16, 2), add_ri(0, 5), mov_mr(5, -56, 0), lea_rm(7, 0, 11), mov_rm(6, 5, -48), call("rt_rem_slot"), mov_rm(7, 5, -40), mov_rm(6, 5, -56), call("rt_jev_memo_put"), mov_rm(0, 5, -56), fun xa_rt_emit_jev_epi_dec_onto/1).

%% Evacuate vectors and HAMT interior nodes out of a JIT arena using lazy copy-on-change and memoization.
xa_rt_emit_jev_vh_onto(Acc) ->
    xa_asm(Acc, label("rt_jev_hnode"), xa_rt_emit_jev_pro_inc_onto(7, 64), mov_mr(5, -40, 7), mov_mr(5, -48, 7), mov_mr(5, -72, 6), mov_mr(5, -80, 2), mov_rm(1, 7, -5), mov_mr(5, -120, 1), mov_rm(8, 7, 3), mov_mr(5, -128, 8), shr_ri(1, 8), sub_ri(1, 16), shr_ri(1, 3), mov_mr(5, -88, 1), shl_ri(1, 3), add_ri(1, 16), mov_mr(5, -96, 1), jmp("rt_jev_vh_common"), label("rt_jev_vec"), xa_rt_emit_jev_pro_inc_onto(7, 64), mov_mr(5, -40, 7), mov_mr(5, -48, 7), mov_mr(5, -72, 6), mov_mr(5, -80, 2), mov_rm(1, 7, 3), mov_mr(5, -88, 1), mov_mr(5, -128, 1), shl_ri(1, 3), add_ri(1, 16), mov_mr(5, -96, 1), shl_ri(1, 8), or_ri(1, 104), mov_mr(5, -120, 1), label("rt_jev_vh_common"), mov_ri(0, 0), mov_mr(5, -112, 0), mov_rm(8, 5, -40), sub_ri(8, 5), mov_rm(6, 5, -72), cmp_rr(8, 6), jcc("b", "rt_jev_vh_loop_init"), mov_rm(2, 5, -80), cmp_rr(8, 2), jcc("ae", "rt_jev_vh_loop_init"), mov_rm(7, 5, -96), fun xa_rt_emit_jev_alloc_rdi_onto/1, mov_rm(1, 5, -120), mov_mr(0, 0, 1), mov_rm(1, 5, -128), mov_mr(0, 8, 1), mov_rm(1, 5, -88), mov_ri(8, 0), mov_ri(9, 7), lea_rm(10, 0, 16), label("rt_jev_vh_z0"), cmp_rr(8, 1), jcc("ae", "rt_jev_vh_zd0"), mov_xr64(10, 8, 9), add_ri(8, 1), jmp("rt_jev_vh_z0"), label("rt_jev_vh_zd0"), add_ri(0, 5), mov_mr(5, -48, 0), mov_ri(1, 1), mov_mr(5, -112, 1), mov_rm(7, 5, -40), mov_rr(6, 0), call("rt_jev_memo_put"), label("rt_jev_vh_loop_init"), mov_ri(0, 0), mov_mr(5, -104, 0), label("rt_jev_vh_loop"), mov_rm(8, 5, -104), mov_rm(1, 5, -88), cmp_rr(8, 1), jcc("ae", "rt_jev_vh_ret"), mov_rm(9, 5, -40), lea_rm(9, 9, 11), mov_rx64(7, 9, 8), mov_rm(6, 5, -72), mov_rm(2, 5, -80), call("rt_jev_rec"), mov_mr(5, -56, 0), mov_rm(8, 5, -112), cmp_ri(8, 0), jcc("ne", "rt_jev_vh_write"), mov_rm(9, 5, -40), lea_rm(9, 9, 11), mov_rm(10, 5, -104), mov_rx64(9, 9, 10), cmp_rr(0, 9), jcc("e", "rt_jev_vh_next"), mov_rm(7, 5, -96), fun xa_rt_emit_jev_alloc_rdi_onto/1, mov_rm(1, 5, -120), mov_mr(0, 0, 1), mov_rm(1, 5, -128), mov_mr(0, 8, 1), mov_rm(1, 5, -88), mov_ri(8, 0), mov_ri(9, 7), lea_rm(10, 0, 16), label("rt_jev_vh_zg"), cmp_rr(8, 1), jcc("ae", "rt_jev_vh_zdg"), mov_xr64(10, 8, 9), add_ri(8, 1), jmp("rt_jev_vh_zg"), label("rt_jev_vh_zdg"), add_ri(0, 5), mov_mr(5, -48, 0), mov_ri(1, 1), mov_mr(5, -112, 1), mov_ri(0, 0), mov_mr(5, -120, 0), label("rt_jev_vh_cp"), mov_rm(8, 5, -120), mov_rm(1, 5, -104), cmp_rr(8, 1), jcc("ae", "rt_jev_vh_write"), mov_rm(9, 5, -40), lea_rm(9, 9, 11), mov_rx64(6, 9, 8), mov_rm(10, 5, -48), lea_rm(10, 10, 11), shl_ri(8, 3), add_rr(10, 8), mov_rr(7, 10), call("rt_rem_slot"), mov_rm(8, 5, -120), add_ri(8, 1), mov_mr(5, -120, 8), jmp("rt_jev_vh_cp"), label("rt_jev_vh_write"), mov_rm(8, 5, -104), mov_rm(9, 5, -48), lea_rm(9, 9, 11), shl_ri(8, 3), add_rr(9, 8), mov_rr(7, 9), mov_rm(6, 5, -56), call("rt_rem_slot"), label("rt_jev_vh_next"), mov_rm(8, 5, -104), add_ri(8, 1), mov_mr(5, -104, 8), jmp("rt_jev_vh_loop"), label("rt_jev_vh_ret"), mov_rm(8, 5, -40), sub_ri(8, 5), mov_rm(6, 5, -72), cmp_rr(8, 6), jcc("b", "rt_jev_vh_mput"), mov_rm(2, 5, -80), cmp_rr(8, 2), jcc("b", "rt_jev_vh_done"), label("rt_jev_vh_mput"), mov_rm(7, 5, -40), mov_rm(6, 5, -48), call("rt_jev_memo_put"), label("rt_jev_vh_done"), mov_rm(0, 5, -48), fun xa_rt_emit_jev_epi_dec_onto/1).

%% Emit rt_jit_evacuate_val and rt_b_xa_jit_call: compile forms into a W^X 32 MiB arena (<2 GiB), run export, evacuate result, and unmap.
xa_rt_emit_jit_call_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_jev_helpers_onto/1, fun xa_rt_emit_jev_boxes_onto/1, label("rt_jit_evacuate_val"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 0), jcc("e", "rt_jev_same"), cmp_ri(0, 7), jcc("e", "rt_jev_same"), cmp_ri(0, 3), jcc("e", "rt_jev_same"), xa_rt_pro_with(4, 8), call("rt_jev_rec"), mov_mr(5, -40, 0), call("rt_jev_memo_end"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', label("rt_jev_rec"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 0), jcc("e", "rt_jev_same"), cmp_ri(0, 7), jcc("e", "rt_jev_same"), cmp_ri(0, 3), jcc("e", "rt_jev_same"), fun xa_rt_emit_jev_bud_chk_onto/1, mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("e", "rt_jev_str"), cmp_ri(0, 1), jcc("e", "rt_jev_p_entry"), cmp_ri(0, 5), fun xa_rt_emit_jev_dispatch_onto/1, mov_rr(0, 7), ret(), label("rt_jev_str"), mov_rr(8, 7), sub_ri(8, 2), cmp_rr(8, 6), jcc("b", "rt_jev_same"), cmp_rr(8, 2), jcc("ae", "rt_jev_same"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmp_ri(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), xa_rt_pro_with(5, 0), mov_mr(5, -40, 7), mov_rm(6, 7, 6), lea_rm(7, 7, 14), fun xa_rt_emit_jev_str_charge_onto/1, call("rt_str_from_buf"), mov_mr(5, -48, 0), mov_rm(7, 5, -40), mov_rr(6, 0), call("rt_jev_memo_put"), mov_rm(0, 5, -48), 'xa-rt-epi-onto', label("rt_jev_same"), mov_rr(0, 7), label("rt_jev_ret_rax"), ret(), label("rt_jev_p_entry"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmp_ri(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), label("rt_jev_pair"), fun xa_rt_emit_jev_pair_body_onto/1, label("rt_jev_tag5"), mov_rm(0, 7, -5), and_ri(0, 248), fun xa_rt_emit_jev_tag5_ext_onto/1, jcc("ne", "rt_jev_same"), label("rt_jev_t5_memo"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmp_ri(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("e", "rt_jev_vec"), cmp_ri(0, 232), jcc("e", "rt_jev_hnode"), cmp_ri(0, 168), jcc("ne", "rt_jev_tagbox"), fun xa_rt_emit_jev_map_onto/1, fun xa_rt_emit_jev_vh_onto/1, label("rt_b_xa_jit_call"), fun xa_rt_emit_jc_sb_chk_onto/1, fun xa_rt_emit_jitc_fnchk_onto/1, xa_rt_pro_with(9, 80), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), mov_ri(0, 0), mov_ripr("rt_flag_pure_binary", 0), fun xa_rt_emit_jitc_fn_nonul_onto/1, mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 33554432), mov_ri(2, 3), mov_ri(10, 98), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_rc_jit_oom"), mov_ri(1, 2147483648), cmp_rr(0, 1), jcc("ae", "rt_rc_jit_unmap_oom"), fun xa_rt_emit_jit_set_gs400_onto/1, call("rt_build_jit_symalist"), mov_mr(5, -64, 0), mov_rm(7, 5, -88), shl_ri(7, 3), mov_ri(6, 7), call("rt_b_cons"), mov_mr(5, -72, 0), mov_rm(7, 5, -64), mov_rm(6, 5, -72), call("rt_b_cons"), mov_mr(5, -72, 0), mov_rm(7, 5, -40), mov_rm(6, 5, -72), call("rt_b_cons"), mov_mr(5, -72, 0), lea_rip(7, "xa_exports_table"), lea_rip(6, "rt_name_jit_comp"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_err_nojit"), mov_rr(7, 0), mov_rm(6, 5, -72), call("rt_apply_list"), mov_mr(5, -72, 0), mov_rr(11, 0), mov_rm(0, 11, 7), sar_ri(0, 3), cmp_ri(0, 33554408), jcc("a", "rt_rc_jit_oom"), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), mov_mr(5, -112, 0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), mov_mr(5, -104, 0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), mov_mr(5, -96, 0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), push(0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), push(0), mov_rm(11, 11, 15), mov_rm(6, 11, 7), mov_rm(7, 5, -88), fun xa_rt_emit_unpack_jit32_onto/1, mov_ri(0, 10), mov_rm(7, 5, -88), mov_rm(6, 5, -112), mov_ri(2, 5), syscall(), cmp_ri(0, 0), jcc("l", "rt_rc_jit_oom"), mov_rgs(8, 280), mov_mr(5, -120, 8), mov_rgs(8, 288), mov_mr(5, -128, 8), mov_rgs(8, 296), mov_mr(5, -136, 8), mov_rgs(8, 304), mov_mr(5, -144, 8), fun xa_rt_emit_jitc_save480_onto/1, pop(1), pop(0), mov_gsr(280, 0), mov_gsr(288, 1), xa_rt_emit_jit_store_arena_g_onto(-88), mov_rm(0, 5, -96), mov_gsr(296, 0), mov_rm(11, 5, -104), mov_gsr(304, 11), call_r(11), mov_rm(7, 5, -96), mov_rm(6, 5, -48), lea_rm(6, 6, 14), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rc_notfound"), mov_rr(7, 0), mov_rm(6, 5, -56), call("rt_apply_list"), mov_mr(5, -80, 0), mov_rr(7, 0), mov_rm(6, 5, -88), mov_rr(2, 6), add_ri(2, 33554432), fun xa_rt_emit_jev_call_reset_onto/1, mov_mr(5, -80, 0), fun xa_rt_emit_jitc_evac_stash_onto/1, mov_rm(8, 5, -120), mov_gsr(280, 8), mov_rm(8, 5, -128), mov_gsr(288, 8), mov_rm(8, 5, -136), mov_gsr(296, 8), mov_rm(8, 5, -144), fun xa_rt_emit_jitc_rst480_onto/1, mov_gsr(304, 8), mov_ri(0, 11), mov_rm(7, 5, -88), mov_ri(6, 33554432), fun xa_rt_emit_jit_rst_gs400_onto/1, mov_rm(0, 5, -80), 'xa-rt-epi-onto').

%% Emit rt_write_json_cstr, rt_print_profile (top-25 RDTSC table in text or JSON), and rt_run_comp_daemon (persistent prefix-cached compiler server).
xa_rt_emit_profile_daemon_onto(Acc) ->
    xa_asm(Acc, label("rt_write_json_cstr"), xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_ri(0, 0), mov_mr(5, -56, 0), mov_mr(5, -64, 0), label("rt_wjc_loop"), mov_rm(8, 5, -48), mov_rm(9, 5, -64), movzx_rx8(0, 8, 9), cmp_ri(0, 0), jcc("e", "rt_wjc_end"), cmp_ri(0, 34), jcc("e", "rt_wjc_esc"), cmp_ri(0, 92), jcc("e", "rt_wjc_esc"), cmp_ri(0, 32), jcc("b", "rt_wjc_ctrl"), add_ri(9, 1), mov_mr(5, -64, 9), jmp("rt_wjc_loop"), label("rt_wjc_ctrl"), mov_rm(10, 5, -56), mov_rr(2, 9), sub_rr(2, 10), cmp_ri(2, 0), jcc("le", "rt_wjc_cq"), mov_rm(7, 5, -40), mov_rr(6, 8), add_rr(6, 10), call("rt_write_all"), label("rt_wjc_cq"), mov_rm(7, 5, -40), lea_rip(6, "rt_msg_profj_qmark"), call("rt_write_cstr"), jmp("rt_wjc_next"), label("rt_wjc_esc"), mov_rm(10, 5, -56), mov_rr(2, 9), sub_rr(2, 10), cmp_ri(2, 0), jcc("le", "rt_wjc_escout"), mov_rm(7, 5, -40), mov_rr(6, 8), add_rr(6, 10), call("rt_write_all"), label("rt_wjc_escout"), mov_rm(8, 5, -48), mov_rm(9, 5, -64), movzx_rx8(0, 8, 9), cmp_ri(0, 34), jcc("ne", "rt_wjc_escbs"), lea_rip(6, "rt_msg_profj_esc_q"), jmp("rt_wjc_escdone"), label("rt_wjc_escbs"), lea_rip(6, "rt_msg_profj_esc_bs"), label("rt_wjc_escdone"), mov_rm(7, 5, -40), call("rt_write_cstr"), label("rt_wjc_next"), mov_rm(9, 5, -64), add_ri(9, 1), mov_mr(5, -64, 9), mov_mr(5, -56, 9), jmp("rt_wjc_loop"), label("rt_wjc_end"), mov_rm(10, 5, -56), mov_rr(2, 9), sub_rr(2, 10), cmp_ri(2, 0), jcc("le", "rt_wjc_done"), mov_rm(7, 5, -40), mov_rr(6, 8), add_rr(6, 10), call("rt_write_all"), label("rt_wjc_done"), 'xa-rt-epi-onto', label("rt_print_profile"), xa_rt_pro_with(3, 32), mov_ri(0, 0), mov_mr(5, -56, 0), mov_rrip(1, "rt_opt_profjson"), cmp_ri(1, 0), jcc("ne", "rt_prof_jhdr"), lea_rip(8, "xa_prof_table"), mov_rm(0, 8, 0), cmp_ri(0, 0), jcc("e", "rt_prof_done"), mov_ri(7, 2), lea_rip(6, "rt_msg_prof_hdr"), call("rt_write_cstr"), jmp("rt_prof_init"), label("rt_prof_jhdr"), mov_ri(7, 2), lea_rip(6, "rt_msg_profj_hdr"), call("rt_write_cstr"), lea_rip(8, "xa_prof_table"), mov_rm(0, 8, 0), cmp_ri(0, 0), jcc("e", "rt_prof_end_chk"), label("rt_prof_init"), mov_ri(0, 0), mov_mr(5, -40, 0), label("rt_prof_top"), mov_rm(0, 5, -40), cmp_ri(0, 25), jcc("ae", "rt_prof_end_chk"), lea_rip(8, "xa_prof_table"), mov_ri(9, 0), mov_ri(10, -1), label("rt_prof_scan"), mov_rm(0, 8, 0), cmp_ri(0, 0), jcc("e", "rt_prof_emit"), mov_rm(1, 8, 8), cmp_ri(1, 0), jcc("le", "rt_prof_snxt"), mov_rm(2, 8, 16), cmp_rr(2, 10), jcc("le", "rt_prof_snxt"), mov_rr(10, 2), mov_rr(9, 8), label("rt_prof_snxt"), add_ri(8, 24), jmp("rt_prof_scan"), label("rt_prof_emit"), cmp_ri(9, 0), jcc("e", "rt_prof_end_chk"), mov_mr(5, -48, 9), mov_rrip(0, "rt_opt_profjson"), cmp_ri(0, 0), jcc("ne", "rt_prof_emit_json"), mov_ri(7, 2), lea_rip(6, "rt_msg_bt_at"), call("rt_write_cstr"), mov_rm(9, 5, -48), mov_ri(7, 2), mov_rm(6, 9, 0), call("rt_write_cstr"), mov_ri(7, 2), lea_rip(6, "rt_msg_prof_calls"), call("rt_write_cstr"), mov_rm(9, 5, -48), mov_ri(7, 2), mov_rm(6, 9, 8), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_prof_cyc"), call("rt_write_cstr"), mov_rm(9, 5, -48), mov_ri(7, 2), mov_rm(6, 9, 16), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), jmp("rt_prof_clear"), label("rt_prof_emit_json"), mov_rm(0, 5, -56), cmp_ri(0, 0), jcc("e", "rt_pej_item"), mov_ri(7, 2), lea_rip(6, "rt_msg_profj_comma"), call("rt_write_cstr"), label("rt_pej_item"), mov_rm(0, 5, -56), add_ri(0, 1), mov_mr(5, -56, 0), mov_ri(7, 2), lea_rip(6, "rt_msg_profj_fn"), call("rt_write_cstr"), mov_rm(9, 5, -48), mov_ri(7, 2), mov_rm(6, 9, 0), call("rt_write_json_cstr"), mov_ri(7, 2), lea_rip(6, "rt_msg_profj_calls"), call("rt_write_cstr"), mov_rm(9, 5, -48), mov_ri(7, 2), mov_rm(6, 9, 8), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_profj_cyc"), call("rt_write_cstr"), mov_rm(9, 5, -48), mov_ri(7, 2), mov_rm(6, 9, 16), mov_ri(2, 1), call("rt_write_u64"), mov_ri(7, 2), lea_rip(6, "rt_msg_profj_rbrace"), call("rt_write_cstr"), label("rt_prof_clear"), mov_rm(9, 5, -48), mov_ri(0, 0), mov_mr(9, 8, 0), mov_rm(0, 5, -40), add_ri(0, 1), mov_mr(5, -40, 0), jmp("rt_prof_top"), label("rt_prof_end_chk"), mov_rrip(0, "rt_opt_profjson"), cmp_ri(0, 0), jcc("e", "rt_prof_done"), mov_ri(7, 2), lea_rip(6, "rt_msg_profj_end"), call("rt_write_cstr"), label("rt_prof_done"), 'xa-rt-epi-onto', label("rt_run_comp_daemon"), xa_rt_pro_with(10, 32), lea_rip(7, "xa_exports_table"), lea_rip(6, "rt_name_pfx_build"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rp_badfn"), mov_rr(7, 0), mov_ri(6, 7), call("rt_apply_list"), mov_mr(5, -40, 0), lea_rip(7, "xa_exports_table"), lea_rip(6, "rt_name_comp_pfx"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rp_badfn"), mov_mr(5, -88, 0), label("rt_cd_loop"), call("rt_b_read_line"), cmp_ri(0, 7), jcc("e", "rt_cd_done"), mov_mr(5, -48, 0), mov_rm(10, 0, 6), cmp_ri(10, 0), jcc("e", "rt_cd_loop"), mov_mr(5, -112, 10), lea_rm(8, 0, 14), movzx_rm8(2, 8, 0), cmp_ri(2, 113), jcc("e", "rt_cd_done"), mov_ri(11, 0), cmp_ri(2, 109), jcc("ne", "rt_cd_sm"), mov_ri(11, 1), label("rt_cd_sm"), mov_mr(5, -120, 11), mov_ri(9, 0), label("rt_cd_s1"), cmp_rr(9, 10), jcc("ae", "rt_cd_loop"), movzx_rx8(2, 8, 9), cmp_ri(2, 9), jcc("e", "rt_cd_f1"), cmp_ri(2, 32), jcc("e", "rt_cd_f1"), add_ri(9, 1), jmp("rt_cd_s1"), label("rt_cd_f1"), mov_mr(5, -96, 9), add_ri(9, 1), label("rt_cd_s2"), cmp_rr(9, 10), jcc("ae", "rt_cd_loop"), movzx_rx8(2, 8, 9), cmp_ri(2, 9), jcc("e", "rt_cd_f2"), cmp_ri(2, 32), jcc("e", "rt_cd_f2"), add_ri(9, 1), jmp("rt_cd_s2"), label("rt_cd_f2"), mov_mr(5, -104, 9), mov_rm(7, 5, -48), mov_rm(6, 5, -96), add_ri(6, 1), shl_ri(6, 3), mov_rr(2, 9), shl_ri(2, 3), call("rt_b_substring"), mov_mr(5, -56, 0), mov_rm(7, 5, -48), mov_rm(6, 5, -104), add_ri(6, 1), shl_ri(6, 3), mov_rm(2, 5, -112), shl_ri(2, 3), call("rt_b_substring"), mov_mr(5, -64, 0), mov_rm(0, 5, -120), cmp_ri(0, 0), jcc("ne", "rt_cd_man"), mov_rm(7, 5, -56), call("rt_b_read_file"), mov_rr(7, 0), call("rt_parse_lisp"), mov_mr(5, -72, 0), jmp("rt_cd_comp"), label("rt_cd_man"), mov_rm(7, 5, -56), lea_rm(7, 7, 14), call("rt_load_lisp_manifest"), mov_mr(5, -72, 0), label("rt_cd_comp"), mov_rm(7, 5, -40), mov_ri(6, 7), call("rt_b_cons"), mov_rr(6, 0), mov_rm(7, 5, -72), call("rt_b_cons"), mov_rr(6, 0), mov_rm(7, 5, -88), call("rt_apply_list"), mov_mr(5, -80, 0), mov_rm(7, 5, -64), lea_rm(7, 7, 14), mov_rr(6, 0), call("rt_write_elf_raw"), mov_ri(7, 1), lea_rip(6, "rt_msg_ok_pfx"), call("rt_write_cstr"), mov_rm(8, 5, -64), mov_rm(2, 8, 6), lea_rm(6, 8, 14), mov_ri(7, 1), call("rt_write_all"), mov_ri(7, 1), lea_rip(6, "rt_msg_nl"), call("rt_write_cstr"), jmp("rt_cd_loop"), label("rt_cd_done"), 'xa-rt-epi-onto').

%% Emit rt_alloc_slow's normal path: retry nursery bump after rt_gc, allocate >half-nursery objects directly in old space, and re-cap sandbox r13.
xa_rt_emit_alloc_slow_norm_onto(Acc) ->
    xa_asm(Acc, label("rt_as_normal"), mov_rgs(0, 32), shr_ri(0, 1), cmp_rr(7, 0), jcc("a", "rt_alloc_large"), fun xa_rt_emit_arena_grow_onto/1, label("rt_alloc_retry"), mov_rm(7, 5, -40), call("rt_gc"), mov_rm(7, 5, -40), mov_rr(0, 12), add_rr(0, 7), cmp_rr(0, 13), jcc("a", "rt_alloc_retry"), mov_rr(1, 12), mov_rr(12, 0), mov_rr(0, 1), jmp("rt_as_done"), label("rt_alloc_large"), mov_rm(7, 5, -40), mov_rgs(1, 56), add_rr(1, 7), mov_rgs(2, 48), cmp_rr(1, 2), jcc("be", "rt_al_bump"), call("rt_gc"), mov_rm(7, 5, -40), label("rt_al_bump"), mov_rgs(0, 56), mov_rr(1, 0), add_rr(1, 7), mov_gsr(56, 1), mov_rgs(2, 176), add_rr(2, 7), mov_gsr(176, 2), label("rt_as_done"), mov_rgs(1, 320), cmp_ri(1, 2), jcc("ne", "rt_as_epi"), label("rt_as_sb_cap"), mov_gsr(368, 13), mov_gsr(408, 12), mov_rr(1, 13), sub_rr(1, 12), mov_rgs(2, 336), cmp_rr(1, 2), jcc("be", "rt_as_epi"), mov_rr(13, 12), add_rr(13, 2), label("rt_as_epi"), 'xa-rt-epi-onto').

%% with-arena region growth: when the main-thread nursery is exhausted while a with-arena frame is open (outside the
%% sandbox), raise the young-space end TLS[24] and r13 by one nursery size (capped at rt_nur_rsv_end) and retry the
%% bump instead of collecting, so the scope's temporaries are never copied and its O(1) exit reset stays valid. Once
%% the reservation is used up this falls through to the normal GC; the outermost scope's reset or the next GC shrinks
%% the nursery back (xa-rt-emit-arena-exit-shrink-onto, xa-rt-emit-gc-nursery-shrink-onto).
xa_rt_emit_arena_grow_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 65496), cmp_ri(0, 0), jcc("e", "rt_alloc_retry"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_alloc_retry"), mov_rgs(0, 16), mov_rrip(1, "rt_nur_rsv_base"), cmp_rr(0, 1), jcc("ne", "rt_alloc_retry"), mov_rrip(1, "rt_nur_rsv_end"), mov_rgs(0, 24), cmp_rr(0, 1), jcc("ae", "rt_alloc_retry"), mov_rgs(2, 32), add_rr(0, 2), cmp_rr(0, 1), cmovcc("a", 0, 1), mov_gsr(24, 0), mov_rr(13, 0), mov_rm(7, 5, -40), mov_rr(0, 12), add_rr(0, 7), cmp_rr(0, 13), jcc("a", "rt_alloc_retry"), mov_rr(1, 12), mov_rr(12, 0), mov_rr(0, 1), jmp("rt_as_done")).

%% After a collection of the main-thread nursery (r14 = its base), drop any with-arena growth: young space ends again
%% at base + TLS[32] (r15 and TLS[24]); everything that lived in the grown part has just been promoted. Skipped while a
%% sandbox is active (TLS[320] = 2): its exit restores r13 from TLS[368], saved against the unshrunk TLS[24].
xa_rt_emit_gc_nursery_shrink_onto(Lbl, Acc) ->
    xa_asm(Acc, mov_rrip(0, "rt_nur_rsv_base"), cmp_rr(0, 14), jcc("ne", Lbl), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", Lbl), mov_rgs(15, 32), add_rr(15, 14), mov_gsr(24, 15), label(Lbl)).

%% Probe thread stack limit TLS[504] at the entry of rt_alloc_slow before opening a GC frame.
xa_rt_emit_alloc_slow_stkchk_onto(Acc) ->
    xa_asm(Acc, label("rt_alloc_slow"), mov_rgs(0, 504), cmp_ri(0, 0), jcc("e", "rt_as_stkok"), cmp_rr(4, 0), jcc("be", "rt_sb_stack_err"), label("rt_as_stkok")).

%% Emit rt_alloc_slow: enforce sandbox remaining memory budget (TLS[336]) before falling through to GC or large-object old-space allocation.
xa_rt_emit_alloc_slow_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_alloc_slow_stkchk_onto/1, xa_rt_pro_with(3, 16), mov_mr(5, -40, 7), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_as_normal"), cmp_ri(7, 0), jcc("l", "rt_sandbox_mem_err"), mov_rr(1, 12), mov_rgs(8, 408), sub_rr(1, 8), mov_rgs(2, 336), cmp_rr(1, 2), jcc("a", "rt_sandbox_mem_err"), sub_rr(2, 1), cmp_rr(7, 2), jcc("a", "rt_sandbox_mem_err"), sub_rr(2, 7), mov_gsr(336, 2), mov_rgs(13, 368), mov_rr(8, 13), sub_rr(8, 12), cmp_rr(7, 8), jcc("a", "rt_as_normal"), mov_rr(0, 12), add_rr(12, 7), jmp("rt_as_sb_cap"), fun xa_rt_emit_alloc_slow_norm_onto/1).

%% AUTHORITATIVE per-thread TLS (gs) layout. One mmap of xa-rt-tls-size bytes per thread (main, actor, pool worker via
%% rt_init_thread_tls; TCP accept/reader threads in xa_rt_actors map the same size), gs:0 = block base.
%%   [0..511]        fixed slots (heap/GC/sandbox/actor/io state; all 64 words are in use, plus the mv-root slots)
%%   [512..8703]     extra call arguments (max 1030 args)
%%   [8704..63391]   catch-return record table, 32-byte records (prev, rbp, rsp, handler); records are linked by prev, and
%%                   after the last record of this segment (63360) the next one goes to the overflow segment at 66624
%%                   (see below). gs:208 = innermost record, 0 = none. User catch-return / xa-try / xa-jit-sandbox
%%                   records stop at the end of this segment (1709 records, the documented limit: error "Catch-return nesting
%%                   depth exceeded"); task barriers (rt_call_clo_task) alone may continue into the overflow segment
%%   [63392..63399]  actor error hook (rt_actor_catch or 0)
%%   [63400..63407]  sandbox sort-keys function pointer (map-keys in a sandbox, installed by xa_init_program)
%%   [63408..63423]  reserved
%%   [63424..65471]  arena stack, 64 x 32 bytes
%%   [65472..65535]  sandbox stack limit (65472), arena/fd/sandbox fields 65480..65528
%%   [65536..66559]  error-message scratch buffer, 1024 bytes (xa-rt-ef-buf)
%%   [66560..66623]  error-message scratch words (xa-rt-ef-st/ld n = 0..7)
%%   [66624..69631]  catch-return overflow segment, 94 records (see above)
%%   [69632..69639]  jev_ht_ptr (raw mmap pointer for rt_jit_evacuate_val memo table, 0 when inactive)
%%   [69640..69647]  jev_ht_bytes (raw mmap byte size for jev_ht_ptr, 0 when inactive)
%%   [69648..69655]  jev_vals_vec (GC-rooted val vector for jev memo entries, 7=nil when inactive)
%%   [69656..73727]  reserved
%% The error scratch and the sort-keys pointer used to sit INSIDE the catch-return table (60416..61471, 61472), so a
%% catch-return nest deeper than ~1616 had its records overwritten by error-message bytes (segfault / jump to message
%% bytes). The sort-keys pointer now lives in the spare words of the actor-hook slot (inside the old 64 KiB core, which
%% keeps compiler-generated code that runs inside a stage-1 compiler built by the previous compiler valid), the error
%% scratch past the old block; the table keeps its documented maximum depth of 1709.
%% xa-rt-tls-size checks the ordering below whenever the runtime is emitted, so a future overlap fails the build.
%% Byte offset (65536) of the 1024-byte per-thread error-formatting scratch buffer in TLS.
xa_rt_tls_errbuf_off() ->
    65536.

%% Byte offset (66560) of the 8 error-formatting scratch qwords in TLS.
xa_rt_tls_efw_off() ->
    66560.

%% Byte offset (63400) of the sandbox map-keys sorter function pointer in TLS.
xa_rt_tls_sortkeys_off() ->
    63400.

%% Compile-time assertion proving all fixed, call-arg, catch-return, arena, scratch, overflow, and jev TLS regions are non-overlapping within 73728 bytes.
xa_rt_tls_layout_ok() ->
    (((512 + 8192) =< 8704) andalso ((8704 + (32 * 1709)) =< 63392) andalso ((63392 + 8) =< xa_rt_tls_sortkeys_off()) andalso ((xa_rt_tls_sortkeys_off() + 8) =< 63424) andalso ((63424 + (64 * 32)) =< 65472) andalso (65536 =< xa_rt_tls_errbuf_off()) andalso ((xa_rt_tls_errbuf_off() + 1024) =< xa_rt_tls_efw_off()) andalso ((xa_rt_tls_efw_off() + 64) =< 66624) andalso ((66624 + (32 * 94)) =< 69632) andalso ((69632 + 24) =< 73728)).

%% Return the verified per-thread TLS mmap size (73728 bytes), failing compilation if TLS regions overlap.
xa_rt_tls_size() ->
    case al_truthy(xa_rt_tls_layout_ok()) of
        true -> 73728;
        false -> error("Compiler error: TLS layout areas overlap")
    end.

%% Emit rt_fatal entry: clean up jev memo table and redirect to sandbox/try unwind (TLS[320]!=0) or actor crash hook (TLS[63392]!=0).
xa_rt_emit_fatal_entry_onto(Acc) ->
    xa_asm(Acc, label("rt_fatal"), call("rt_jev_memo_end"), mov_rgs(0, 320), cmp_ri(0, 0), jcc("ne", "rt_sb_unwind_cstr"), mov_rgs(0, 63392), cmp_ri(0, 0), jcc("ne", "rt_actor_catch")).

%% Emit rt_b_error entry: route user (error ...) calls to sandbox/try unwind or actor crash handler before normal stderr exit.
xa_rt_emit_error_entry_onto(Acc) ->
    xa_asm(Acc, label("rt_b_error"), mov_rgs(0, 320), cmp_ri(0, 0), jcc("ne", "rt_b_error_sb"), mov_rgs(0, 63392), cmp_ri(0, 0), jcc("e", "rt_b_error_normal"), call("rt_jev_memo_end"), jmp("rt_actor_catch"), label("rt_b_error_normal")).

%% Close any open file descriptor tracked in TLS[65520] during sandbox/try unwinding to prevent fd leaks.
xa_rt_emit_sb_close_fd_onto(Acc) ->
    xa_asm(Acc, mov_rgs(8, 65520), cmp_ri(8, 0), jcc("e", "rt_sbl_fd_ok"), push(7), mov_ri(9, 0), mov_gsr(65520, 9), sub_ri(8, 1), mov_rr(7, 8), mov_ri(0, 3), syscall(), pop(7), label("rt_sbl_fd_ok")).

%% Release a thread-pool level spinlock during unwind if its ownership bit is set in TLS[432].
xa_rt_emit_sbl_pool_bit_onto(Bit, NextLbl, Off, Acc) ->
    xa_asm(Acc, test_ri(8, Bit), jcc("e", NextLbl), lea_rip(9, "xa_bss_base"), add_ri(9, 46592), mov_ri(10, 0), mov_mr(9, Off, 10)).

%% Release all tracked runtime spinlocks (perm/sym/pool), clear depth/guard TLS fields, unmap scratch buffers, and close tracked fds on unwind.
xa_rt_emit_sb_unlock_locks_onto(Acc) ->
    xa_asm(Acc, mov_rgs(8, 432), cmp_ri(8, 0), jcc("e", "rt_sbl_clr"), test_ri(8, 1), jcc("e", "rt_sbl_chk2"), lea_rip(9, "rt_perm_lock"), mov_ri(10, 0), mov_mr(9, 0, 10), label("rt_sbl_chk2"), test_ri(8, 2), jcc("e", "rt_sbl_chk4"), lea_rip(9, "rt_sym_lock"), mov_ri(10, 0), mov_mr(9, 0, 10), label("rt_sbl_chk4"), xa_rt_emit_sbl_pool_bit_onto(4, "rt_sbl_chk8", 40), label("rt_sbl_chk8"), xa_rt_emit_sbl_pool_bit_onto(8, "rt_sbl_clr", 2176), label("rt_sbl_clr"), mov_ri(9, 0), mov_gsr(432, 9), mov_gsr(440, 9), mov_gsr(448, 9), mov_gsr(456, 9), mov_gsr(464, 9), mov_gsr(472, 9), mov_gsr(496, 9), mov_gsr(504, 9), mov_gsr(65512, 9), mov_gsr(65528, 9), fun xa_rt_emit_sb_clear_mv_onto/1, mov_rgs(8, 88), cmp_ri(8, 0), jcc("e", "rt_sbl_s2n_ok"), push(7), push(6), push(2), mov_rr(7, 8), mov_rgs(6, 312), mov_ri(9, 0), mov_gsr(88, 9), mov_gsr(312, 9), mov_ri(0, 11), syscall(), pop(2), pop(6), pop(7), label("rt_sbl_s2n_ok"), fun xa_rt_emit_sb_close_fd_onto/1).

%% Emit stack-overflow/cap/limit unwind stubs, rt_sandbox_tick (fuel decrement + stack probe), and rt_sb_chk_cap (capability bitmask check).
xa_rt_emit_sb_guards_onto(Acc) ->
    xa_asm(Acc, label("rt_sb_stack_err"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_sb_stack_err_sb"), lea_rip(7, "rt_msg_stack_overflow"), jmp("rt_fatal"), label("rt_sb_stack_err_sb"), lea_rip(7, "rt_msg_sb_stack"), jmp("rt_sb_unwind_cstr"), label("rt_sb_cap_err"), lea_rip(7, "rt_msg_sb_cap"), jmp("rt_sb_unwind_cstr"), label("rt_sb_bad_lim"), lea_rip(7, "rt_msg_sb_lim"), jmp("rt_sb_unwind_cstr"), label("rt_sandbox_tick"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_sbt_stk"), mov_rgs(0, 328), sub_ri(0, 1), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_sbt_stk"), mov_rgs(0, 504), cmp_ri(0, 0), jcc("e", "rt_sbt_ok"), cmp_rr(4, 0), jcc("be", "rt_sb_stack_err"), label("rt_sbt_ok"), ret(), label("rt_sb_chk_cap"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_sbcc_ok"), test_rr(1, 1), jcc("e", "rt_sb_cap_err"), mov_rgs(0, 496), and_rr(0, 1), cmp_rr(0, 1), jcc("ne", "rt_sb_cap_err"), label("rt_sbcc_ok"), ret(), fun xa_rt_emit_sb_parse_caps_onto/1).

%% Parse short capability token names (io=1, fs=6, net=16, jit=0) into sandbox capability bitmasks.
xa_rt_emit_sb_cap_tok_onto(Acc) ->
    xa_asm(Acc, label("rt_sb_parse_cap_tok"), cmp_ri(6, 2), jcc("ne", "rt_sbct_3"), movzx_rm8(0, 7, 0), movzx_rm8(1, 7, 1), cmp_ri(0, 105), jcc("ne", "rt_sbct_fs"), cmp_ri(1, 111), jcc("ne", "rt_sbct_0"), mov_ri(0, 1), ret(), label("rt_sbct_fs"), cmp_ri(0, 102), jcc("ne", "rt_sbct_0"), cmp_ri(1, 115), jcc("ne", "rt_sbct_0"), mov_ri(0, 6), ret(), label("rt_sbct_3"), cmp_ri(6, 3), jcc("ne", "rt_sbct_4"), movzx_rm8(0, 7, 0), movzx_rm8(1, 7, 1), movzx_rm8(2, 7, 2), cmp_ri(0, 110), jcc("ne", "rt_sbct_jit"), cmp_ri(1, 101), jcc("ne", "rt_sbct_0"), cmp_ri(2, 116), jcc("ne", "rt_sbct_0"), mov_ri(0, 16), ret(), label("rt_sbct_jit"), cmp_ri(0, 106), jcc("ne", "rt_sbct_0"), cmp_ri(1, 105), jcc("ne", "rt_sbct_0"), cmp_ri(2, 116), jcc("ne", "rt_sbct_0"), mov_ri(0, 0), ret(), fun xa_rt_emit_sb_cap_tok2_onto/1).

%% Parse 4..6-char capability token names (exec=8, fs-ro=2, fs-rw=6, actors=32) into sandbox capability bitmasks.
xa_rt_emit_sb_cap_tok2_onto(Acc) ->
    xa_asm(Acc, label("rt_sbct_4"), cmp_ri(6, 4), jcc("ne", "rt_sbct_5"), movzx_rm8(0, 7, 0), cmp_ri(0, 101), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 1), cmp_ri(0, 120), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 2), cmp_ri(0, 101), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 3), cmp_ri(0, 99), jcc("ne", "rt_sbct_0"), mov_ri(0, 8), ret(), label("rt_sbct_5"), cmp_ri(6, 5), jcc("ne", "rt_sbct_6"), movzx_rm8(0, 7, 0), cmp_ri(0, 102), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 1), cmp_ri(0, 115), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 2), cmp_ri(0, 45), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 3), cmp_ri(0, 114), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 4), cmp_ri(0, 111), jcc("ne", "rt_sbct_fsrw"), mov_ri(0, 2), ret(), label("rt_sbct_fsrw"), cmp_ri(0, 119), jcc("ne", "rt_sbct_0"), mov_ri(0, 6), ret(), label("rt_sbct_6"), cmp_ri(6, 6), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 0), cmp_ri(0, 97), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 1), cmp_ri(0, 99), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 2), cmp_ri(0, 116), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 3), cmp_ri(0, 111), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 4), cmp_ri(0, 114), jcc("ne", "rt_sbct_0"), movzx_rm8(0, 7, 5), cmp_ri(0, 115), jcc("ne", "rt_sbct_0"), mov_ri(0, 32), ret(), label("rt_sbct_0"), mov_ri(0, 0), ret()).

%% Recognize wildcard capability strings "*" and "all" as full mask 63.
xa_rt_emit_sb_is_all_onto(Acc) ->
    xa_asm(Acc, label("rt_sb_is_all_str"), mov_rm(8, 7, 6), cmp_ri(8, 1), jcc("ne", "rt_sbia_chk3"), movzx_rm8(0, 7, 14), cmp_ri(0, 42), jcc("ne", "rt_sbia_no"), mov_ri(0, 63), ret(), label("rt_sbia_chk3"), cmp_ri(8, 3), jcc("ne", "rt_sbia_no"), movzx_rm8(0, 7, 14), cmp_ri(0, 97), jcc("ne", "rt_sbia_no"), movzx_rm8(0, 7, 15), cmp_ri(0, 108), jcc("ne", "rt_sbia_no"), movzx_rm8(0, 7, 16), cmp_ri(0, 108), jcc("ne", "rt_sbia_no"), mov_ri(0, 63), ret(), label("rt_sbia_no"), mov_ri(0, 0), ret()).

%% Emit rt_sb_parse_cap_str (comma-separated string) and rt_sb_parse_caps (nil, string, symbol, or list -> bitmask).
xa_rt_emit_sb_parse_caps_onto(Acc) ->
    xa_asm(xa_rt_emit_sb_cap_tok_onto(Acc), fun xa_rt_emit_sb_is_all_onto/1, label("rt_sb_parse_cap_str"), mov_rm(8, 7, 6), lea_rm(9, 7, 14), mov_ri(10, 0), mov_ri(11, 0), label("rt_sbpcs_loop"), cmp_rr(10, 8), jcc("ae", "rt_sbpcs_done"), mov_rr(7, 9), add_rr(7, 10), mov_rr(6, 10), label("rt_sbpcs_scan"), cmp_rr(10, 8), jcc("ae", "rt_sbpcs_tok"), movzx_rx8(0, 9, 10), cmp_ri(0, 44), jcc("e", "rt_sbpcs_tok"), add_ri(10, 1), jmp("rt_sbpcs_scan"), label("rt_sbpcs_tok"), mov_rr(1, 10), sub_rr(1, 6), mov_rr(6, 1), call("rt_sb_parse_cap_tok"), or_rr(11, 0), cmp_rr(10, 8), jcc("ae", "rt_sbpcs_done"), add_ri(10, 1), jmp("rt_sbpcs_loop"), label("rt_sbpcs_done"), mov_rr(0, 11), ret(), label("rt_sb_parse_caps"), cmp_ri(7, 7), jcc("e", "rt_sbpc_zero"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("e", "rt_sbpc_sole_str"), cmp_ri(0, 3), jcc("ne", "rt_sbpc_lst"), mov_rm(7, 7, 5), label("rt_sbpc_sole_str"), call("rt_sb_is_all_str"), cmp_ri(0, 0), jcc("ne", "rt_sbpc_ret"), jmp("rt_sb_parse_cap_str"), label("rt_sbpc_ret"), ret(), label("rt_sbpc_lst"), cmp_ri(0, 1), jcc("ne", "rt_sbpc_zero"), mov_rm(8, 7, 15), cmp_ri(8, 7), jcc("ne", "rt_sbpc_lst_multi"), mov_rm(7, 7, 7), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("e", "rt_sbpc_lst1_str"), cmp_ri(0, 3), jcc("ne", "rt_sbpc_zero"), mov_rm(7, 7, 5), label("rt_sbpc_lst1_str"), call("rt_sb_is_all_str"), cmp_ri(0, 0), jcc("ne", "rt_sbpc_ret"), mov_rm(6, 7, 6), lea_rm(7, 7, 14), jmp("rt_sb_parse_cap_tok"), label("rt_sbpc_lst_multi"), push(5), mov_rr(5, 4), push(3), push(14), mov_rr(3, 7), mov_ri(14, 0), label("rt_sbpc_lloop"), mov_rr(0, 3), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_sbpc_ldone"), mov_rm(7, 3, 7), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("e", "rt_sbpc_lstr"), cmp_ri(0, 3), jcc("ne", "rt_sbpc_lnext"), mov_rm(7, 7, 5), label("rt_sbpc_lstr"), mov_rm(6, 7, 6), lea_rm(7, 7, 14), call("rt_sb_parse_cap_tok"), or_rr(14, 0), label("rt_sbpc_lnext"), mov_rm(3, 3, 15), jmp("rt_sbpc_lloop"), label("rt_sbpc_ldone"), mov_rr(0, 14), pop(14), pop(3), mov_rr(4, 5), pop(5), ret(), label("rt_sbpc_zero"), mov_ri(0, 0), ret()).

%% Emit rt_sandbox_fuel_err, rt_sandbox_mem_err, rt_b_error_sb, and rt_sb_unwind_common (restore frame/regs/locks/arenas, format error, longjmp).
xa_rt_emit_sandbox_unwind_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_sb_guards_onto/1, label("rt_sandbox_fuel_err"), lea_rip(7, "rt_msg_sb_fuel"), jmp("rt_sb_unwind_cstr"), label("rt_sandbox_mem_err"), mov_ri(0, 1), mov_gsr(424, 0), lea_rip(7, "rt_msg_sb_mem"), jmp("rt_sb_unwind_cstr"), label("rt_sb_unwind_cstr"), mov_ri(6, 0), jmp("rt_sb_unwind_common"), label("rt_b_error_sb"), cmp_ri(7, 0), jcc("g", "rt_bersb_arg"), lea_rip(7, "rt_msg_sb_err"), jmp("rt_sb_unwind_cstr"), label("rt_bersb_arg"), mov_rm(7, 6, 0), mov_ri(6, 1), label("rt_sb_unwind_common"), call("rt_jev_memo_end"), mov_gsr(416, 12), mov_rgs(0, 320), mov_rr(2, 0), mov_ri(1, 0), mov_gsr(320, 1), mov_gsr(200, 1), mov_gsr(xa_rt_tls_sortkeys_off(), 1), cmp_ri(0, 2), jcc("ne", "rt_sbu_r13ok"), mov_rgs(13, 368), label("rt_sbu_r13ok"), fun xa_rt_emit_sb_unlock_locks_onto/1, mov_rgs(5, 344), mov_rgs(4, 352), fun xa_rt_emit_sb_unw_pick_stk_onto/1, mov_rm(3, 5, -16), mov_rm(14, 5, -24), mov_rm(15, 5, -32), fun xa_rt_emit_sb_unwind_arena_onto/1, cmp_ri(6, 0), jcc("ne", "rt_bersb_fmt"), call("rt_str_from_cstr"), jmp("rt_sb_do_longjmp"), label("rt_bersb_fmt"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("e", "rt_bersb_isstr"), cmp_ri(2, 2), jcc("ne", "rt_bersb_dofmt"), cmp_ri(0, 0), jcc("e", "rt_bersb_dofmt"), cmp_ri(0, 3), jcc("e", "rt_bersb_dofmt"), cmp_ri(0, 7), jcc("e", "rt_bersb_dofmt"), lea_rip(7, "rt_msg_sb_err"), call("rt_str_from_cstr"), jmp("rt_sb_do_longjmp"), label("rt_bersb_dofmt"), call("rt_b_format_sexp"), jmp("rt_sb_do_longjmp"), label("rt_bersb_isstr"), mov_rr(0, 7), label("rt_sb_do_longjmp"), mov_rgs(4, 352), mov_rgs(11, 360), jmp_r(11)).

%% Verify a sandbox limit argument is a fixnum (else rt_ux_notnum) and untag it.
xa_rt_emit_sb_chkfix_sar_onto(Acc) ->
    xa_asm(Acc, test_ri(0, 7), jcc("ne", "rt_ux_notnum"), sar_ri(0, 3)).

%% Zero the sandbox execution-phase flag ([rbp-224]) and stats-captured flag ([rbp-280]) on sandbox entry.
xa_rt_emit_sb_init_modes_onto(Acc) ->
    Buf = xa_asm(Acc, mov_mr(5, -224, 0)),
    xa_asm(Buf, mov_mr(5, -280, 0)).

%% Snapshot sandbox telemetry stats once on normal completion and mark [rbp-280] captured.
xa_rt_emit_sb_set_captured_onto(Acc) ->
    xa_asm(Acc, call("rt_sb_capture_stats"), mov_ri(0, 1), mov_mr(5, -280, 0)).

%% Capture sandbox telemetry stats on unwind only if not already captured before post-run evacuation.
xa_rt_emit_sb_catch_stats_chk_onto(Acc) ->
    xa_asm(Acc, mov_rm(0, 5, -280), cmp_ri(0, 0), jcc("ne", "rt_sb_catch_nostats"), call("rt_sb_capture_stats")).

%% Execute clock_gettime(CLOCK_MONOTONIC) for sandbox timing, returning 0 on kernel error.
xa_rt_emit_sb_now_chk_onto(Acc) ->
    xa_asm(Acc, syscall(), cmp_ri(0, 0), jcc("ge", "rt_sbnn_ok"), mov_ri(0, 0), ret(), label("rt_sbnn_ok")).

%% Save caller TLS[480..488] and mirror outer JIT globals there so GC preserves them while sandbox installs its own JIT globals.
xa_rt_emit_sb_mirror480_onto(Acc) ->
    xa_asm(Acc, mov_rgs(9, 480), mov_mr(5, -288, 9), mov_rgs(8, 488), mov_mr(5, -296, 8), cmp_ri(9, 0), jcc("ne", "rt_sb_keep480"), mov_rm(8, 5, -168), mov_gsr(480, 8), mov_rm(8, 5, -176), mov_gsr(488, 8), label("rt_sb_keep480")).

%% Tighten active stack limit TLS[504] to max(rsp - 1 MiB, thread floor TLS[65504], existing TLS[504]) for bounded recursion.
xa_rt_emit_clamp_floor_onto(Pfx, Acc) ->
    Lnbor = (Pfx ++ "_nbor"),
    Lno65504 = (Pfx ++ "_no65504"),
    Lno504 = (Pfx ++ "_no504"),
    xa_asm(Acc, mov_rr(0, 4), sub_ri(0, 1048576), jcc("ae", Lnbor), mov_ri(0, 0), label(Lnbor), mov_rgs(1, 65504), cmp_ri(1, 0), jcc("e", Lno65504), cmp_rr(0, 1), jcc("ae", Lno65504), mov_rr(0, 1), label(Lno65504), mov_rgs(1, 504), cmp_ri(1, 0), jcc("e", Lno504), cmp_rr(0, 1), jcc("ae", Lno504), mov_rr(0, 1), label(Lno504), mov_gsr(504, 0)).

%% Save caller JIT chain, stack limit, arena depth, and actor receive stash across a sandbox invocation.
xa_rt_emit_sb_save400_onto(Acc) ->
    xa_asm(Acc, mov_rgs(8, 400), mov_mr(5, -304, 8), mov_rgs(8, 504), mov_mr(5, -312, 8), mov_rgs(8, 65496), mov_mr(5, -320, 8), mov_rgs(8, 65480), mov_mr(5, -96, 8), mov_ri(8, 7), mov_gsr(65480, 8)).

%% Restore the caller's saved actor receive stash into TLS[65480] after leaving a sandbox.
xa_rt_emit_sb_rst_stash_onto(Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -96), mov_gsr(65480, 8), mov_ri(8, 7), mov_mr(5, -96, 8)).

%% Link the sandbox's newly mapped 32 MiB JIT arena onto TLS[400] so GC scans and unwinds track it.
xa_rt_emit_sb_link400_onto(Acc) ->
    xa_asm(Acc, mov_mr(5, -136, 0), mov_ri(8, 0), mov_mr(0, 33554408, 8), mov_mr(0, 33554416, 8), mov_rm(8, 5, -304), mov_mr(0, 33554424, 8), mov_gsr(400, 0)).

%% Parse capability bitmask into TLS[496], activate the dedicated sandbox stack limit TLS[65472]->TLS[504], and arm mode 2.
xa_rt_emit_sb_enter_guards_onto(Acc) ->
    xa_asm(Acc, mov_rm(7, 5, -64), call("rt_sb_parse_caps"), mov_gsr(496, 0), mov_rgs(0, 65472), mov_gsr(504, 0), mov_ri(0, 2)).

%% Clear sandbox capability mask TLS[496], restore host stack limit TLS[504], and downgrade TLS[320] to mode 1 during evacuation.
xa_rt_emit_sb_exit_guards_onto(Acc) ->
    xa_asm(Acc, mov_ri(1, 0), mov_gsr(496, 1), mov_rm(1, 5, -312), mov_gsr(504, 1), mov_ri(1, 1)).

%% Restore the caller's prior JIT arena chain head (TLS[400]) and stack floor (TLS[504]).
xa_rt_emit_sb_rst400_onto(Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -304), mov_gsr(400, 8), mov_rm(8, 5, -312), mov_gsr(504, 8)).

%% Restore the caller's saved secondary JIT globals root range in TLS[480..488].
xa_rt_emit_sb_rst480_onto(Acc) ->
    xa_asm(Acc, mov_rm(9, 5, -288), mov_gsr(480, 9), mov_rm(9, 5, -296), mov_gsr(488, 9)).

%% Validate and clamp sandbox memory (<=64 MiB), fuel (<=1e9), and NUL-free target function name string.
xa_rt_emit_sb_validate_args_onto(Acc) ->
    xa_asm(Acc, mov_rm(0, 5, -120), fun xa_rt_emit_sb_chkfix_sar_onto/1, cmp_ri(0, 0), jcc("le", "rt_sb_bad_lim"), mov_ri(1, 67108864), cmp_rr(0, 1), jcc("le", "rt_sb_mb_ok"), mov_rr(0, 1), label("rt_sb_mb_ok"), mov_mr(5, -120, 0), mov_rm(0, 5, -128), fun xa_rt_emit_sb_chkfix_sar_onto/1, cmp_ri(0, 0), jcc("le", "rt_sb_bad_lim"), mov_ri(1, 1000000000), cmp_rr(0, 1), jcc("le", "rt_sb_ms_ok"), mov_rr(0, 1), label("rt_sb_ms_ok"), mov_mr(5, -128, 0), mov_rm(7, 5, -48), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_sb_fn_notstr"), call("rt_check_no_nul")).

%% Emit rt_b_xa_jit_sandbox / rt_b_xa_jit_sandbox_stats entry: reject nesting, save host state, arm mode-1 catch frame, validate limits, map 32 MiB JIT arena.
xa_rt_emit_sandbox_part1_onto(Acc) ->
    xa_asm(Acc, label("rt_b_xa_jit_sandbox"), mov_ri(10, 0), jmp("rt_sb_common"), label("rt_b_xa_jit_sandbox_stats"), mov_ri(10, 1), label("rt_sb_common"), cmp_ri(7, 6), jcc("ne", "rt_sb_bad_arity"), mov_rgs(0, 320), cmp_ri(0, 0), jcc("ne", "rt_sb_nested_sb_err"), xa_rt_pro_with(13, 208), mov_mr(5, -216, 10), mov_ri(0, 0), mov_ripr("rt_flag_pure_binary", 0), fun xa_rt_emit_sb_init_modes_onto/1, mov_gsr(424, 0), mov_gsr(65528, 0), mov_gsr(416, 12), mov_rm(0, 6, 0), mov_mr(5, -40, 0), mov_rm(0, 6, 8), mov_mr(5, -48, 0), mov_rm(0, 6, 16), mov_mr(5, -56, 0), mov_rm(0, 6, 24), mov_mr(5, -64, 0), mov_rm(0, 6, 32), mov_mr(5, -120, 0), mov_rm(0, 6, 40), mov_mr(5, -128, 0), mov_rm(0, 5, -216), cmp_ri(0, 0), jcc("e", "rt_sb_t0_compile_skip"), call("rt_sb_now_ns"), mov_mr(5, -232, 0), label("rt_sb_t0_compile_skip"), mov_rgs(8, 280), mov_mr(5, -168, 8), mov_rgs(8, 288), mov_mr(5, -176, 8), fun xa_rt_emit_sb_mirror480_onto/1, mov_rgs(8, 296), mov_mr(5, -184, 8), mov_rgs(8, 304), mov_mr(5, -192, 8), mov_rgs(8, 208), mov_mr(5, -200, 8), mov_rgs(8, 224), mov_mr(5, -208, 8), mov_ri(0, 0), mov_mr(5, -136, 0), fun xa_rt_emit_sb_save400_onto/1, fun xa_rt_emit_sb_clear_mv_onto/1, mov_gsr(344, 5), mov_gsr(352, 4), lea_rip(0, "rt_sb_catch"), mov_gsr(360, 0), mov_gsr(376, 3), mov_gsr(384, 14), mov_gsr(392, 15), xa_rt_emit_clamp_floor_onto("rt_sbcf"), mov_ri(0, 1), mov_gsr(320, 0), fun xa_rt_emit_sb_validate_args_onto/1, mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 33554432), mov_ri(2, 3), mov_ri(10, 98), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_rc_jit_oom"), mov_ri(1, 2147483648), cmp_rr(0, 1), jcc("ae", "rt_rc_jit_unmap_oom"), fun xa_rt_emit_sb_link400_onto/1, fun xa_rt_emit_sb_stack_setup_onto/1).

%% Compile sandboxed forms via xa-jit-compile-sandbox, unpack W^X pages, push catch-return barrier, cap r13/fuel/caps, and enter mode 2.
xa_rt_emit_sandbox_part2_onto(Acc) ->
    xa_asm(Acc, call("rt_build_jit_symalist"), mov_mr(5, -72, 0), mov_rm(7, 5, -64), mov_ri(6, 7), call("rt_b_cons"), mov_mr(5, -80, 0), mov_rm(7, 5, -136), shl_ri(7, 3), mov_rm(6, 5, -80), call("rt_b_cons"), mov_mr(5, -80, 0), mov_rm(7, 5, -72), mov_rm(6, 5, -80), call("rt_b_cons"), mov_mr(5, -80, 0), mov_rm(7, 5, -40), mov_rm(6, 5, -80), call("rt_b_cons"), mov_mr(5, -80, 0), mov_ri(0, 7), mov_mr(5, -72, 0), lea_rip(7, "xa_exports_table"), lea_rip(6, "rt_name_jit_sb"), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_err_nojit"), mov_rr(7, 0), mov_rm(6, 5, -80), call("rt_apply_list"), mov_mr(5, -80, 0), mov_rr(11, 0), mov_rm(0, 11, 7), sar_ri(0, 3), cmp_ri(0, 33554408), jcc("a", "rt_rc_jit_oom"), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), mov_mr(5, -144, 0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), mov_mr(5, -152, 0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), mov_mr(5, -160, 0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), push(0), mov_rm(11, 11, 15), mov_rm(0, 11, 7), sar_ri(0, 3), push(0), mov_rm(11, 11, 15), mov_rm(6, 11, 7), mov_rm(7, 5, -136), fun xa_rt_emit_unpack_jit32_onto/1, mov_ri(0, 10), mov_rm(7, 5, -136), mov_rm(6, 5, -144), mov_ri(2, 5), syscall(), cmp_ri(0, 0), jcc("l", "rt_rc_jit_oom"), pop(1), pop(0), mov_gsr(280, 0), mov_gsr(288, 1), xa_rt_emit_jit_store_arena_g_onto(-136), mov_rm(0, 5, -160), mov_gsr(296, 0), mov_rm(11, 5, -152), mov_gsr(304, 11), mov_ri(0, 7), mov_mr(5, -80, 0), call("rt_catch_barrier"), mov_rm(0, 5, -128), mov_gsr(328, 0), mov_rm(0, 5, -120), mov_gsr(336, 0), mov_gsr(368, 13), mov_gsr(408, 12), mov_rr(1, 13), sub_rr(1, 12), cmp_rr(1, 0), jcc("be", "rt_sb_cap_ok"), mov_rr(13, 12), add_rr(13, 0), label("rt_sb_cap_ok"), mov_ri(0, 1), mov_mr(5, -224, 0), mov_rm(0, 5, -216), cmp_ri(0, 0), jcc("e", "rt_sb_t0_exec_skip"), call("rt_sb_now_ns"), mov_mr(5, -232, 0), label("rt_sb_t0_exec_skip"), fun xa_rt_emit_sb_clear_mv_onto/1, fun xa_rt_emit_sb_enter_guards_onto/1, mov_gsr(320, 0), fun xa_rt_emit_sandbox_part3_onto/1).

%% Invoke sandboxed export, release sandbox stack/arenas, capture stats, evacuate return value under caps, unmap JIT arena, and build #(ok val ...).
xa_rt_emit_sandbox_part3_onto(Acc) ->
    xa_asm(Acc, mov_rm(6, 5, -48), lea_rm(6, 6, 14), mov_rm(7, 5, -160), call("rt_find_export"), cmp_ri(0, 0), jcc("e", "rt_rc_notfound"), mov_rm(11, 5, -152), mov_mr(5, -152, 0), call_r(11), mov_rm(7, 5, -152), mov_rm(6, 5, -56), call("rt_apply_list"), mov_gsr(416, 12), fun xa_rt_emit_sb_exit_guards_onto/1, mov_gsr(320, 1), mov_rgs(13, 368), mov_mr(5, -80, 0), fun xa_rt_emit_sb_clear_mv_onto/1, fun xa_rt_emit_sb_norm_rel_onto/1, mov_rm(0, 5, -216), cmp_ri(0, 0), jcc("e", "rt_sb_norm_nostats"), fun xa_rt_emit_sb_set_captured_onto/1, label("rt_sb_norm_nostats"), mov_rm(7, 5, -80), mov_rm(6, 5, -136), mov_rr(2, 6), add_ri(2, 33554432), fun xa_rt_emit_jev_call_capped_onto/1, mov_mr(5, -80, 0), mov_rm(8, 5, -168), mov_gsr(280, 8), mov_rm(8, 5, -176), mov_gsr(288, 8), mov_rm(8, 5, -184), mov_gsr(296, 8), mov_rm(8, 5, -192), mov_gsr(304, 8), mov_rm(8, 5, -200), mov_gsr(208, 8), mov_rm(8, 5, -208), fun xa_rt_emit_sb_rst480_onto/1, mov_gsr(224, 8), mov_ri(8, 0), mov_gsr(320, 8), mov_gsr(200, 8), mov_ri(0, 11), mov_rm(7, 5, -136), mov_ri(6, 33554432), syscall(), mov_ri(0, 0), fun xa_rt_emit_sb_rst400_onto/1, mov_mr(5, -136, 0), lea_rip(7, "rt_sym_ok_cstr"), mov_ri(6, 2), call("rt_intern_buf"), mov_mr(5, -88, 0), jmp("rt_sb_mk_vec_ret"), fun xa_rt_emit_sandbox_catch_onto/1).

%% Loop header in rt_sb_catch walking every JIT arena pushed since sandbox entry for evacuation and munmap.
xa_rt_emit_sb_catch_jstart_onto(Acc) ->
    xa_asm(Acc, label("rt_sb_catch_jloop"), mov_rgs(8, 400), cmp_ri(8, 0), jcc("e", "rt_sb_catch_nojit"), mov_rm(9, 5, -304), cmp_rr(8, 9), jcc("e", "rt_sb_catch_nojit")).

%% Unmap a popped 32 MiB JIT arena during sandbox error cleanup and continue draining the arena chain.
xa_rt_emit_sb_catch_munmap_jmp_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, 11), mov_ri(6, 33554432), syscall(), jmp("rt_sb_catch_jloop")).

%% Emit rt_sb_catch (unwind arenas/stack/JIT maps, restore host TLS) and result vector builders (#(ok/err val) or 5-tuple stats vector).
xa_rt_emit_sandbox_catch_onto(Acc) ->
    xa_asm(Acc, label("rt_sb_catch"), mov_rm(3, 5, -16), mov_rm(14, 5, -24), mov_rm(15, 5, -32), mov_mr(5, -80, 0), fun xa_rt_emit_sb_clear_mv_onto/1, mov_ri(8, 0), mov_gsr(65528, 8), fun xa_rt_emit_sb_rst_stash_onto/1, mov_ri(0, 7), mov_mr(5, -72, 0), call("rt_sb_stk_release"), fun xa_rt_emit_sb_catch_arena_onto/1, mov_rm(0, 5, -216), cmp_ri(0, 0), jcc("e", "rt_sb_catch_nostats"), fun xa_rt_emit_sb_catch_stats_chk_onto/1, label("rt_sb_catch_nostats"), fun xa_rt_emit_sb_catch_jstart_onto/1, cmp_ri(8, 0), jcc("e", "rt_sb_catch_nojit"), mov_rm(7, 5, -80), mov_rr(6, 8), mov_rr(2, 8), add_ri(2, 33554432), fun xa_rt_emit_jev_call_reset_onto/1, mov_mr(5, -80, 0), mov_rgs(7, 400), mov_rm(9, 7, 33554424), mov_gsr(400, 9), fun xa_rt_emit_sb_catch_munmap_jmp_onto/1, label("rt_sb_catch_nojit"), mov_ri(0, 0), fun xa_rt_emit_sb_rst400_onto/1, mov_mr(5, -136, 0), mov_rm(8, 5, -168), mov_gsr(280, 8), mov_rm(8, 5, -176), mov_gsr(288, 8), mov_rm(8, 5, -184), mov_gsr(296, 8), mov_rm(8, 5, -192), mov_gsr(304, 8), mov_rm(8, 5, -200), mov_gsr(208, 8), mov_rm(8, 5, -208), fun xa_rt_emit_sb_rst480_onto/1, mov_gsr(224, 8), mov_ri(8, 0), mov_gsr(200, 8), lea_rip(7, "rt_sym_err_cstr"), mov_ri(6, 3), call("rt_intern_buf"), mov_mr(5, -88, 0), label("rt_sb_mk_vec_ret"), mov_rm(0, 5, -216), cmp_ri(0, 0), jcc("ne", "rt_sb_mk_vec_5"), mov_ri(7, 32), call("rt_alloc"), mov_ri(2, 8296), mov_mr(0, 0, 2), mov_ri(1, 2), mov_mr(0, 8, 1), mov_rm(8, 5, -88), mov_mr(0, 16, 8), mov_rm(9, 5, -80), mov_mr(0, 24, 9), mov_rr(7, 0), call("rt_vec_rem_chk"), 'xa-rt-epi-onto', label("rt_sb_mk_vec_5"), mov_rm(7, 5, -240), call("rt_i64_to_val"), mov_mr(5, -96, 0), mov_rm(7, 5, -248), call("rt_i64_to_val"), mov_mr(5, -104, 0), mov_rm(7, 5, -256), call("rt_i64_to_val"), mov_mr(5, -112, 0), mov_ri(7, 56), call("rt_alloc"), mov_ri(2, 14440), mov_mr(0, 0, 2), mov_ri(1, 5), mov_mr(0, 8, 1), mov_rm(8, 5, -88), mov_mr(0, 16, 8), mov_rm(8, 5, -80), mov_mr(0, 24, 8), mov_rm(8, 5, -96), mov_mr(0, 32, 8), mov_rm(8, 5, -104), mov_mr(0, 40, 8), mov_rm(8, 5, -112), mov_mr(0, 48, 8), mov_rr(7, 0), call("rt_vec_rem_chk"), 'xa-rt-epi-onto', label("rt_sb_bad_arity"), lea_rip(7, "rt_msg_sb_arity"), jmp("rt_fatal"), label("rt_sb_nested_err"), lea_rip(7, "rt_msg_sb_err"), jmp("rt_fatal"), label("rt_sb_fn_notstr"), lea_rip(7, "rt_msg_not_str"), jmp("rt_fatal"), fun xa_rt_emit_sandbox_stats_helpers_onto/1).

%% Emit rt_sb_now_ns (CLOCK_MONOTONIC ns) and rt_sb_capture_stats (elapsed ns, fuel consumed, memory bytes used).
xa_rt_emit_sandbox_stats_helpers_onto(Acc) ->
    xa_asm(Acc, label("rt_sb_now_ns"), mov_ri(7, 1), lea_rm(6, 5, -272), mov_ri(0, 228), fun xa_rt_emit_sb_now_chk_onto/1, mov_rm(0, 5, -272), mov_ri(1, 1000000000), imul_rr(0, 1), mov_rm(2, 5, -264), add_rr(0, 2), ret(), label("rt_sb_capture_stats"), call("rt_sb_now_ns"), mov_rm(1, 5, -232), sub_rr(0, 1), cmp_ri(0, 0), jcc("ge", "rt_sbcs_ns_ok"), mov_ri(0, 0), label("rt_sbcs_ns_ok"), mov_mr(5, -256, 0), mov_rm(0, 5, -224), cmp_ri(0, 0), jcc("ne", "rt_sbcs_exec"), mov_mr(5, -240, 0), mov_mr(5, -248, 0), ret(), label("rt_sbcs_exec"), mov_rm(0, 5, -128), mov_rgs(1, 328), sub_rr(0, 1), cmp_ri(0, 0), jcc("ge", "rt_sbcs_st_ok"), mov_ri(0, 0), label("rt_sbcs_st_ok"), mov_mr(5, -240, 0), mov_rm(2, 5, -120), mov_rgs(1, 424), cmp_ri(1, 0), jcc("e", "rt_sbcs_mem_calc"), mov_rr(0, 2), jmp("rt_sbcs_mem_st"), label("rt_sbcs_mem_calc"), mov_rgs(0, 416), mov_rgs(1, 408), sub_rr(0, 1), mov_rgs(1, 336), sub_rr(1, 0), mov_rr(0, 2), sub_rr(0, 1), cmp_ri(0, 0), jcc("ge", "rt_sbcs_mem_hi"), mov_ri(0, 0), label("rt_sbcs_mem_hi"), cmp_rr(0, 2), jcc("le", "rt_sbcs_mem_st"), mov_rr(0, 2), label("rt_sbcs_mem_st"), mov_mr(5, -248, 0), ret()).

%% Save caller JIT globals/exports/chain before entering xa-try (live actor receive stash TLS[65480] is preserved/evacuated on unwind).
xa_rt_emit_try_save_jit_onto(Acc) ->
    xa_asm(Acc, mov_rgs(8, 280), mov_mr(5, -64, 8), mov_rgs(8, 288), mov_mr(5, -72, 8), mov_rgs(8, 296), mov_mr(5, -80, 8), mov_rgs(8, 304), mov_mr(5, -88, 8), mov_rgs(8, 480), mov_mr(5, -120, 8), mov_rgs(8, 488), mov_mr(5, -128, 8), mov_rgs(8, 400), mov_mr(5, -112, 8)).

%% Restore caller JIT pointers and evacuate/unmap any 32 MiB JIT arenas abandoned by an error inside xa-try.
xa_rt_emit_try_catch_jit_onto(Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -64), mov_gsr(280, 8), mov_rm(8, 5, -72), mov_gsr(288, 8), mov_rm(8, 5, -80), mov_gsr(296, 8), mov_rm(8, 5, -88), mov_gsr(304, 8), mov_rm(8, 5, -120), mov_gsr(480, 8), mov_rm(8, 5, -128), mov_gsr(488, 8), label("rt_try_jit_loop"), mov_rgs(8, 400), cmp_ri(8, 0), jcc("e", "rt_try_nojit"), mov_rm(9, 5, -112), cmp_rr(8, 9), jcc("e", "rt_try_nojit"), mov_rgs(7, 65480), cmp_ri(7, 7), jcc("e", "rt_try_jit_st_ok"), mov_rr(6, 8), mov_rr(2, 8), add_ri(2, 33554432), fun xa_rt_emit_jev_call_reset_onto/1, mov_gsr(65480, 0), label("rt_try_jit_st_ok"), mov_rgs(8, 400), mov_rm(7, 5, -40), mov_rr(6, 8), mov_rr(2, 8), add_ri(2, 33554432), fun xa_rt_emit_jev_call_reset_onto/1, mov_mr(5, -40, 0), mov_rgs(7, 400), mov_rm(9, 7, 33554424), mov_gsr(400, 9), mov_ri(0, 11), mov_ri(6, 33554432), syscall(), jmp("rt_try_jit_loop"), label("rt_try_nojit"), mov_rm(8, 5, -112), mov_gsr(400, 8)).

%% Emit rt_catch_barrier / rt_catch_barrier_task (isolate return-val frames) and rt_b_xa_try (mode-3 error trap returning #(ok v) or #(err msg)).
xa_rt_emit_xa_try_onto(Acc) ->
    xa_asm(Acc, label("rt_catch_barrier"), push(3), mov_ri(3, 63392), jmp("rt_cbar_body"), label("rt_catch_barrier_task"), push(3), mov_ri(3, 69632), label("rt_cbar_body"), push(0), push(1), push(2), mov_rgs(1, 208), cmp_ri(1, 0), jcc("e", "rt_cbar_zero"), lea_rm(2, 1, 32), mov_rgs(0, 0), add_ri(0, 63392), cmp_rr(2, 0), jcc("ne", "rt_cbar_nj"), cmp_ri(3, 63392), jcc("e", "rt_err_catch_depth"), mov_rgs(2, 0), add_ri(2, 66624), jmp("rt_cbar_push"), label("rt_cbar_nj"), mov_rgs(0, 0), add_rr(0, 3), cmp_rr(2, 0), jcc("ae", "rt_err_catch_depth"), jmp("rt_cbar_push"), label("rt_cbar_zero"), mov_rgs(2, 0), add_ri(2, 8704), label("rt_cbar_push"), mov_mr(2, 0, 1), mov_mr(2, 8, 5), mov_mr(2, 16, 4), lea_rip(0, "rt_bad_ret"), mov_mr(2, 24, 0), mov_gsr(208, 2), pop(2), pop(1), pop(0), pop(3), ret(), label("rt_b_xa_try"), mov_rgs(0, 320), cmp_ri(0, 0), jcc("e", "rt_try_mode_ok"), cmp_ri(0, 3), jcc("ne", "rt_sb_nested_try_err"), label("rt_try_mode_ok"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_try_notfn"), mov_rgs(0, 504), cmp_rr(4, 0), jcc("be", "rt_sb_stack_err"), xa_rt_pro_with(6, 168), mov_mr(5, -40, 7), fun xa_rt_emit_try_save_jit_onto/1, mov_rgs(8, 208), mov_mr(5, -96, 8), mov_rgs(8, 224), mov_mr(5, -104, 8), mov_rgs(8, 504), mov_mr(5, -136, 8), mov_rgs(8, 320), mov_mr(5, -144, 8), mov_rgs(8, 344), mov_mr(5, -152, 8), mov_rgs(8, 352), mov_mr(5, -160, 8), mov_rgs(8, 360), mov_mr(5, -168, 8), mov_rgs(8, 376), mov_mr(5, -176, 8), mov_rgs(8, 384), mov_mr(5, -184, 8), mov_rgs(8, 392), mov_mr(5, -192, 8), mov_rgs(8, 496), mov_mr(5, -200, 8), mov_rgs(8, xa_rt_tls_sortkeys_off()), mov_mr(5, -208, 8), mov_rgs(8, 65528), mov_mr(5, -216, 8), call("rt_catch_barrier"), mov_gsr(344, 5), mov_gsr(352, 4), lea_rip(0, "rt_try_catch"), mov_gsr(360, 0), mov_gsr(376, 3), mov_gsr(384, 14), mov_gsr(392, 15), xa_rt_emit_clamp_floor_onto("rt_tryf"), mov_ri(0, 3), mov_gsr(320, 0), mov_rm(7, 5, -40), mov_ri(6, 0), mov_rr(2, 4), call("rt_call_clo"), mov_rm(8, 5, -144), mov_gsr(320, 8), mov_rm(8, 5, -152), mov_gsr(344, 8), mov_rm(8, 5, -160), mov_gsr(352, 8), mov_rm(8, 5, -168), mov_gsr(360, 8), mov_rm(8, 5, -176), mov_gsr(376, 8), mov_rm(8, 5, -184), mov_gsr(384, 8), mov_rm(8, 5, -192), mov_gsr(392, 8), mov_rm(8, 5, -200), mov_gsr(496, 8), mov_rm(8, 5, -208), mov_gsr(xa_rt_tls_sortkeys_off(), 8), mov_rm(8, 5, -216), mov_gsr(65528, 8), mov_ri(8, 0), mov_gsr(200, 8), mov_rm(8, 5, -136), mov_gsr(504, 8), mov_rm(8, 5, -96), mov_gsr(208, 8), mov_rm(8, 5, -104), mov_gsr(224, 8), mov_mr(5, -40, 0), lea_rip(7, "rt_sym_ok_cstr"), mov_ri(6, 2), call("rt_intern_buf"), mov_mr(5, -48, 0), jmp("rt_try_mkvec"), label("rt_try_catch"), mov_mr(5, -40, 0), mov_rm(8, 5, -144), mov_gsr(320, 8), mov_rm(8, 5, -152), mov_gsr(344, 8), mov_rm(8, 5, -160), mov_gsr(352, 8), mov_rm(8, 5, -168), mov_gsr(360, 8), mov_rm(8, 5, -176), mov_gsr(376, 8), mov_rm(8, 5, -184), mov_gsr(384, 8), mov_rm(8, 5, -192), mov_gsr(392, 8), mov_rm(8, 5, -200), mov_gsr(496, 8), mov_rm(8, 5, -208), mov_gsr(xa_rt_tls_sortkeys_off(), 8), mov_rm(8, 5, -216), mov_gsr(65528, 8), mov_ri(8, 0), mov_gsr(200, 8), mov_rm(8, 5, -96), mov_gsr(208, 8), mov_rm(8, 5, -104), mov_gsr(224, 8), mov_rm(8, 5, -136), mov_gsr(504, 8), fun xa_rt_emit_try_catch_jit_onto/1, lea_rip(7, "rt_sym_err_cstr"), mov_ri(6, 3), call("rt_intern_buf"), mov_mr(5, -48, 0), label("rt_try_mkvec"), mov_ri(7, 32), call("rt_alloc"), mov_ri(2, 8296), mov_mr(0, 0, 2), mov_ri(1, 2), mov_mr(0, 8, 1), mov_rm(8, 5, -48), mov_mr(0, 16, 8), mov_rm(9, 5, -40), mov_mr(0, 24, 9), mov_rr(7, 0), call("rt_vec_rem_chk"), 'xa-rt-epi-onto', label("rt_try_notfn"), lea_rip(7, "rt_msg_bad_try"), jmp("rt_fatal")).

%% Assemble the complete W^X JIT sandbox, stack-guard, unwind, and xa-try runtime subsystem.
xa_rt_emit_sandbox_all_onto(Acc) ->
    _Th1 = xa_rt_emit_sb_stack_onto(Acc),
    _Th2 = xa_rt_emit_sandbox_unwind_onto(_Th1),
    _Th3 = xa_rt_emit_sandbox_part1_onto(_Th2),
    xa_rt_emit_xa_try_onto(_Th3).

%% ---- Sandbox stack budget (security): dedicated 16 MiB mmap'd sandbox stack with a 64 KiB PROT_NONE
%% guard + 64 KiB reserve; gs:[65472] = lowest permitted rsp (0 outside a sandbox).
%% Emit .data error message strings for forbidden sandbox nesting and disallowed xa-jit-call/xa-try inside sandboxes.
xa_rt_emit_sb_stack_data_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_data_cstr("rt_msg_sb_jitcall", "xa-jit-call is not allowed inside a sandbox", _Th1),
    _Th3 = xa_rt_data_cstr("rt_msg_sb_nested", "xa-jit-sandbox cannot be nested inside a sandbox or xa-try", _Th2),
    xa_rt_data_cstr("rt_msg_sb_try", "xa-try is not available inside a sandbox", _Th3).

%% Emit sandbox stack/nesting error unwind trampolines and include rt_sb_stkchk / rt_sb_stk_release.
xa_rt_emit_sb_stack_onto(Acc) ->
    xa_asm(Acc, label("rt_sandbox_stack_err"), lea_rip(7, "rt_msg_sb_stack"), jmp("rt_sb_unwind_cstr"), label("rt_jc_sb_forbid"), lea_rip(7, "rt_msg_sb_jitcall"), jmp("rt_sb_unwind_cstr"), label("rt_sb_nested_sb_err"), lea_rip(7, "rt_msg_sb_nested"), jmp("rt_fatal"), label("rt_sb_nested_try_err"), lea_rip(7, "rt_msg_sb_try"), jmp("rt_fatal"), fun xa_rt_emit_sb_stack_helpers_onto/1).

%% rt_sb_stkchk: register-preserving stack-limit probe (flags clobbered): sandbox limit gs:[65472] (message "Sandbox stack limit exceeded") and the thread limit gs:[504] (rt_sb_stack_err); no-op while both are 0.
%% rt_sb_stk_release: unmap the sandbox stack (if any) and clear gs:[65472]; clobbers rax/rcx/rsi/rdi/r11.
xa_rt_emit_sb_stack_helpers_onto(Acc) ->
    xa_asm(Acc, label("rt_sb_stkchk"), push(0), mov_rgs(0, 65472), cmp_rr(4, 0), pop(0), jcc("b", "rt_sandbox_stack_err"), push(0), mov_rgs(0, 504), cmp_rr(4, 0), pop(0), jcc("be", "rt_sb_stack_err"), ret(), label("rt_sb_stk_release"), mov_rgs(0, 65472), cmp_ri(0, 0), jcc("e", "rt_sbsr_ret"), mov_ri(1, 0), mov_gsr(65472, 1), mov_gsr(xa_rt_tls_sortkeys_off(), 1), mov_rr(7, 0), sub_ri(7, 131072), mov_ri(6, 16777216), mov_ri(0, 11), syscall(), label("rt_sbsr_ret"), ret()).

%% Sandbox entry: mmap the sandbox stack, publish its limit (gs:[65472] & gs:[504]), protect the guard,
%% switch rsp onto it, then run the (compile + execute) phases of rt_b_xa_jit_sandbox there.
xa_rt_emit_sb_stack_setup_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 16777216), mov_ri(2, 3), mov_ri(10, 16418), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_rc_jit_oom"), mov_rr(7, 0), mov_rr(1, 0), add_ri(1, 131072), mov_gsr(65472, 1), mov_gsr(504, 1), mov_gsr(xa_rt_tls_sortkeys_off(), 9), mov_ri(6, 65536), mov_ri(2, 0), mov_ri(0, 10), syscall(), cmp_ri(0, 0), jcc("l", "rt_rc_jit_oom"), mov_rgs(0, 65472), add_ri(0, 16646128), mov_rr(4, 0), fun xa_rt_emit_sandbox_part2_onto/1).

%% Normal sandbox exit: back to the host stack (rbp - 320 matching xa-rt-pro-with 13 208), unmap the sandbox stack.
xa_rt_emit_sb_norm_rel_onto(Acc) ->
    xa_asm(Acc, mov_rr(4, 5), sub_ri(4, 320), call("rt_sb_stk_release"), fun xa_rt_emit_sb_norm_arena_onto/1, fun xa_rt_emit_sb_rst_stash_onto/1).

%% Unwind: while the sandbox stack is live, format the error message on its (abandoned, empty) top so that
%% the recursion checks stay meaningful; the host rsp is reinstated right before the longjmp.
xa_rt_emit_sb_unw_pick_stk_onto(Acc) ->
    xa_asm(Acc, mov_rgs(8, 65472), cmp_ri(8, 0), jcc("e", "rt_sbu_hoststk"), add_ri(8, 16646128), mov_rr(4, 8), label("rt_sbu_hoststk")).

%% xa-jit-call is refused while sandboxed code runs (gs:[320] == 2): a derived compile would escape caps/pure/fuel.
xa_rt_emit_jc_sb_chk_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_jc_sb_forbid")).

%% The low 12 bits identify the descriptor. The remaining bits carry its generation.
%% Pinning holds the registry lock while obtaining a close-on-exec duplicate.
xa_rt_emit_ux_fd_helpers_onto(Acc) ->
    xa_asm(Acc, label("rt_ux_sb_chk"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_io_err"), ret(), label("rt_ux_fd_publish"), cmp_ri(7, 4096), jcc("ae", "rt_ux_publish_close"), mov_rr(10, 7), lea_rip(7, "rt_ux_fd_lock"), call("rt_act_spin_lock"), mov_rrip(0, "rt_ux_fd_generation"), mov_ri(1, 281474976710655), cmp_rr(0, 1), jcc("ae", "rt_ux_publish_full"), add_ri(0, 1), mov_ripr("rt_ux_fd_generation", 0), shl_ri(0, 12), or_rr(0, 10), lea_rip(8, "rt_unix_fd_tab"), mov_xr64(8, 10, 0), shl_ri(0, 3), jmp("rt_ux_unlock_return"), label("rt_ux_publish_full"), call("rt_act_spin_unlock"), mov_rr(7, 10), label("rt_ux_publish_close"), mov_ri(0, 3), syscall(), jmp("rt_ret_nil"), label("rt_ux_fd_pin"), mov_ri(2, 0), jmp("rt_ux_fd_get"), label("rt_ux_fd_remove"), mov_ri(2, 1), label("rt_ux_fd_get"), cmp_ri(7, 4096), jcc("l", "rt_ux_fd_missing"), mov_rr(10, 7), and_ri(10, 4095), mov_rr(1, 7), lea_rip(7, "rt_ux_fd_lock"), call("rt_act_spin_lock"), lea_rip(8, "rt_unix_fd_tab"), mov_rx64(0, 8, 10), cmp_rr(0, 1), jcc("ne", "rt_ux_fd_unlock_missing"), cmp_ri(2, 0), jcc("e", "rt_ux_dup"), mov_ri(0, 0), mov_xr64(8, 10, 0), mov_rr(0, 10), jmp("rt_ux_unlock_return"), label("rt_ux_dup"), push(6), mov_rr(7, 10), mov_ri(6, 1030), mov_ri(0, 72), syscall(), pop(6), jmp("rt_ux_unlock_return"), label("rt_ux_fd_unlock_missing"), mov_ri(0, -1), label("rt_ux_unlock_return"), lea_rip(7, "rt_ux_fd_lock"), jmp("rt_act_spin_unlock"), label("rt_ux_fd_missing"), mov_ri(0, -1), ret()).

%% Verify socket(2) succeeded and its fd fits in the 4096-entry rt_unix_fd_tab registry.
xa_rt_emit_ux_sock_store_chk_onto(Acc) ->
    xa_asm(Acc, jcc("l", "rt_ux_ret_nil"), mov_mr(5, -48, 0), cmp_ri(0, 4096), jcc("ae", "rt_ux_close_nil")).

%% Retry connect(2) on EINTR (-4) for Unix-domain client connections.
xa_rt_emit_uxc_syscall_onto(Acc) ->
    xa_asm(Acc, label("rt_uxc_conn"), syscall(), cmp_ri(0, -4), jcc("ne", "rt_uxc_conn_done"), mov_rm(7, 5, -48), lea_rm(6, 5, -176), mov_ri(2, 110), mov_ri(0, 42), jmp("rt_uxc_conn"), label("rt_uxc_conn_done")).

%% Retry accept4(SOCK_CLOEXEC) on EINTR (-4) for Unix-domain server accept.
xa_rt_emit_uxa_syscall_onto(Acc) ->
    xa_asm(Acc, label("rt_uxa_loop"), syscall(), cmp_ri(0, -4), jcc("ne", "rt_uxa_done"), mov_ri(6, 0), mov_ri(2, 0), mov_ri(10, 524288), mov_ri(0, 288), jmp("rt_uxa_loop"), label("rt_uxa_done")).

%% Bind failures never own the pathname. Later failures clean up only the
%% socket inode observed after bind. The caller controls the socket directory;
%% lstat and unlink are separate syscalls.
xa_rt_emit_ux_listen_onto(Acc) ->
    xa_asm(Acc, label("rt_b_unix_listen"), call("rt_ux_sb_chk"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), mov_rm(1, 7, 6), cmp_ri(1, 1), jcc("l", "rt_ret_nil"), cmp_ri(1, 107), jcc("g", "rt_ret_nil"), call("rt_check_no_nul"), xa_rt_pro_with(4, 296), mov_mr(5, -40, 7), mov_ri(7, 1), mov_ri(6, 524289), mov_ri(2, 0), mov_ri(0, 41), syscall(), cmp_ri(0, 0), fun xa_rt_emit_ux_sock_store_chk_onto/1, mov_rm(7, 5, -40), lea_rm(8, 5, -176), call("rt_unix_fill_sockaddr"), mov_rm(7, 5, -48), lea_rm(6, 5, -176), mov_ri(2, 110), mov_ri(0, 49), syscall(), cmp_ri(0, 0), jcc("l", "rt_ux_close_nil"), call("rt_uxl_stat"), cmp_ri(0, 0), jcc("l", "rt_ux_close_nil"), mov_rm(0, 5, -320), mov_mr(5, -56, 0), mov_rm(0, 5, -312), mov_mr(5, -64, 0), mov_rm(7, 5, -40), lea_rm(7, 7, 14), mov_ri(6, 384), mov_ri(0, 90), syscall(), cmp_ri(0, 0), jcc("l", "rt_uxl_unlink_close"), mov_rm(7, 5, -48), mov_ri(6, 16), mov_ri(0, 50), syscall(), cmp_ri(0, 0), jcc("l", "rt_uxl_unlink_close"), mov_rm(7, 5, -48), call("rt_ux_fd_publish"), cmp_ri(0, 7), jcc("e", "rt_uxl_publish_failed"), 'xa-rt-epi-onto', label("rt_uxl_publish_failed"), call("rt_uxl_unlink_owned"), jmp("rt_ux_ret_nil"), label("rt_uxl_unlink_close"), call("rt_uxl_unlink_owned"), jmp("rt_ux_close_nil"), label("rt_uxl_unlink_owned"), call("rt_uxl_stat"), cmp_ri(0, 0), jcc("l", "rt_uxl_unlink_done"), mov_rm(0, 5, -320), mov_rm(1, 5, -56), cmp_rr(0, 1), jcc("ne", "rt_uxl_unlink_done"), mov_rm(0, 5, -312), mov_rm(1, 5, -64), cmp_rr(0, 1), jcc("ne", "rt_uxl_unlink_done"), mov_rm(7, 5, -40), lea_rm(7, 7, 14), mov_ri(0, 87), syscall(), label("rt_uxl_unlink_done"), ret(), label("rt_uxl_stat"), mov_rm(7, 5, -40), lea_rm(7, 7, 14), lea_rm(6, 5, -320), mov_ri(0, 6), syscall(), cmp_ri(0, 0), jcc("l", "rt_uxl_stat_done"), mov_rm(0, 5, -296), and_ri(0, 61440), cmp_ri(0, 49152), jcc("e", "rt_uxl_stat_done"), mov_ri(0, -1), label("rt_uxl_stat_done"), ret()).

%% Emit rt_ux_notnum, rt_unix_fill_sockaddr (AF_UNIX path copy), rt_b_unix_listen, and rt_b_unix_connect.
xa_rt_emit_unix_sockets_onto(Acc) ->
    xa_asm(xa_rt_emit_ux_fd_helpers_onto(Acc), label("rt_ux_notnum"), lea_rip(7, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_unix_fill_sockaddr"), mov_ri(1, 0), mov_ri(9, 0), label("rt_ufs_zloop"), cmp_ri(1, 14), jcc("ae", "rt_ufs_copy"), mov_xr64(8, 1, 9), add_ri(1, 1), jmp("rt_ufs_zloop"), label("rt_ufs_copy"), mov_ri(9, 1), mov_mr(8, 0, 9), mov_rm(1, 7, 6), lea_rm(6, 7, 14), lea_rm(7, 8, 2), rep_movsb(), mov_ri(2, 0), mov_mr8(7, 0, 2), ret(), fun xa_rt_emit_ux_listen_onto/1, label("rt_b_unix_connect"), call("rt_ux_sb_chk"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), mov_rm(1, 7, 6), cmp_ri(1, 1), jcc("l", "rt_ret_nil"), cmp_ri(1, 107), jcc("g", "rt_ret_nil"), call("rt_check_no_nul"), xa_rt_pro_with(4, 152), mov_mr(5, -40, 7), mov_ri(7, 1), mov_ri(6, 524289), mov_ri(2, 0), mov_ri(0, 41), syscall(), cmp_ri(0, 0), fun xa_rt_emit_ux_sock_store_chk_onto/1, mov_rm(7, 5, -40), lea_rm(8, 5, -176), call("rt_unix_fill_sockaddr"), mov_rm(7, 5, -48), lea_rm(6, 5, -176), mov_ri(2, 110), mov_ri(0, 42), fun xa_rt_emit_uxc_syscall_onto/1, cmp_ri(0, 0), jcc("l", "rt_ux_close_nil"), mov_rm(7, 5, -48), call("rt_ux_fd_publish"), 'xa-rt-epi-onto', label("rt_ux_close_nil"), mov_rm(7, 5, -48), mov_ri(0, 3), syscall(), label("rt_ux_ret_nil"), mov_ri(0, 7), 'xa-rt-epi-onto', fun xa_rt_emit_unix_sockets_rw_onto/1).

%% Emit rt_b_unix_accept: pin listening fd, accept4(SOCK_CLOEXEC), close dup, and publish accepted fd with generation token.
xa_rt_emit_ux_accept_onto(Acc) ->
    xa_asm(Acc, label("rt_b_unix_accept"), call("rt_ux_sb_chk"), test_ri(7, 7), jcc("ne", "rt_ux_notnum"), sar_ri(7, 3), call("rt_ux_fd_pin"), cmp_ri(0, 0), jcc("l", "rt_ret_nil"), mov_rr(7, 0), push(7), mov_ri(6, 0), mov_ri(2, 0), mov_ri(10, 524288), mov_ri(0, 288), fun xa_rt_emit_uxa_syscall_onto/1, pop(7), push(0), mov_ri(0, 3), syscall(), pop(0), cmp_ri(0, 0), jcc("l", "rt_ret_nil"), mov_rr(7, 0), jmp("rt_ux_fd_publish")).

%% The bounded reader counts raw bytes before LF, including a possible CR.
%% It uses nonblocking recv and a monotonic deadline without changing socket flags.
xa_rt_emit_ux_read_line_onto(Acc) ->
    xa_asm(Acc, label("rt_b_unix_read_line"), mov_ri(6, 16777216), mov_ri(2, -1), jmp("rt_url_prepare"), label("rt_b_unix_read_line_bounded"), mov_rr(0, 6), or_rr(0, 2), test_ri(0, 7), jcc("ne", "rt_ux_notnum"), sar_ri(6, 3), sar_ri(2, 3), cmp_ri(6, 1), jcc("l", "rt_prim_oob"), cmp_ri(6, 16777216), jcc("g", "rt_prim_oob"), cmp_ri(2, 1), jcc("l", "rt_prim_oob"), cmp_ri(2, 60000), jcc("g", "rt_prim_oob"), add_ri(6, 1), imul_rri(2, 2, 1000000), label("rt_url_prepare"), call("rt_ux_sb_chk"), test_ri(7, 7), jcc("ne", "rt_ux_notnum"), sar_ri(7, 3), xa_rt_pro_with(3, 72), mov_mr(5, -64, 6), mov_mr(5, -80, 2), call("rt_ux_fd_pin"), cmp_ri(0, 0), jcc("l", "rt_url_nil"), mov_mr(5, -40, 0), mov_rm(2, 5, -80), cmp_ri(2, 0), jcc("l", "rt_url_map"), mov_ri(8, 4294967296), or_rr(8, 0), mov_mr(5, -88, 8), call("rt_ux_now_ns"), cmp_ri(0, 0), jcc("l", "rt_url_map_failed"), mov_rm(2, 5, -80), add_rr(0, 2), jcc("o", "rt_url_map_failed"), mov_mr(5, -80, 0), label("rt_url_map"), mov_ri(7, 0), mov_rm(6, 5, -64), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), mov_ri(0, 9), syscall(), cmp_ri(0, 0), jcc("l", "rt_url_map_failed"), mov_mr(5, -48, 0), mov_ri(0, 0), mov_mr(5, -56, 0), mov_mr(5, -72, 0), fun xa_rt_emit_ux_read_bytes_onto/1).

%% Emit blocking/nonblocking byte-read loop with poll timeout and LF detection for Unix-domain line readers.
xa_rt_emit_ux_read_bytes_onto(Acc) ->
    xa_asm(Acc, label("rt_url_read"), mov_rm(0, 5, -80), cmp_ri(0, 0), jcc("l", "rt_url_args"), call("rt_url_time_left"), label("rt_url_args"), mov_rm(1, 5, -56), mov_rm(2, 5, -64), cmp_rr(1, 2), jcc("ae", "rt_url_err_nil"), mov_rm(7, 5, -40), mov_rm(6, 5, -48), add_rr(6, 1), mov_ri(2, 1), mov_rm(0, 5, -80), cmp_ri(0, 0), jcc("l", "rt_url_blocking"), mov_ri(10, 64), mov_ri(8, 0), mov_ri(9, 0), mov_ri(0, 45), syscall(), cmp_ri(0, -11), jcc("e", "rt_url_poll"), cmp_ri(0, 0), jcc("e", "rt_url_err_nil"), jmp("rt_url_read_result"), label("rt_url_blocking"), mov_ri(0, 0), syscall(), label("rt_url_read_result"), cmp_ri(0, -4), jcc("e", "rt_url_read"), cmp_ri(0, 0), jcc("l", "rt_url_err_nil"), jcc("e", "rt_url_done"), mov_ri(8, 1), mov_mr(5, -72, 8), mov_rm(1, 5, -56), mov_rm(6, 5, -48), movzx_rx8(2, 6, 1), cmp_ri(2, 10), jcc("ne", "rt_url_next"), mov_rm(0, 5, -80), cmp_ri(0, 0), jcc("l", "rt_url_done"), call("rt_url_time_left"), jmp("rt_url_done"), label("rt_url_next"), add_ri(1, 1), mov_mr(5, -56, 1), jmp("rt_url_read"), label("rt_url_poll"), call("rt_url_time_left"), call("rt_ux_poll_with_timeout"), cmp_ri(0, -4), jcc("e", "rt_url_read"), cmp_ri(0, 0), jcc("g", "rt_url_read"), jmp("rt_url_err_nil"), fun xa_rt_emit_ux_finish_read_onto/1).

%% Strip optional trailing CR, materialize string from mmap line buffer, unmap buffer, close pinned dup fd, and emit time-left guard.
xa_rt_emit_ux_finish_read_onto(Acc) ->
    xa_asm(Acc, label("rt_url_done"), mov_rm(8, 5, -72), cmp_ri(8, 0), jcc("ne", "rt_url_strip"), label("rt_url_err_nil"), call("rt_ux_release_line"), mov_ri(0, 11), mov_rm(7, 5, -48), mov_rm(6, 5, -64), syscall(), mov_ri(0, 7), 'xa-rt-epi-onto', label("rt_url_strip"), call("rt_ux_release_line"), mov_rm(1, 5, -56), mov_rm(7, 5, -48), cmp_ri(1, 0), jcc("le", "rt_url_mk"), mov_rr(2, 1), sub_ri(2, 1), movzx_rx8(9, 7, 2), cmp_ri(9, 13), jcc("ne", "rt_url_mk"), mov_rr(1, 2), label("rt_url_mk"), mov_rr(6, 1), call("rt_str_from_buf"), push(0), mov_ri(0, 11), mov_rm(7, 5, -48), mov_rm(6, 5, -64), syscall(), pop(0), 'xa-rt-epi-onto', label("rt_url_map_failed"), call("rt_ux_release_line"), label("rt_url_nil"), mov_ri(0, 7), 'xa-rt-epi-onto', label("rt_ux_release_line"), mov_rm(7, 5, -40), mov_ri(0, 3), syscall(), ret(), label("rt_url_time_left"), call("rt_ux_time_left"), cmp_ri(0, 0), jcc("le", "rt_url_err_nil"), ret()).

%% Emit rt_ux_time_left, rt_ux_now_ns (CLOCK_MONOTONIC), and rt_ux_poll_with_timeout (round-up ns->ms poll) for bounded Unix socket I/O.
xa_rt_emit_ux_deadline_onto(Acc) ->
    xa_asm(Acc, label("rt_ux_time_left"), call("rt_ux_now_ns"), cmp_ri(0, 0), jcc("l", "rt_ux_time_left_return"), mov_rm(8, 5, -80), sub_rr(8, 0), mov_rr(0, 8), label("rt_ux_time_left_return"), ret(), label("rt_ux_now_ns"), mov_ri(7, 1), lea_rm(6, 5, -104), mov_ri(0, 228), syscall(), cmp_ri(0, 0), jcc("l", "rt_ux_clock_return"), mov_rm(0, 5, -104), imul_rri(0, 0, 1000000000), mov_rm(1, 5, -96), add_rr(0, 1), label("rt_ux_clock_return"), ret(), label("rt_ux_poll_with_timeout"), add_ri(0, 999999), cqo(), mov_ri(8, 1000000), idiv_r(8), mov_rr(2, 0), lea_rm(7, 5, -88), mov_ri(6, 1), mov_ri(0, 7), syscall(), ret()).

%% Assemble Unix-domain socket accept, bounded/unbounded line read, deadline helpers, and Alien-S bounded write/close routines.
xa_rt_emit_unix_sockets_rw_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_ux_accept_onto(_Th1),
    _Th3 = xa_rt_emit_ux_read_line_onto(_Th2),
    _Th4 = xa_sys_emit_group("ux-write-bounded", _Th3),
    _Th5 = xa_rt_emit_ux_deadline_onto(_Th4),
    xa_sys_emit_group("ux-write-close", _Th5).

%% Emits x86-64 native assembly routines for sys-lstat, sys-readlink, and sys-getcwd.
xa_rt_emit_sys_p2_onto(Acc) ->
    xa_asm(Acc, label("rt_b_sys_lstat"), mov_ri(1, 2), call("rt_sb_chk_cap"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), xa_rt_pro_with(4, 168), call("rt_check_no_nul"), lea_rm(7, 7, 14), lea_rm(6, 5, -208), mov_ri(0, 6), syscall(), cmp_ri(0, 0), jcc("l", "rt_b_sys_lstat_nil"), lea_rm(8, 5, -184), mov_ri(9, 0), mov_rx32(1, 8, 9), mov_rr(2, 1), and_ri(2, 61440), mov_ri(7, 7), cmp_ri(2, 16384), jcc("ne", "rt_b_sys_lstat_notdir"), mov_rrip(7, "rt_val_t"), label("rt_b_sys_lstat_notdir"), mov_ri(6, 7), call("rt_b_cons"), mov_mr(5, -40, 0), lea_rm(8, 5, -184), mov_ri(9, 0), mov_rx32(7, 8, 9), shl_ri(7, 3), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), mov_rm(7, 5, -120), call("rt_i64_to_val"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), mov_rm(7, 5, -160), call("rt_i64_to_val"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), 'xa-rt-epi-onto', label("rt_b_sys_lstat_nil"), mov_ri(0, 7), 'xa-rt-epi-onto', label("rt_b_sys_readlink"), mov_ri(1, 2), call("rt_sb_chk_cap"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), xa_rt_pro_with(3, 4096), call("rt_check_no_nul"), lea_rm(7, 7, 14), lea_rm(6, 5, -4128), mov_ri(2, 4096), mov_ri(0, 89), syscall(), cmp_ri(0, 0), jcc("l", "rt_b_sys_readlink_nil"), cmp_ri(0, 4096), jcc("ge", "rt_b_sys_readlink_nil"), mov_rr(6, 0), lea_rm(7, 5, -4128), call("rt_str_from_buf"), 'xa-rt-epi-onto', label("rt_b_sys_readlink_nil"), mov_ri(0, 7), 'xa-rt-epi-onto', label("rt_b_sys_getcwd"), mov_ri(1, 2), call("rt_sb_chk_cap"), xa_rt_pro_with(3, 4096), lea_rm(7, 5, -4128), mov_ri(6, 4096), mov_ri(0, 79), syscall(), cmp_ri(0, 0), jcc("le", "rt_b_sys_getcwd_err"), sub_ri(0, 1), mov_rr(6, 0), lea_rm(7, 5, -4128), call("rt_str_from_buf"), 'xa-rt-epi-onto', label("rt_b_sys_getcwd_err"), jmp("rt_io_err")).

%% Emit x86-64 native subprocess pipe helpers: child fd/signal/exec setup for rt_b_proc_spawn.
xa_rt_emit_proc_spawn_child_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, 0), mov_mr(5, -112, 0), mov_mr(5, -104, 0), mov_mr(5, -96, 0), mov_mr(5, -88, 0), mov_ri(7, 13), lea_rm(6, 5, -112), mov_ri(2, 0), mov_ri(10, 8), mov_ri(0, 13), syscall(), mov_ri(7, 25), lea_rm(6, 5, -112), mov_ri(2, 0), mov_ri(10, 8), mov_ri(0, 13), syscall(), lea_rm(8, 5, -56), mov_ri(9, 0), mov_rx32(7, 8, 9), cmp_ri(7, 0), jcc("ne", "rt_proc_sp_dup_in"), mov_ri(6, 2), mov_ri(2, 0), mov_ri(0, 72), syscall(), jmp("rt_proc_sp_in_ok"), label("rt_proc_sp_dup_in"), mov_ri(6, 0), mov_ri(0, 33), syscall(), label("rt_proc_sp_in_ok"), lea_rm(8, 5, -64), mov_ri(9, 1), mov_rx32(7, 8, 9), cmp_ri(7, 1), jcc("ne", "rt_proc_sp_dup_out"), mov_ri(6, 2), mov_ri(2, 0), mov_ri(0, 72), syscall(), jmp("rt_proc_sp_out_ok"), label("rt_proc_sp_dup_out"), mov_ri(6, 1), mov_ri(0, 33), syscall(), label("rt_proc_sp_out_ok"), lea_rm(8, 5, -56), mov_ri(9, 0), mov_rx32(7, 8, 9), call("rt_os_close_gt2"), lea_rm(8, 5, -56), mov_ri(9, 1), mov_rx32(7, 8, 9), call("rt_os_close_gt2"), lea_rm(8, 5, -64), mov_ri(9, 0), mov_rx32(7, 8, 9), call("rt_os_close_gt2"), lea_rm(8, 5, -64), mov_ri(9, 1), mov_rx32(7, 8, 9), call("rt_os_close_gt2"), mov_rm(8, 5, -2688), mov_ri(9, 0), label("rt_proc_sp_slash"), movzx_rx8(0, 8, 9), cmp_ri(0, 0), jcc("e", "rt_proc_sp_path"), cmp_ri(0, 47), jcc("e", "rt_proc_sp_verbatim"), add_ri(9, 1), cmp_ri(9, 480), jcc("g", "rt_proc_sp_cdie"), jmp("rt_proc_sp_slash"), label("rt_proc_sp_verbatim"), mov_rm(7, 5, -2688), lea_rm(6, 5, -2688), mov_rrip(2, "rt_cli_envp"), mov_ri(0, 59), syscall(), jmp("rt_proc_sp_cdie"), label("rt_proc_sp_path"), cmp_ri(9, 0), jcc("e", "rt_proc_sp_cdie"), lea_rip(7, "rt_cstr_pfx_usrbin"), mov_rm(6, 5, -2688), lea_rm(2, 5, -624), lea_rm(1, 5, -2688), call("rt_sexec_try_pfx"), lea_rip(7, "rt_cstr_pfx_bin"), mov_rm(6, 5, -2688), lea_rm(2, 5, -624), lea_rm(1, 5, -2688), call("rt_sexec_try_pfx"), lea_rip(7, "rt_cstr_pfx_usrlocbin"), mov_rm(6, 5, -2688), lea_rm(2, 5, -624), lea_rm(1, 5, -2688), call("rt_sexec_try_pfx"), label("rt_proc_sp_cdie"), mov_rm(8, 5, -2688), mov_ri(9, 0), mov_ri(10, 0), label("rt_proc_sp_nl"), movzx_rx8(0, 8, 9), cmp_ri(0, 0), jcc("e", "rt_proc_sp_nl_done"), cmp_ri(0, 47), jcc("ne", "rt_proc_sp_nlc"), mov_ri(10, 1), label("rt_proc_sp_nlc"), add_ri(9, 1), jmp("rt_proc_sp_nl"), label("rt_proc_sp_nl_done"), mov_ri(7, 2), lea_rip(6, "rt_msg_pspawn_pre"), mov_ri(2, 28), mov_ri(0, 1), syscall(), mov_ri(7, 2), mov_rr(6, 8), mov_rr(2, 9), mov_ri(0, 1), syscall(), cmp_ri(10, 0), jcc("e", "rt_proc_sp_hint"), lea_rip(6, "rt_msg_sexec_post2"), mov_ri(2, 2), jmp("rt_proc_sp_dgw"), label("rt_proc_sp_hint"), lea_rip(6, "rt_msg_sexec_post"), mov_ri(2, 89), label("rt_proc_sp_dgw"), mov_ri(7, 2), mov_ri(0, 1), syscall(), mov_ri(7, 127), mov_ri(0, 231), syscall()).

%% Emit x86-64 native rt_b_proc_spawn with 64-slot generation-pinned table reservation and zero-leak cleanup.
xa_rt_emit_proc_spawn_onto(Acc) ->
    xa_asm(Acc, label("rt_proc_err_handle"), lea_rip(7, "rt_msg_proc_handle"), jmp("rt_fatal"), label("rt_proc_err_full"), lea_rip(7, "rt_msg_proc_full"), jmp("rt_fatal"), label("rt_b_proc_spawn"), mov_ri(1, 8), call("rt_sb_chk_cap"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_err_pair"), xa_rt_pro_with(3, 2720), lea_rm(8, 5, -2688), mov_ri(9, 0), label("rt_proc_sp_avloop"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_proc_sp_avend"), cmp_ri(9, 256), jcc("ge", "rt_prim_oob"), mov_rm(10, 7, 7), mov_rr(0, 10), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), push(7), push(8), push(9), sub_ri(4, 8), mov_rr(7, 10), call("rt_check_no_nul"), add_ri(4, 8), pop(9), pop(8), pop(7), mov_rm(10, 7, 7), lea_rm(10, 10, 14), mov_xr64(8, 9, 10), add_ri(9, 1), mov_rm(7, 7, 15), jmp("rt_proc_sp_avloop"), label("rt_proc_sp_avend"), cmp_ri(7, 7), jcc("ne", "rt_err_pair"), mov_ri(10, 0), mov_xr64(8, 9, 10), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_lock"), lea_rip(8, "rt_proc_tab"), mov_ri(9, 0), label("rt_proc_sp_scan"), mov_rr(10, 9), shl_ri(10, 5), mov_rr(0, 8), add_rr(0, 10), mov_rm(1, 0, 0), cmp_ri(1, 0), jcc("e", "rt_proc_sp_slot_ok"), add_ri(9, 1), cmp_ri(9, 64), jcc("b", "rt_proc_sp_scan"), label("rt_proc_sp_full_unlock"), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_proc_err_full"), label("rt_proc_sp_slot_ok"), mov_rrip(2, "rt_proc_generation"), mov_ri(1, 281474976710655), cmp_rr(2, 1), jcc("ae", "rt_proc_sp_full_unlock"), add_ri(2, 1), mov_ripr("rt_proc_generation", 2), shl_ri(2, 6), or_rr(2, 9), mov_mr(5, -40, 9), mov_mr(5, -48, 2), mov_ri(1, -1), mov_mr(0, 0, 1), mov_ri(2, 0), mov_mr(0, 8, 2), mov_mr(0, 16, 1), mov_mr(0, 24, 1), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), lea_rm(7, 5, -56), mov_ri(6, 524288), mov_ri(0, 293), syscall(), cmp_ri(0, 0), jcc("l", "rt_proc_sp_err_slot"), lea_rm(7, 5, -64), mov_ri(6, 524288), mov_ri(0, 293), syscall(), cmp_ri(0, 0), jcc("l", "rt_proc_sp_err_p1"), mov_ri(0, 57), syscall(), cmp_ri(0, 0), jcc("l", "rt_proc_sp_err_p2"), cmp_ri(0, 0), jcc("ne", "rt_proc_sp_parent"), fun xa_rt_emit_proc_spawn_child_onto/1, label("rt_proc_sp_err_p2"), lea_rm(8, 5, -64), mov_ri(9, 0), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rm(8, 5, -64), mov_ri(9, 1), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), label("rt_proc_sp_err_p1"), lea_rm(8, 5, -56), mov_ri(9, 0), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rm(8, 5, -56), mov_ri(9, 1), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), label("rt_proc_sp_err_slot"), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_lock"), mov_rm(9, 5, -40), shl_ri(9, 5), lea_rip(8, "rt_proc_tab"), add_rr(8, 9), mov_ri(0, 0), mov_mr(8, 0, 0), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_io_err"), label("rt_proc_sp_parent"), mov_mr(5, -72, 0), lea_rm(8, 5, -56), mov_ri(9, 0), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rm(8, 5, -64), mov_ri(9, 1), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rm(8, 5, -56), mov_ri(9, 1), mov_rx32(0, 8, 9), mov_mr(5, -80, 0), lea_rm(8, 5, -64), mov_ri(9, 0), mov_rx32(0, 8, 9), mov_mr(5, -88, 0), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_lock"), mov_rm(9, 5, -40), shl_ri(9, 5), lea_rip(8, "rt_proc_tab"), add_rr(8, 9), mov_rm(0, 5, -72), mov_mr(8, 8, 0), mov_rm(0, 5, -80), mov_mr(8, 16, 0), mov_rm(0, 5, -88), mov_mr(8, 24, 0), mov_rm(0, 5, -48), mov_mr(8, 0, 0), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), mov_rm(0, 5, -48), shl_ri(0, 3), 'xa-rt-epi-onto').

%% Emit x86-64 native rt_b_proc_write, rt_b_proc_read_line, and rt_b_proc_wait over the generation-pinned process table.
xa_rt_emit_proc_io_wait_onto(Acc) ->
    xa_asm(Acc, label("rt_b_proc_write"), mov_ri(1, 8), call("rt_sb_chk_cap"), mov_rr(0, 7), test_ri(0, 7), jcc("ne", "rt_proc_err_handle"), sar_ri(7, 3), cmp_ri(7, 64), jcc("l", "rt_proc_err_handle"), cmp_ri(6, 7), jcc("e", "rt_proc_wr_eof"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_os_notstr"), xa_rt_pro_with(3, 32), mov_mr(5, -64, 7), lea_rm(8, 6, 14), mov_mr(5, -48, 8), mov_rm(9, 6, 6), mov_mr(5, -56, 9), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_lock"), mov_rm(8, 5, -64), mov_rr(9, 8), and_ri(9, 63), shl_ri(9, 5), lea_rip(10, "rt_proc_tab"), add_rr(10, 9), mov_rm(0, 10, 0), cmp_rr(0, 8), jcc("ne", "rt_proc_wr_bad_unlock"), mov_rm(7, 10, 16), cmp_ri(7, 0), jcc("l", "rt_proc_wr_closed_unlock"), mov_ri(6, 1030), mov_ri(2, 0), mov_ri(0, 72), syscall(), mov_mr(5, -40, 0), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), mov_rm(0, 5, -40), cmp_ri(0, 0), jcc("l", "rt_io_err"), label("rt_proc_wr_loop"), mov_rm(2, 5, -56), cmp_ri(2, 0), jcc("le", "rt_proc_wr_ok"), mov_rm(7, 5, -40), mov_rm(6, 5, -48), mov_ri(0, 1), syscall(), cmp_ri(0, -4), jcc("e", "rt_proc_wr_loop"), cmp_ri(0, 0), jcc("le", "rt_proc_wr_err"), mov_rm(8, 5, -48), add_rr(8, 0), mov_mr(5, -48, 8), mov_rm(8, 5, -56), sub_rr(8, 0), mov_mr(5, -56, 8), jmp("rt_proc_wr_loop"), label("rt_proc_wr_ok"), mov_rm(7, 5, -40), mov_ri(0, 3), syscall(), mov_rrip(0, "rt_val_t"), 'xa-rt-epi-onto', label("rt_proc_wr_err"), mov_rm(7, 5, -40), mov_ri(0, 3), syscall(), jmp("rt_io_err"), label("rt_proc_wr_bad_unlock"), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_proc_err_handle"), label("rt_proc_wr_closed_unlock"), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_io_err"), label("rt_proc_wr_eof"), xa_rt_pro_with(3, 16), mov_mr(5, -40, 7), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_lock"), mov_rm(8, 5, -40), mov_rr(9, 8), and_ri(9, 63), shl_ri(9, 5), lea_rip(10, "rt_proc_tab"), add_rr(10, 9), mov_rm(0, 10, 0), cmp_rr(0, 8), jcc("ne", "rt_proc_wr_bad_unlock"), mov_rm(2, 10, 16), mov_ri(1, -1), mov_mr(10, 16, 1), mov_mr(5, -48, 2), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), mov_rm(7, 5, -48), cmp_ri(7, 0), jcc("l", "rt_proc_wr_eof_done"), mov_ri(0, 3), syscall(), label("rt_proc_wr_eof_done"), mov_rrip(0, "rt_val_t"), 'xa-rt-epi-onto', label("rt_b_proc_read_line"), mov_ri(1, 8), call("rt_sb_chk_cap"), mov_rr(0, 7), test_ri(0, 7), jcc("ne", "rt_proc_err_handle"), sar_ri(7, 3), cmp_ri(7, 64), jcc("l", "rt_proc_err_handle"), xa_rt_pro_with(3, 16), mov_mr(5, -40, 7), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_lock"), mov_rm(8, 5, -40), mov_rr(9, 8), and_ri(9, 63), shl_ri(9, 5), lea_rip(10, "rt_proc_tab"), add_rr(10, 9), mov_rm(0, 10, 0), cmp_rr(0, 8), jcc("ne", "rt_proc_wr_bad_unlock"), mov_rm(7, 10, 24), cmp_ri(7, 0), jcc("l", "rt_proc_wr_closed_unlock"), mov_ri(6, 1030), mov_ri(2, 0), mov_ri(0, 72), syscall(), mov_mr(5, -40, 0), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), mov_rm(7, 5, -40), cmp_ri(7, 0), jcc("l", "rt_io_err"), mov_rr(8, 7), add_ri(8, 1), mov_gsr(65520, 8), call("rt_fd_read_line"), mov_rr(14, 0), mov_ri(8, 0), mov_gsr(65520, 8), mov_rm(7, 5, -40), mov_ri(0, 3), syscall(), mov_rr(0, 14), 'xa-rt-epi-onto', label("rt_b_proc_wait"), mov_ri(1, 8), call("rt_sb_chk_cap"), mov_rr(0, 7), test_ri(0, 7), jcc("ne", "rt_proc_err_handle"), sar_ri(7, 3), cmp_ri(7, 64), jcc("l", "rt_proc_err_handle"), xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_lock"), mov_rm(8, 5, -40), mov_rr(9, 8), and_ri(9, 63), shl_ri(9, 5), lea_rip(10, "rt_proc_tab"), add_rr(10, 9), mov_rm(0, 10, 0), cmp_rr(0, 8), jcc("ne", "rt_proc_wr_bad_unlock"), mov_rm(1, 10, 8), mov_mr(5, -40, 1), mov_rm(1, 10, 16), mov_mr(5, -48, 1), mov_rm(1, 10, 24), mov_mr(5, -56, 1), mov_ri(1, 0), mov_mr(10, 0, 1), mov_mr(10, 8, 1), mov_ri(1, -1), mov_mr(10, 16, 1), mov_mr(10, 24, 1), lea_rip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), mov_rm(7, 5, -48), cmp_ri(7, 0), jcc("l", "rt_proc_wt_cl_out"), mov_ri(0, 3), syscall(), label("rt_proc_wt_cl_out"), mov_rm(7, 5, -56), cmp_ri(7, 0), jcc("l", "rt_proc_wt_wait"), mov_ri(0, 3), syscall(), label("rt_proc_wt_wait"), mov_ri(0, 0), mov_mr(5, -64, 0), label("rt_proc_wt_w4"), mov_rm(7, 5, -40), lea_rm(6, 5, -64), mov_ri(2, 0), mov_ri(10, 0), mov_ri(0, 61), syscall(), cmp_ri(0, -4), jcc("e", "rt_proc_wt_w4"), cmp_ri(0, 0), jcc("l", "rt_io_err"), mov_rm(0, 5, -64), and_ri(0, 65535), mov_rr(1, 0), and_ri(1, 127), cmp_ri(1, 0), jcc("ne", "rt_proc_wt_sig"), shr_ri(0, 8), and_ri(0, 255), jmp("rt_proc_wt_ret"), label("rt_proc_wt_sig"), mov_rr(0, 1), add_ri(0, 128), label("rt_proc_wt_ret"), shl_ri(0, 3), 'xa-rt-epi-onto').

%% Assemble OS builtins (Alien-S os-cold group: env/clock/exec/fs), Unix sockets, and streaming proc-* pipe builtins.
xa_rt_emit_os_builtins_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sys_emit_group("os-cold", _Th1),
    _Th3 = xa_rt_emit_unix_sockets_onto(_Th2),
    _Th4 = xa_rt_emit_sys_p2_onto(_Th3),
    _Th5 = xa_rt_emit_proc_spawn_onto(_Th4),
    xa_rt_emit_proc_io_wait_onto(_Th5).

%% Unwind any active with-arena frames above the target rbp when unwinding outside a dedicated sandbox stack.
xa_rt_emit_sb_unwind_arena_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 65472), cmp_ri(0, 0), jcc("ne", "rt_sbu_noarena"), mov_rgs(0, 65496), cmp_ri(0, 0), jcc("e", "rt_sbu_noarena"), push(7), push(6), push(2), sub_ri(4, 8), mov_rr(7, 5), mov_ri(6, 0), call("rt_arena_unwind_to"), add_ri(4, 8), pop(2), pop(6), pop(7), label("rt_sbu_noarena")).

%% Unwind any with-arena frames leaked inside a failed sandbox invocation and mark the enclosing arena dirty.
xa_rt_emit_sb_catch_arena_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 65496), mov_rm(7, 5, -320), cmp_rr(0, 7), jcc("be", "rt_sbc_noarena"), mov_ri(6, 1), call("rt_arena_unwind_to_depth"), label("rt_sbc_noarena")).

%% Unwind any with-arena frames left open at normal sandbox exit without dirtying outer arenas.
xa_rt_emit_sb_norm_arena_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 65496), mov_rm(7, 5, -320), cmp_rr(0, 7), jcc("be", "rt_sbnr_noarena"), mov_ri(6, 0), call("rt_arena_unwind_to_depth"), label("rt_sbnr_noarena")).

%% Emit rt_gc_sync_arenas: rebase every active arena frame's nursery mark to the fresh nursery base after GC.
xa_rt_emit_gc_sync_arenas_onto(Acc) ->
    xa_asm(Acc, label("rt_gc_sync_arenas"), mov_rgs(0, 65496), cmp_ri(0, 0), jcc("e", "rt_gcsa_done"), mov_gsr(65488, 14), mov_rgs(1, 0), add_ri(1, 63424), mov_ri(2, 0), label("rt_gcsa_loop"), cmp_rr(2, 0), jcc("ae", "rt_gcsa_done"), mov_mr(1, 0, 14), add_ri(1, 32), add_ri(2, 1), jmp("rt_gcsa_loop"), label("rt_gcsa_done"), ret()).

%% Emit rt_old_alloc: bump-allocate directly in old space (triggering major GC if full) for arena-escaping value evacuation.
xa_rt_emit_old_alloc_onto(Acc) ->
    xa_asm(Acc, label("rt_old_alloc"), cmp_ri(7, 536870912), jcc("a", "rt_prim_oob"), mov_rgs(0, 56), mov_rr(1, 0), add_rr(1, 7), mov_rgs(2, 48), cmp_rr(1, 2), jcc("a", "rt_oa_slow"), mov_gsr(56, 1), mov_rgs(8, 176), add_rr(8, 7), mov_gsr(176, 8), ret(), label("rt_oa_slow"), xa_rt_pro_with(3, 16), mov_mr(5, -40, 7), mov_ri(7, -1), call("rt_gc"), mov_rm(7, 5, -40), mov_rgs(0, 56), mov_rr(1, 0), add_rr(1, 7), mov_rgs(2, 48), cmp_rr(1, 2), jcc("a", "rt_io_err"), mov_gsr(56, 1), mov_rgs(8, 176), add_rr(8, 7), mov_gsr(176, 8), 'xa-rt-epi-onto').

%% Emit rt_arena_enter: push a 32-byte arena frame (nursery mark, GC count, catch-return ptr, rbp) onto TLS+63424 (max depth 64).
xa_rt_emit_arena_enter_onto(Acc) ->
    xa_asm(Acc, label("rt_arena_enter"), mov_rgs(0, 65496), cmp_ri(0, 64), jcc("ae", "rt_err_arena_depth"), mov_rr(1, 0), shl_ri(1, 5), mov_rgs(2, 0), add_rr(1, 2), lea_rm(1, 1, 63424), mov_mr(1, 0, 12), mov_rgs(2, 144), mov_mr(1, 8, 2), mov_rgs(2, 208), shl_ri(2, 1), mov_mr(1, 16, 2), mov_mr(1, 24, 5), mov_gsr(65488, 12), add_ri(0, 1), mov_gsr(65496, 0), mov_ri(0, 7), ret()).

%% Emit rt_arena_unwind_to_depth: truncate the arena stack to a saved depth and optionally mark the outer arena dirty.
xa_rt_emit_arena_unwind_depth_onto(Acc) ->
    xa_asm(Acc, label("rt_arena_unwind_to_depth"), mov_rgs(0, 65496), cmp_rr(0, 7), jcc("be", "rt_aud_ret"), mov_gsr(65496, 7), cmp_ri(7, 0), jcc("ne", "rt_aud_outer"), mov_ri(10, 0), mov_gsr(65488, 10), ret(), label("rt_aud_outer"), mov_rr(1, 7), sub_ri(1, 1), shl_ri(1, 5), mov_rgs(8, 0), add_rr(1, 8), lea_rm(1, 1, 63424), mov_rm(10, 1, 0), mov_gsr(65488, 10), cmp_ri(6, 0), jcc("e", "rt_aud_ret"), mov_rm(10, 1, 16), or_ri(10, 1), mov_mr(1, 16, 10), label("rt_aud_ret"), ret()).

%% Emit rt_arena_unwind_to: pop arena frames belonging to unwound stack/catch-return frames and dirty the surviving outer arena.
xa_rt_emit_arena_unwind_onto(Acc) ->
    xa_asm(Acc, label("rt_arena_unwind_to"), mov_rgs(0, 65496), mov_rgs(8, 0), add_ri(8, 63424), label("rt_auw_loop"), cmp_ri(0, 0), jcc("be", "rt_auw_done"), mov_rr(1, 0), sub_ri(1, 1), shl_ri(1, 5), add_rr(1, 8), mov_rm(10, 1, 24), cmp_rr(10, 7), jcc("b", "rt_auw_pop"), jcc("a", "rt_auw_mark_outer"), cmp_ri(6, 0), jcc("e", "rt_auw_mark_outer"), mov_rm(11, 1, 16), shr_ri(11, 1), cmp_rr(11, 6), jcc("b", "rt_auw_mark_outer"), label("rt_auw_pop"), sub_ri(0, 1), jmp("rt_auw_loop"), label("rt_auw_mark_outer"), mov_rm(11, 1, 16), or_ri(11, 1), mov_mr(1, 16, 11), mov_rm(10, 1, 0), jmp("rt_auw_store"), label("rt_auw_done"), mov_ri(10, 0), label("rt_auw_store"), mov_gsr(65496, 0), mov_gsr(65488, 10), ret(), fun xa_rt_emit_arena_unwind_depth_onto/1).

%% When the outermost with-arena has exited (depth now 0) outside the sandbox and r12 is at or below the main nursery's
%% base + TLS[32], drop any region growth (TLS[24] = r13 = that soft end, only when TLS[24] is above it), so code after
%% the scope does not inherit the grown nursery. Scratch registers ra/rb only; lbl must be unique. Error unwinds
%% (rt_arena_unwind_to*) leave the shrink to the next GC, which keeps r13 consistent with the sandbox's saved TLS[368].
xa_rt_emit_arena_exit_shrink_onto(Lbl, Ra, Rb, Acc) ->
    xa_asm(Acc, mov_rgs(Ra, 65496), cmp_ri(Ra, 0), jcc("ne", Lbl), mov_rgs(Ra, 320), cmp_ri(Ra, 2), jcc("e", Lbl), mov_rgs(Ra, 16), mov_rrip(Rb, "rt_nur_rsv_base"), cmp_rr(Ra, Rb), jcc("ne", Lbl), mov_rgs(Rb, 32), add_rr(Ra, Rb), cmp_rr(12, Ra), jcc("a", Lbl), mov_rgs(Rb, 24), cmp_rr(Rb, Ra), jcc("be", Lbl), mov_gsr(24, Ra), mov_rr(13, Ra), label(Lbl)).

%% Emit rt_arena_do_reset: rewind bump pointer r12 back to the arena mark, charging sandbox used bytes before reclaiming nursery space.
xa_rt_emit_arena_reset_onto(Acc) ->
    xa_asm(Acc, label("rt_arena_do_reset"), mov_rgs(1, 320), cmp_ri(1, 2), jcc("e", "rt_drst_sb"), mov_rr(12, 7), xa_rt_emit_arena_exit_shrink_onto("rt_drst_nshr", 1, 2), ret(), label("rt_drst_sb"), mov_rgs(2, 408), cmp_rr(12, 2), jcc("be", "rt_drst_set408"), mov_rr(8, 12), sub_rr(8, 2), mov_rgs(9, 336), cmp_rr(8, 9), jcc("a", "rt_drst_mem_err"), sub_rr(9, 8), mov_gsr(336, 9), label("rt_drst_set408"), mov_gsr(408, 7), mov_rr(12, 7), mov_rgs(13, 368), mov_rgs(8, 336), mov_rr(9, 13), sub_rr(9, 12), cmp_rr(8, 9), jcc("ae", "rt_drst_done"), mov_rr(13, 12), add_rr(13, 8), label("rt_drst_done"), ret(), label("rt_drst_mem_err"), mov_ri(9, 0), mov_gsr(336, 9), jmp("rt_sandbox_mem_err")).

%% Emit rt_arena_evac_copy: Cheney-copy an arena-allocated object into old space via rt_old_alloc with forwarding pointers.
xa_rt_emit_arena_evac_onto(Acc) ->
    xa_asm(Acc, label("rt_arena_evac_copy"), mov_rr(0, 7), test_ri(7, 7), jcc("e", "rt_aev_ret"), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 7), jcc("e", "rt_aev_ret"), mov_rr(6, 7), and_ri(6, -8), cmp_rr(6, 14), jcc("b", "rt_aev_ret"), cmp_rr(6, 15), jcc("ae", "rt_aev_ret"), mov_rm(2, 6, 0), test_ri(2, 7), jcc("e", "rt_aev_move"), mov_rr(0, 2), ret(), label("rt_aev_move"), mov_rr(8, 2), shr_ri(8, 8), push(6), push(8), push(1), mov_rr(7, 8), call("rt_old_alloc"), pop(10), pop(8), pop(6), mov_rr(9, 6), mov_rr(2, 0), mov_rr(7, 0), mov_rr(1, 8), shr_ri(1, 3), rep_movsq(), mov_rr(0, 2), or_rr(0, 10), mov_mr(9, 0, 0), label("rt_aev_ret"), ret(), fun xa_rt_emit_arena_scan_onto/1).

%% Emit rt_arena_scan_range: evacuate every pointer slot in an evacuated old-space object and record write barriers via rt_rem_slot.
xa_rt_emit_arena_scan_onto(Acc) ->
    xa_asm(Acc, label("rt_arena_scan_range"), label("rt_asr_loop"), cmp_rr(11, 10), jcc("ae", "rt_asr_done"), push(10), push(11), sub_ri(4, 8), mov_rm(7, 11, 0), call("rt_arena_evac_copy"), mov_rm(7, 4, 8), mov_rr(6, 0), call("rt_rem_slot"), add_ri(4, 8), pop(11), pop(10), add_ri(11, 8), jmp("rt_asr_loop"), label("rt_asr_done"), ret()).

%% Emit rt_arena_exit entry: bypass arena rewind (marking outer arena dirty) when returning multiple values.
xa_rt_emit_arena_exit_mv_onto(Acc) ->
    xa_asm(Acc, label("rt_arena_exit"), lea_rm(10, 4, 8), mov_rgs(9, 224), cmp_rr(9, 10), jcc("ne", "rt_ae_single"), mov_rgs(9, 216), cmp_ri(9, 1), jcc("le", "rt_ae_single"), label("rt_arena_exit_mv"), mov_rgs(0, 65496), cmp_ri(0, 0), jcc("e", "rt_ae_mv_ret"), sub_ri(0, 1), mov_gsr(65496, 0), cmp_ri(0, 0), jcc("e", "rt_ae_mv_zmark"), mov_rr(10, 0), shl_ri(10, 5), mov_rgs(11, 0), add_rr(11, 10), lea_rm(11, 11, 63424), mov_rm(9, 11, -32), mov_gsr(65488, 9), mov_rm(9, 11, -16), or_ri(9, 1), mov_mr(11, -16, 9), jmp("rt_ae_mv_ret"), label("rt_ae_mv_zmark"), mov_ri(9, 0), mov_gsr(65488, 9), xa_rt_emit_arena_exit_shrink_onto("rt_ae_mv_nshr", 9, 10), label("rt_ae_mv_ret"), mov_rr(0, 7), ret(), label("rt_ae_single")).

%% Emit rt_arena_exit: pop arena frame, fast-reset r12 if clean and return value is outside arena, or evacuate return graph if inside.
xa_rt_emit_arena_exit_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_arena_exit_mv_onto/1, mov_rgs(0, 65496), cmp_ri(0, 0), jcc("ne", "rt_ae_pop"), mov_rr(0, 7), ret(), label("rt_ae_pop"), sub_ri(0, 1), mov_gsr(65496, 0), mov_rr(1, 0), shl_ri(1, 5), mov_rgs(8, 0), add_rr(8, 1), lea_rm(8, 8, 63424), mov_rm(9, 8, 0), mov_rm(10, 8, 8), mov_rm(11, 8, 16), cmp_ri(0, 0), jcc("e", "rt_ae_zero_mark"), mov_rm(1, 8, -32), jmp("rt_ae_set_mark"), label("rt_ae_zero_mark"), mov_ri(1, 0), label("rt_ae_set_mark"), mov_gsr(65488, 1), test_ri(11, 1), jcc("e", "rt_ae_chk_gc"), cmp_ri(0, 0), jcc("e", "rt_ae_ret_unchanged"), mov_rm(1, 8, -16), or_ri(1, 1), mov_mr(8, -16, 1), jmp("rt_ae_ret_unchanged"), label("rt_ae_chk_gc"), mov_rgs(1, 144), cmp_rr(10, 1), jcc("ne", "rt_ae_ret_unchanged"), cmp_rr(12, 9), jcc("be", "rt_ae_ret_unchanged"), test_ri(7, 7), jcc("e", "rt_ae_fast_reset"), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 7), jcc("e", "rt_ae_fast_reset"), mov_rr(2, 7), and_ri(2, -8), cmp_rr(2, 9), jcc("b", "rt_ae_fast_reset"), cmp_rr(2, 12), jcc("ae", "rt_ae_fast_reset"), jmp("rt_ae_evac"), label("rt_ae_fast_reset"), mov_rr(0, 7), mov_rr(7, 9), jmp("rt_arena_do_reset"), label("rt_ae_ret_unchanged"), xa_rt_emit_arena_exit_shrink_onto("rt_ae_nshr", 10, 11), mov_rr(0, 7), ret(), fun xa_rt_emit_arena_evac_main_onto/1).

%% Emit rt_ae_evac: trigger major GC if old space lacks room for worst-case arena evacuation, else enter Cheney evacuation.
xa_rt_emit_arena_evac_main_onto(Acc) ->
    xa_asm(Acc, label("rt_ae_evac"), xa_rt_pro_with(4, 40), mov_mr(5, -40, 7), mov_mr(5, -48, 9), mov_mr(5, -56, 12), mov_rr(14, 9), mov_rr(15, 12), mov_rgs(0, 56), mov_rr(1, 15), sub_rr(1, 14), add_rr(0, 1), mov_rgs(2, 48), cmp_rr(0, 2), jcc("be", "rt_ae_do_evac"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_ae_pf_nogas"), mov_rgs(0, 408), cmp_rr(12, 0), jcc("be", "rt_ae_pf_nogas"), mov_rr(1, 12), sub_rr(1, 0), mov_rgs(8, 336), cmp_rr(1, 8), jcc("a", "rt_sandbox_mem_err"), sub_rr(8, 1), mov_gsr(336, 8), mov_gsr(408, 12), label("rt_ae_pf_nogas"), mov_ri(7, -1), call("rt_gc"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_ae_pf_done"), mov_gsr(368, 13), mov_gsr(408, 12), mov_rr(7, 12), call("rt_arena_do_reset"), label("rt_ae_pf_done"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', fun xa_rt_emit_arena_cheney_onto/1).

%% Emit rt_ae_do_evac: BFS Cheney-scan evacuated return graph in old space, charge sandbox memory, dirty outer arena, and rewind r12.
xa_rt_emit_arena_cheney_onto(Acc) ->
    xa_asm(Acc, label("rt_ae_do_evac"), mov_rgs(3, 56), mov_mr(5, -64, 3), mov_rm(7, 5, -40), call("rt_arena_evac_copy"), mov_mr(5, -40, 0), label("rt_ae_cheney"), mov_rgs(1, 56), cmp_rr(3, 1), jcc("ae", "rt_ae_evac_done"), mov_rm(0, 3, 0), mov_rr(1, 0), shr_ri(1, 8), add_rr(1, 3), mov_mr(5, -72, 1), and_ri(0, 248), cmp_ri(0, 8), jcc("e", "rt_ae_ch_pair"), xa_rt_emit_slot8_branches_onto("rt_ae_ch_cell"), cmp_ri(0, 32), jcc("e", "rt_ae_ch_clo"), cmp_ri(0, 104), jcc("e", "rt_ae_ch_vec"), cmp_ri(0, 168), jcc("e", "rt_ae_ch_s16"), cmp_ri(0, 232), jcc("e", "rt_ae_ch_hnode"), mov_rm(3, 5, -72), jmp("rt_ae_cheney"), label("rt_ae_ch_hnode"), mov_rm(10, 5, -72), lea_rm(11, 3, 16), jmp("rt_ae_ch_scan"), label("rt_ae_ch_vec"), mov_rm(10, 3, 8), shl_ri(10, 3), lea_rm(11, 3, 16), add_rr(10, 11), jmp("rt_ae_ch_scan"), label("rt_ae_ch_s16"), lea_rm(11, 3, 16), lea_rm(10, 3, 24), jmp("rt_ae_ch_scan"), label("rt_ae_ch_pair"), lea_rm(11, 3, 8), lea_rm(10, 3, 24), jmp("rt_ae_ch_scan"), label("rt_ae_ch_cell"), lea_rm(11, 3, 8), lea_rm(10, 3, 16), jmp("rt_ae_ch_scan"), label("rt_ae_ch_clo"), mov_rm(10, 3, 24), add_ri(10, 1), shl_ri(10, 3), lea_rm(11, 3, 32), add_rr(10, 11), label("rt_ae_ch_scan"), call("rt_arena_scan_range"), mov_rm(3, 5, -72), jmp("rt_ae_cheney"), label("rt_ae_evac_done"), mov_rgs(8, 56), mov_rm(9, 5, -64), sub_rr(8, 9), mov_rgs(1, 320), cmp_ri(1, 2), jcc("ne", "rt_ae_nosb"), mov_rgs(9, 336), cmp_rr(8, 9), jcc("a", "rt_sandbox_mem_err"), sub_rr(9, 8), mov_gsr(336, 9), label("rt_ae_nosb"), mov_rgs(8, 65496), cmp_ri(8, 0), jcc("e", "rt_ae_noouter"), sub_ri(8, 1), shl_ri(8, 5), mov_rgs(9, 0), add_rr(8, 9), lea_rm(8, 8, 63424), mov_rm(9, 8, 16), or_ri(9, 1), mov_mr(8, 16, 9), label("rt_ae_noouter"), mov_rm(0, 5, -40), mov_rm(7, 5, -48), call("rt_arena_do_reset"), 'xa-rt-epi-onto').

%% Assemble the scoped with-arena nursery-rewind and return-value evacuation runtime subsystem.
xa_rt_emit_arena_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_gc_sync_arenas_onto(_Th1),
    _Th3 = xa_rt_emit_old_alloc_onto(_Th2),
    _Th4 = xa_rt_emit_arena_enter_onto(_Th3),
    _Th5 = xa_rt_emit_arena_unwind_onto(_Th4),
    _Th6 = xa_rt_emit_arena_reset_onto(_Th5),
    _Th7 = xa_rt_emit_arena_evac_onto(_Th6),
    xa_rt_emit_arena_exit_onto(_Th7).

%% Top-level emitter assembling _start/CLI, syscalls, CPUID, perm/2-gen GC, arenas, symbols, strings, file/console I/O, parser, JIT, sandbox, profiler, and OS/Unix sockets.
xa_rt_emit_gcio_all_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_start_cli_onto(_Th1),
    _Th3 = xa_rt_emit_sys_helpers_onto(_Th2),
    _Th4 = xa_rt_emit_cpu_detect_onto(_Th3),
    _Th5 = xa_rt_emit_perm_alloc_onto(_Th4),
    _Th6 = xa_rt_emit_gc_alloc_onto(_Th5),
    _Th7 = xa_rt_emit_arena_onto(_Th6),
    _Th8 = xa_rt_emit_init_onto(_Th7),
    _Th9 = xa_rt_emit_symbols_onto(_Th8),
    _Th10 = xa_rt_emit_strings_onto(_Th9),
    _Th11 = xa_rt_emit_string_ext_onto(_Th10),
    _Th12 = xa_rt_emit_file_io_onto(_Th11),
    _Th13 = xa_rt_emit_console_io_onto(_Th12),
    _Th14 = xa_rt_emit_manifest_repl_part1_onto(_Th13),
    _Th15 = xa_rt_emit_fast_parser_part1_onto(_Th14),
    _Th16 = xa_rt_emit_jit_call_onto(_Th15),
    _Th17 = xa_rt_emit_sandbox_all_onto(_Th16),
    _Th18 = xa_rt_emit_profile_daemon_onto(_Th17),
    xa_rt_emit_os_builtins_onto(_Th18).

%% Non-blocking opens: read-file / write-file open with O_NONBLOCK so that opening a FIFO or device with no peer can never
%% hang the host. Sandboxed code keeps the regular-file-only contract (non-regular targets are rejected after fstat);
%% unrestricted code gets the blocking mode back via fcntl(F_SETFL, 0) before any I/O on a non-regular file.
xa_rt_sb_nb_flag(Flags, Buf) ->
    xa_asm(Buf, mov_ri(6, Flags), mov_rgs(1, 320), cmp_ri(1, 2), jcc("ne", ("rt_nbf_" ++ al_str(Flags))), or_ri(6, 2048), label(("rt_nbf_" ++ al_str(Flags)))).

%% Clamp each streaming read-file chunk request to at most 64 KiB.
xa_rt_rf_clamp(Buf) ->
    xa_asm(Buf, cmp_ri(2, 65536), jcc("be", "rt_rf_sclamp"), mov_ri(2, 65536), label("rt_rf_sclamp")).

%% write frame: fd at [rbp-56]; fstat buffer at [rbp-216] (st_mode at [rbp-192]). Only sandboxed opens are O_NONBLOCK
%% (see xa-rt-sb-nb-flag) and must be regular files; unrestricted code keeps the blocking open of FIFOs/devices.
xa_rt_wcf_nbchk(Buf) ->
    xa_asm(Buf, mov_rgs(1, 320), cmp_ri(1, 2), jcc("ne", "rt_wcf_nb_ok"), mov_rr(7, 0), lea_rm(6, 5, -216), mov_ri(0, 5), syscall(), cmp_ri(0, 0), jcc("l", "rt_wcf_nb_bad"), mov_rm(1, 5, -192), and_ri(1, 61440), cmp_ri(1, 32768), jcc("e", "rt_wcf_nb_ok"), label("rt_wcf_nb_bad"), mov_rm(7, 5, -56), mov_ri(0, 3), syscall(), jmp("rt_wcfc_err"), label("rt_wcf_nb_ok"), mov_rm(0, 5, -56)).

%% Heap / nursery / TLS mappings made at thread start are checked (MAP_FAILED = -4095..-1): a failed mapping prints a clear
%% message and exits 1 instead of faulting on a wild pointer. rt_init_oom must not touch gs (the TLS block may be the failed map).
xa_rt_itt_chk(Buf) ->
    xa_asm(Buf, cmp_ri(0, -4096), jcc("a", "rt_init_oom")).

%% Emit rt_init_oom: GS-free stderr OOM exit for failed thread/TLS startup mmaps, followed by rt_apply_tp.
xa_rt_emit_init_oom_onto(Acc) ->
    xa_asm(Acc, label("rt_init_oom"), mov_ri(7, 2), lea_rip(6, "rt_msg_init_oom"), mov_ri(2, 64), mov_ri(0, 1), syscall(), mov_ri(7, 1), mov_ri(0, 231), syscall(), 'xa-rt-emit-apply-tp-onto').

%% Bare "." (an unescaped one-byte token, never |.|) is the dotted-pair marker. Per-frame flags ride in the frame kind
%% ([rbp-168]: 1 list / 2 vec): 32 = the token being attached is a bare dot (cleared when it gets quoted), 4 = the item
%% attached last was a bare dot, 8 = the one before it was; 64 = an item was already attached, so a bare dot attached while 64 is clear is a LEADING dot and never sets 4 (parse-lisp needs a third item below a penultimate dot, so `#(. 1)` is the symbol `.` then 1, not a dotted vector). A list closes as dotted only when flag 8 is set, i.e. the
%% penultimate item is a bare dot; the symbol |.| (and a quoted '.) stays an ordinary element.
xa_rt_pl_dotmark(Acc) ->
    xa_rt_emit_insts_onto([["cmp-ri", 6, 1], ["jcc", "ne", "rt_pl_dm1"], ["movzx-rm8", 0, 7, 0], ["cmp-ri", 0, 46], ["jcc", "ne", "rt_pl_dm1"], ["mov-rm", 0, 5, -168], ["or-ri", 0, 32], ["mov-mr", 5, -168, 0], ["label", "rt_pl_dm1"]], Acc).

%% Shift the native reader's per-frame bare-dot history bits (bit 32->4->8 and bit 64 non-empty) as each item attaches.
xa_rt_pl_flagupd(Acc) ->
    xa_rt_emit_insts_onto([["mov-rm", 0, 5, -168], ["mov-rr", 2, 0], ["and-ri", 2, 67], ["test-ri", 0, 4], ["jcc", "e", "rt_pl_fu1"], ["or-ri", 2, 8], ["label", "rt_pl_fu1"], ["test-ri", 0, 32], ["jcc", "e", "rt_pl_fu2"], ["test-ri", 0, 64], ["jcc", "e", "rt_pl_fu2"], ["or-ri", 2, 4], ["label", "rt_pl_fu2"], ["or-ri", 2, 64], ["mov-mr", 5, -168, 2]], Acc).

%% Reader error messages, worded exactly like parse-lisp's (xa-std-parse-*). A streaming reader cannot know about a
%% later tokenizer error, so for an input with several faults the first fault in source order is the one reported
%% (parse-lisp reports tokenizer faults, i.e. unterminated string / |symbol|, before parse faults).
xa_rt_pl_errdata(Buf) ->
    xa_rt_data_cstr("rt_msg_pl_ubar", "Unterminated |symbol|\n", xa_rt_data_cstr("rt_msg_pl_ustr", "Unterminated string literal\n", xa_rt_data_cstr("rt_msg_pl_unexp", "Unexpected ')'\n", xa_rt_data_cstr("rt_msg_pl_dang", "Dangling quote before ')'\n", xa_rt_data_cstr("rt_msg_pl_uncl", "Unclosed '(' or '#(' or dangling quote\n", Buf))))).

%% Emit the five native reader fatal error trampolines matching xa-std-parse-* diagnostics.
xa_rt_pl_errmsgs(Acc) ->
    xa_rt_emit_insts_onto([["label", "rt_pl_err_ubar"], ["lea-rip", 7, "rt_msg_pl_ubar"], ["jmp", "rt_fatal"], ["label", "rt_pl_err_ustr"], ["lea-rip", 7, "rt_msg_pl_ustr"], ["jmp", "rt_fatal"], ["label", "rt_pl_err_unexp"], ["lea-rip", 7, "rt_msg_pl_unexp"], ["jmp", "rt_fatal"], ["label", "rt_pl_err_dang"], ["lea-rip", 7, "rt_msg_pl_dang"], ["jmp", "rt_fatal"], ["label", "rt_pl_err_uncl"], ["lea-rip", 7, "rt_msg_pl_uncl"], ["jmp", "rt_fatal"]], Acc).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

