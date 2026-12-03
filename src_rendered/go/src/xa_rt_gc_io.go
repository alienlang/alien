// [Alien pure view (go) | 298 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	default:
		return alEq(a, b)
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer

// Emit n zero-initialized 64-bit .data words (used for rt_hs_slots and rt_conn_pend tables).
func xaRtDataHsSlotsOnto(n any, acc any) any {
	if alEqual(n, 0) {
		return acc
	} else {
		return xaRtDataHsSlotsOnto((n - 1), xaOp1("quad-data", 0, acc))
	}
}

// Emit .data globals for randomized hashing, AVX2/FMA detection, TCP backpressure/handshake tables, monitor freelist,
// Unix fd registry, and the main-thread nursery reservation bounds used for with-arena region growth (0 = none).
func xaRtEmitExtraScalarsOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataQ("rt_hash_seed", 0, __th_1)
	__th_3 := xaRtDataQ("rt_has_avx2_fma", 0, __th_2)
	__th_4 := xaRtDataQ("rt_has_sha_ni", 0, __th_3)
	__th_5 := xaRtDataQ("rt_tcp_conn_cnt", 0, __th_4)
	__th_6 := xaRtDataQ("rt_cpend_next", 0, __th_5)
	__th_7 := xaRtDataQ("rt_hs_next", 0, __th_6)
	__th_8 := xaOp1("label", "rt_hs_slots", __th_7)
	__th_9 := xaRtDataHsSlotsOnto(32, __th_8)
	__th_10 := xaOp1("label", "rt_conn_pend", __th_9)
	__th_11 := xaRtDataHsSlotsOnto(256, __th_10)
	__th_12 := xaRtDataQ("rt_mon_freelist", 0, __th_11)
	__th_13 := xaRtDataQ("rt_mon_fl_lock", 0, __th_12)
	__th_14 := xaRtDataQ("rt_ux_fd_lock", 0, __th_13)
	__th_15 := xaRtDataQ("rt_ux_fd_generation", 0, __th_14)
	__th_16 := xaRtDataQ("rt_proc_lock", 0, __th_15)
	__th_17 := xaRtDataQ("rt_proc_generation", 0, __th_16)
	__th_18 := xaRtDataQ("rt_rl_stdin_poison", 0, __th_17)
	__th_19 := xaRtDataQ("rt_flag_pure_binary", 0, __th_18)
	__th_20 := xaRtDataQ("rt_nur_rsv_base", 0, __th_19)
	return xaRtDataQ("rt_nur_rsv_end", 0, __th_20)
}

// Emit core runtime .data globals, static GC root range, Unix fd table, and pre-allocated static empty map/strings/t symbol.
func xaRtEmitDataScalarsOnto(acc any) any {
	return xaAsm(acc, xaRtDataQ("rt_val_t", 0), xaRtDataQ("rt_val_empty_str", 0), xaRtDataQ("rt_val_nil_str", 0), xaRtDataQ("rt_val_empty_map", 0), xaRtDataQ("rt_semi_size", 33554432), xaRtDataQ("rt_perm_ptr", 0), xaRtDataQ("rt_perm_end", 0), xaRtDataQ("rt_perm_lock", 0), xaRtDataQ("rt_remote_symbol_bytes", 0), xaRtDataQ("rt_sym_lock", 0), xaRtDataQ("rt_const_frozen", 0), xaRtDataQ("rt_multicore_active", 0), xaRtDataQ("rt_node_id", 0), xaRtDataQ("rt_next_local_id", 2), xaRtDataQ("rt_actor_lock", 0), xaRtDataQ("rt_peer_lock", 0), xaRtDataQ("rt_listen_fd", -1), xaRtDataQ("rt_listen_port", 0), xaRtDataQ("rt_cli_argc", 0), xaRtDataQ("rt_cli_argv", 0), xaRtDataQ("rt_cli_envp", 0), xaRtDataQ("rt_main_stk_limit", 0), xaRtDataQ("rt_opt_bench", 0), xaRtDataQ("rt_opt_raw", 0), xaRtDataQ("rt_opt_fmtprog", 0), xaRtDataQ("rt_opt_gcstats", 0), xaRtDataQ("rt_opt_call_cstr", 0), xaRtDataQ("rt_opt_out_cstr", 0), xaRtDataQ("rt_opt_outelf_cstr", 0), xaRtDataQ("rt_opt_outelfraw_cstr", 0), xaRtDataQ("rt_opt_jitlisp_cstr", 0), xaRtDataQ("rt_opt_repl_init", 0), xaRtDataQ("rt_opt_repl_step", 0), xaRtDataQ("rt_opt_repl_reply", 0), xaRtDataQ("rt_opt_turn_sep", 0), xaRtDataQ("rt_opt_script_file", 0), xaRtDataQ("rt_opt_profile", 0), xaRtDataQ("rt_opt_profjson", 0), xaRtDataQ("rt_opt_comp_daemon", 0), xaRtDataQ("rt_opt_sbworker", 0), xaRtEmitExtraScalarsOnto, label("rt_unix_fd_tab"), zeroBytes(32768), align8(), label("rt_proc_tab"), zeroBytes(2048), align8(), label("rt_static_roots_start"), xaRtDataQ("rt_user_cli_list", 7), xaRtDataQ("rt_cli_call_args", 7), label("rt_static_roots_end"), label("rt_map_empty"), quadData(6312), quadData(0), quadData(7), label("rt_str_empty"), quadData(6160), quadData(0), zeroBytes(8), label("rt_str_nil"), quadData(6160), quadData(3), ascii("nil"), zeroBytes(5), label("rt_str_t"), quadData(6160), quadData(1), ascii("t"), zeroBytes(7), label("rt_sym_t"), quadData(8216), quadData(0), quadData(0), quadData(0), xaRtEmitDataMsgsOnto)
}

// Emit runtime diagnostic strings, CLI option names, backtrace/profile/REPL templates, type prefixes, and reader symbol literals.
func xaRtEmitDataMsgsOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataCstr("rt_msg_no_popcnt", "Alien requires a CPU with POPCNT\n", __th_1)
	__th_3 := xaRtDataCstr("rt_msg_not_num", "Expected integer\n", __th_2)
	__th_4 := xaRtDataCstr("rt_msg_div_zero", "Division by zero\n", __th_3)
	__th_5 := xaRtDataCstr("rt_msg_not_pair", "Expected pair\n", __th_4)
	__th_6 := xaRtDataCstr("rt_msg_not_str", "Expected string\n", __th_5)
	__th_7 := xaRtDataCstr("rt_msg_not_fn", "Not callable\n", __th_6)
	__th_8 := xaRtDataCstr("rt_msg_arity", "Arity mismatch\n", __th_7)
	__th_9 := xaRtDataCstr("rt_msg_oob", "Index out of bounds\n", __th_8)
	__th_10 := xaRtDataCstr("rt_msg_i32_rng", "i32 element out of range (expected -2147483648..2147483647)\n", __th_9)
	__th_11 := xaRtDataCstr("rt_msg_u8_rng", "u8 element out of range (expected 0..255)\n", __th_10)
	__th_12 := xaRtDataCstr("rt_msg_f64_int", "f64->int: value is NaN, infinite, or outside the 64-bit integer range\n", __th_11)
	__th_13 := xaRtDataCstr("rt_msg_i32add_len", "i32-vec-add length mismatch\n", __th_12)
	__th_14 := xaRtDataCstr("rt_msg_f32add_len", "f32-vec-add length mismatch\n", __th_13)
	__th_15 := xaRtDataCstr("rt_msg_io", "File I/O error\n", __th_14)
	__th_16 := xaRtDataCstr("rt_msg_heap_oom", "Out of memory: heap size limit exceeded or cannot map more heap\n", __th_15)
	__th_17 := xaRtDataCstr("rt_msg_bad_call", "Unknown exported function\n", __th_16)
	__th_18 := xaRtDataCstr("rt_msg_err_pfx", "LispError: ", __th_17)
	__th_19 := xaRtDataCstr("rt_msg_bench_pfx", "BENCH_MS=", __th_18)
	__th_20 := xaRtDataCstr("rt_msg_gc_pfx", "GC_COLLECTIONS=", __th_19)
	__th_21 := xaRtDataCstr("rt_msg_gc_peak", " PEAK_LIVE=", __th_20)
	__th_22 := xaRtDataCstr("rt_msg_gc_alloc", " ALLOC_BYTES=", __th_21)
	__th_23 := xaRtDataCstr("rt_msg_gc_minor", " MINOR=", __th_22)
	__th_24 := xaRtDataCstr("rt_msg_gc_major", " MAJOR=", __th_23)
	__th_25 := xaRtDataCstr("rt_msg_gc_wswept", " WEAK_SWEPT=", __th_24)
	__th_26 := xaRtDataCstr("rt_msg_nl", "\n", __th_25)
	__th_27 := xaRtDataCstr("rt_msg_sp", " ", __th_26)
	__th_28 := xaRtDataCstr("rt_msg_dot", ".", __th_27)
	__th_29 := xaRtDataCstr("rt_fl_call", "--call", __th_28)
	__th_30 := xaRtDataCstr("rt_fl_args", "--args", __th_29)
	__th_31 := xaRtDataCstr("rt_msg_cli_args", "invalid --args: expected exactly one proper list\n", __th_30)
	__th_32 := xaRtDataCstr("rt_fl_arg", "--arg", __th_31)
	__th_33 := xaRtDataCstr("rt_fl_intarg", "--int-arg", __th_32)
	__th_34 := xaRtDataCstr("rt_fl_filearg", "--file-arg", __th_33)
	__th_35 := xaRtDataCstr("rt_fl_filearg2", "--file-arg2", __th_34)
	__th_36 := xaRtDataCstr("rt_fl_lisparg", "--aln-file-arg", __th_35)
	__th_37 := xaRtDataCstr("rt_fl_out", "--out", __th_36)
	__th_38 := xaRtDataCstr("rt_fl_outelf", "--out-elf-hex", __th_37)
	__th_39 := xaRtDataCstr("rt_fl_outelfraw", "--out-elf", __th_38)
	__th_40 := xaRtDataCstr("rt_fl_raw", "--raw", __th_39)
	__th_41 := xaRtDataCstr("rt_fl_fmtprog", "--format-program", __th_40)
	__th_42 := xaRtDataCstr("rt_fl_bench", "--bench", __th_41)
	__th_43 := xaRtDataCstr("rt_fl_gcstats", "--gc-stats", __th_42)
	__th_44 := xaRtDataCstr("rt_fl_gcsize", "--gc-size", __th_43)
	__th_45 := xaRtDataCstr("rt_fl_gcthresh", "--gc-thresh", __th_44)
	__th_46 := xaRtDataCstr("rt_fl_jitlisp", "--jit-aln", __th_45)
	__th_47 := xaRtDataCstr("rt_fl_lispman", "--aln-manifest", __th_46)
	__th_48 := xaRtDataCstr("rt_fl_rinit", "--repl-init", __th_47)
	__th_49 := xaRtDataCstr("rt_fl_rstep", "--repl-step", __th_48)
	__th_50 := xaRtDataCstr("rt_fl_rreply", "--repl-reply", __th_49)
	__th_51 := xaRtDataCstr("rt_fl_tsep", "--turn-sep", __th_50)
	__th_52 := xaRtDataCstr("rt_fl_sfile", "--script-file", __th_51)
	__th_53 := xaRtDataCstr("rt_msg_bt_hdr", "Backtrace:\n", __th_52)
	__th_54 := xaRtDataCstr("rt_msg_bt_at", "  at ", __th_53)
	__th_55 := xaRtDataCstr("rt_msg_bt_top", "<top-level>", __th_54)
	__th_56 := xaRtDataCstr("rt_msg_turn_h1", "===TURN ", __th_55)
	__th_57 := xaRtDataCstr("rt_msg_turn_h2", "===\n", __th_56)
	__th_58 := xaRtDataCstr("rt_msg_turn_e1", "\n===END_TURN ", __th_57)
	__th_59 := xaRtDataCstr("rt_name_jit_comp", "xa-jit-compile", __th_58)
	__th_60 := xaRtDataCstr("rt_name_pfx_build", "xa-rt-stream-prefix", __th_59)
	__th_61 := xaRtDataCstr("rt_name_comp_pfx", "xa-stream-compile-pfx", __th_60)
	__th_62 := xaRtDataCstr("rt_msg_jit_oom", "JIT mmap/mprotect failed or overflow\n", __th_61)
	__th_63 := xaRtDataCstr("rt_fl_profile", "--profile", __th_62)
	__th_64 := xaRtDataCstr("rt_fl_profjson", "--profile-json", __th_63)
	__th_65 := xaRtDataCstr("rt_fl_compd", "--compile-daemon", __th_64)
	__th_66 := xaRtDataCstr("rt_fl_sbworker", "--sandbox-worker", __th_65)
	__th_67 := xaRtDataCstr("rt_fl_notypecheck", "--no-typecheck", __th_66)
	__th_68 := xaRtDataCstr("rt_msg_prof_hdr", "PROFILE_TOP:\n", __th_67)
	__th_69 := xaRtDataCstr("rt_msg_prof_calls", " calls=", __th_68)
	__th_70 := xaRtDataCstr("rt_msg_prof_cyc", " cycles=", __th_69)
	__th_71 := xaRtDataCstr("rt_msg_profj_hdr", "{\"profile\":[", __th_70)
	__th_72 := xaRtDataCstr("rt_msg_profj_fn", "{\"fn\":\"", __th_71)
	__th_73 := xaRtDataCstr("rt_msg_profj_calls", "\",\"calls\":", __th_72)
	__th_74 := xaRtDataCstr("rt_msg_profj_cyc", ",\"cycles\":", __th_73)
	__th_75 := xaRtDataCstr("rt_msg_profj_rbrace", "}", __th_74)
	__th_76 := xaRtDataCstr("rt_msg_profj_comma", ",", __th_75)
	__th_77 := xaRtDataCstr("rt_msg_profj_end", "]}\n", __th_76)
	__th_78 := xaRtDataCstr("rt_msg_profj_esc_q", "\\\"", __th_77)
	__th_79 := xaRtDataCstr("rt_msg_profj_esc_bs", "\\\\", __th_78)
	__th_80 := xaRtDataCstr("rt_msg_profj_qmark", "?", __th_79)
	__th_81 := xaRtDataQ("rt_msg_vec_open", 10275, __th_80)
	__th_82 := xaRtDataQ("rt_msg_vec_close", 41, __th_81)
	__th_83 := xaRtDataCstr("rt_msg_map_pfx", "#<map:", __th_82)
	__th_84 := xaRtDataCstr("rt_msg_pid_pfx", "#<pid:", __th_83)
	__th_85 := xaRtDataCstr("rt_msg_i64v_pfx", "#<i64-vec:", __th_84)
	__th_86 := xaRtDataCstr("rt_msg_f32v_pfx", "#<f32-vec:", __th_85)
	__th_87 := xaRtDataCstr("rt_msg_i32v_pfx", "#<i32-vec:", __th_86)
	__th_88 := xaRtDataCstr("rt_msg_f64v_pfx", "#<f64-vec:", __th_87)
	__th_89 := xaRtDataCstr("rt_msg_u8v_pfx", "#<u8-vec:", __th_88)
	__th_90 := xaRtDataCstr("rt_msg_gt", ">", __th_89)
	__th_91 := xaRtDataCstr("rt_msg_not_map", "Expected map\n", __th_90)
	__th_92 := xaRtDataCstr("rt_msg_not_pid", "Expected pid\n", __th_91)
	__th_93 := xaRtDataCstr("rt_msg_clone_err", "Actor clone failed\n", __th_92)
	__th_94 := xaRtDataCstr("rt_msg_net_err", "Network syscall error\n", __th_93)
	__th_95 := xaRtDataCstr("rt_msg_msg_err", "Unserializable message value\n", __th_94)
	__th_96 := xaRtDataCstr("rt_sym_down_cstr", "down", __th_95)
	__th_97 := xaRtDataCstr("rt_sym_normal_cstr", "normal", __th_96)
	__th_98 := xaRtDataCstr("rt_sym_timeout_cstr", "timeout", __th_97)
	__th_99 := xaRtDataCstr("rt_sym_ok_cstr", "ok", __th_98)
	__th_100 := xaRtDataCstr("rt_sym_error_cstr", "error", __th_99)
	__th_101 := xaRtDataCstr("rt_sym_noproc_cstr", "noproc", __th_100)
	__th_102 := xaRtPlErrdata(__th_101)
	__th_103 := xaRtDataCstr("rt_msg_parse_vdot", "Dotted pair syntax not allowed inside vector literal\n", __th_102)
	__th_104 := xaRtDataCstr("rt_msg_parse_err", "Lisp parse error\n", __th_103)
	__th_105 := xaRtDataCstr("rt_msg_ok_pfx", "OK ", __th_104)
	__th_106 := xaRtDataCstr("rt_sym_quote_cstr", "quote", __th_105)
	__th_107 := xaRtDataCstr("rt_sym_qq_cstr", "quasiquote", __th_106)
	__th_108 := xaRtDataCstr("rt_sym_unq_cstr", "unquote", __th_107)
	__th_109 := xaRtDataCstr("rt_sym_unqs_cstr", "unquote-splicing", __th_108)
	__th_110 := xaRtDataCstr("rt_sym_dot_cstr", ".", __th_109)
	__th_111 := xaRtDataCstr("rt_sym_veclit_cstr", "__xa_vec_lit", __th_110)
	__th_112 := xaRtDataCstr("rt_fl_dashdash", "--", __th_111)
	__th_113 := xaRtDataCstr("rt_cstr_xa_cli_main", "xa-cli-main", __th_112)
	__th_114 := xaRtDataCstr("rt_cstr_pfx_usrbin", "/usr/bin/", __th_113)
	__th_115 := xaRtDataCstr("rt_cstr_pfx_bin", "/bin/", __th_114)
	__th_116 := xaRtDataCstr("rt_cstr_pfx_usrlocbin", "/usr/local/bin/", __th_115)
	__th_117 := xaRtDataCstr("rt_env_profjson", "ALIEN_PROFILE_JSON=", __th_116)
	__th_118 := xaRtDataCstr("rt_env_gcstats", "ALIEN_GC_STATS=", __th_117)
	__th_119 := xaRtDataCstr("rt_env_no_shani", "ALIEN_NO_SHA_NI=", __th_118)
	return xaRtEmitSandboxDataOnto(__th_119)
}

// Emit sandbox, capability, stack-overflow, file-I/O, and sys-exec error message C strings in .data.
func xaRtEmitSandboxDataOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtEmitSbStackDataOnto(__th_1)
	__th_3 := xaRtDataCstr("rt_name_jit_sb", "xa-jit-compile-sandbox", __th_2)
	__th_4 := xaRtDataCstr("rt_sym_err_cstr", "err", __th_3)
	__th_5 := xaRtDataCstr("rt_msg_sb_fuel", "Sandbox fuel limit exceeded", __th_4)
	__th_6 := xaRtDataCstr("rt_msg_sb_mem", "Sandbox memory limit exceeded", __th_5)
	__th_7 := xaRtDataCstr("rt_msg_sb_arity", "xa-jit-sandbox expects 6 arguments", __th_6)
	__th_8 := xaRtDataCstr("rt_msg_sb_err", "Sandbox runtime error", __th_7)
	__th_9 := xaRtDataCstr("rt_msg_type", "Runtime type error\n", __th_8)
	__th_10 := xaRtDataCstr("rt_msg_clo_jit", "Cannot return closure from JIT/sandbox\n", __th_9)
	__th_11 := xaRtDataCstr("rt_msg_bad_ret", "return-val outside catch-return\n", __th_10)
	__th_12 := xaRtDataCstr("rt_msg_clo_str", "#<fn>", __th_11)
	__th_13 := xaRtDataCstr("rt_msg_xfer_big", "Task value too large to transfer between threads (over 512 MiB)\n", __th_12)
	__th_14 := xaRtDataCstr("rt_msg_xfer_cell", "Task value holds a mutable cell and cannot be transferred between threads\n", __th_13)
	__th_15 := xaRtDataCstr("rt_msg_xfer_bad", "Task value has a corrupt object header\n", __th_14)
	__th_16 := xaRtDataCstr("rt_msg_sb_ext_fut", "Sandbox error: cannot force external pending future", __th_15)
	__th_17 := xaRtDataCstr("rt_msg_not_fut", "Expected future\n", __th_16)
	__th_18 := xaRtDataCstr("rt_msg_fut_str", "#<future>", __th_17)
	__th_19 := xaRtDataCstr("rt_msg_obj_str", "#<obj>", __th_18)
	__th_20 := xaRtDataCstr("rt_msg_depth", "Maximum recursion depth exceeded\n", __th_19)
	__th_21 := xaRtDataCstr("rt_msg_catch_depth", "Catch-return nesting depth exceeded", __th_20)
	__th_22 := xaRtDataCstr("rt_msg_arena_depth", "with-arena nesting depth exceeded", __th_21)
	__th_23 := xaRtDataCstr("rt_msg_sb_mmap", "mmap-file not allowed in sandbox", __th_22)
	__th_24 := xaRtEmitVcfDataOnto(__th_23)
	__th_25 := xaRtDataCstr("rt_msg_sb_stack", "Sandbox stack limit exceeded", __th_24)
	__th_26 := xaRtDataCstr("rt_msg_stack_overflow", "Stack overflow\n", __th_25)
	__th_27 := xaRtDataCstr("rt_msg_mmf_notreg", "mmap-file: not a regular file\n", __th_26)
	__th_28 := xaRtDataCstr("rt_msg_rf_toolarge", "read-file: input exceeds the 67108864-byte limit for non-regular or unsized files\n", __th_27)
	__th_29 := xaRtDataCstr("rt_msg_sb_cap", "Capability violation", __th_28)
	__th_30 := xaRtDataCstr("rt_msg_bad_try", "xa-try expects a 0-arg function\n", __th_29)
	__th_31 := xaRtDataCstr("rt_msg_ellipsis", "...", __th_30)
	__th_32 := xaRtDataCstr("rt_msg_sb_lim", "Sandbox invalid limits", __th_31)
	__th_33 := xaRtDataCstr("rt_msg_unbound", "Unbound variable\n", __th_32)
	__th_34 := xaRtDataCstr("rt_msg_sexec_post", "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)\n", __th_33)
	__th_35 := xaRtDataCstr("rt_msg_sexec_post2", "'\n", __th_34)
	__th_36 := xaRtDataCstr("rt_msg_sexec_pre", "sys-exec: cannot execute '", __th_35)
	__th_37 := xaRtDataCstr("rt_msg_pspawn_pre", "proc-spawn: cannot execute '", __th_36)
	__th_38 := xaRtDataCstr("rt_msg_rl_toolarge", "read-line exceeded 16 MiB limit\n", __th_37)
	__th_39 := xaRtDataCstr("rt_msg_proc_handle", "proc: invalid or closed handle\n", __th_38)
	return xaRtDataCstr("rt_msg_proc_full", "proc-spawn: process table full\n", __th_39)
}

// Emit runtime error-trampoline labels (type/unbound/bad-ret/depth) and rt_check_no_nul rejecting embedded NUL bytes in OS paths.
func xaRtEmitSecHelpersOnto(acc any) any {
	return xaAsm(acc, label("rt_err_type"), leaRip(7, "rt_msg_type"), jmp("rt_fatal"), label("rt_err_unbound"), leaRip(7, "rt_msg_unbound"), jmp("rt_fatal"), label("rt_bad_ret"), leaRip(7, "rt_msg_bad_ret"), jmp("rt_fatal"), label("rt_err_depth"), leaRip(7, "rt_msg_depth"), jmp("rt_fatal"), label("rt_err_catch_depth"), leaRip(7, "rt_msg_catch_depth"), jmp("rt_fatal"), label("rt_err_arena_depth"), leaRip(7, "rt_msg_arena_depth"), jmp("rt_fatal"), label("rt_check_no_nul"), movRm(8, 7, 6), leaRm(9, 7, 14), movRi(1, 0), label("rt_cnul_loop"), cmpRr(1, 8), jcc("ae", "rt_cnul_ok"), movzxRx8(0, 9, 1), cmpRi(0, 0), jcc("e", "rt_io_err"), addRi(1, 1), jmp("rt_cnul_loop"), label("rt_cnul_ok"), ret())
}

// Emit rt_detect_cpu_features: require POPCNT, gate AVX2+FMA into rt_has_avx2_fma, and gate SSSE3+SSE4.1+SHA-NI (unless ALIEN_NO_SHA_NI=1) into rt_has_sha_ni.
func xaRtEmitCpuDetectOnto(acc any) any {
	return xaAsm(acc, label("rt_detect_cpu_features"), push(3), movRi(0, 0), movRipr("rt_has_avx2_fma", 0), movRipr("rt_has_sha_ni", 0), cpuid(), movRr(8, 0), cmpRi(8, 1), jcc("b", "rt_cpu_no_popcnt"), movRi(0, 1), cpuid(), movRr(9, 1), testRi(9, 8388608), jcc("e", "rt_cpu_no_popcnt"), cmpRi(8, 7), jcc("b", "rt_cpu_done"), movRr(10, 9), andRi(10, 402657280), cmpRi(10, 402657280), jcc("ne", "rt_cpu_chk_shani"), xorRr(1, 1), xgetbv(), andRi(0, 6), cmpRi(0, 6), jcc("ne", "rt_cpu_chk_shani"), movRi(0, 7), xorRr(1, 1), cpuid(), testRi(3, 32), jcc("e", "rt_cpu_chk_shani"), movRi(0, 1), movRipr("rt_has_avx2_fma", 0), label("rt_cpu_chk_shani"), movRr(10, 9), andRi(10, 524800), cmpRi(10, 524800), jcc("ne", "rt_cpu_done"), movRi(0, 7), xorRr(1, 1), cpuid(), testRi(3, 536870912), jcc("e", "rt_cpu_done"), leaRip(7, "rt_env_no_shani"), movRi(6, 16), call("rt_nsec_env_get"), cmpRi(0, 0), jcc("e", "rt_cpu_set_shani"), cmpRi(2, 1), jcc("ne", "rt_cpu_set_shani"), movzxRm8(0, 0, 0), cmpRi(0, 49), jcc("e", "rt_cpu_done"), label("rt_cpu_set_shani"), movRi(0, 1), movRipr("rt_has_sha_ni", 0), label("rt_cpu_done"), pop(3), ret(), label("rt_cpu_no_popcnt"), pop(3), leaRip(7, "rt_msg_no_popcnt"), jmp("rt_fatal"))
}

// Short-circuit rt_write_all with status 0 once remaining byte count reaches <= 0.
func xaRtEmitWallOkChkOnto(acc any) any {
	return xaAsm(acc, jcc("g", "rt_wall_go"), movRi(0, 0), jmp("rt_wall_done"), label("rt_wall_go"))
}

// Retry write(2) on EINTR (-4) and return -1 on write errors or zero-byte writes in rt_write_all.
func xaRtEmitWallResChkOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, -4), jcc("e", "rt_wall_loop"), cmpRi(0, 0), jcc("g", "rt_wall_adv"), movRi(0, -1), jmp("rt_wall_done"), label("rt_wall_adv"))
}

// Emit zero-libc syscall utilities: rt_write_all, rt_cstr_len, rt_cstr_eq, rt_write_cstr, rt_fatal, backtrace symbolizer, and rt_write_u64.
func xaRtEmitSysHelpersOnto(acc any) any {
	return xaAsm(xaRtEmitSecHelpersOnto(acc), label("rt_write_all"), push(7), push(6), push(2), label("rt_wall_loop"), cmpRi(2, 0), xaRtEmitWallOkChkOnto, movRi(0, 1), syscall(), cmpRi(0, 0), xaRtEmitWallResChkOnto, addRr(6, 0), subRr(2, 0), jmp("rt_wall_loop"), label("rt_wall_done"), pop(2), pop(6), pop(7), ret(), label("rt_cstr_len"), movRi(0, 0), label("rt_csl_loop"), movzxRx8(1, 7, 0), cmpRi(1, 0), jcc("e", "rt_csl_done"), addRi(0, 1), jmp("rt_csl_loop"), label("rt_csl_done"), ret(), label("rt_cstr_eq"), movRi(1, 0), label("rt_cse_loop"), movzxRx8(0, 7, 1), movzxRx8(2, 6, 1), cmpRr(0, 2), jcc("ne", "rt_cse_no"), cmpRi(0, 0), jcc("e", "rt_cse_yes"), addRi(1, 1), jmp("rt_cse_loop"), label("rt_cse_yes"), movRi(0, 1), ret(), label("rt_cse_no"), movRi(0, 0), ret(), label("rt_write_cstr"), push(7), push(6), movRr(7, 6), call("rt_cstr_len"), movRr(2, 0), pop(6), pop(7), jmp("rt_write_all"), xaRtEmitFatalEntryOnto, push(5), movRr(5, 4), push(7), movRi(7, 2), leaRip(6, "rt_msg_err_pfx"), call("rt_write_cstr"), movRm(6, 5, -8), movRi(7, 2), call("rt_write_cstr"), pop(7), call("rt_cstr_len"), cmpRi(0, 0), jcc("e", "rt_fatal_nl_emit"), subRi(0, 1), movzxRx8(1, 7, 0), cmpRi(1, 10), jcc("e", "rt_fatal_bt"), label("rt_fatal_nl_emit"), movRi(7, 2), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), label("rt_fatal_bt"), call("rt_print_backtrace"), movRi(0, 231), movRi(7, 1), syscall(), label("rt_bt_scan_tbl"), cmpRi(6, 0), jcc("e", "rt_btst_ret"), cmpRr(7, 2), jcc("ae", "rt_btst_ret"), label("rt_btst_loop"), movRm(10, 6, 0), cmpRi(10, 0), jcc("e", "rt_btst_ret"), movRm(11, 6, 8), cmpRi(11, 0), jcc("e", "rt_btst_bar"), movRm(11, 11, 8), cmpRr(11, 7), jcc("ae", "rt_btst_next"), cmpRr(11, 8), jcc("be", "rt_btst_next"), movRr(8, 11), movRr(9, 10), jmp("rt_btst_next"), label("rt_btst_bar"), movRm(11, 6, 16), cmpRi(11, 0), jcc("e", "rt_btst_next"), cmpRr(11, 7), jcc("ae", "rt_btst_next"), cmpRr(11, 8), jcc("be", "rt_btst_next"), movRr(8, 11), movRi(9, 0), label("rt_btst_next"), addRi(6, 24), jmp("rt_btst_loop"), label("rt_btst_ret"), ret(), label("rt_bt_scan_any"), cmpRi(6, 0), jcc("e", "rt_btst_ret"), movRr(1, 6), label("rt_bta_end"), movRm(10, 6, 0), cmpRi(10, 0), jcc("e", "rt_bta_term"), addRi(6, 24), jmp("rt_bta_end"), label("rt_bta_term"), movRm(11, 6, 8), movRi(10, 1112817986), cmpRr(11, 10), jcc("ne", "rt_bta_orig"), addRi(6, 24), jmp("rt_bt_scan_tbl"), label("rt_bta_orig"), movRr(6, 1), jmp("rt_bt_scan_tbl"), label("rt_print_backtrace"), push(3), push(14), push(15), movRr(3, 5), movRi(14, 0), movRi(15, 0), label("rt_bt_loop"), cmpRi(3, 4096), jcc("b", "rt_bt_done"), cmpRi(14, 24), jcc("ae", "rt_bt_done"), movRm(7, 3, 8), movRi(8, 0), movRi(9, 0), leaRip(6, "xa_exports_table"), leaRip(2, "xa_init_program"), call("rt_bt_scan_any"), movRgs(6, 296), movRgs(2, 304), call("rt_bt_scan_any"), cmpRi(9, 0), jcc("e", "rt_bt_next"), cmpRi(15, 0), jcc("ne", "rt_bt_prfr"), movRi(15, 1), push(9), movRi(7, 2), leaRip(6, "rt_msg_bt_hdr"), call("rt_write_cstr"), pop(9), label("rt_bt_prfr"), push(9), movRi(7, 2), leaRip(6, "rt_msg_bt_at"), call("rt_write_cstr"), pop(6), movRi(7, 2), call("rt_write_cstr"), movRi(7, 2), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), addRi(14, 1), label("rt_bt_next"), movRm(0, 3, 0), cmpRr(0, 3), jcc("be", "rt_bt_done"), movRr(3, 0), jmp("rt_bt_loop"), label("rt_bt_done"), pop(15), pop(14), pop(3), ret(), label("rt_write_u64"), push(5), movRr(5, 4), subRi(4, 48), movMr(5, -8, 7), leaRm(8, 5, -16), movRr(0, 6), movRr(9, 2), movRi(1, 10), movRi(10, 0), label("rt_wu_loop"), movRi(2, 0), divR(1), addRi(2, 48), subRi(8, 1), movMr8(8, 0, 2), addRi(10, 1), cmpRi(0, 0), jcc("ne", "rt_wu_loop"), cmpRr(10, 9), jcc("l", "rt_wu_loop"), movRm(7, 5, -8), movRr(6, 8), movRr(2, 10), call("rt_write_all"), movRr(4, 5), pop(5), ret())
}

// Mark rt_perm_lock held in TLS[432] bit 0 and enforce the 512 MiB permanent-allocation size cap.
func xaRtEmitPaGotOnto(acc any) any {
	return xaAsm(acc, label("rt_pa_got"), movRgs(9, 432), orRi(9, 1), movGsr(432, 9), cmpRi(7, 536870912), jcc("be", "rt_pa_szok"), movRi(9, 0), movMr(8, 0, 9), movRgs(9, 432), andRi(9, -2), movGsr(432, 9), jmp("rt_prim_oob"), label("rt_pa_szok"))
}

// Release rt_perm_lock and clear its unwind-tracking bit 0 in TLS[432].
func xaRtEmitPaUnlockOnto(acc any) any {
	return xaAsm(acc, movMr(8, 0, 9), movRgs(9, 432), andRi(9, -2), movGsr(432, 9))
}

// Verify rt_perm_grow's anonymous mmap succeeded, releasing rt_perm_lock before jumping to rt_io_err on failure.
func xaRtEmitPgMmapChkOnto(acc any) any {
	return xaAsm(acc, syscall(), cmpRi(0, 0), jcc("g", "rt_pg_ok"), pop(6), pop(7), leaRip(8, "rt_perm_lock"), movRi(9, 0), xaRtEmitPaUnlockOnto, jmp("rt_io_err"), label("rt_pg_ok"))
}

// Emit rt_perm_alloc: spinlock-serialized bump allocator for immortal non-GC'd runtime objects (grows in >=8 MiB chunks).
func xaRtEmitPermAllocOnto(acc any) any {
	return xaAsm(acc, label("rt_perm_alloc"), leaRip(8, "rt_perm_lock"), label("rt_pa_spin"), movRi(9, 1), lockXchgMr(8, 0, 9), cmpRi(9, 0), jcc("e", "rt_pa_got"), pause(), jmp("rt_pa_spin"), xaRtEmitPaGotOnto, movRrip(0, "rt_perm_ptr"), movRr(1, 0), addRr(1, 7), movRrip(2, "rt_perm_end"), cmpRr(1, 2), jcc("a", "rt_perm_grow"), movRipr("rt_perm_ptr", 1), movRi(9, 0), xaRtEmitPaUnlockOnto, ret(), label("rt_perm_grow"), push(7), movRi(6, 8388608), cmpRr(7, 6), jcc("b", "rt_pg_mm"), movRr(6, 7), addRi(6, 4096), label("rt_pg_mm"), push(6), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtEmitPgMmapChkOnto, pop(6), pop(7), addRr(6, 0), movRipr("rt_perm_end", 6), movRr(1, 0), addRr(1, 7), movRipr("rt_perm_ptr", 1), leaRip(8, "rt_perm_lock"), movRi(9, 0), xaRtEmitPaUnlockOnto, ret())
}

// Entry guard for rt_alloc rejecting single-object heap requests above 512 MiB.
func xaRtEmitAllocChkOnto(acc any) any {
	return xaAsm(acc, label("rt_alloc"), cmpRi(7, 536870912), jcc("a", "rt_prim_oob"))
}

// Execute an mmap syscall and abort via rt_io_err on negative/zero return.
func xaRtEmitMmapChkOnto(acc any) any {
	return xaAsm(acc, syscall(), cmpRi(0, 0), jcc("le", "rt_io_err"))
}

// Execute a GC semispace/remset mmap syscall and raise rt_gc_oom on failure.
func xaRtEmitGcMmapChkOnto(acc any) any {
	return xaAsm(acc, syscall(), cmpRi(0, 0), jcc("le", "rt_gc_oom"))
}

// Mark the active with-arena frame dirty (bit 0 of flags) if a write stores a nursery pointer outside the current arena.
func xaRtEmitArenaWriteChkOnto(acc any) any {
	return xaAsm(acc, movRgs(10, 65496), cmpRi(10, 0), jcc("e", "rt_cs_noarena"), movRgs(11, 63424), cmpRr(2, 11), jcc("b", "rt_cs_noarena"), cmpRr(2, 12), jcc("ae", "rt_cs_noarena"), movRgs(11, 65488), cmpRr(7, 11), jcc("b", "rt_cs_dirty"), cmpRr(7, 12), jcc("b", "rt_cs_noarena"), label("rt_cs_dirty"), subRi(10, 1), shlRi(10, 5), movRgs(11, 0), leaRm(11, 11, 63424), addRr(11, 10), movRm(10, 11, 16), orRi(10, 1), movMr(11, 16, 10), label("rt_cs_noarena"))
}

// Emit fast bump allocator rt_alloc (r12/r13) and generational write barriers rt_cell_set / rt_rem_slot with dynamic remembered-set growth.
func xaRtEmitGcAllocOnto(acc any) any {
	return xaAsm(acc, xaRtEmitAllocChkOnto, movRr(0, 12), addRr(0, 7), cmpRr(0, 13), jcc("a", "rt_alloc_slow"), movRr(1, 12), movRr(12, 0), movRr(0, 1), ret(), xaRtEmitAllocSlowOnto, label("rt_cell_set"), addRi(7, 3), label("rt_rem_slot"), movMr(7, 0, 6), movRr(0, 6), testRi(6, 7), jcc("e", "rt_cs_ret"), movRr(1, 6), andRi(1, 7), cmpRi(1, 7), jcc("e", "rt_cs_ret"), movRr(2, 6), andRi(2, -8), movRgs(8, 16), cmpRr(2, 8), jcc("b", "rt_cs_ret"), movRgs(9, 24), cmpRr(2, 9), jcc("ae", "rt_cs_ret"), xaRtEmitArenaWriteChkOnto, movRr(1, 7), cmpRr(1, 8), jcc("b", "rt_cs_rec"), cmpRr(1, 9), jcc("b", "rt_cs_ret"), label("rt_cs_rec"), movRgs(10, 128), movRgs(11, 136), cmpRr(10, 11), jcc("b", "rt_cs_store"), push(0), push(1), shlRi(11, 1), push(11), movRr(6, 11), shlRi(6, 3), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtEmitGcMmapChkOnto, movRr(8, 0), movRr(7, 0), movRgs(6, 120), movRgs(1, 128), repMovsq(), push(8), movRgs(7, 120), movRgs(6, 136), shlRi(6, 3), movRi(0, 11), syscall(), pop(8), pop(11), movGsr(120, 8), movGsr(136, 11), pop(1), pop(0), movRgs(10, 128), label("rt_cs_store"), movRgs(8, 120), movXr64(8, 10, 1), addRi(10, 1), movGsr(128, 10), label("rt_cs_ret"), ret(), xaRtEmitGcCopyOnto)
}

// Emit the Cheney forwarding-pointer copier for minor and major GC, preserving r11 for the scan cursor.
func xaRtEmitGcCopyOnto(acc any) any {
	return xaAsm(acc, label("rt_gc_copy"), movRr(0, 7), testRi(7, 7), jcc("e", "rt_gcc_ret"), movRr(1, 7), andRi(1, 7), cmpRi(1, 7), jcc("e", "rt_gcc_ret"), movRr(6, 7), andRi(6, -8), cmpRr(6, 14), jcc("b", "rt_gcc_chkold"), cmpRr(6, 15), jcc("b", "rt_gcc_in"), label("rt_gcc_chkold"), movRgs(10, 96), cmpRi(10, 0), jcc("e", "rt_gcc_ret"), movRgs(10, 40), cmpRr(6, 10), jcc("b", "rt_gcc_ret"), movRgs(10, 48), cmpRr(6, 10), jcc("ae", "rt_gcc_ret"), label("rt_gcc_in"), movRm(2, 6, 0), testRi(2, 7), jcc("e", "rt_gcc_move"), movRr(0, 2), ret(), label("rt_gcc_move"), movRr(9, 6), movRr(0, 3), orRr(0, 1), movRr(1, 2), shrRi(1, 11), cmpRi(1, 3), jcc("ne", "rt_gcc_bulk"), movRm(8, 6, 8), movRm(10, 6, 16), movMr(3, 0, 2), movMr(3, 8, 8), movMr(3, 16, 10), addRi(3, 24), movMr(9, 0, 0), ret(), label("rt_gcc_bulk"), movRr(7, 3), repMovsq(), movRr(3, 7), movMr(9, 0, 0), label("rt_gcc_ret"), ret(), xaRtEmitGcMainPart1Onto)
}

// Emit rt_gc entry: record allocation bytes and choose minor (promote young->old) vs major (grow+mmap new old to-space) collection.
func xaRtEmitGcMainPart1Onto(acc any) any {
	return xaAsm(acc, label("rt_gc"), push(5), movRr(5, 4), movRi(0, 0), push(0), push(3), push(14), push(15), subRi(4, 64), movMr(5, -40, 7), movRgs(14, 16), movRgs(15, 24), movRr(0, 12), subRr(0, 14), movRgs(1, 176), addRr(1, 0), movGsr(176, 1), cmpRi(7, -1), jcc("ne", "rt_gc_chkmin"), movRi(7, 0), movMr(5, -40, 7), jmp("rt_gc_major"), label("rt_gc_chkmin"), movRgs(1, 32), shrRi(1, 1), cmpRr(7, 1), jcc("a", "rt_gc_major"), movRgs(1, 56), addRr(1, 0), movRgs(2, 48), cmpRr(1, 2), jcc("a", "rt_gc_major"), movRi(1, 0), movGsr(96, 1), movRgs(3, 56), movMr(5, -64, 3), movRgs(8, 40), movMr(5, -48, 8), jmp("rt_gc_scan_roots"), label("rt_gc_major"), movRi(1, 1), movGsr(96, 1), movRgs(8, 56), movRgs(9, 40), subRr(8, 9), addRr(8, 0), addRr(8, 7), addRi(8, 4096), movRr(3, 8), movRr(9, 7), shlRi(9, 2), xaRtEmitGcRoomCapOnto("rt_gc_room_mj", 7, 9, 10), cmpRr(9, 8), jcc("be", "rt_gc_msz"), movRr(8, 9), label("rt_gc_msz"), movRgs(6, 80), movRgs(9, 32), addRr(6, 9), label("rt_gc_growloop"), cmpRr(6, 8), jcc("ae", "rt_gc_mmap"), xaRtEmitGcGrowCapOnto, jmp("rt_gc_growloop"), label("rt_gc_mmap"), movMr(5, -56, 6), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("g", "rt_gc_mmap_ok"), xaRtEmitGcMmapMinOnto, label("rt_gc_mmap_ok"), movMr(5, -48, 0), movMr(5, -64, 0), movRr(3, 0), xaRtEmitGcMainPart2Onto)
}

// Inside a sandbox (TLS[320] = 2) cap the room register at the request register plus the remaining budget
// TLS[336]: the sandbox cannot allocate more, so a major GC never maps (or keeps) 4 * request past it. Clobbers rtmp.
func xaRtEmitGcRoomCapOnto(lbl any, rreq any, rroom any, rtmp any, acc any) any {
	return xaAsm(acc, movRgs(rtmp, 320), cmpRi(rtmp, 2), jcc("ne", lbl), movRgs(rtmp, 336), addRr(rtmp, rreq), cmpRr(rroom, rtmp), jcc("be", lbl), movRr(rroom, rtmp), label(lbl))
}

// The major-GC to-space mmap of [rbp-56] bytes failed (e.g. RLIMIT_AS in a Tier-2 worker): retry with the minimal
// size, rbx = live + nursery + request + 4096 rounded to 4 KiB, when that is smaller; rt_gc_oom otherwise.
func xaRtEmitGcMmapMinOnto(acc any) any {
	return xaAsm(acc, addRi(3, 4095), andRi(3, -4096), movRm(6, 5, -56), cmpRr(3, 6), jcc("ae", "rt_gc_oom"), movRr(6, 3), movMr(5, -56, 6), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtEmitGcMmapChkOnto)
}

// Double major-GC to-space size while enforcing the 4 GiB hard heap ceiling (rt_gc_oom).
func xaRtEmitGcGrowCapOnto(acc any) any {
	return xaAsm(acc, shlRi(6, 1), movRi(10, 4294967296), cmpRr(6, 10), jcc("a", "rt_gc_oom"))
}

// Emit rt_gc root scanning: walk GC-tagged stack frames, TLS roots, JIT global chains, static/mutable/unfrozen-const globals, and remembered set.
func xaRtEmitGcMainPart2Onto(acc any) any {
	return xaAsm(acc, label("rt_gc_scan_roots"), movRm(0, 5, 0), movMr(5, -72, 0), label("rt_gc_frloop"), movRm(0, 5, -72), cmpRi(0, 0), jcc("e", "rt_gc_roots_static"), movRm(1, 0, -8), movMr(5, -88, 1), movRi(2, 1), movMr(5, -80, 2), label("rt_gc_slloop"), movRm(2, 5, -80), movRm(1, 5, -88), cmpRr(2, 1), jcc("g", "rt_gc_frnext"), movRm(11, 5, -72), movRr(0, 2), addRi(0, 1), shlRi(0, 3), subRr(11, 0), movRm(7, 11, 0), call("rt_gc_copy"), movMr(11, 0, 0), movRm(2, 5, -80), addRi(2, 1), movMr(5, -80, 2), jmp("rt_gc_slloop"), label("rt_gc_frnext"), movRm(0, 5, -72), movRm(0, 0, 0), movMr(5, -72, 0), jmp("rt_gc_frloop"), label("rt_gc_roots_static"), movRgs(11, 0), addRi(11, 232), leaRm(10, 11, 32), call("rt_gc_scan_range"), movRgs(11, 0), addRi(11, 65480), leaRm(10, 11, 8), call("rt_gc_scan_range"), movRgs(11, 0), addRi(11, 69648), leaRm(10, 11, 8), call("rt_gc_scan_range"), movRgs(11, 280), movRgs(10, 288), cmpRr(11, 10), jcc("ae", "rt_gc_nojit"), call("rt_gc_scan_range"), label("rt_gc_nojit"), movRgs(11, 480), movRgs(10, 488), cmpRr(11, 10), jcc("ae", "rt_gc_nojit2"), call("rt_gc_scan_range"), label("rt_gc_nojit2"), xaRtEmitGcJchainOnto, movRgs(10, 200), cmpRi(10, 0), jcc("le", "rt_gc_chkmain"), movRgs(11, 0), addRi(11, 512), shlRi(10, 3), addRr(10, 11), call("rt_gc_scan_range"), label("rt_gc_chkmain"), movRgs(0, 272), cmpRi(0, 0), jcc("ne", "rt_gc_remscan"), leaRip(11, "rt_static_roots_start"), leaRip(10, "rt_static_roots_end"), call("rt_gc_scan_range"), leaRip(11, "xa_mut_globals_start"), leaRip(10, "xa_mut_globals_end"), call("rt_gc_scan_range"), movRrip(0, "rt_const_frozen"), cmpRi(0, 0), jcc("ne", "rt_gc_remscan"), leaRip(11, "xa_const_globals_start"), leaRip(10, "xa_const_globals_end"), call("rt_gc_scan_range"), label("rt_gc_remscan"), movRgs(0, 96), cmpRi(0, 0), jcc("ne", "rt_gc_cheney"), movRgs(10, 128), cmpRi(10, 0), jcc("le", "rt_gc_cheney"), movRgs(11, 120), shlRi(10, 3), addRr(10, 11), label("rt_gc_remloop"), cmpRr(11, 10), jcc("ae", "rt_gc_cheney"), movRm(8, 11, 0), push(10), push(8), movRm(7, 8, 0), call("rt_gc_copy"), pop(8), pop(10), movMr(8, 0, 0), addRi(11, 8), jmp("rt_gc_remloop"), xaRtEmitGcMainPart3Onto)
}

// Walk the per-thread linked list of active 32 MiB JIT arenas (TLS[400]) and scan each arena's live globals range.
func xaRtEmitGcJchainOnto(acc any) any {
	return xaAsm(acc, movRgs(8, 400), label("rt_gc_jchain_loop"), cmpRi(8, 0), jcc("e", "rt_gc_jchain_done"), movRm(11, 8, 33554408), movRm(10, 8, 33554416), cmpRr(11, 10), jcc("ae", "rt_gc_jchain_next"), movRgs(9, 280), cmpRr(11, 9), jcc("e", "rt_gc_jchain_next"), movRgs(9, 480), cmpRr(11, 9), jcc("e", "rt_gc_jchain_next"), push(8), push(8), call("rt_gc_scan_range"), pop(8), pop(8), label("rt_gc_jchain_next"), movRm(8, 8, 33554424), jmp("rt_gc_jchain_loop"), label("rt_gc_jchain_done"))
}

// Adaptively double the young nursery (up to 32 MiB main / 16 MiB pool) after minor GC when live survival exceeds 25% of nursery.
// Moving the reserved main nursery unmaps its whole with-arena reservation and disables region growth (rt_nur_rsv_* = 0).
func xaRtEmitGcNurseryGrowOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 272), cmpRi(0, 1), jcc("e", "rt_gc_ng_skip"), movRi(1, 33554432), cmpRi(0, 0), jcc("e", "rt_gc_ng_cap"), movRi(1, 16777216), label("rt_gc_ng_cap"), movRgs(2, 80), cmpRr(1, 2), jcc("be", "rt_gc_ng_chk"), movRr(1, 2), label("rt_gc_ng_chk"), movRgs(6, 32), cmpRr(6, 1), jcc("ae", "rt_gc_ng_skip"), movRr(7, 6), shrRi(7, 2), movRgs(8, 184), cmpRr(8, 7), jcc("be", "rt_gc_ng_skip"), shlRi(6, 1), cmpRr(6, 1), jcc("be", "rt_gc_ng_mmap"), movRr(6, 1), label("rt_gc_ng_mmap"), movMr(5, -96, 6), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, -4096), jcc("a", "rt_gc_ng_skip"), movRr(14, 0), movRgs(7, 16), movRgs(6, 32), movRrip(0, "rt_nur_rsv_base"), cmpRr(0, 7), jcc("ne", "rt_gc_ng_unmap"), movRrip(6, "rt_nur_rsv_end"), subRr(6, 7), movRi(0, 0), movRipr("rt_nur_rsv_base", 0), movRipr("rt_nur_rsv_end", 0), label("rt_gc_ng_unmap"), movRi(0, 11), syscall(), movRm(1, 5, -96), movRr(15, 14), addRr(15, 1), movGsr(16, 14), movGsr(24, 15), movGsr(32, 1), label("rt_gc_ng_skip"))
}

// Emit header-subtag comparisons for single-root-at-offset-8 objects (cell 40, sym 24, slice 200, f64s 120, i64s 152, future 176).
func xaRtEmitSlot8BranchesOnto(target any, acc any) any {
	return xaAsm(acc, cmpRi(0, 40), jcc("e", target), cmpRi(0, 24), jcc("e", target), cmpRi(0, 200), jcc("e", target), cmpRi(0, 120), jcc("e", target), cmpRi(0, 152), jcc("e", target), cmpRi(0, 176), jcc("e", target))
}

// Trim the old space a major GC just compacted (base [rbp-48], mapped size [rbp-56], bump rbx) to
// align_4k(young + max(semi TLS[80], live + room + 4096)), room = 4 * request [rbp-40] (capped inside a sandbox by
// xa-rt-emit-gc-room-cap-onto), young = max(TLS[32], r15 - r14) after the shrink, and unmap the tail. Major GCs run exactly when the old space is full and size the to-space for that
// pre-collection occupancy, so keeping the whole mapping doubled the old space on every major GC up to rt_gc_oom.
// The kept part is at least the semi + nursery base the next to-space starts from, and it still fits the pending
// request with room for three more (the 4 * request floor rt_gc_major sizes with) plus a whole-nursery promotion.
// TLS[48]/TLS[72] take the trimmed end.
func xaRtEmitGcMajorTrimOnto(acc any) any {
	return xaAsm(acc, movRm(8, 5, -48), movRr(0, 3), subRr(0, 8), movRm(1, 5, -40), movRr(9, 1), shlRi(9, 2), xaRtEmitGcRoomCapOnto("rt_gc_room_tr", 1, 9, 10), addRr(0, 9), addRi(0, 4096), movRgs(1, 80), cmpRr(0, 1), jcc("ae", "rt_gc_trim_sz"), movRr(0, 1), label("rt_gc_trim_sz"), movRr(1, 15), subRr(1, 14), movRgs(2, 32), cmpRr(1, 2), jcc("ae", "rt_gc_trim_yz"), movRr(1, 2), label("rt_gc_trim_yz"), addRr(0, 1), addRi(0, 4095), andRi(0, -4096), movRm(6, 5, -56), cmpRr(0, 6), jcc("ae", "rt_gc_trim_done"), subRr(6, 0), movRr(7, 8), addRr(7, 0), movGsr(48, 7), movGsr(72, 7), movRi(0, 11), syscall(), label("rt_gc_trim_done"))
}

// Emit Cheney BFS heap scan, weak-symbol table sweeping (rt_gc_sweep_weak_syms), stats update, major semispace swap, and rt_gc_scan_range.
func xaRtEmitGcMainPart3Onto(acc any) any {
	return xaAsm(acc, label("rt_gc_cheney"), movRm(11, 5, -64), cmpRr(11, 3), jcc("ae", "rt_gc_finish"), movRm(0, 11, 0), movRr(1, 0), shrRi(1, 8), addRr(1, 11), movMr(5, -64, 1), andRi(0, 248), cmpRi(0, 8), jcc("e", "rt_gc_ch_pair"), xaRtEmitSlot8BranchesOnto("rt_gc_ch_cell"), cmpRi(0, 32), jcc("e", "rt_gc_ch_clo"), cmpRi(0, 104), jcc("e", "rt_gc_ch_vec"), cmpRi(0, 168), jcc("e", "rt_gc_ch_s16"), cmpRi(0, 232), jcc("e", "rt_gc_ch_hnode"), jmp("rt_gc_cheney"), label("rt_gc_ch_hnode"), movRm(10, 5, -64), addRi(11, 16), call("rt_gc_scan_range"), jmp("rt_gc_cheney"), label("rt_gc_ch_vec"), movRm(10, 11, 8), shlRi(10, 3), addRi(11, 16), addRr(10, 11), call("rt_gc_scan_range"), jmp("rt_gc_cheney"), label("rt_gc_ch_s16"), movRm(7, 11, 16), call("rt_gc_copy"), movMr(11, 16, 0), jmp("rt_gc_cheney"), label("rt_gc_ch_pair"), movRm(7, 11, 8), call("rt_gc_copy"), movMr(11, 8, 0), movRm(7, 11, 16), call("rt_gc_copy"), movMr(11, 16, 0), jmp("rt_gc_cheney"), label("rt_gc_ch_cell"), movRm(7, 11, 8), call("rt_gc_copy"), movMr(11, 8, 0), jmp("rt_gc_cheney"), label("rt_gc_ch_clo"), movRm(10, 11, 24), addRi(10, 1), shlRi(10, 3), addRi(11, 32), addRr(10, 11), call("rt_gc_scan_range"), jmp("rt_gc_cheney"), label("rt_gc_finish"), movRrip(0, "rt_multicore_active"), cmpRi(0, 0), jcc("ne", "rt_gc_stats_up"), movRgs(0, 104), movRgs(1, 96), cmpRi(1, 0), jcc("e", "rt_gc_chkws"), movRgs(2, 112), orRr(0, 2), label("rt_gc_chkws"), cmpRi(0, 0), jcc("e", "rt_gc_stats_up"), call("rt_gc_sweep_weak_syms"), label("rt_gc_stats_up"), movRi(0, 0), movGsr(128, 0), movRm(8, 5, -48), movRr(0, 3), subRr(0, 8), movGsr(184, 0), movRgs(1, 192), cmpRr(0, 1), jcc("be", "rt_gc_nopk"), movGsr(192, 0), label("rt_gc_nopk"), movRgs(1, 144), addRi(1, 1), movGsr(144, 1), movRgs(0, 96), cmpRi(0, 0), jcc("ne", "rt_gc_fin_major"), movRgs(1, 152), addRi(1, 1), movGsr(152, 1), movGsr(56, 3), xaRtEmitGcNurseryGrowOnto, xaRtEmitGcNurseryShrinkOnto("rt_gc_nshr_mn"), call("rt_gc_sync_arenas"), movRr(12, 14), movRr(13, 15), xaRtEpiOnto, label("rt_gc_fin_major"), movRgs(1, 160), addRi(1, 1), movGsr(160, 1), movRgs(7, 40), cmpRi(7, 0), jcc("e", "rt_gc_swap"), movRgs(6, 48), subRr(6, 7), movRi(0, 11), syscall(), label("rt_gc_swap"), movRm(8, 5, -48), movRm(9, 5, -56), movGsr(40, 8), movGsr(64, 8), addRr(8, 9), movGsr(48, 8), movGsr(72, 8), movGsr(56, 3), movRgs(0, 184), shlRi(0, 1), movRgs(1, 80), label("rt_gc_semiup"), cmpRr(0, 1), jcc("b", "rt_gc_semidn"), shlRi(1, 1), jmp("rt_gc_semiup"), label("rt_gc_semidn"), movGsr(80, 1), xaRtEmitGcNurseryShrinkOnto("rt_gc_nshr_mj"), xaRtEmitGcMajorTrimOnto, call("rt_gc_sync_arenas"), movRr(12, 14), movRr(13, 15), xaRtEpiOnto, label("rt_gc_sweep_weak_syms"), movRi(9, 0), xaRtEmitSymtabBaseOnto(11), movRi(1, 0), movRgs(7, 40), movRgs(6, 48), label("rt_ws_bkt"), cmpRi(1, 16384), jcc("ae", "rt_ws_done"), movRr(8, 11), movRm(0, 8, 0), label("rt_ws_walk"), cmpRi(0, 0), jcc("e", "rt_ws_bnext"), movRm(2, 0, 24), cmpRr(0, 14), jcc("b", "rt_ws_chkold"), cmpRr(0, 15), jcc("b", "rt_ws_incol"), label("rt_ws_chkold"), movRgs(10, 96), cmpRi(10, 0), jcc("e", "rt_ws_keep"), cmpRr(0, 7), jcc("b", "rt_ws_keep"), cmpRr(0, 6), jcc("ae", "rt_ws_keep"), label("rt_ws_incol"), movRm(10, 0, 0), testRi(10, 7), jcc("e", "rt_ws_dead"), andRi(10, -8), movMr(8, 0, 10), movMr(10, 24, 2), leaRm(8, 10, 24), movRi(9, 1), movRr(0, 2), jmp("rt_ws_walk"), label("rt_ws_dead"), movMr(8, 0, 2), movRgs(10, 168), addRi(10, 1), movGsr(168, 10), movRr(0, 2), jmp("rt_ws_walk"), label("rt_ws_keep"), leaRm(8, 0, 24), movRr(0, 2), jmp("rt_ws_walk"), label("rt_ws_bnext"), addRi(11, 8), addRi(1, 1), jmp("rt_ws_bkt"), label("rt_ws_done"), movRi(10, 0), movGsr(104, 10), movRgs(10, 96), cmpRi(10, 0), jcc("ne", "rt_ws_setold"), cmpRi(9, 0), jcc("e", "rt_ws_ret"), label("rt_ws_setold"), movGsr(112, 9), label("rt_ws_ret"), ret(), label("rt_gc_scan_range"), label("rt_gcsr_loop"), cmpRr(11, 10), jcc("ae", "rt_gcsr_done"), push(10), movRm(7, 11, 0), call("rt_gc_copy"), pop(10), movMr(11, 0, 0), addRi(11, 8), jmp("rt_gcsr_loop"), label("rt_gcsr_done"), ret())
}

// Skip the nursery reservation (jump to rt_itt_nmap1) unless getrlimit(res) succeeds with an unlimited soft limit:
// a finite RLIMIT_AS (9) or RLIMIT_DATA (2, which counts private anonymous mappings) must not be eaten by it.
func xaRtEmitIttRlimInfOnto(res any, acc any) any {
	return xaAsm(acc, subRi(4, 16), leaRm(6, 5, -64), movRi(7, res), movRi(0, 97), syscall(), movRm(6, 5, -64), addRi(4, 16), cmpRi(0, 0), jcc("ne", "rt_itt_nmap1"), cmpRi(6, -1), jcc("ne", "rt_itt_nmap1"))
}

// Map the thread nursery of soft size [rbp-40]; rax = base. The main thread (kind [rbp-16] = 0) first tries to reserve
// 4x that size as demand-paged MAP_NORESERVE memory and records it in rt_nur_rsv_base/end, so a with-arena scope that
// outgrows the nursery keeps bump-allocating there (xa-rt-emit-arena-grow-onto) instead of copying its live
// temporaries in a minor GC. Isolated sandbox workers (rt_opt_sbworker != 0, whose RLIMIT_AS is installed later and
// whose region growth is disabled), finite RLIMIT_AS/RLIMIT_DATA, or mapping failure fall back to mapping just the
// nursery with no growth.
func xaRtEmitIttNurseryMapOnto(acc any) any {
	return xaAsm(acc, movRm(2, 5, -16), cmpRi(2, 0), jcc("ne", "rt_itt_nmap1"), movRrip(2, "rt_opt_sbworker"), cmpRi(2, 0), jcc("ne", "rt_itt_nmap1"), xaRtEmitIttRlimInfOnto(9), xaRtEmitIttRlimInfOnto(2), movRm(6, 5, -40), shlRi(6, 2), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 16418), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, -4096), jcc("a", "rt_itt_nmap1"), movRipr("rt_nur_rsv_base", 0), movRm(6, 5, -40), shlRi(6, 2), addRr(6, 0), movRipr("rt_nur_rsv_end", 6), jmp("rt_itt_nrsv"), label("rt_itt_nmap1"), movRm(6, 5, -40), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), xaRtIttChk, label("rt_itt_nrsv"))
}

// Emit rt_init_thread_tls (map TLS, nursery, old space, remset; set GS) and rt_init (bootstrap static values, t symbol, and 256 1-byte cached strings).
func xaRtEmitInitOnto(acc any) any {
	return xaAsm(acc, label("rt_init_thread_tls"), push(5), movRr(5, 4), subRi(4, 48), movMr(5, -8, 7), movMr(5, -16, 6), movMr(5, -24, 2), movRi(0, 9), movRi(7, 0), movRi(6, xaRtTlsSize()), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), xaRtIttChk, movMr(5, -32, 0), movRr(6, 0), movRi(7, 4097), movRi(0, 158), syscall(), movRm(0, 5, -32), movGsr(0, 0), movRm(0, 5, -24), movGsr(8, 0), movRm(0, 5, -16), movGsr(272, 0), movRi(1, 7), movGsr(232, 1), movGsr(240, 1), movGsr(248, 1), movGsr(256, 1), movGsr(65480, 1), movGsr(69648, 1), movRm(6, 5, -8), movGsr(80, 6), movRi(1, 33554432), movRm(2, 5, -16), cmpRi(2, 0), jcc("e", "rt_itt_nsz"), movRi(1, 8388608), cmpRi(2, 2), jcc("e", "rt_itt_nsz"), movRi(1, 262144), label("rt_itt_nsz"), cmpRr(6, 1), jcc("ae", "rt_itt_nmm"), movRr(1, 6), label("rt_itt_nmm"), movMr(5, -40, 1), movGsr(32, 1), xaRtEmitIttNurseryMapOnto, movRr(12, 0), movGsr(16, 0), movRm(6, 5, -40), addRr(0, 6), movRr(13, 0), movGsr(24, 0), movRm(6, 5, -8), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), xaRtIttChk, movGsr(40, 0), movGsr(56, 0), movGsr(64, 0), movRm(6, 5, -8), addRr(0, 6), movGsr(48, 0), movGsr(72, 0), movRi(6, 65536), movRi(11, 8192), movRm(2, 5, -16), cmpRi(2, 0), jcc("e", "rt_itt_rmm"), movRi(6, 16384), movRi(11, 2048), cmpRi(2, 2), jcc("e", "rt_itt_rmm"), movRi(6, 4096), movRi(11, 512), label("rt_itt_rmm"), push(11), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), xaRtIttChk, pop(11), movGsr(120, 0), movGsr(136, 11), movRi(0, 0), movGsr(128, 0), movGsr(480, 0), movGsr(488, 0), movGsr(88, 0), movGsr(216, 0), movGsr(312, 0), movGsr(496, 0), movGsr(504, 0), movGsr(65472, 0), movGsr(65488, 0), movGsr(65496, 0), movGsr(65504, 0), movGsr(65512, 0), movGsr(65520, 0), movGsr(65528, 0), movGsr(69632, 0), movGsr(69640, 0), movRm(0, 5, -32), movRr(4, 5), pop(5), ret(), label("rt_init"), xaRtProWith(3, 64), movRrip(7, "rt_semi_size"), movRi(6, 0), movRi(2, 1), xaRtEmitInitSecOnto, leaRip(0, "rt_map_empty"), addRi(0, 5), movRipr("rt_val_empty_map", 0), leaRip(0, "rt_str_empty"), addRi(0, 2), movRipr("rt_val_empty_str", 0), leaRip(0, "rt_str_nil"), addRi(0, 2), movRipr("rt_val_nil_str", 0), leaRip(0, "rt_str_t"), addRi(0, 2), leaRip(1, "rt_sym_t"), movMr(1, 8, 0), leaRip(7, "rt_str_t"), addRi(7, 16), movRi(6, 1), call("rt_hash_lower"), leaRip(1, "rt_sym_t"), movMr(1, 16, 0), andRi(0, 16383), xaRtEmitSymtabBaseOnto(2), movXr64(2, 0, 1), addRi(1, 3), movRipr("rt_val_t", 1), movRi(7, 6144), call("rt_perm_alloc"), leaRip(8, "xa_bss_base"), addRi(8, 33280), movRi(1, 0), label("rt_init_csloop"), cmpRi(1, 256), jcc("ge", "rt_init_done"), movRi(2, 6160), movMr(0, 0, 2), movRi(2, 1), movMr(0, 8, 2), movMr8(0, 16, 1), movRi(2, 0), movMr8(0, 17, 2), movRr(9, 0), addRi(9, 2), movXr64(8, 1, 9), addRi(0, 24), addRi(1, 1), jmp("rt_init_csloop"), label("rt_init_done"), xaRtEpiOnto, xaRtEmitFreezeMulticoreOnto)
}

// Emit rt_freeze_val (copy graphs to perm heap), rt_freeze_const_globals, and rt_enter_multicore (promote weak symbols to perm before spawning threads).
func xaRtEmitFreezeMulticoreOnto(acc any) any {
	return xaAsm(acc, label("rt_freeze_val"), movRr(0, 7), testRi(7, 7), jcc("e", "rt_fv_ret"), movRr(1, 7), andRi(1, 7), cmpRi(1, 7), jcc("e", "rt_fv_ret"), movRr(6, 7), andRi(6, -8), movRgs(8, 16), cmpRr(6, 8), jcc("b", "rt_fv_chkold"), movRgs(8, 24), cmpRr(6, 8), jcc("b", "rt_fv_do"), label("rt_fv_chkold"), movRgs(8, 40), cmpRr(6, 8), jcc("b", "rt_fv_ret"), movRgs(8, 48), cmpRr(6, 8), jcc("ae", "rt_fv_ret"), label("rt_fv_do"), call("rt_sb_stkchk"), push(5), movRr(5, 4), subRi(4, 48), movMr(5, -8, 6), movMr(5, -16, 1), movRm(7, 6, 0), shrRi(7, 8), movMr(5, -32, 7), call("rt_perm_alloc"), movMr(5, -24, 0), movRr(7, 0), movRm(6, 5, -8), movRm(1, 5, -32), shrRi(1, 3), repMovsq(), movRm(1, 5, -16), cmpRi(1, 1), jcc("e", "rt_fv_pair"), movRm(8, 5, -24), movRm(0, 8, 0), andRi(0, 248), cmpRi(0, 104), jcc("e", "rt_fv_slots"), cmpRi(0, 232), jcc("e", "rt_fv_slots"), cmpRi(0, 168), jcc("e", "rt_fv_s16"), xaRtEmitSlot8BranchesOnto("rt_fv_slot8"), cmpRi(0, 32), jcc("e", "rt_fv_closure"), jmp("rt_fv_done"), label("rt_fv_slot8"), movRm(7, 8, 8), call("rt_freeze_val"), movRm(8, 5, -24), movMr(8, 8, 0), jmp("rt_fv_done"), label("rt_fv_s16"), movRm(7, 8, 16), call("rt_freeze_val"), movRm(8, 5, -24), movMr(8, 16, 0), jmp("rt_fv_done"), label("rt_fv_pair"), movRm(8, 5, -24), movRm(7, 8, 8), call("rt_freeze_val"), movRm(8, 5, -24), movMr(8, 8, 0), movRm(7, 8, 16), call("rt_freeze_val"), movRm(8, 5, -24), movMr(8, 16, 0), jmp("rt_fv_done"), label("rt_fv_closure"), movRi(0, 40), jmp("rt_fv_slots_setup"), label("rt_fv_slots"), movRi(0, 16), label("rt_fv_slots_setup"), movMr(5, -40, 0), label("rt_fv_sloop"), movRm(0, 5, -40), movRm(1, 5, -32), cmpRr(0, 1), jcc("ae", "rt_fv_done"), movRm(8, 5, -24), addRr(8, 0), movRm(7, 8, 0), call("rt_freeze_val"), movRm(8, 5, -24), movRm(1, 5, -40), addRr(8, 1), movMr(8, 0, 0), addRi(1, 8), movMr(5, -40, 1), jmp("rt_fv_sloop"), label("rt_fv_done"), movRm(0, 5, -24), movRm(1, 5, -16), orRr(0, 1), movRr(4, 5), pop(5), label("rt_fv_ret"), ret(), label("rt_freeze_const_globals"), movRrip(0, "rt_const_frozen"), cmpRi(0, 0), jcc("ne", "rt_fcg_ret"), push(5), movRr(5, 4), subRi(4, 16), leaRip(0, "xa_const_globals_start"), leaRip(1, "xa_const_globals_end"), movMr(5, -8, 0), movMr(5, -16, 1), label("rt_fcg_loop"), movRm(8, 5, -8), movRm(9, 5, -16), cmpRr(8, 9), jcc("ae", "rt_fcg_done"), movRm(7, 8, 0), call("rt_freeze_val"), movRm(8, 5, -8), movMr(8, 0, 0), addRi(8, 8), movMr(5, -8, 8), jmp("rt_fcg_loop"), label("rt_fcg_done"), movRi(0, 1), movRipr("rt_const_frozen", 0), movRr(4, 5), pop(5), label("rt_fcg_ret"), ret(), label("rt_enter_multicore"), movRrip(0, "rt_multicore_active"), cmpRi(0, 0), jcc("ne", "rt_em_fastret"), movRgs(0, 104), movRgs(1, 112), orRr(0, 1), cmpRi(0, 0), jcc("e", "rt_em_mark"), xaRtProWith(3, 48), movRi(7, -1), call("rt_gc"), movRi(0, 0), movMr(5, -40, 0), label("rt_em_bkt"), movRm(1, 5, -40), cmpRi(1, 16384), jcc("ae", "rt_em_rewrite"), xaRtEmitSymtabBaseOnto(8), shlRi(1, 3), addRr(8, 1), movMr(5, -48, 8), movRm(0, 8, 0), movMr(5, -56, 0), label("rt_em_walk"), movRm(9, 5, -56), cmpRi(9, 0), jcc("e", "rt_em_bnext"), movRm(10, 9, 24), movMr(5, -64, 10), movRgs(11, 40), cmpRr(9, 11), jcc("b", "rt_em_keep"), movRgs(11, 48), cmpRr(9, 11), jcc("ae", "rt_em_keep"), movRm(7, 9, 8), call("rt_freeze_val"), movMr(5, -72, 0), movRi(7, 32), call("rt_perm_alloc"), movRm(9, 5, -56), movRi(2, 8216), movMr(0, 0, 2), movRm(2, 5, -72), movMr(0, 8, 2), movRm(2, 9, 16), movMr(0, 16, 2), movRm(10, 5, -64), movMr(0, 24, 10), movRm(8, 5, -48), movMr(8, 0, 0), movRr(2, 0), addRi(2, 3), movMr(9, 0, 2), leaRm(8, 0, 24), movMr(5, -48, 8), movMr(5, -56, 10), jmp("rt_em_walk"), label("rt_em_keep"), leaRm(8, 9, 24), movMr(5, -48, 8), movRm(10, 5, -64), movMr(5, -56, 10), jmp("rt_em_walk"), label("rt_em_bnext"), movRm(1, 5, -40), addRi(1, 1), movMr(5, -40, 1), jmp("rt_em_bkt"), label("rt_em_rewrite"), movRi(0, 0), movGsr(104, 0), movGsr(112, 0), movRi(7, -1), call("rt_gc"), movRi(0, 1), movRipr("rt_multicore_active", 0), xaRtEpiOnto, label("rt_em_mark"), movRi(0, 1), movRipr("rt_multicore_active", 0), label("rt_em_fastret"), ret())
}

// Initialize main-thread TLS, ignore SIGPIPE via rt_sigaction(13), and seed rt_hash_seed from getrandom(318).
func xaRtEmitInitSecOnto(acc any) any {
	return xaAsm(acc, call("rt_init_thread_tls"), movRi(0, 1), movMr(5, -80, 0), movRi(0, 0), movMr(5, -72, 0), movMr(5, -64, 0), movMr(5, -56, 0), movRi(7, 13), leaRm(6, 5, -80), movRi(2, 0), movRi(10, 8), movRi(0, 13), syscall(), movRi(0, -7046029254386353131), movMr(5, -48, 0), leaRm(7, 5, -48), movRi(6, 8), movRi(2, 0), movRi(0, 318), syscall(), movRm(0, 5, -48), movRipr("rt_hash_seed", 0))
}

// Initialize the 64-bit FNV-1a offset basis XORed with per-process randomized rt_hash_seed.
func xaRtEmitFnvInitOnto(acc any) any {
	return xaAsm(acc, movRi(0, -3750763034362895579), movRrip(8, "rt_hash_seed"), xorRr(0, 8))
}

// Record rt_sym_lock ownership in TLS[432] bit 1 before re-probing the intern table under multicore.
func xaRtEmitSymLockMarkOnto(acc any) any {
	return xaAsm(acc, label("rt_int_recheck"), movRgs(9, 432), orRi(9, 2), movGsr(432, 9))
}

// Release rt_sym_lock and clear its unwind-tracking bit 1 in TLS[432].
func xaRtEmitSymUnlockOnto(acc any) any {
	return xaAsm(acc, movMr(8, 0, 9), movRgs(9, 432), andRi(9, -3), movGsr(432, 9))
}

// Charge new remote symbols under the existing symbol-table lock.
func xaRtEmitRemoteSymbolBudgetOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 65512), cmpRi(0, 0), jcc("e", "rt_int_remote_ok"), movRr(2, 7), addRi(2, 24), andRi(2, -8), addRi(2, 32), movRrip(1, "rt_remote_symbol_bytes"), addRr(2, 1), cmpRi(2, 8388608), jcc("be", "rt_int_remote_charge"), leaRip(8, "rt_sym_lock"), movRi(9, 0), xaRtEmitSymUnlockOnto, jmp("rt_act_err_msg"), label("rt_int_remote_charge"), movRipr("rt_remote_symbol_bytes", 2), label("rt_int_remote_ok"))
}

// Enforce symbol length (<=16 MiB), remote symbol budget, and sandbox 1 KiB / 16x-weighted memory quota before allocating a new symbol.
func xaRtEmitIntSbChkOnto(acc any) any {
	return xaAsm(acc, label("rt_int_new"), movRm(7, 5, -48), cmpRi(7, 16777216), jcc("be", "rt_int_sb_lenok"), movRm(1, 5, -72), cmpRi(1, 0), jcc("e", "rt_prim_oob"), leaRip(8, "rt_sym_lock"), movRi(9, 0), xaRtEmitSymUnlockOnto, jmp("rt_prim_oob"), label("rt_int_sb_lenok"), xaRtEmitRemoteSymbolBudgetOnto, movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_int_sb_ok"), cmpRi(7, 1024), jcc("a", "rt_int_sb_fail"), addRi(7, 24), andRi(7, -8), addRi(7, 32), shlRi(7, 4), movRr(10, 12), movRgs(11, 408), subRr(10, 11), movRgs(2, 336), cmpRr(10, 2), jcc("a", "rt_int_sb_fail"), movRr(11, 2), subRr(11, 10), cmpRr(7, 11), jcc("a", "rt_int_sb_fail"), subRr(2, 7), movGsr(336, 2), movRgs(10, 408), addRr(10, 2), cmpRr(10, 13), jcc("ae", "rt_int_sb_ok"), movRr(13, 10), jmp("rt_int_sb_ok"), label("rt_int_sb_fail"), movRm(1, 5, -72), cmpRi(1, 0), jcc("e", "rt_sandbox_mem_err"), leaRip(8, "rt_sym_lock"), movRi(9, 0), xaRtEmitSymUnlockOnto, jmp("rt_sandbox_mem_err"), label("rt_int_sb_ok"))
}

// Load the base address of the 16,384-bucket global symbol hash table at xa_bss_base + 49152.
func xaRtEmitSymtabBaseOnto(reg any, acc any) any {
	return xaAsm(acc, leaRip(reg, "xa_bss_base"), addRi(reg, 49152))
}

// Fold one ASCII-lowercased byte into the FNV-1a hash accumulator in rax.
func xaRtEmitHashLowerStepOnto(mix_lbl any, acc any) any {
	return xaAsm(acc, movzxRx8(2, 7, 1), movRr(9, 2), subRi(9, 65), cmpRi(9, 26), jcc("ae", mix_lbl), addRi(2, 32), label(mix_lbl), xorRr(0, 2), imulRr(0, 8), addRi(1, 1))
}

// Hash 8 pure-ASCII bytes per iteration using branchless SWAR A-Z lowercasing (falls back to byte loop if high bit set).
func xaRtEmitHashLowerSwarOnto(pfx any, acc any) any {
	qloop := alCat(pfx, "_qloop")
	return xaAsm(acc, label(qloop), movRr(9, 6), subRr(9, 1), cmpRi(9, 8), jcc("b", alCat(pfx, "_loop")), movRr(2, 7), addRr(2, 1), movRm(2, 2, 0), testRr(2, 10), jcc("ne", alCat(pfx, "_bchunk")), movRi(9, 4557430888798830399), addRr(9, 2), movRi(11, 2676586395008836901), addRr(11, 2), xorRr(9, 11), andRr(9, 10), shrRi(9, 2), orRr(2, 9), movRrip(9, "rt_hash_seed"), xorRr(2, 9), movRi(11, -1800455987208640293), xorRr(0, 11), mulR(2), xorRr(0, 2), addRi(1, 8), jmp(qloop))
}

// Byte-by-byte fallback for an 8-byte chunk containing non-ASCII bytes (>=0x80) during case-insensitive symbol hashing.
func xaRtEmitHashLowerBchunkOnto(pfx any, acc any) any {
	bcloop := alCat(pfx, "_bcloop")
	return xaAsm(acc, label(alCat(pfx, "_bchunk")), leaRm(11, 1, 8), label(bcloop), xaRtEmitHashLowerStepOnto(alCat(pfx, "_bcmix")), cmpRr(1, 11), jcc("b", bcloop), jmp(alCat(pfx, "_qloop")))
}

// Hash the trailing <8 bytes of a symbol name case-insensitively.
func xaRtEmitHashLowerTailOnto(pfx any, acc any) any {
	loop_lbl := alCat(pfx, "_loop")
	done_lbl := alCat(pfx, "_done")
	return xaAsm(acc, label(loop_lbl), cmpRr(1, 6), jcc("ae", done_lbl), xaRtEmitHashLowerStepOnto(alCat(pfx, "_mix")), jmp(loop_lbl), label(done_lbl))
}

// Enforce sandbox 1 KiB symbol-hash length cap and charge 1 fuel unit per 64 bytes hashed.
func xaRtEmitHashSbChkOnto(pfx any, acc any) any {
	oklbl := alCat(pfx, "_sbok")
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("ne", oklbl), cmpRi(6, 1024), jcc("a", "rt_sandbox_mem_err"), movRr(8, 6), shrRi(8, 6), addRi(8, 1), movRgs(0, 328), subRr(0, 8), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label(oklbl))
}

// Avalanche-finalize the FNV-1a hash so low bucket-index bits mix all 8-byte SWAR lanes.
func xaRtEmitHashFinalOnto(acc any) any {
	return xaAsm(acc, movRr(2, 0), shrRi(2, 32), xorRr(0, 2), movRi(8, -4658895280553007687), imulRr(0, 8), movRr(2, 0), shrRi(2, 29), xorRr(0, 2))
}

// Emit the complete sandbox-checked, seeded, SWAR-accelerated case-insensitive hash pipeline.
func xaRtEmitHashLowerBodyOnto(pfx any, acc any) any {
	return xaAsm(xaRtEmitHashSbChkOnto(pfx, acc), xaRtEmitFnvInitOnto, movRi(8, 1099511628211), movRi(1, 0), cmpRi(6, 8), jcc("b", alCat(pfx, "_loop")), movRi(10, -9187201950435737472), xaRtEmitHashLowerSwarOnto(pfx), xaRtEmitHashLowerBchunkOnto(pfx), xaRtEmitHashLowerTailOnto(pfx), xaRtEmitHashFinalOnto)
}

// Emit rt_hash_lower: callable case-insensitive string hash routine for symbol interning.
func xaRtEmitHashLowerOnto(acc any) any {
	return xaAsm(acc, label("rt_hash_lower"), xaRtEmitHashLowerBodyOnto("rt_hl"), ret())
}

// Compare candidate symbol bytes (rdi) against interned lowercase string (rsi) of length r11 using branchless
// unrolled exact-match fast paths (0..3 bytes, 4..7 u32+overlap, 8..16 qword+overlap, >16 qword loop+overlap)
// with ASCII case-folding byte fallback only on uppercase input or hash collision.
func xaRtEmitIntFastCmpOnto(acc any) any {
	return xaAsm(acc, cmpRi(11, 8), jcc("b", "rt_int_fast_lt8"), movRm(0, 7, 0), movRm(2, 6, 0), cmpRr(0, 2), jcc("ne", "rt_int_fast_ci0"), cmpRi(11, 8), jcc("e", "rt_int_fast_found"), cmpRi(11, 16), jcc("be", "rt_int_fast_qtail"), movRi(1, 8), label("rt_int_fast_qloop"), movRr(0, 11), subRr(0, 1), cmpRi(0, 8), jcc("b", "rt_int_fast_qtail"), movRr(0, 7), addRr(0, 1), movRm(0, 0, 0), movRr(2, 6), addRr(2, 1), movRm(2, 2, 0), cmpRr(0, 2), jcc("ne", "rt_int_fast_cmp"), addRi(1, 8), jmp("rt_int_fast_qloop"), label("rt_int_fast_qtail"), leaRm(1, 11, -8), movRr(0, 7), addRr(0, 1), movRm(0, 0, 0), movRr(2, 6), addRr(2, 1), movRm(2, 2, 0), cmpRr(0, 2), jcc("e", "rt_int_fast_found"), jmp("rt_int_fast_cmp"), label("rt_int_fast_lt8"), cmpRi(11, 4), jcc("b", "rt_int_fast_lt4"), movRm32(0, 7, 0), movRm32(2, 6, 0), cmpRr(0, 2), jcc("ne", "rt_int_fast_ci0"), cmpRi(11, 4), jcc("e", "rt_int_fast_found"), leaRm(1, 11, -4), movRr(0, 7), addRr(0, 1), movRm32(0, 0, 0), movRr(2, 6), addRr(2, 1), movRm32(2, 2, 0), cmpRr(0, 2), jcc("e", "rt_int_fast_found"), jmp("rt_int_fast_ci0"), label("rt_int_fast_lt4"), cmpRi(11, 0), jcc("e", "rt_int_fast_found"), movzxRm8(0, 7, 0), movzxRm8(2, 6, 0), cmpRr(0, 2), jcc("ne", "rt_int_fast_ci0"), cmpRi(11, 1), jcc("e", "rt_int_fast_found"), movzxRm8(0, 7, 1), movzxRm8(2, 6, 1), cmpRr(0, 2), jcc("ne", "rt_int_fast_ci0"), cmpRi(11, 2), jcc("e", "rt_int_fast_found"), movzxRm8(0, 7, 2), movzxRm8(2, 6, 2), cmpRr(0, 2), jcc("e", "rt_int_fast_found"), label("rt_int_fast_ci0"), movRi(1, 0), label("rt_int_fast_cmp"), cmpRr(1, 11), jcc("ae", "rt_int_fast_found"), movzxRx8(0, 7, 1), movzxRx8(2, 6, 1), cmpRr(0, 2), jcc("e", "rt_int_fast_cnext"), subRi(0, 65), cmpRi(0, 26), jcc("ae", "rt_int_fast_next"), addRi(0, 97), cmpRr(0, 2), jcc("ne", "rt_int_fast_next"), label("rt_int_fast_cnext"), addRi(1, 1), jmp("rt_int_fast_cmp"))
}

// Emit rt_intern_buf: lock-free read fast path over the 16,384-bucket symbol table with spinlock-serialized permanent insertion on miss.
func xaRtEmitSymbolsOnto(acc any) any {
	return xaAsm(acc, xaRtEmitHashLowerOnto, label("rt_intern_buf"), xaRtEmitHashLowerBodyOnto("rt_ib_hl"), movRr(11, 6), movRr(10, 0), movRr(9, 0), andRi(9, 16383), xaRtEmitSymtabBaseOnto(2), movRx64(8, 2, 9), label("rt_int_fast_walk"), cmpRi(8, 0), jcc("e", "rt_int_miss_slow"), movRm(0, 8, 16), cmpRr(0, 10), jcc("ne", "rt_int_fast_next"), movRm(2, 8, 8), movRm(0, 2, 6), cmpRr(0, 11), jcc("ne", "rt_int_fast_next"), leaRm(6, 2, 14), xaRtEmitIntFastCmpOnto, label("rt_int_fast_found"), movRr(0, 8), addRi(0, 3), ret(), label("rt_int_fast_next"), call("rt_sandbox_tick"), movRm(8, 8, 24), jmp("rt_int_fast_walk"), label("rt_int_miss_slow"), xaRtProWith(3, 48), movMr(5, -40, 7), movMr(5, -48, 11), movMr(5, -56, 10), movMr(5, -64, 9), movRrip(0, "rt_multicore_active"), movMr(5, -72, 0), cmpRi(0, 0), jcc("e", "rt_int_new"), leaRip(8, "rt_sym_lock"), label("rt_int_spin"), movRi(9, 1), lockXchgMr(8, 0, 9), cmpRi(9, 0), jcc("e", "rt_int_recheck"), pause(), jmp("rt_int_spin"), xaRtEmitSymLockMarkOnto, xaRtEmitSymtabBaseOnto(2), movRm(1, 5, -64), movRx64(8, 2, 1), label("rt_int_walk"), cmpRi(8, 0), jcc("e", "rt_int_new"), movRm(9, 8, 16), movRm(10, 5, -56), cmpRr(9, 10), jcc("ne", "rt_int_next"), movRm(9, 8, 8), movRm(10, 9, 6), movRm(11, 5, -48), cmpRr(10, 11), jcc("ne", "rt_int_next"), movRm(7, 5, -40), leaRm(6, 9, 14), movRi(1, 0), label("rt_int_cmp"), cmpRr(1, 11), jcc("ae", "rt_int_found"), movzxRx8(0, 7, 1), cmpRi(0, 65), jcc("b", "rt_int_c2"), cmpRi(0, 90), jcc("a", "rt_int_c2"), addRi(0, 32), label("rt_int_c2"), movzxRx8(2, 6, 1), cmpRr(0, 2), jcc("ne", "rt_int_next"), addRi(1, 1), jmp("rt_int_cmp"), label("rt_int_found"), movRr(0, 8), addRi(0, 3), jmp("rt_int_ret"), label("rt_int_next"), call("rt_sandbox_tick"), movRm(8, 8, 24), jmp("rt_int_walk"), xaRtEmitIntSbChkOnto, movRm(7, 5, -48), addRi(7, 24), andRi(7, -8), push(7), call("rt_perm_alloc"), pop(2), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(11, 5, -48), movMr(0, 8, 11), movRm(7, 5, -40), leaRm(6, 0, 16), movRi(1, 0), label("rt_int_cpl"), cmpRr(1, 11), jcc("ae", "rt_int_cpend"), movzxRx8(2, 7, 1), cmpRi(2, 65), jcc("b", "rt_int_cps"), cmpRi(2, 90), jcc("a", "rt_int_cps"), addRi(2, 32), label("rt_int_cps"), movXr8(6, 1, 2), addRi(1, 1), jmp("rt_int_cpl"), label("rt_int_cpend"), movRi(2, 0), movXr8(6, 11, 2), addRi(0, 2), push(0), movRi(7, 32), call("rt_perm_alloc"), pop(9), movRi(2, 8216), movMr(0, 0, 2), movMr(0, 8, 9), movRm(2, 5, -56), movMr(0, 16, 2), xaRtEmitSymtabBaseOnto(2), movRm(1, 5, -64), movRx64(8, 2, 1), movMr(0, 24, 8), movXr64(2, 1, 0), addRi(0, 3), label("rt_int_ret"), movRm(1, 5, -72), cmpRi(1, 0), jcc("e", "rt_int_ep"), leaRip(8, "rt_sym_lock"), movRi(9, 0), xaRtEmitSymUnlockOnto, label("rt_int_ep"), xaRtEpiOnto)
}

// Emit rt_memcpy_fast (XMM-clean GPR rep movsq/16B-unrolled/overlapping 8B/4B/byte), rt_str_from_buf (cached 0/1-byte strings), and rt_str_from_cstr.
func xaRtEmitStringsOnto(acc any) any {
	return xaAsm(acc, label("rt_memcpy_fast"), cmpRi(1, 16), jcc("ae", "rt_mcp_ge16"), cmpRi(1, 8), jcc("b", "rt_mcp_lt8"), movRm(2, 6, 0), movMr(7, 0, 2), addRr(6, 1), addRr(7, 1), movRm(2, 6, -8), movMr(7, -8, 2), xorRr(1, 1), ret(), label("rt_mcp_lt8"), cmpRi(1, 4), jcc("b", "rt_mcp_lt4"), movRm32(2, 6, 0), movMr32(7, 0, 2), addRr(6, 1), addRr(7, 1), movRm32(2, 6, -4), movMr32(7, -4, 2), xorRr(1, 1), ret(), label("rt_mcp_lt4"), cmpRi(1, 0), jcc("e", "rt_mcp_done"), movzxRm8(2, 6, 0), movMr8(7, 0, 2), cmpRi(1, 1), jcc("e", "rt_mcp_adv"), movzxRm8(2, 6, 1), movMr8(7, 1, 2), cmpRi(1, 2), jcc("e", "rt_mcp_adv"), movzxRm8(2, 6, 2), movMr8(7, 2, 2), label("rt_mcp_adv"), addRr(6, 1), addRr(7, 1), xorRr(1, 1), label("rt_mcp_done"), ret(), label("rt_mcp_ge16"), cmpRi(1, 64), jcc("b", "rt_mcp_16"), movRr(2, 1), andRi(2, 7), shrRi(1, 3), repMovsq(), cmpRi(2, 0), jcc("e", "rt_mcp_done"), addRr(6, 2), addRr(7, 2), movRm(2, 6, -8), movMr(7, -8, 2), ret(), label("rt_mcp_16"), movRm(2, 6, 0), movMr(7, 0, 2), movRm(2, 6, 8), movMr(7, 8, 2), addRi(6, 16), addRi(7, 16), subRi(1, 16), cmpRi(1, 16), jcc("ae", "rt_mcp_16"), cmpRi(1, 0), jcc("e", "rt_mcp_done"), cmpRi(1, 8), jcc("be", "rt_mcp_tail8"), movRm(2, 6, 0), movMr(7, 0, 2), label("rt_mcp_tail8"), addRr(6, 1), addRr(7, 1), movRm(2, 6, -8), movMr(7, -8, 2), xorRr(1, 1), ret(), label("rt_str_from_buf"), cmpRi(6, 0), jcc("ne", "rt_sfb_chk1"), movRrip(0, "rt_val_empty_str"), ret(), label("rt_sfb_chk1"), cmpRi(6, 1), jcc("ne", "rt_sfb_alloc"), movzxRm8(1, 7, 0), leaRip(2, "xa_bss_base"), addRi(2, 33280), movRx64(0, 2, 1), ret(), label("rt_sfb_alloc"), xaRtProWith(3, 32), movMr(5, -40, 7), movMr(5, -48, 6), movRr(7, 6), addRi(7, 24), andRi(7, -8), movMr(5, -56, 7), call("rt_alloc"), movRm(2, 5, -56), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(1, 5, -48), movMr(0, 8, 1), leaRm(7, 0, 16), movRm(6, 5, -40), call("rt_memcpy_fast"), movRi(2, 0), movMr8(7, 0, 2), addRi(0, 2), xaRtEpiOnto, label("rt_str_from_cstr"), push(7), call("rt_cstr_len"), pop(7), movRr(6, 0), jmp("rt_str_from_buf"), xaRtEmitStringBuiltinsOnto)
}

// Verify register holds a tag-2 string or abort via rt_cca_notstr.
func xaRtEmitChkStrRegOnto(reg any, acc any) any {
	return xaAsm(acc, movRr(0, reg), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_cca_notstr"))
}

// Verify register holds a tag-0 fixnum or abort via rt_ux_notnum.
func xaRtEmitChkFixRegOnto(reg any, acc any) any {
	buf := xaAsm(acc, testRi(reg, 7))
	return xaAsm(buf, jcc("ne", "rt_ux_notnum"))
}

// Emit callable rt_check_string helper validating tag-2 string in rdi (else rt_os_notstr).
func xaRtEmitCheckStringOnto(acc any) any {
	return xaAsm(acc, label("rt_check_string"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), ret())
}

// Emit rt_b_char_code: return first byte of string as fixnum, or 0 for empty string.
func xaRtEmitCcBodyOnto(acc any) any {
	return xaAsm(acc, label("rt_b_char_code"), xaRtEmitChkStrRegOnto(7), movRm(0, 7, 6), cmpRi(0, 0), jcc("le", "rt_cc_empty"), movzxRm8(0, 7, 14), shlRi(0, 3), ret(), label("rt_cc_empty"), movRi(0, 0))
}

// Emit rt_b_string_ref entry type guards validating string rdi and fixnum index rsi.
func xaRtEmitSrefChkOnto(acc any) any {
	buf := xaRtEmitChkStrRegOnto(7, xaAsm(acc, label("rt_b_string_ref")))
	return xaRtEmitChkFixRegOnto(6, buf)
}

// Bounds-check resolved string index against [0, len) or abort via rt_cca_oob.
func xaRtEmitSrefOobOnto(acc any) any {
	return xaAsm(acc, label("rt_sref_pos"), cmpRi(6, 0), jcc("l", "rt_cca_oob"), cmpRr(6, 1), jcc("ge", "rt_cca_oob"))
}

// Validate tag-3 symbol in rdi for rt_b_symbol_to_string (else rt_err_type).
func xaRtEmitSymChkOnto(acc any) any {
	return xaAsm(acc, label("rt_sym2s_ok"), movRr(0, 7), andRi(0, 7), cmpRi(0, 3), jcc("ne", "rt_err_type"))
}

// Enforce the 64 MiB combined string-length limit in rt_str_append2 before allocation.
func xaRtEmitSa2CapOnto(acc any) any {
	return xaAsm(acc, label("rt_sa2_go"), cmpRi(1, 67108864), jcc("a", "rt_err_str_big"), cmpRi(2, 67108864), jcc("a", "rt_err_str_big"), addRr(1, 2), cmpRi(1, 67108864), jcc("a", "rt_err_str_big"))
}

// Validate each string argument and accumulate total length under the 64 MiB cap in rt_b_string_append.
func xaRtEmitBsaItemChkOnto(acc any) any {
	return xaAsm(acc, movRx64(8, 6, 1), xaRtEmitChkStrRegOnto(8), movRm(9, 8, 6), cmpRi(9, 67108864), jcc("a", "rt_err_str_big"), addRr(2, 9), cmpRi(2, 67108864), jcc("a", "rt_err_str_big"))
}

// Route string->symbol to permanent interning when multicore or a with-arena frame is active (avoiding weak-sym arena dangling refs).
func xaRtEmitWsymArenaChkOnto(acc any) any {
	return xaAsm(acc, jcc("ne", "rt_wsym_perm"), movRgs(0, 65496), cmpRi(0, 0), jcc("e", "rt_wsym_st"), label("rt_wsym_perm"))
}

// Emit string-length, char-code, string-ref, string->symbol (with single-threaded GC-collectible weak symbols), and symbol->string.
func xaRtEmitStringBuiltinsOnto(acc any) any {
	return xaAsm(acc, xaRtEmitCheckStringOnto, label("rt_b_string_length"), xaRtEmitChkStrRegOnto(7), movRm(0, 7, 6), shlRi(0, 3), ret(), xaRtEmitCcBodyOnto, ret(), xaRtEmitSrefChkOnto, sarRi(6, 3), movRm(1, 7, 6), cmpRi(6, 0), jcc("ge", "rt_sref_pos"), addRr(6, 1), xaRtEmitSrefOobOnto, leaRm(2, 7, 14), movzxRx8(1, 2, 6), leaRip(2, "xa_bss_base"), addRi(2, 33280), movRx64(0, 2, 1), ret(), label("rt_b_string_to_symbol"), xaRtEmitChkStrRegOnto(7), movRrip(0, "rt_multicore_active"), cmpRi(0, 0), xaRtEmitWsymArenaChkOnto, movRm(6, 7, 6), leaRm(7, 7, 14), jmp("rt_intern_buf"), label("rt_wsym_st"), xaRtProWith(5, 32), movMr(5, -40, 7), movRm(6, 7, 6), leaRm(7, 7, 14), call("rt_hash_lower"), movMr(5, -56, 0), movRr(1, 0), andRi(1, 16383), movMr(5, -64, 1), xaRtEmitSymtabBaseOnto(2), movRx64(8, 2, 1), label("rt_wsym_walk"), cmpRi(8, 0), jcc("e", "rt_wsym_new"), movRm(9, 8, 16), movRm(10, 5, -56), cmpRr(9, 10), jcc("ne", "rt_wsym_next"), movRm(9, 8, 8), movRm(10, 9, 6), movRm(7, 5, -40), movRm(11, 7, 6), cmpRr(10, 11), jcc("ne", "rt_wsym_next"), leaRm(7, 7, 14), leaRm(6, 9, 14), movRi(1, 0), label("rt_wsym_cmp"), cmpRr(1, 11), jcc("ae", "rt_wsym_found"), movzxRx8(0, 7, 1), cmpRi(0, 65), jcc("b", "rt_wsym_c2"), cmpRi(0, 90), jcc("a", "rt_wsym_c2"), addRi(0, 32), label("rt_wsym_c2"), movzxRx8(2, 6, 1), cmpRr(0, 2), jcc("ne", "rt_wsym_next"), addRi(1, 1), jmp("rt_wsym_cmp"), label("rt_wsym_found"), movRr(0, 8), addRi(0, 3), xaRtEpiOnto, label("rt_wsym_next"), call("rt_sandbox_tick"), movRm(8, 8, 24), jmp("rt_wsym_walk"), label("rt_wsym_new"), movRm(8, 5, -40), movRm(7, 8, 6), cmpRi(7, 0), jcc("ne", "rt_wsym_allocs"), movRrip(0, "rt_val_empty_str"), movMr(5, -48, 0), jmp("rt_wsym_mknode"), label("rt_wsym_allocs"), addRi(7, 24), andRi(7, -8), movMr(5, -72, 7), call("rt_alloc"), movRm(2, 5, -72), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(8, 5, -40), movRm(11, 8, 6), movMr(0, 8, 11), leaRm(7, 8, 14), leaRm(6, 0, 16), movRi(1, 0), label("rt_wsym_cpl"), cmpRr(1, 11), jcc("ae", "rt_wsym_cpend"), movzxRx8(2, 7, 1), cmpRi(2, 65), jcc("b", "rt_wsym_cps"), cmpRi(2, 90), jcc("a", "rt_wsym_cps"), addRi(2, 32), label("rt_wsym_cps"), movXr8(6, 1, 2), addRi(1, 1), jmp("rt_wsym_cpl"), label("rt_wsym_cpend"), movRi(2, 0), movXr8(6, 11, 2), addRi(0, 2), movMr(5, -48, 0), label("rt_wsym_mknode"), movRi(7, 32), call("rt_alloc"), movRi(2, 8216), movMr(0, 0, 2), movRm(9, 5, -48), movMr(0, 8, 9), movRm(2, 5, -56), movMr(0, 16, 2), xaRtEmitSymtabBaseOnto(2), movRm(1, 5, -64), movRx64(8, 2, 1), movMr(0, 24, 8), movXr64(2, 1, 0), movRi(2, 1), movGsr(104, 2), addRi(0, 3), xaRtEpiOnto, label("rt_b_symbol_to_string"), cmpRi(7, 7), jcc("ne", "rt_sym2s_ok"), movRrip(0, "rt_val_nil_str"), ret(), xaRtEmitSymChkOnto, movRm(0, 7, 5), ret(), xaRtEmitStringAllocOpsOnto)
}

// Emit inline sandbox fuel charge of (lreg >> 6) + 1 (clobbering rax and sreg), trapping when fuel < 0.
func xaRtEmitStrFuelOnto(lreg any, sreg any, oklbl any, acc any) any {
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("ne", oklbl), movRr(sreg, lreg), shrRi(sreg, 6), addRi(sreg, 1), movRgs(0, 328), subRr(0, sreg), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label(oklbl))
}

// Emit inline sandbox fuel charge of (lreg >> 6) (clobbering rax and sreg), trapping when fuel < 0.
func xaRtEmitStrFuelBytesOnto(lreg any, sreg any, oklbl any, acc any) any {
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("ne", oklbl), movRr(sreg, lreg), shrRi(sreg, 6), movRgs(0, 328), subRr(0, sreg), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label(oklbl))
}

// Emit rt_b_substring with Python-style bounds, frameless 0/1-byte/full-string zero-copy, and nursery bump-alloc fast paths.
func xaRtEmitStringAllocOpsOnto(acc any) any {
	return xaAsm(xaRtEmitChkFixRegOnto(6, xaRtEmitChkStrRegOnto(7, xaAsm(acc, label("rt_b_substring")))), xaRtEmitChkFixRegOnto(2), movRm(8, 7, 6), sarRi(6, 3), sarRi(2, 3), cmpRi(6, 0), jcc("ge", "rt_sub_s1"), addRr(6, 8), cmpRi(6, 0), jcc("ge", "rt_sub_s1"), movRi(6, 0), label("rt_sub_s1"), cmpRr(6, 8), jcc("le", "rt_sub_e0"), movRr(6, 8), label("rt_sub_e0"), cmpRi(2, 0), jcc("ge", "rt_sub_e1"), addRr(2, 8), cmpRi(2, 0), jcc("ge", "rt_sub_e1"), movRi(2, 0), label("rt_sub_e1"), cmpRr(2, 8), jcc("le", "rt_sub_len"), movRr(2, 8), label("rt_sub_len"), subRr(2, 6), cmpRi(2, 0), jcc("g", "rt_sub_chk1"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_sub_emp_sbok"), call("rt_sandbox_tick"), label("rt_sub_emp_sbok"), movRrip(0, "rt_val_empty_str"), ret(), label("rt_sub_chk1"), cmpRi(2, 1), jcc("ne", "rt_sub_chkfull"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_sub_one_sbok"), call("rt_sandbox_tick"), label("rt_sub_one_sbok"), leaRm(8, 7, 14), movzxRx8(1, 8, 6), leaRip(2, "xa_bss_base"), addRi(2, 33280), movRx64(0, 2, 1), ret(), label("rt_sub_chkfull"), cmpRi(6, 0), jcc("ne", "rt_sub_alloc"), cmpRr(2, 8), jcc("ne", "rt_sub_alloc"), xaRtEmitStrFuelOnto(2, 9, "rt_sub_full_sbok"), movRr(0, 7), ret(), label("rt_sub_alloc"), xaRtEmitStrFuelOnto(2, 9, "rt_sub_sbok"), movRr(9, 2), addRi(9, 24), andRi(9, -8), movRr(10, 12), addRr(10, 9), cmpRr(10, 13), jcc("a", "rt_sub_slow"), movRr(0, 12), movRr(12, 10), movRr(11, 9), shlRi(11, 8), orRi(11, 16), movMr(0, 0, 11), movMr(0, 8, 2), movRr(1, 2), leaRm(8, 7, 14), addRr(6, 8), leaRm(7, 0, 16), call("rt_memcpy_fast"), movRi(2, 0), movMr8(7, 0, 2), addRi(0, 2), ret(), label("rt_sub_slow"), xaRtProWith(4, 32), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -56, 2), movMr(5, -64, 9), movRr(7, 9), call("rt_alloc"), movRm(2, 5, -64), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(1, 5, -56), movMr(0, 8, 1), leaRm(7, 0, 16), movRm(6, 5, -40), leaRm(6, 6, 14), movRm(8, 5, -48), addRr(6, 8), call("rt_memcpy_fast"), movRi(2, 0), movMr8(7, 0, 2), addRi(0, 2), xaRtEpiOnto, xaRtEmitStringDowncaseAppendOnto)
}

// Emit rt_b_string_downcase (ASCII A-Z), binary rt_str_append2, and variadic rt_b_string_append.
func xaRtEmitStringDowncaseAppendOnto(acc any) any {
	return xaAsm(acc, label("rt_b_string_downcase"), xaRtEmitChkStrRegOnto(7), movRm(1, 7, 6), xaRtEmitStrFuelOnto(1, 8, "rt_sdc_sbok"), cmpRi(1, 0), jcc("ne", "rt_sdc_go"), movRrip(0, "rt_val_empty_str"), ret(), label("rt_sdc_go"), leaRm(6, 7, 14), movRr(8, 1), cmpRi(8, 8), jcc("b", "rt_sdc_sc1"), movRi(9, -9187201950435737472), movRi(10, 4557430888798830399), movRi(11, 2676586395008836901), label("rt_sdc_sc8"), movRm(0, 6, 0), testRr(0, 9), jcc("ne", "rt_sdc_sc1"), movRr(2, 0), addRr(0, 10), addRr(2, 11), xorRr(0, 2), testRr(0, 9), jcc("ne", "rt_sdc_alloc"), addRi(6, 8), subRi(8, 8), cmpRi(8, 8), jcc("ae", "rt_sdc_sc8"), label("rt_sdc_sc1"), cmpRi(8, 0), jcc("e", "rt_sdc_same"), movzxRm8(0, 6, 0), subRi(0, 65), cmpRi(0, 26), jcc("b", "rt_sdc_alloc"), addRi(6, 1), subRi(8, 1), jmp("rt_sdc_sc1"), label("rt_sdc_same"), movRr(0, 7), ret(), label("rt_sdc_alloc"), xaRtProWith(4, 16), movMr(5, -40, 7), movRr(7, 1), addRi(7, 24), andRi(7, -8), movMr(5, -48, 7), call("rt_alloc"), movRm(2, 5, -48), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(7, 5, -40), movRm(8, 7, 6), movMr(0, 8, 8), leaRm(6, 7, 14), leaRm(9, 0, 16), movRi(1, 0), label("rt_sdc_loop"), cmpRr(1, 8), jcc("ae", "rt_sdc_done"), movzxRx8(2, 6, 1), cmpRi(2, 65), jcc("b", "rt_sdc_st"), cmpRi(2, 90), jcc("a", "rt_sdc_st"), addRi(2, 32), label("rt_sdc_st"), movXr8(9, 1, 2), addRi(1, 1), jmp("rt_sdc_loop"), label("rt_sdc_done"), movRi(2, 0), movXr8(9, 8, 2), addRi(0, 2), xaRtEpiOnto, label("rt_str_append2"), xaRtEmitChkStrRegOnto(7), xaRtEmitChkStrRegOnto(6), xaRtProWith(5, 16), movMr(5, -40, 7), movMr(5, -48, 6), movRm(1, 7, 6), cmpRi(1, 0), jcc("ne", "rt_sa2_c2"), call("rt_sandbox_tick"), movRr(0, 6), xaRtEpiOnto, label("rt_sa2_c2"), movRm(2, 6, 6), cmpRi(2, 0), jcc("ne", "rt_sa2_go"), call("rt_sandbox_tick"), movRr(0, 7), xaRtEpiOnto, xaRtEmitSa2CapOnto, xaRtEmitStrFuelOnto(1, 8, "rt_sa2_sbok"), movMr(5, -56, 1), movRr(7, 1), addRi(7, 24), andRi(7, -8), movMr(5, -64, 7), call("rt_alloc"), movRm(2, 5, -64), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(2, 5, -56), movMr(0, 8, 2), leaRm(7, 0, 16), movRm(8, 5, -40), movRm(1, 8, 6), leaRm(6, 8, 14), call("rt_memcpy_fast"), movRm(8, 5, -48), movRm(1, 8, 6), leaRm(6, 8, 14), call("rt_memcpy_fast"), movRi(2, 0), movMr8(7, 0, 2), addRi(0, 2), xaRtEpiOnto, label("rt_b_string_append"), xaRtProWith(3, 32), movMr(5, -40, 7), movMr(5, -48, 6), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_bsa_sb1"), movRr(8, 7), addRi(8, 1), movRgs(0, 328), subRr(0, 8), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_bsa_sb1"), movRi(1, 0), movRi(2, 0), label("rt_bsa_sum"), cmpRr(1, 7), jcc("ge", "rt_bsa_alloc"), xaRtEmitBsaItemChkOnto, addRi(1, 1), jmp("rt_bsa_sum"), label("rt_bsa_alloc"), cmpRi(2, 0), jcc("ne", "rt_bsa_do"), movRrip(0, "rt_val_empty_str"), xaRtEpiOnto, label("rt_bsa_do"), xaRtEmitStrFuelBytesOnto(2, 8, "rt_bsa_sb2"), movMr(5, -56, 2), movRr(7, 2), addRi(7, 24), andRi(7, -8), movMr(5, -64, 7), call("rt_alloc"), movRm(2, 5, -64), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(2, 5, -56), movMr(0, 8, 2), leaRm(7, 0, 16), movRm(8, 5, -40), movRm(9, 5, -48), movRi(10, 0), label("rt_bsa_cp"), cmpRr(10, 8), jcc("ge", "rt_bsa_end"), movRx64(11, 9, 10), movRm(1, 11, 6), leaRm(6, 11, 14), call("rt_memcpy_fast"), addRi(10, 1), jmp("rt_bsa_cp"), label("rt_bsa_end"), movRi(2, 0), movMr8(7, 0, 2), addRi(0, 2), xaRtEpiOnto)
}

// Charge sandbox fuel (1 unit per 64 bytes) for string-eq-at comparisons.
func xaRtEmitSeqaFuelOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_seqa_sbok"), movRr(10, 9), shrRi(10, 6), addRi(10, 1), movRgs(0, 328), subRr(0, 10), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_seqa_sbok"))
}

// Validate and untag fixnum index in rsi for rt_b_char_code_at.
func xaRtEmitCcaIdxChkOnto(acc any) any {
	return xaAsm(acc, testRi(6, 7), jcc("ne", "rt_ux_notnum"), sarRi(6, 3))
}

// D1 type guards for the string-family builtins: rax-scratch tag==2 (string) check and fixnum check.
func xaRtChkStrOnto(reg any, buf any) any {
	return xaAsm(buf, movRr(0, reg), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_bytes_notstr"))
}

// Inline tag-0 fixnum type guard aborting via rt_ux_notnum.
func xaRtChkFixOnto(reg any, buf any) any {
	b1 := xaAsm(buf, testRi(reg, 7))
	return xaAsm(b1, jcc("ne", "rt_ux_notnum"))
}

// Emit char-code-at (negative-index aware), qword-accelerated string-eq-at, sandbox-ticked string-find, and 64 MiB-capped string-join.
func xaRtEmitStringExtOnto(acc any) any {
	return xaAsm(acc, label("rt_b_char_code_at"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_cca_notstr"), xaRtEmitCcaIdxChkOnto, movRm(1, 7, 6), cmpRi(6, 0), jcc("ge", "rt_cca_chk"), addRr(6, 1), label("rt_cca_chk"), cmpRi(6, 0), jcc("l", "rt_cca_oob"), cmpRr(6, 1), jcc("ge", "rt_cca_oob"), leaRm(2, 7, 14), movzxRx8(0, 2, 6), shlRi(0, 3), ret(), label("rt_cca_notstr"), leaRip(7, "rt_msg_not_str"), jmp("rt_fatal"), label("rt_cca_oob"), leaRip(7, "rt_msg_oob"), jmp("rt_fatal"), label("rt_b_string_eq_at"), xaRtEmitChkStrRegOnto(7), xaRtEmitChkStrRegOnto(2), movRr(0, 6), andRi(0, 7), cmpRi(0, 0), jcc("e", "rt_seqa_fix"), cmpRi(0, 6), jcc("e", "rt_ret_nil"), jmp("rt_ux_notnum"), label("rt_seqa_fix"), sarRi(6, 3), cmpRi(6, 0), jcc("l", "rt_ret_nil"), movRm(8, 7, 6), movRm(9, 2, 6), movRr(10, 6), addRr(10, 9), cmpRr(10, 8), jcc("a", "rt_ret_nil"), xaRtEmitSeqaFuelOnto, leaRm(7, 7, 14), addRr(7, 6), leaRm(6, 2, 14), movRr(8, 9), cmpRr(7, 6), jcc("e", "rt_ret_t"), jmp("rt_sleq_cmp_bytes"), label("rt_b_string_find"), xaRtEmitChkStrRegOnto(7), xaRtEmitChkStrRegOnto(6), xaRtEmitChkFixRegOnto(2), sarRi(2, 3), cmpRi(2, 0), jcc("ge", "rt_sfind_s0"), movRi(2, 0), label("rt_sfind_s0"), movRm(8, 7, 6), movRm(9, 6, 6), cmpRi(9, 0), jcc("ne", "rt_sfind_ne"), cmpRr(2, 8), jcc("a", "rt_sfind_miss_sb"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_sfind_ret_s"), call("rt_sandbox_tick"), label("rt_sfind_ret_s"), movRr(0, 2), shlRi(0, 3), ret(), label("rt_sfind_ne"), movRr(10, 8), subRr(10, 9), cmpRr(2, 10), jcc("g", "rt_sfind_miss_sb"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_sfind_sb"), leaRm(7, 7, 14), leaRm(6, 6, 14), cmpRi(9, 1), jcc("ne", "rt_sfind_n2"), movzxRm8(0, 6, 0), movRr(6, 2), movRr(2, 0), cmpRi(8, 16), jcc("l", "rt_bfb_tail"), subRi(4, 40), movupdMx(4, 0, 0), movupdMx(4, 16, 1), call("rt_bfb_unsb_go"), movupdXm(0, 4, 0), movupdXm(1, 4, 16), addRi(4, 40), ret(), label("rt_sfind_n2"), movRr(8, 7), addRr(8, 10), movRr(10, 7), addRr(10, 2), leaRm(11, 9, -1), addRr(11, 10), movRr(0, 8), subRr(0, 10), cmpRi(0, 15), jcc("l", "rt_sfind_tail"), subRi(4, 96), movupdMx(4, 0, 0), movupdMx(4, 16, 1), movupdMx(4, 32, 2), movupdMx(4, 48, 3), movRi(2, 72340172838076673), movzxRm8(0, 6, 0), imulRr(0, 2), movqXr(1, 0), punpcklqdqXx(1, 1), leaRm(1, 9, -1), movzxRx8(0, 6, 1), imulRr(0, 2), movqXr(2, 0), punpcklqdqXx(2, 2), subRi(8, 15), label("rt_sfind_sse"), cmpRr(10, 8), jcc("a", "rt_sfind_sse_end"), movdquXm(0, 10, 0), pcmpeqbXx(0, 1), pmovmskbRx(0, 0), movdquXm(3, 11, 0), pcmpeqbXx(3, 2), pmovmskbRx(1, 3), andRr(0, 1), jcc("ne", "rt_sfind_sse_hit"), addRi(10, 16), addRi(11, 16), jmp("rt_sfind_sse"), label("rt_sfind_sse_hit"), cmpRi(9, 2), jcc("ne", "rt_sfind_vinit"), bsfRr(1, 0), addRr(10, 1), subRr(10, 7), movRr(0, 10), shlRi(0, 3), jmp("rt_sfind_sse_ret"), label("rt_sfind_vinit"), movMr(4, 72, 8), movMr(4, 88, 11), label("rt_sfind_blp"), bsfRr(1, 0), movMr(4, 80, 1), leaRm(2, 0, -1), andRr(0, 2), movMr(4, 64, 0), leaRm(2, 10, 1), addRr(2, 1), leaRm(1, 6, 1), leaRm(8, 9, -2), label("rt_sfind_v16"), cmpRi(8, 16), jcc("b", "rt_sfind_v8"), movdquXm(0, 2, 0), movdquXm(3, 1, 0), pcmpeqbXx(0, 3), pmovmskbRx(0, 0), cmpRi(0, 65535), jcc("ne", "rt_sfind_bnxt"), addRi(2, 16), addRi(1, 16), subRi(8, 16), jmp("rt_sfind_v16"), label("rt_sfind_v8"), cmpRi(8, 8), jcc("b", "rt_sfind_v4"), movRm(0, 2, 0), movRm(11, 1, 0), cmpRr(0, 11), jcc("ne", "rt_sfind_bnxt"), addRi(2, 8), addRi(1, 8), subRi(8, 8), label("rt_sfind_v4"), cmpRi(8, 4), jcc("b", "rt_sfind_v1"), movRm32(0, 2, 0), movRm32(11, 1, 0), cmpRr(0, 11), jcc("ne", "rt_sfind_bnxt"), addRi(2, 4), addRi(1, 4), subRi(8, 4), label("rt_sfind_v1"), cmpRi(8, 0), jcc("e", "rt_sfind_vhit"), movzxRm8(0, 2, 0), movzxRm8(11, 1, 0), cmpRr(0, 11), jcc("ne", "rt_sfind_bnxt"), addRi(2, 1), addRi(1, 1), subRi(8, 1), jmp("rt_sfind_v1"), label("rt_sfind_vhit"), movRm(1, 4, 80), addRr(10, 1), subRr(10, 7), movRr(0, 10), shlRi(0, 3), label("rt_sfind_sse_ret"), movupdXm(0, 4, 0), movupdXm(1, 4, 16), movupdXm(2, 4, 32), movupdXm(3, 4, 48), addRi(4, 96), ret(), label("rt_sfind_bnxt"), movRm(0, 4, 64), cmpRi(0, 0), jcc("ne", "rt_sfind_blp"), movRm(8, 4, 72), movRm(11, 4, 88), addRi(10, 16), addRi(11, 16), jmp("rt_sfind_sse"), label("rt_sfind_sse_end"), movupdXm(0, 4, 0), movupdXm(1, 4, 16), movupdXm(2, 4, 32), movupdXm(3, 4, 48), addRi(4, 96), addRi(8, 15), label("rt_sfind_tail"), label("rt_sfind_tlp"), cmpRr(10, 8), jcc("a", "rt_sfind_miss"), movzxRm8(0, 10, 0), movzxRm8(2, 6, 0), cmpRr(0, 2), jcc("ne", "rt_sfind_tnxt"), leaRm(1, 9, -1), movzxRm8(0, 11, 0), movzxRx8(2, 6, 1), cmpRr(0, 2), jcc("ne", "rt_sfind_tnxt"), cmpRi(9, 2), jcc("e", "rt_sfind_thit"), movRi(1, 1), label("rt_sfind_tv1"), movRr(0, 9), subRi(0, 1), cmpRr(1, 0), jcc("ae", "rt_sfind_thit"), movzxRx8(0, 10, 1), movzxRx8(2, 6, 1), cmpRr(0, 2), jcc("ne", "rt_sfind_tnxt"), addRi(1, 1), jmp("rt_sfind_tv1"), label("rt_sfind_tnxt"), addRi(10, 1), addRi(11, 1), jmp("rt_sfind_tlp"), label("rt_sfind_thit"), movRr(0, 10), subRr(0, 7), shlRi(0, 3), ret(), label("rt_sfind_sb"), leaRm(7, 7, 14), leaRm(6, 6, 14), movRr(8, 7), addRr(8, 2), addRr(10, 7), movRr(2, 7), movzxRm8(11, 6, 0), call("rt_sandbox_tick"), label("rt_sfind_out"), cmpRr(8, 10), jcc("a", "rt_sfind_miss"), movzxRm8(0, 8, 0), cmpRr(0, 11), jcc("ne", "rt_sfind_nxt"), movRi(1, 1), label("rt_sfind_in"), cmpRr(1, 9), jcc("ae", "rt_sfind_hit"), testRi(1, 63), jcc("ne", "rt_sfind_itok"), call("rt_sandbox_tick"), label("rt_sfind_itok"), movzxRx8(0, 8, 1), movzxRx8(7, 6, 1), cmpRr(0, 7), jcc("ne", "rt_sfind_in_fail"), addRi(1, 1), jmp("rt_sfind_in"), label("rt_sfind_in_fail"), call("rt_sandbox_tick"), addRi(8, 1), jmp("rt_sfind_out"), label("rt_sfind_nxt"), addRi(8, 1), movRr(0, 8), subRr(0, 2), testRi(0, 63), jcc("ne", "rt_sfind_out"), call("rt_sandbox_tick"), jmp("rt_sfind_out"), label("rt_sfind_hit"), movRr(0, 8), subRr(0, 2), shlRi(0, 3), ret(), label("rt_sfind_miss_sb"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_sfind_miss"), call("rt_sandbox_tick"), label("rt_sfind_miss"), movRi(0, -8), ret(), label("rt_b_string_join"), movRr(0, 6), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), cmpRi(7, 7), jcc("ne", "rt_sj_chk_pair"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_sj_ret_emp"), call("rt_sandbox_tick"), label("rt_sj_ret_emp"), movRrip(0, "rt_val_empty_str"), ret(), label("rt_sj_chk_pair"), movRr(0, 7), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_err_pair"), movRm(10, 7, 15), cmpRi(10, 7), jcc("ne", "rt_sj_multi"), movRm(11, 7, 7), movRr(0, 11), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_sj_one_ok"), call("rt_sandbox_tick"), call("rt_sandbox_tick"), label("rt_sj_one_ok"), movRr(0, 11), ret(), label("rt_sj_multi"), movRi(8, 0), movRi(9, 0), movRr(10, 7), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_sj_sum_sb_entry"), label("rt_sj_sum"), movRr(1, 10), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_sj_chk"), xaRtEmitSjElemChkOnto, movRm(2, 11, 6), xaRtEmitSjAddChkOnto, addRi(9, 1), movRm(10, 10, 15), jmp("rt_sj_sum"), label("rt_sj_sum_sb_entry"), call("rt_sandbox_tick"), label("rt_sj_sum_sb"), movRr(1, 10), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_sj_chk"), xaRtEmitSjElemChkOnto, movRm(2, 11, 6), xaRtEmitSjAddChkOnto, addRi(9, 1), movRgs(0, 328), subRi(0, 1), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), movRm(10, 10, 15), jmp("rt_sj_sum_sb"), label("rt_sj_chk"), cmpRi(10, 7), jcc("ne", "rt_err_pair"), movRm(2, 6, 6), cmpRi(2, 0), jcc("e", "rt_sj_nosep_len"), subRi(9, 1), xaRtEmitSjMulChkOnto, xaRtEmitSjTotChkOnto, label("rt_sj_nosep_len"), cmpRi(8, 0), jcc("e", "rt_sj_ret_emp"), xaRtEmitStrFuelBytesOnto(8, 9, "rt_sj_tot_sbok"), movRr(10, 8), addRi(10, 24), andRi(10, -8), movRr(11, 12), addRr(11, 10), cmpRr(11, 13), jcc("a", "rt_sj_slow"), movRr(0, 12), movRr(12, 11), shlRi(10, 8), orRi(10, 16), movMr(0, 0, 10), movMr(0, 8, 8), movRr(9, 6), movRr(8, 7), leaRm(7, 0, 16), movRm(1, 9, 6), cmpRi(1, 0), jcc("ne", "rt_sj_fsep"), label("rt_sj_fnosep"), cmpRi(8, 7), jcc("e", "rt_sj_fdone"), movRm(11, 8, 7), movRm(1, 11, 6), cmpRi(1, 8), jcc("a", "rt_sj_fns_cp"), cmpRi(1, 4), jcc("b", "rt_sj_fns_lt4"), leaRm(6, 11, 14), movRm32(2, 6, 0), movMr32(7, 0, 2), addRr(6, 1), addRr(7, 1), movRm32(2, 6, -4), movMr32(7, -4, 2), jmp("rt_sj_fns_next"), label("rt_sj_fns_lt4"), cmpRi(1, 0), jcc("e", "rt_sj_fns_next"), movzxRm8(2, 11, 14), movMr8(7, 0, 2), cmpRi(1, 1), jcc("e", "rt_sj_fns_adv"), movzxRm8(2, 11, 15), movMr8(7, 1, 2), cmpRi(1, 2), jcc("e", "rt_sj_fns_adv"), movzxRm8(2, 11, 16), movMr8(7, 2, 2), label("rt_sj_fns_adv"), addRr(7, 1), jmp("rt_sj_fns_next"), label("rt_sj_fns_cp"), leaRm(6, 11, 14), call("rt_memcpy_fast"), label("rt_sj_fns_next"), movRm(8, 8, 15), jmp("rt_sj_fnosep"), label("rt_sj_fsep"), movRi(10, 0), label("rt_sj_fs_lp"), cmpRi(8, 7), jcc("e", "rt_sj_fdone"), cmpRi(10, 0), jcc("e", "rt_sj_fs_item"), movRm(1, 9, 6), cmpRi(1, 1), jcc("ne", "rt_sj_fs_sepcp"), movzxRm8(2, 9, 14), movMr8(7, 0, 2), addRi(7, 1), jmp("rt_sj_fs_item"), label("rt_sj_fs_sepcp"), leaRm(6, 9, 14), call("rt_memcpy_fast"), label("rt_sj_fs_item"), movRi(10, 1), movRm(11, 8, 7), movRm(1, 11, 6), cmpRi(1, 0), jcc("e", "rt_sj_fs_next"), cmpRi(1, 1), jcc("ne", "rt_sj_fs_icp"), movzxRm8(2, 11, 14), movMr8(7, 0, 2), addRi(7, 1), jmp("rt_sj_fs_next"), label("rt_sj_fs_icp"), leaRm(6, 11, 14), call("rt_memcpy_fast"), label("rt_sj_fs_next"), movRm(8, 8, 15), jmp("rt_sj_fs_lp"), label("rt_sj_fdone"), movRi(2, 0), movMr8(7, 0, 2), addRi(0, 2), ret(), label("rt_sj_slow"), xaRtProWith(5, 32), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -56, 8), movMr(5, -72, 10), movRr(7, 10), call("rt_alloc"), movRm(2, 5, -72), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(2, 5, -56), movMr(0, 8, 2), leaRm(7, 0, 16), movRm(8, 5, -40), movRm(9, 5, -48), movRm(1, 9, 6), cmpRi(1, 0), jcc("ne", "rt_sj_ssep"), label("rt_sj_snosep"), cmpRi(8, 7), jcc("e", "rt_sj_done"), movRm(11, 8, 7), movRm(1, 11, 6), cmpRi(1, 0), jcc("e", "rt_sj_sns_next"), leaRm(6, 11, 14), call("rt_memcpy_fast"), label("rt_sj_sns_next"), movRm(8, 8, 15), jmp("rt_sj_snosep"), label("rt_sj_ssep"), movRi(10, 0), label("rt_sj_cp"), cmpRi(8, 7), jcc("e", "rt_sj_done"), cmpRi(10, 0), jcc("e", "rt_sj_cpitem"), movRm(1, 9, 6), leaRm(6, 9, 14), call("rt_memcpy_fast"), label("rt_sj_cpitem"), movRi(10, 1), movRm(11, 8, 7), movRm(1, 11, 6), cmpRi(1, 0), jcc("e", "rt_sj_cpnext"), leaRm(6, 11, 14), call("rt_memcpy_fast"), label("rt_sj_cpnext"), movRm(8, 8, 15), jmp("rt_sj_cp"), label("rt_sj_done"), movRi(2, 0), movMr8(7, 0, 2), addRi(0, 2), xaRtEpiOnto)
}

// Validate each list element in string-join is a tag-2 string.
func xaRtEmitSjElemChkOnto(acc any) any {
	return xaAsm(acc, movRm(11, 10, 7), movRr(0, 11), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"))
}

// Accumulate element byte lengths in string-join while enforcing the 64 MiB total cap.
func xaRtEmitSjAddChkOnto(acc any) any {
	return xaAsm(acc, addRr(8, 2), cmpRi(8, 67108864), jcc("a", "rt_err_str_big"))
}

// Compute (count-1) * sep_len in string-join with overflow protection under the 64 MiB cap.
func xaRtEmitSjMulChkOnto(acc any) any {
	return xaAsm(acc, cmpRi(9, 67108864), jcc("a", "rt_err_str_big"), cmpRi(2, 67108864), jcc("a", "rt_err_str_big"), imulRr(9, 2), cmpRi(9, 67108864), jcc("a", "rt_err_str_big"))
}

// Add separator bytes to total string-join length under the 64 MiB cap.
func xaRtEmitSjTotChkOnto(acc any) any {
	return xaAsm(acc, addRr(8, 9), cmpRi(8, 67108864), jcc("a", "rt_err_str_big"))
}

// Validate read-file path is a NUL-free tag-2 string and point rdi at its C-string bytes.
func xaRtEmitRfArgchkOnto(acc any) any {
	return xaAsm(acc, movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), call("rt_check_no_nul"), leaRm(7, 7, 14))
}

// Cap lseek-sized regular-file reads at 256 MiB, closing the fd on overflow.
func xaRtEmitRfLseekChkOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, 268435456), jcc("be", "rt_rf_sz_ok"), movRm(7, 5, -48), movRi(0, 3), syscall(), jmp("rt_io_err"), label("rt_rf_sz_ok"))
}

// Pre-check sandbox memory quota before allocating a file-content string, closing the fd on OOM.
func xaRtEmitRfSbChkOnto(acc any) any {
	return xaAsm(acc, movMr(5, -64, 7), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_rf_sb_ok"), movRr(1, 12), movRgs(8, 408), subRr(1, 8), movRgs(2, 336), cmpRr(1, 2), jcc("a", "rt_rf_sb_oom"), subRr(2, 1), cmpRr(7, 2), jcc("be", "rt_rf_sb_ok"), label("rt_rf_sb_oom"), movRm(7, 5, -48), movRi(0, 3), syscall(), jmp("rt_sandbox_mem_err"), label("rt_rf_sb_ok"))
}

// Track open file fd+1 in TLS[65520] across rt_alloc so a sandbox unwind closes the fd without leaking.
func xaRtEmitRfAllocCallOnto(acc any) any {
	return xaAsm(acc, movRm(8, 5, -48), addRi(8, 1), movGsr(65520, 8), call("rt_alloc"), movRi(8, 0), movGsr(65520, 8))
}

// Handle EINTR retry, read error, and early EOF inside rt_read_cstr_file's read loop.
func xaRtEmitRfRdchkOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, -4), jcc("e", "rt_rf_rloop"), cmpRi(0, 0), jcc("l", "rt_rf_rderr"), jcc("e", "rt_rf_done"))
}

// Clear tracked fd slot, close the open file descriptor, and jump to rt_io_err on read failure.
func xaRtEmitRfRderrOnto(acc any) any {
	return xaAsm(acc, label("rt_rf_rderr"), movRi(8, 0), movGsr(65520, 8), movRm(7, 5, -48), movRi(0, 3), syscall(), jmp("rt_io_err"))
}

// read-file / mmap-file on files whose st_size cannot be trusted (pipes, devices, /proc, empty regular files):
// read until EOF into an anonymous scratch mapping (64 MiB cap, +1 page to detect overflow), then build the string.
// Entered with the fd in [rbp-48] from the read-file / mmap-file frames (192 raw bytes: [rbp-80] = mapping, [rbp-56] = length).
func xaRtEmitRfFstatOnto(acc any) any {
	return xaAsm(acc, movRm(7, 5, -48), leaRm(6, 5, -232), movRi(0, 5), syscall(), cmpRi(0, 0), jcc("l", "rt_rf_close_ioerr"), movRm(1, 5, -208), andRi(1, 61440), cmpRi(1, 16384), jcc("e", "rt_rf_close_ioerr"), movRgs(2, 320), xaRtEmitRfFstat2Onto)
}

// Route sized regular files to exact-size lseek/read, empty/non-regular files to streaming read (or reject non-regular in sandbox).
func xaRtEmitRfFstat2Onto(acc any) any {
	return xaAsm(acc, cmpRi(1, 32768), jcc("ne", "rt_rf_fs_nonreg"), movRm(0, 5, -184), cmpRi(0, 0), jcc("ne", "rt_rf_fs_sized"), cmpRi(2, 2), jcc("e", "rt_rf_empty"), jmp("rt_rf_stream"), label("rt_rf_fs_nonreg"), cmpRi(2, 2), jcc("e", "rt_rf_close_ioerr"), jmp("rt_rf_stream"), label("rt_rf_fs_sized"), movRm(0, 5, -48))
}

// Map a 64 MiB + 4 KiB MAP_NORESERVE scratch buffer for streaming reads of pipes, /proc files, or unsized files.
func xaRtEmitRfStream3Onto(acc any) any {
	return xaAsm(acc, label("rt_rf_close_ioerr"), movRm(7, 5, -48), movRi(0, 3), syscall(), jmp("rt_io_err"), label("rt_rf_stream"), movRi(0, 9), movRi(7, 0), movRi(6, 67112960), movRi(2, 3), movRi(10, 16418), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_rf_close_ioerr"), movMr(5, -80, 0), movRi(1, 0), movMr(5, -56, 1), xaRtEmitRfStream4Onto)
}

// Read chunks up to 64 KiB into the streaming scratch buffer until EOF or the 64 MiB cap is exceeded.
func xaRtEmitRfStream4Onto(acc any) any {
	return xaAsm(acc, label("rt_rf_sloop"), movRm(1, 5, -56), movRi(2, 67108865), subRr(2, 1), xaRtRfClamp, movRm(6, 5, -80), addRr(6, 1), movRm(7, 5, -48), movRi(0, 0), syscall(), cmpRi(0, -4), jcc("e", "rt_rf_sloop"), cmpRi(0, 0), jcc("l", "rt_rf_srderr"), jcc("e", "rt_rf_sdone"), movRm(1, 5, -56), addRr(1, 0), movMr(5, -56, 1), cmpRi(1, 67108864), jcc("a", "rt_rf_stoolarge"), jmp("rt_rf_sloop"), xaRtEmitRfStream5Onto)
}

// Close fd, materialize streaming scratch into a heap string, unmap scratch, and emit overflow/non-regular error exits.
func xaRtEmitRfStream5Onto(acc any) any {
	return xaAsm(acc, label("rt_rf_sdone"), movRm(7, 5, -48), movRi(0, 3), syscall(), movRm(7, 5, -80), movRm(6, 5, -56), call("rt_str_from_buf"), movMr(5, -40, 0), xaRtEmitRfSunmapOnto, movRm(0, 5, -40), xaRtEpiOnto, label("rt_rf_srderr"), xaRtEmitRfSunmapOnto, jmp("rt_rf_close_ioerr"), label("rt_rf_stoolarge"), xaRtEmitRfSunmapOnto, movRm(7, 5, -48), movRi(0, 3), syscall(), leaRip(7, "rt_msg_rf_toolarge"), jmp("rt_fatal"), label("rt_mmf_notreg"), movRm(7, 5, -48), movRi(0, 3), syscall(), leaRip(7, "rt_msg_mmf_notreg"), jmp("rt_fatal"))
}

// Unmap the 64 MiB + 4 KiB streaming read scratch buffer.
func xaRtEmitRfSunmapOnto(acc any) any {
	return xaAsm(acc, movRm(7, 5, -80), movRi(6, 67112960), movRi(0, 11), syscall())
}

// Emit rt_b_read_file / rt_read_cstr_file (cap-checked, fstat-dispatched, fd-leak-safe) plus rt_io_err and rt_gc_oom stubs.
func xaRtEmitFileIoOnto(acc any) any {
	return xaAsm(acc, label("rt_b_read_file"), movRi(1, 2), call("rt_sb_chk_cap"), xaRtEmitRfArgchkOnto, label("rt_read_cstr_file"), xaRtProWith(4, 192), movRi(0, 2), xaRtSbNbFlag(524288), movRi(2, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_io_err"), movMr(5, -48, 0), xaRtEmitRfFstatOnto, movRr(7, 0), movRi(6, 0), movRi(2, 2), movRi(0, 8), syscall(), cmpRi(0, 0), xaRtEmitRfLseekChkOnto, movMr(5, -56, 0), movRm(7, 5, -48), movRi(6, 0), movRi(2, 0), movRi(0, 8), syscall(), movRm(7, 5, -56), cmpRi(7, 0), jcc("ne", "rt_rf_alloc"), label("rt_rf_empty"), movRm(7, 5, -48), movRi(0, 3), syscall(), movRrip(0, "rt_val_empty_str"), xaRtEpiOnto, label("rt_rf_alloc"), addRi(7, 24), andRi(7, -8), xaRtEmitRfSbChkOnto, xaRtEmitRfAllocCallOnto, movRm(2, 5, -64), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(1, 5, -56), movMr(0, 8, 1), addRi(0, 2), movMr(5, -40, 0), movRi(0, 0), movMr(5, -72, 0), label("rt_rf_rloop"), movRm(1, 5, -72), movRm(2, 5, -56), subRr(2, 1), cmpRi(2, 0), jcc("le", "rt_rf_done"), movRm(6, 5, -40), leaRm(6, 6, 14), addRr(6, 1), movRm(7, 5, -48), movRi(0, 0), syscall(), xaRtEmitRfRdchkOnto, movRm(1, 5, -72), addRr(1, 0), movMr(5, -72, 1), jmp("rt_rf_rloop"), label("rt_rf_done"), movRm(8, 5, -40), movRm(1, 5, -72), movMr(8, 6, 1), leaRm(6, 8, 14), movRi(2, 0), movXr8(6, 1, 2), movRm(7, 5, -48), movRi(0, 3), syscall(), movRm(0, 5, -40), xaRtEpiOnto, xaRtEmitRfRderrOnto, label("rt_io_err"), leaRip(7, "rt_msg_io"), jmp("rt_fatal"), label("rt_gc_oom"), leaRip(7, "rt_msg_heap_oom"), jmp("rt_fatal"), xaRtEmitMmapFileOnto, xaRtEmitWriteIoOnto)
}

// Emit rt_b_mmap_file: refuse inside sandbox, open regular files up to 512 MiB, and load contents via exact or streaming read.
func xaRtEmitMmapFileOnto(acc any) any {
	return xaAsm(xaRtEmitRfStream3Onto(acc), label("rt_b_mmap_file"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_mmf_sb_forbid"), call("rt_check_string"), call("rt_check_no_nul"), leaRm(7, 7, 14), xaRtProWith(4, 192), movRi(6, 526336), movRi(2, 0), movRi(0, 2), syscall(), cmpRi(0, 0), jcc("l", "rt_io_err"), movMr(5, -48, 0), movRr(7, 0), leaRm(6, 5, -232), movRi(0, 5), syscall(), cmpRi(0, 0), jcc("l", "rt_mmf_err_close"), movRm(1, 5, -208), andRi(1, 61440), cmpRi(1, 32768), jcc("ne", "rt_mmf_notreg"), movRm(7, 5, -184), cmpRi(7, 536870888), jcc("a", "rt_mmf_err_close"), movMr(5, -56, 7), cmpRi(7, 0), jcc("e", "rt_rf_stream"), jmp("rt_rf_alloc"), label("rt_mmf_err_close"), movRm(7, 5, -48), movRi(0, 3), syscall(), jmp("rt_io_err"), label("rt_mmf_sb_forbid"), leaRip(7, "rt_msg_sb_mmap"), jmp("rt_sb_unwind_cstr"))
}

// Save mode/fchmod flags for rt_write_cstr_file_chk and mask the 12-bit Unix permission mode.
func xaRtEmitWcfModePrepOnto(acc any) any {
	return xaAsm(acc, movMr(5, -64, 1), movRr(2, 1), andRi(2, 4095))
}

// Write full buffer via rt_write_all and optionally apply fchmod(91) (e.g., 0755 for emitted ELF binaries).
func xaRtEmitWcfFinishOnto(acc any) any {
	return xaAsm(acc, call("rt_write_all"), movMr(5, -72, 0), movRm(6, 5, -64), testRi(6, 65536), jcc("e", "rt_wcf_nofch"), andRi(6, 4095), movRm(7, 5, -56), movRi(0, 91), syscall(), label("rt_wcf_nofch"))
}

// Return 0 on write success or -1 on error from rt_write_cstr_file_chk.
func xaRtEmitWcfRetchkOnto(acc any) any {
	return xaAsm(acc, movRm(0, 5, -72), cmpRi(0, 0), jcc("l", "rt_wcfc_err"), movRi(0, 0), xaRtEpiOnto, label("rt_wcfc_err"), movRi(0, -1), xaRtEpiOnto)
}

// Validate both path and content arguments to write-file are tag-2 strings with no NUL in path.
func xaRtEmitWfArgchkOnto(acc any) any {
	return xaAsm(acc, movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), movRr(0, 6), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), call("rt_check_no_nul"), movRm(2, 6, 6))
}

// Emit rt_unpack_chunks: bounds-checked unpacker expanding packed fixnums, zero-runs, strings, and XAO relocation vectors into a raw byte buffer.
func xaRtEmitUnpackChunksOnto(acc any) any {
	return xaAsm(acc, label("rt_unpack_chunks"), movRr(8, 7), movRr(11, 6), label("rt_raw_loop"), movRr(1, 11), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_raw_done"), movRm(10, 11, 7), movRm(11, 11, 15), testRi(10, 7), jcc("ne", "rt_raw_str"), sarRi(10, 3), cmpRi(10, 0), jcc("l", "rt_raw_zskip"), movRr(9, 10), shrRi(9, 56), cmpRi(9, 7), jcc("a", "rt_raw_err"), movRr(0, 2), subRr(0, 8), cmpRr(9, 0), jcc("a", "rt_raw_err"), cmpRi(9, 0), jcc("e", "rt_raw_loop"), movRr(1, 9), shlRi(1, 3), movRi(0, 64), subRr(0, 1), movRr(1, 0), shlRcl(10), shrRcl(10), movRr(0, 2), subRr(0, 8), cmpRi(0, 8), jcc("b", "rt_raw_bloop"), movMr(8, 0, 10), addRr(8, 9), jmp("rt_raw_loop"), label("rt_raw_bloop"), cmpRi(9, 0), jcc("e", "rt_raw_loop"), movMr8(8, 0, 10), shrRi(10, 8), addRi(8, 1), subRi(9, 1), jmp("rt_raw_bloop"), label("rt_raw_zskip"), negR(10), movRr(0, 2), subRr(0, 8), cmpRr(10, 0), jcc("a", "rt_raw_err"), addRr(8, 10), jmp("rt_raw_loop"), label("rt_raw_str"), movRr(0, 10), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_raw_chkvec"), movRm(1, 10, 6), movRr(0, 2), subRr(0, 8), cmpRr(1, 0), jcc("a", "rt_raw_err"), leaRm(6, 10, 14), movRr(7, 8), repMovsb(), movRr(8, 7), jmp("rt_raw_loop"), label("rt_raw_chkvec"), cmpRi(0, 5), jcc("ne", "rt_raw_err"), movRm(0, 10, -5), andRi(0, 248), cmpRi(0, 104), jcc("ne", "rt_raw_err"), movRm(0, 10, 3), cmpRi(0, 2), jcc("ne", "rt_raw_err"), movRm(6, 10, 11), movRm(7, 10, 19), movRr(0, 6), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_raw_err"), movRm(0, 6, -5), andRi(0, 248), cmpRi(0, 136), jcc("ne", "rt_raw_err"), movRm(9, 6, 3), cmpRi(9, 0), jcc("l", "rt_raw_err"), cmpRi(9, 67108864), jcc("a", "rt_raw_err"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_raw_err"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 136), jcc("ne", "rt_raw_err"), movRm(10, 7, 3), cmpRi(10, 0), jcc("l", "rt_raw_err"), testRi(10, 1), jcc("ne", "rt_raw_err"), cmpRi(10, 67108864), jcc("a", "rt_raw_err"), push(11), push(12), push(13), leaRm(12, 6, 11), movRr(13, 9), leaRm(6, 7, 11), shlRi(10, 3), movRr(7, 6), addRr(7, 10), movRi(11, 0), label("rt_raw_vloop"), cmpRr(11, 13), jcc("ae", "rt_raw_vdone"), cmpRr(6, 7), jcc("ae", "rt_raw_vp_from_pvec"), movRm(10, 6, 0), cmpRr(11, 10), jcc("ne", "rt_raw_vp_from_pvec"), movRm(10, 6, 8), addRi(6, 16), jmp("rt_raw_vhave_el"), label("rt_raw_vp_from_pvec"), movRx64(10, 12, 11), label("rt_raw_vhave_el"), addRi(11, 1), cmpRi(10, 0), jcc("l", "rt_raw_vzskip"), movRr(9, 10), shrRi(9, 56), cmpRi(9, 7), jcc("a", "rt_raw_verr"), movRr(0, 2), subRr(0, 8), cmpRr(9, 0), jcc("a", "rt_raw_verr"), cmpRi(9, 0), jcc("e", "rt_raw_vloop"), movRr(1, 9), shlRi(1, 3), movRi(0, 64), subRr(0, 1), movRr(1, 0), shlRcl(10), shrRcl(10), movRr(0, 2), subRr(0, 8), cmpRi(0, 8), jcc("b", "rt_raw_vbloop"), movMr(8, 0, 10), addRr(8, 9), jmp("rt_raw_vloop"), label("rt_raw_vbloop"), cmpRi(9, 0), jcc("e", "rt_raw_vloop"), movMr8(8, 0, 10), shrRi(10, 8), addRi(8, 1), subRi(9, 1), jmp("rt_raw_vbloop"), label("rt_raw_vzskip"), negR(10), movRr(0, 2), subRr(0, 8), cmpRr(10, 0), jcc("a", "rt_raw_verr"), addRr(8, 10), jmp("rt_raw_vloop"), label("rt_raw_vdone"), cmpRr(6, 7), jcc("ne", "rt_raw_verr"), pop(13), pop(12), pop(11), jmp("rt_raw_loop"), label("rt_raw_verr"), pop(13), pop(12), pop(11), jmp("rt_raw_err"), label("rt_raw_done"), cmpRi(11, 7), jcc("ne", "rt_raw_err"), movRi(0, 0), ret(), label("rt_raw_err"), movRi(0, -1), ret())
}

// Write unpacked ELF buffer to disk, unmap the scratch mapping, and abort via rt_io_err on write failure.
func xaRtEmitWriteChkUnmapOnto(acc any) any {
	return xaAsm(acc, call("rt_write_cstr_file_chk"), movMr(5, -48, 0), movRi(0, 11), movRm(7, 5, -72), movRm(6, 5, -64), syscall(), movRm(0, 5, -48), cmpRi(0, 0), jcc("l", "rt_io_err"), xaRtEpiOnto)
}

// Emit rt_write_elf_raw: unpack (totbytes . chunks) into a temporary mmap (<=256 MiB) and write an executable 0755 ELF file.
func xaRtEmitWriteElfRawImplOnto(acc any) any {
	return xaAsm(acc, label("rt_write_elf_raw"), xaRtProWith(4, 32), movMr(5, -40, 6), movMr(5, -48, 7), movRm(8, 6, 7), testRi(8, 7), jcc("ne", "rt_ux_notnum"), sarRi(8, 3), cmpRi(8, 268435456), jcc("a", "rt_prim_oob"), movMr(5, -56, 8), movRr(6, 8), addRi(6, 4096), movMr(5, -64, 6), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtEmitMmapChkOnto, movMr(5, -72, 0), movRr(7, 0), movRm(2, 5, -56), addRr(2, 7), movRm(6, 5, -40), movRm(6, 6, 15), call("rt_unpack_chunks"), cmpRi(0, 0), jcc("e", "rt_wer_ok"), movRi(0, 11), movRm(7, 5, -72), movRm(6, 5, -64), syscall(), jmp("rt_io_err"), label("rt_wer_ok"), movRm(7, 5, -48), movRm(6, 5, -72), movRm(2, 5, -56), movRi(1, 66029), xaRtEmitWriteChkUnmapOnto)
}

// Emit rt_write_cstr_file, rt_write_cstr_file_chk, rt_b_write_file, rt_write_elf_hex (hex->bin 0755 writer), and rt_hex_nib.
func xaRtEmitWriteIoOnto(acc any) any {
	return xaAsm(acc, label("rt_write_cstr_file"), call("rt_write_cstr_file_chk"), cmpRi(0, 0), jcc("l", "rt_io_err"), movRrip(0, "rt_val_t"), ret(), label("rt_write_cstr_file_chk"), xaRtProWith(3, 192), movMr(5, -40, 6), movMr(5, -48, 2), xaRtEmitWcfModePrepOnto, xaRtSbNbFlag(524865), movRi(0, 2), syscall(), cmpRi(0, 0), jcc("l", "rt_wcfc_err"), movMr(5, -56, 0), xaRtWcfNbchk, movRr(7, 0), movRm(6, 5, -40), movRm(2, 5, -48), xaRtEmitWcfFinishOnto, movRm(7, 5, -56), movRi(0, 3), syscall(), xaRtEmitWcfRetchkOnto, label("rt_b_write_file"), movRi(1, 4), call("rt_sb_chk_cap"), xaRtEmitWfArgchkOnto, leaRm(6, 6, 14), leaRm(7, 7, 14), movRi(1, 420), jmp("rt_write_cstr_file"), label("rt_append_cstr_file"), call("rt_append_cstr_file_chk"), cmpRi(0, 0), jcc("l", "rt_io_err"), movRrip(0, "rt_val_t"), ret(), label("rt_append_cstr_file_chk"), xaRtProWith(3, 192), movMr(5, -40, 6), movMr(5, -48, 2), movRr(2, 1), andRi(2, 4095), movRi(6, 656449), movRgs(1, 320), cmpRi(1, 2), jcc("ne", "rt_anbf_656449"), orRi(6, 2048), label("rt_anbf_656449"), movRi(0, 2), syscall(), cmpRi(0, 0), jcc("l", "rt_acfc_err"), movMr(5, -56, 0), movRgs(1, 320), cmpRi(1, 2), jcc("ne", "rt_acf_nb_ok"), movRr(7, 0), leaRm(6, 5, -216), movRi(0, 5), syscall(), cmpRi(0, 0), jcc("l", "rt_acf_nb_bad"), movRm(1, 5, -192), andRi(1, 61440), cmpRi(1, 32768), jcc("e", "rt_acf_nb_ok"), label("rt_acf_nb_bad"), movRm(7, 5, -56), movRi(0, 3), syscall(), jmp("rt_acfc_err"), label("rt_acf_nb_ok"), movRm(7, 5, -56), movRm(6, 5, -40), movRm(2, 5, -48), call("rt_write_all"), movMr(5, -72, 0), movRm(7, 5, -56), movRi(0, 3), syscall(), movRm(0, 5, -72), cmpRi(0, 0), jcc("l", "rt_acfc_err"), movRi(0, 0), xaRtEpiOnto, label("rt_acfc_err"), movRi(0, -1), xaRtEpiOnto, label("rt_b_append_file"), movRi(1, 4), call("rt_sb_chk_cap"), xaRtEmitWfArgchkOnto, leaRm(6, 6, 14), leaRm(7, 7, 14), movRi(1, 420), jmp("rt_append_cstr_file"), label("rt_write_elf_hex"), movRi(1, 4), call("rt_sb_chk_cap"), xaRtProWith(4, 32), movMr(5, -40, 6), movMr(5, -48, 7), movRm(8, 6, 6), shrRi(8, 1), movMr(5, -56, 8), movRr(6, 8), addRi(6, 4096), movMr(5, -64, 6), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtEmitMmapChkOnto, movMr(5, -72, 0), movRm(7, 5, -40), leaRm(7, 7, 14), movRm(8, 5, -56), movRi(1, 0), label("rt_hex_dloop"), cmpRr(1, 8), jcc("ae", "rt_hex_write"), movRr(9, 1), shlRi(9, 1), movzxRx8(2, 7, 9), call("rt_hex_nib"), shlRi(2, 4), movRr(10, 2), addRi(9, 1), movzxRx8(2, 7, 9), call("rt_hex_nib"), orRr(10, 2), movXr8(0, 1, 10), addRi(1, 1), jmp("rt_hex_dloop"), label("rt_hex_write"), movRm(7, 5, -48), movRm(6, 5, -72), movRm(2, 5, -56), movRi(1, 66029), xaRtEmitWriteChkUnmapOnto, xaRtEmitUnpackChunksOnto, xaRtEmitWriteElfRawImplOnto, label("rt_hex_nib"), cmpRi(2, 57), jcc("a", "rt_hn_alpha"), subRi(2, 48), ret(), label("rt_hn_alpha"), orRi(2, 32), subRi(2, 87), ret())
}

// Emit rt_b_write_elf_raw builtin wrapper validating FS-write cap, NUL-free path string, and packed-chunk pair.
func xaRtEmitWriteElfRawOnto(acc any) any {
	return xaAsm(xaAsm(acc, label("rt_b_write_elf_raw"), movRi(1, 4)), call("rt_sb_chk_cap"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), movRr(0, 6), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_err_pair"), call("rt_check_no_nul"), leaRm(7, 7, 14), call("rt_write_elf_raw"), movRrip(0, "rt_val_t"), ret())
}

// Handle EINTR retry, EOF, and read errors inside rt_fd_read_line's byte-at-a-time loop.
func xaRtEmitRlRdchkOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, -4), jcc("e", "rt_rl_do_read"), cmpRi(0, 0), jcc("e", "rt_rl_done"), cmpRi(0, 0), jcc("g", "rt_rl_got"), movRi(8, 0), movMr(5, -56, 8), jmp("rt_rl_done"), label("rt_rl_got"))
}

// Format tag-4 closures as "#<fn>" inside rt_b_format_sexp before checking tag-5 boxes.
func xaRtEmitFsCloChkOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, 4), jcc("ne", "rt_fs_notclo"), leaRip(7, "rt_msg_clo_str"), jmp("rt_str_from_cstr"), label("rt_fs_notclo"), cmpRi(0, 5))
}

// Dispatch extended tag-5 subtypes (i64s, f32/i32/u8/f64 vecs, futures, or generic #<obj>) in rt_b_format_sexp.
func xaRtEmitFsUnkboxOnto(acc any) any {
	return xaAsm(acc, jcc("e", "rt_fs_i64s"), cmpRi(0, 88), jcc("e", "rt_fs_f32v"), cmpRi(0, 184), jcc("e", "rt_fs_i32v"), cmpRi(0, 248), jcc("e", "rt_fs_u8v"), cmpRi(0, 176), jcc("e", "rt_fs_future"), cmpRi(0, 56), jcc("e", "rt_fs_f64v"), leaRip(7, "rt_msg_obj_str"), jmp("rt_str_from_cstr"), label("rt_fs_future"), leaRip(7, "rt_msg_fut_str"), jmp("rt_str_from_cstr"))
}

// Emit a formatting trampoline printing a typed collection as "#<type:len>" via rt_fs_tagcnt.
func xaRtEmitFsTagcntHdrOnto(lbl any, msg_lbl any, acc any) any {
	return xaAsm(acc, label(lbl), leaRip(6, msg_lbl), jmp("rt_fs_tagcnt"))
}

// Check the thread stack limit TLS[504] before recursing in S-expression formatting.
func xaRtEmitFsStkchkOnto(oklbl any, acc any) any {
	return xaAsm(acc, movRgs(0, 504), cmpRi(0, 0), jcc("e", oklbl), cmpRr(4, 0), jcc("be", "rt_sb_stack_err"), label(oklbl))
}

// Track vector formatting nesting depth in TLS[448] and reject depth >= 256 inside a sandbox.
func xaRtEmitFsvEnterOnto(acc any) any {
	return xaAsm(acc, xaRtEmitFsStkchkOnto("rt_fsv_stkok"), movRgs(0, 448), cmpRi(0, 256), jcc("b", "rt_fsv_dok"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_sb_stack_err"), label("rt_fsv_dok"), addRi(0, 1), movGsr(448, 0))
}

// Decrement vector formatting nesting depth in TLS[448] upon returning from rt_fs_vec.
func xaRtEmitFsvExitOnto(acc any) any {
	return xaAsm(acc, movRgs(1, 448), cmpRi(1, 0), jcc("le", "rt_fsv_ddec_ok"), subRi(1, 1), movGsr(448, 1), label("rt_fsv_ddec_ok"))
}

// Double the active rt_fd_read_line scratch mmap (up to 16 MiB), enforcing Tier-1 sandbox memory budget
// and updating TLS[88]/TLS[312] before unmapping the old buffer. A full 16 MiB buffer goes to the lookahead instead.
func xaRtEmitRlGrowOnto(acc any) any {
	return xaAsm(acc, cmpRi(2, 16777216), jcc("ae", "rt_rl_at_limit"), shlRi(2, 1), movMr(5, -88, 2), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_rl_grow_sbok"), movRr(10, 12), movRgs(11, 408), subRr(10, 11), movRgs(11, 336), cmpRr(10, 11), jcc("a", "rt_rl_grow_sbmem"), subRr(11, 10), movRm(0, 5, -64), addRr(0, 2), cmpRr(0, 11), jcc("a", "rt_rl_grow_sbmem"), label("rt_rl_grow_sbok"), movRi(0, 9), movRi(7, 0), movRr(6, 2), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_rl_grow_fail"), movMr(5, -80, 0), movRr(7, 0), movRm(6, 5, -40), movRm(1, 5, -48), repMovsb(), movRm(8, 5, -80), movRm(9, 5, -88), movGsr(88, 8), movGsr(312, 9), movRi(0, 11), movRm(7, 5, -40), movRm(6, 5, -64), syscall(), movRm(8, 5, -80), movRm(9, 5, -88), movMr(5, -40, 8), movMr(5, -64, 9))
}

// Fail closed on a poisoned stdin reader: when ctx [rbp-96] is 0 (stdin) and an earlier read-line overflowed,
// raise the 16 MiB overflow error again before mapping any buffer so the stream never resyncs onto the tail.
func xaRtEmitRlEntryChkOnto(acc any) any {
	return xaAsm(acc, movRm(0, 5, -96), cmpRi(0, 0), jcc("ne", "rt_rl_psn_ok"), movRrip(0, "rt_rl_stdin_poison"), cmpRi(0, 0), jcc("e", "rt_rl_psn_ok"), leaRip(7, "rt_msg_rl_toolarge"), jmp("rt_fatal"), label("rt_rl_psn_ok"))
}

// At a full 16 MiB buffer read one lookahead byte into [rbp-104]: EOF or \n accepts the 16 MiB line, \r then
// EOF or \n accepts it with that CR already stripped, anything else overflows; read errors keep returning nil.
func xaRtEmitRlLookaheadOnto(acc any) any {
	return xaAsm(acc, label("rt_rl_at_limit"), movRm(7, 5, -72), leaRm(6, 5, -104), movRi(2, 1), movRi(0, 0), syscall(), cmpRi(0, -4), jcc("e", "rt_rl_at_limit"), cmpRi(0, 0), jcc("e", "rt_rl_done"), jcc("l", "rt_rl_lim_rderr"), movzxRm8(2, 5, -104), cmpRi(2, 10), jcc("e", "rt_rl_done"), cmpRi(2, 13), jcc("ne", "rt_rl_too_large"), label("rt_rl_lim_cr"), movRm(7, 5, -72), leaRm(6, 5, -104), movRi(2, 1), movRi(0, 0), syscall(), cmpRi(0, -4), jcc("e", "rt_rl_lim_cr"), cmpRi(0, 0), jcc("e", "rt_rl_lim_mk"), jcc("l", "rt_rl_lim_rderr"), movzxRm8(2, 5, -104), cmpRi(2, 10), jcc("ne", "rt_rl_too_large"), label("rt_rl_lim_mk"), movRm(1, 5, -48), movRm(7, 5, -40), jmp("rt_rl_mk"), label("rt_rl_lim_rderr"), movRi(8, 0), movMr(5, -56, 8), jmp("rt_rl_done"))
}

// Poison the overflowing stream (buffer already unmapped): ctx 0 sets rt_rl_stdin_poison; a proc handle ctx sets
// bit 32 of its live slot's out_r field under rt_proc_lock (only if the slot still holds that handle).
func xaRtEmitRlPoisonOnto(acc any) any {
	return xaAsm(acc, movRm(0, 5, -96), cmpRi(0, 0), jcc("ne", "rt_rl_psn_proc"), movRi(8, 1), movRipr("rt_rl_stdin_poison", 8), jmp("rt_rl_psn_done"), label("rt_rl_psn_proc"), leaRip(7, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8, 5, -96), movRr(9, 8), andRi(9, 63), shlRi(9, 5), leaRip(10, "rt_proc_tab"), addRr(10, 9), movRm(0, 10, 0), cmpRr(0, 8), jcc("ne", "rt_rl_psn_unlock"), movRm(0, 10, 24), cmpRi(0, 0), jcc("l", "rt_rl_psn_unlock"), movRi(9, 4294967296), orRr(0, 9), movMr(10, 24, 0), label("rt_rl_psn_unlock"), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), label("rt_rl_psn_done"))
}

// Tier-1 sandbox peak check before rt_str_from_buf: the scratch buffer (cap) is still mapped while the result string
// ((n + 24) & -8 bytes, n in rcx) is allocated, so require both to fit the remaining budget or unmap and trap.
func xaRtEmitRlSbpeakOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_rl_peak_ok"), cmpRi(1, 0), jcc("le", "rt_rl_peak_ok"), movRr(10, 12), movRgs(11, 408), subRr(10, 11), movRgs(11, 336), cmpRr(10, 11), jcc("a", "rt_rl_grow_sbmem"), subRr(11, 10), leaRm(0, 1, 24), andRi(0, -8), movRm(2, 5, -64), addRr(0, 2), cmpRr(0, 11), jcc("a", "rt_rl_grow_sbmem"), label("rt_rl_peak_ok"))
}

// Emit rt_b_read_line, shared rt_fd_read_line (dynamic 64 KiB..16 MiB growth), rt_b_cli_args, and rt_b_format_sexp.
// rt_fd_read_line takes fd in rdi and the poison context in rsi (0 = stdin reader, else the proc handle integer).
func xaRtEmitConsoleIoOnto(acc any) any {
	return xaAsm(acc, xaRtEmitWriteElfRawOnto, label("rt_b_read_line"), movRi(1, 1), call("rt_sb_chk_cap"), movRi(7, 0), movRi(6, 0), label("rt_fd_read_line"), xaRtProWith(3, 80), movMr(5, -72, 7), movMr(5, -96, 6), xaRtEmitRlEntryChkOnto, movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_rl_init_sbok"), movRr(10, 12), movRgs(11, 408), subRr(10, 11), movRgs(11, 336), cmpRr(10, 11), jcc("a", "rt_sandbox_mem_err"), subRr(11, 10), movRi(0, 65536), cmpRr(0, 11), jcc("a", "rt_sandbox_mem_err"), label("rt_rl_init_sbok"), movRi(0, 9), movRi(7, 0), movRi(6, 65536), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtEmitMmapChkOnto, movMr(5, -40, 0), movRi(8, 65536), movMr(5, -64, 8), movGsr(88, 0), movGsr(312, 8), movRi(1, 0), movMr(5, -48, 1), movMr(5, -56, 1), label("rt_rl_loop"), movRm(1, 5, -48), movRm(2, 5, -64), cmpRr(1, 2), jcc("b", "rt_rl_do_read"), xaRtEmitRlGrowOnto, label("rt_rl_do_read"), movRm(1, 5, -48), movRm(6, 5, -40), addRr(6, 1), movRm(7, 5, -72), movRi(2, 1), movRi(0, 0), syscall(), cmpRi(0, 0), xaRtEmitRlRdchkOnto, movRi(8, 1), movMr(5, -56, 8), movRm(1, 5, -48), movRm(6, 5, -40), movzxRx8(2, 6, 1), cmpRi(2, 10), jcc("e", "rt_rl_done"), addRi(1, 1), movMr(5, -48, 1), jmp("rt_rl_loop"), xaRtEmitRlLookaheadOnto, label("rt_rl_grow_fail"), movRi(8, 0), movGsr(88, 8), movGsr(312, 8), movRi(0, 11), movRm(7, 5, -40), movRm(6, 5, -64), syscall(), jmp("rt_io_err"), label("rt_rl_grow_sbmem"), movRi(8, 0), movGsr(88, 8), movGsr(312, 8), movRi(0, 11), movRm(7, 5, -40), movRm(6, 5, -64), syscall(), jmp("rt_sandbox_mem_err"), label("rt_rl_too_large"), movRi(8, 0), movGsr(88, 8), movGsr(312, 8), movRi(0, 11), movRm(7, 5, -40), movRm(6, 5, -64), syscall(), xaRtEmitRlPoisonOnto, leaRip(7, "rt_msg_rl_toolarge"), jmp("rt_fatal"), label("rt_rl_done"), movRm(8, 5, -56), cmpRi(8, 0), jcc("ne", "rt_rl_strip"), movRi(8, 0), movGsr(88, 8), movGsr(312, 8), movRi(0, 11), movRm(7, 5, -40), movRm(6, 5, -64), syscall(), movRi(0, 7), xaRtEpiOnto, label("rt_rl_strip"), movRm(1, 5, -48), movRm(7, 5, -40), cmpRi(1, 0), jcc("le", "rt_rl_mk"), movRr(2, 1), subRi(2, 1), movzxRx8(9, 7, 2), cmpRi(9, 13), jcc("ne", "rt_rl_mk"), movRr(1, 2), label("rt_rl_mk"), xaRtEmitRlSbpeakOnto, movRr(6, 1), call("rt_str_from_buf"), movRr(14, 0), movRi(8, 0), movGsr(88, 8), movGsr(312, 8), movRi(0, 11), movRm(7, 5, -40), movRm(6, 5, -64), syscall(), movRr(0, 14), xaRtEpiOnto, label("rt_b_cli_args"), movRi(1, 1), call("rt_sb_chk_cap"), movRrip(0, "rt_user_cli_list"), ret(), label("rt_b_format_sexp"), xaRtEmitFsStkchkOnto("rt_fs_stkok"), movRr(0, 7), andRi(0, 7), xaRtEmitFsCloChkOnto, jcc("ne", "rt_fs_std"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 104), jcc("e", "rt_fs_vec"), cmpRi(0, 168), jcc("e", "rt_fs_map"), cmpRi(0, 72), jcc("e", "rt_fs_pid"), cmpRi(0, 216), jcc("e", "rt_b_f64_to_str"), cmpRi(0, 200), jcc("e", "rt_fs_slice"), cmpRi(0, 120), jcc("e", "rt_fs_f64s"), cmpRi(0, 136), jcc("e", "rt_fs_i64v"), cmpRi(0, 152), xaRtEmitFsUnkboxOnto, label("rt_fs_std"), jmp("xfn___xa_format_sexp"), label("rt_fs_slice"), call("rt_b_slice_to_string"), movRr(7, 0), jmp("xfn___xa_format_sexp"), xaRtEmitFsTagcntHdrOnto("rt_fs_u8v", "rt_msg_u8v_pfx"), xaRtEmitFsTagcntHdrOnto("rt_fs_i32v", "rt_msg_i32v_pfx"), xaRtEmitFsTagcntHdrOnto("rt_fs_f32v", "rt_msg_f32v_pfx"), xaRtEmitFsTagcntHdrOnto("rt_fs_f64v", "rt_msg_f64v_pfx"), label("rt_fs_i64v"), leaRip(6, "rt_msg_i64v_pfx"), jmp("rt_fs_tagcnt"), label("rt_fs_map"), leaRip(6, "rt_msg_map_pfx"), label("rt_fs_tagcnt"), xaRtProWith(5, 16), movRm(0, 7, 3), movMr(5, -56, 0), movRr(7, 6), call("rt_str_from_cstr"), movMr(5, -40, 0), movRm(7, 5, -56), shlRi(7, 3), call("rt_b_number_to_string"), movRr(6, 0), movRm(7, 5, -40), call("rt_str_append2"), movRr(7, 0), leaRip(8, "xa_bss_base"), addRi(8, 33776), movRm(6, 8, 0), call("rt_str_append2"), xaRtEpiOnto, label("rt_fs_pid"), xaRtProWith(5, 16), movRm(0, 7, 3), movRr(1, 0), shrRi(1, 32), movMr(5, -56, 1), shlRi(0, 32), shrRi(0, 32), movMr(5, -64, 0), leaRip(7, "rt_msg_pid_pfx"), call("rt_str_from_cstr"), movMr(5, -40, 0), movRm(7, 5, -56), shlRi(7, 3), call("rt_b_number_to_string"), movRr(6, 0), movRm(7, 5, -40), call("rt_str_append2"), movRr(7, 0), leaRip(8, "xa_bss_base"), addRi(8, 33648), movRm(6, 8, 0), call("rt_str_append2"), movMr(5, -40, 0), movRm(7, 5, -64), shlRi(7, 3), call("rt_b_number_to_string"), movRr(6, 0), movRm(7, 5, -40), call("rt_str_append2"), movRr(7, 0), leaRip(8, "xa_bss_base"), addRi(8, 33776), movRm(6, 8, 0), call("rt_str_append2"), xaRtEpiOnto, label("rt_fs_vec"), call("rt_sb_stkchk"), xaRtEmitFsvEnterOnto, xaRtProWith(6, 16), movMr(5, -40, 7), movRi(0, 7), movMr(5, -48, 0), movRm(1, 7, 3), movMr(5, -72, 1), movRi(0, 0), movMr(5, -64, 0), label("rt_fsv_loop"), call("rt_sandbox_tick"), movRm(1, 5, -64), movRm(2, 5, -72), cmpRr(1, 2), jcc("ae", "rt_fsv_join"), movRm(8, 5, -40), leaRm(8, 8, 11), movRx64(7, 8, 1), call("rt_b_format_sexp"), movRr(7, 0), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), movRm(1, 5, -64), addRi(1, 1), movMr(5, -64, 1), jmp("rt_fsv_loop"), label("rt_fsv_join"), movRm(7, 5, -48), call("rt_b_reverse"), movRr(7, 0), leaRip(8, "xa_bss_base"), addRi(8, 33536), movRm(6, 8, 0), call("rt_b_string_join"), movMr(5, -56, 0), leaRip(7, "rt_msg_vec_open"), call("rt_str_from_cstr"), movRr(7, 0), movRm(6, 5, -56), call("rt_str_append2"), movRr(7, 0), leaRip(8, "xa_bss_base"), addRi(8, 33608), movRm(6, 8, 0), call("rt_str_append2"), xaRtEmitFsvExitOnto, xaRtEpiOnto, xaRtEmitFsF64sOnto, xaRtEmitFsI64sOnto, xaRtEmitStdHooksOnto, xaRtEmitPrintErrorOnto)
}

// Emit sandbox-fuel- and stack-checked entry wrappers for stdlib hooks rt_b_format_program and rt_b_parse_lisp.
func xaRtEmitStdHooksOnto(acc any) any {
	return xaAsm(acc, label("rt_b_format_program"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_fp_go"), movRgs(0, 504), cmpRi(0, 0), jcc("e", "rt_fp_stkok"), cmpRr(4, 0), jcc("be", "rt_sb_stack_err"), label("rt_fp_stkok"), movRr(8, 7), movRgs(0, 328), subRi(0, 1), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_fp_sbl"), movRr(1, 8), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_fp_go"), movRgs(0, 328), subRi(0, 1), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), movRm(8, 8, 15), jmp("rt_fp_sbl"), label("rt_fp_go"), jmp("xfn___xa_format_program"), label("rt_b_parse_lisp"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_pl_go"), movRgs(0, 504), cmpRi(0, 0), jcc("e", "rt_pl_stkok"), cmpRr(4, 0), jcc("be", "rt_sb_stack_err"), label("rt_pl_stkok"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_pl_go"), movRm(8, 7, 6), addRi(8, 1), movRgs(0, 328), subRr(0, 8), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_pl_go"), jmp("xfn___xa_parse_lisp"))
}

// Emit rt_fs_f64s: format an unboxed f64 struct record as #(descriptor f0 f1 ...) via Ryu f64->str.
func xaRtEmitFsF64sOnto(acc any) any {
	return xaAsm(acc, label("rt_fs_f64s"), xaRtProWith(7, 16), movMr(5, -40, 7), movRi(0, 7), movMr(5, -48, 0), movRm(1, 7, -5), shrRi(1, 8), subRi(1, 16), shrRi(1, 3), movMr(5, -72, 1), movRi(0, 0), movMr(5, -80, 0), movRm(7, 7, 3), call("rt_b_format_sexp"), movRr(7, 0), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), label("rt_fsf_loop"), movRm(1, 5, -80), movRm(2, 5, -72), cmpRr(1, 2), jcc("ae", "rt_fsf_join"), movRm(8, 5, -40), leaRm(8, 8, 11), movRx64(2, 8, 1), call("rt_f64vec_box_r2"), movRr(7, 0), call("rt_b_f64_to_str"), movRr(7, 0), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), movRm(1, 5, -80), addRi(1, 1), movMr(5, -80, 1), jmp("rt_fsf_loop"), label("rt_fsf_join"), movRm(7, 5, -48), call("rt_b_reverse"), movRr(7, 0), leaRip(8, "xa_bss_base"), addRi(8, 33536), movRm(6, 8, 0), call("rt_b_string_join"), movMr(5, -56, 0), leaRip(7, "rt_msg_vec_open"), call("rt_str_from_cstr"), movRr(7, 0), movRm(6, 5, -56), call("rt_str_append2"), movRr(7, 0), leaRip(8, "xa_bss_base"), addRi(8, 33608), movRm(6, 8, 0), call("rt_str_append2"), xaRtEpiOnto)
}

// Emit rt_fs_i64s: format an unboxed i64 struct record as #(descriptor i0 i1 ...) via rt_i64_to_val.
func xaRtEmitFsI64sOnto(acc any) any {
	return xaAsm(acc, label("rt_fs_i64s"), xaRtProWith(7, 16), movMr(5, -40, 7), movRi(0, 7), movMr(5, -48, 0), movRm(1, 7, -5), shrRi(1, 8), subRi(1, 16), shrRi(1, 3), movMr(5, -72, 1), movRi(0, 0), movMr(5, -80, 0), movRm(7, 7, 3), call("rt_b_format_sexp"), movRr(7, 0), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), label("rt_fsi_loop"), movRm(1, 5, -80), movRm(2, 5, -72), cmpRr(1, 2), jcc("ae", "rt_fsf_join"), movRm(8, 5, -40), leaRm(8, 8, 11), movRx64(7, 8, 1), call("rt_i64_to_val"), movRr(7, 0), call("rt_b_format_sexp"), movRr(7, 0), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), movRm(1, 5, -80), addRi(1, 1), movMr(5, -80, 1), jmp("rt_fsi_loop"))
}

// Define rt_b_print (stdout fd 1) and rt_b_print_err (stderr fd 2) entry points with IO capability checks.
func xaRtEmitPrintEntryOnto(acc any) any {
	return xaAsm(acc, label("rt_b_print"), movRi(10, 1), jmp("rt_print_fd"), label("rt_b_print_err"), movRi(10, 2), label("rt_print_fd"), movRi(1, 1), call("rt_sb_chk_cap"))
}

// Open the GC-scannable print frame and stash the target file descriptor (1 or 2) at [rbp-72].
func xaRtEmitPrintProOnto(acc any) any {
	buf := xaRtProWith(4, 40, acc)
	return xaAsm(buf, movMr(5, -72, 10))
}

// Emit variadic print/print-err (space-separated, newline-terminated) and rt_b_error (prints LispError + backtrace, exits 1).
func xaRtEmitPrintErrorOnto(acc any) any {
	return xaAsm(acc, xaRtEmitPrintEntryOnto, xaRtEmitPrintProOnto, movMr(5, -48, 7), movMr(5, -56, 6), movRi(0, 7), movMr(5, -40, 0), movRi(1, 0), movMr(5, -64, 1), label("rt_pr_loop"), movRm(1, 5, -64), movRm(2, 5, -48), cmpRr(1, 2), jcc("ge", "rt_pr_done"), cmpRi(1, 0), jcc("e", "rt_pr_item"), movRm(7, 5, -72), leaRip(6, "rt_msg_sp"), call("rt_write_cstr"), label("rt_pr_item"), movRm(1, 5, -64), movRm(8, 5, -56), movRx64(7, 8, 1), movMr(5, -40, 7), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("e", "rt_pr_wstr"), call("rt_b_format_sexp"), movRr(7, 0), label("rt_pr_wstr"), movRm(2, 7, 6), leaRm(6, 7, 14), movRm(7, 5, -72), call("rt_write_all"), movRm(1, 5, -64), addRi(1, 1), movMr(5, -64, 1), jmp("rt_pr_loop"), label("rt_pr_done"), movRm(7, 5, -72), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), movRm(0, 5, -40), xaRtEpiOnto, xaRtEmitErrorEntryOnto, xaRtProWith(3, 32), movMr(5, -40, 7), movMr(5, -48, 6), movRi(7, 2), leaRip(6, "rt_msg_err_pfx"), call("rt_write_cstr"), movRi(1, 0), movMr(5, -56, 1), label("rt_er_loop"), movRm(1, 5, -56), movRm(2, 5, -40), cmpRr(1, 2), jcc("ge", "rt_er_done"), cmpRi(1, 0), jcc("e", "rt_er_item"), movRi(7, 2), leaRip(6, "rt_msg_sp"), call("rt_write_cstr"), label("rt_er_item"), movRm(1, 5, -56), movRm(8, 5, -48), movRx64(7, 8, 1), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("e", "rt_er_wstr"), call("rt_b_format_sexp"), movRr(7, 0), label("rt_er_wstr"), movRm(2, 7, 6), leaRm(6, 7, 14), movRi(7, 2), call("rt_write_all"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), jmp("rt_er_loop"), label("rt_er_done"), movRi(7, 2), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), call("rt_print_backtrace"), movRi(0, 231), movRi(7, 1), syscall())
}

// Emit rt_init_env_telemetry: enable GC stats or JSON profiling when ALIEN_GC_STATS=1 or ALIEN_PROFILE_JSON=1.
func xaRtEmitEnvTelemetryOnto(acc any) any {
	return xaAsm(acc, label("rt_init_env_telemetry"), push(5), movRr(5, 4), leaRip(7, "rt_env_gcstats"), movRi(6, 15), call("rt_nsec_env_get"), cmpRi(0, 0), jcc("e", "rt_iet_pchk"), cmpRi(2, 1), jcc("ne", "rt_iet_pchk"), movzxRm8(0, 0, 0), cmpRi(0, 49), jcc("ne", "rt_iet_pchk"), movRi(0, 1), movRipr("rt_opt_gcstats", 0), label("rt_iet_pchk"), leaRip(7, "rt_env_profjson"), movRi(6, 19), call("rt_nsec_env_get"), cmpRi(0, 0), jcc("e", "rt_iet_done"), cmpRi(2, 1), jcc("ne", "rt_iet_done"), movzxRm8(0, 0, 0), cmpRi(0, 49), jcc("ne", "rt_iet_done"), movRi(0, 1), movRipr("rt_opt_profile", 0), movRipr("rt_opt_profjson", 0), label("rt_iet_done"), pop(5), ret())
}

// Main-thread stack limit: gs:[504] (checked by every function prologue, rt_alloc_slow and the printer)
// = (top of the initial stack mapping) - min(RLIMIT_STACK, 1 GiB) + reserve; reserve = 256 KiB (size/4 when
// the stack is < 1 MiB) for runtime routines and the error path. The top comes from AT_EXECFN (the highest
// string of the initial stack), page-rounded up. Left 0 (unchecked) if getrlimit fails or the limit would
// lie above the initial rsp. Published in rt_main_stk_limit so sbworker mode can restore it.
func xaRtEmitMainStkOnto(acc any) any {
	return xaAsm(acc, label("rt_init_main_stk"), push(5), movRr(5, 4), subRi(4, 16), movRi(0, 97), movRi(7, 3), leaRm(6, 5, -16), syscall(), cmpRi(0, 0), jcc("ne", "rt_ims_done"), movRm(8, 5, -16), movRi(9, 1073741824), cmpRr(8, 9), jcc("be", "rt_ims_szok"), movRr(8, 9), label("rt_ims_szok"), xaRtEmitMainStk2Onto)
}

// Walk envp and Linux auxv to locate AT_EXECFN (or estimate from argv) as the top of the initial main-thread stack.
func xaRtEmitMainStk2Onto(acc any) any {
	return xaAsm(acc, movRrip(0, "rt_cli_envp"), label("rt_ims_env"), movRm(1, 0, 0), addRi(0, 8), cmpRi(1, 0), jcc("ne", "rt_ims_env"), label("rt_ims_aux"), movRm(1, 0, 0), movRm(2, 0, 8), addRi(0, 16), cmpRi(1, 31), jcc("e", "rt_ims_exe"), cmpRi(1, 0), jcc("ne", "rt_ims_aux"), movRrip(0, "rt_cli_argv"), movRr(10, 8), shrRi(10, 2), addRr(0, 10), addRi(0, 16384), jmp("rt_ims_top"), label("rt_ims_exe"), label("rt_ims_len"), movzxRm8(1, 2, 0), addRi(2, 1), cmpRi(1, 0), jcc("ne", "rt_ims_len"), movRr(0, 2), label("rt_ims_top"), xaRtEmitMainStk3Onto)
}

// Compute main-thread stack floor (top - rlimit + reserve) and store it in rt_main_stk_limit, TLS[504], and TLS[65504].
func xaRtEmitMainStk3Onto(acc any) any {
	return xaAsm(acc, addRi(0, 4103), andRi(0, -4096), subRr(0, 8), movRi(10, 262144), cmpRi(8, 1048576), jcc("ae", "rt_ims_rsv"), movRr(10, 8), shrRi(10, 2), label("rt_ims_rsv"), addRr(0, 10), movRrip(1, "rt_cli_argv"), subRi(1, 8), cmpRr(0, 1), jcc("ae", "rt_ims_done"), movRipr("rt_main_stk_limit", 0), movGsr(504, 0), movGsr(65504, 0), label("rt_ims_done"), movRr(4, 5), pop(5), ret(), xaRtEmitVcfOnto)
}

// Runtime command-line validation for programs without xa_cli_main (run before rt_parse_cli_flags).
// Scans argv[1..] up to "--": value flags need a following argument, --gc-size/--gc-thresh/--bench values must be
// plain decimal integers within range, anything else is an unknown option. Errors go to stderr, exit status 2.
// Compare current argv token against a list of CLI flag C-strings, jumping to tgt on the first match.
func xaRtEmitVcfChainOnto(flags any, tgt any, acc any) any {
	if (flags == nil) {
		return acc
	} else {
		return xaRtEmitVcfChainOnto(alTail(flags), tgt, xaAsm(acc, movRm(7, 5, -16), leaRip(6, alHead(flags)), call("rt_cstr_eq"), cmpRi(0, 0), jcc("ne", tgt)))
	}
}

// Write a CLI validation error fragment (static label or argv slot) to stderr (fd 2).
func xaRtEmitVcfWriteOnto(regOrLbl any, isreg any, acc any) any {
	buf := xaAsm(acc, movRi(7, 2))
	buf_2 := func() any { if alTruthy(isreg) { return xaAsm(buf, movRm(6, 5, regOrLbl)) }; return xaAsm(buf, leaRip(6, regOrLbl)) }()
	return xaAsm(buf_2, call("rt_write_cstr"))
}

// Emit .data error and usage strings for runtime CLI flag validation.
func xaRtEmitVcfDataOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataCstr("rt_msg_vcf_err", "error: ", __th_1)
	__th_3 := xaRtDataCstr("rt_msg_vcf_unk", "unknown option '", __th_2)
	__th_4 := xaRtDataCstr("rt_msg_vcf_unk2", "'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n", __th_3)
	__th_5 := xaRtDataCstr("rt_msg_vcf_miss", "missing value for '", __th_4)
	__th_6 := xaRtDataCstr("rt_msg_vcf_miss2", "'\n", __th_5)
	__th_7 := xaRtDataCstr("rt_msg_vcf_inv", "invalid value '", __th_6)
	__th_8 := xaRtDataCstr("rt_msg_vcf_inv2", "' for '", __th_7)
	__th_9 := xaRtDataCstr("rt_msg_vcf_invgc", "': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n", __th_8)
	__th_10 := xaRtDataCstr("rt_msg_vcf_invint", "': expected an optional sign followed by decimal digits (e.g. -42)\n", __th_9)
	return xaRtDataCstr("rt_msg_vcf_invb", "': expected a decimal integer from 0 to 4294967295\n", __th_10)
}

// Emit rt_validate_cli_flags loop scanning argv[1..] up to '--' before rt_parse_cli_flags.
func xaRtEmitVcfOnto(acc any) any {
	return xaAsm(acc, label("rt_validate_cli_flags"), push(5), movRr(5, 4), subRi(4, 32), movRi(0, 1), movMr(5, -8, 0), label("rt_vcf_loop"), movRm(0, 5, -8), movRrip(1, "rt_cli_argc"), cmpRr(0, 1), jcc("ge", "rt_vcf_done"), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 0), movMr(5, -16, 7), movMr(5, -24, 7), leaRip(6, "rt_fl_dashdash"), xaRtEmitVcfBodyOnto)
}

// Classify each runtime CLI flag into gc/bench/int/value/boolean buckets or report unknown option and exit 2.
func xaRtEmitVcfBodyOnto(acc any) any {
	return xaAsm(acc, call("rt_cstr_eq"), cmpRi(0, 0), jcc("ne", "rt_vcf_done"), xaRtEmitVcfChainOnto([]any{"rt_fl_gcsize", "rt_fl_gcthresh"}, "rt_vcf_gc"), xaRtEmitVcfChainOnto([]any{"rt_fl_bench"}, "rt_vcf_bench"), xaRtEmitVcfChainOnto([]any{"rt_fl_intarg"}, "rt_vcf_int"), xaRtEmitVcfChainOnto([]any{"rt_fl_call", "rt_fl_arg", "rt_fl_args", "rt_fl_filearg", "rt_fl_filearg2", "rt_fl_lisparg", "rt_fl_lispman", "rt_fl_out", "rt_fl_outelf", "rt_fl_outelfraw", "rt_fl_jitlisp", "rt_fl_rinit", "rt_fl_rstep", "rt_fl_rreply", "rt_fl_tsep", "rt_fl_sfile"}, "rt_vcf_val"), xaRtEmitVcfChainOnto([]any{"rt_fl_raw", "rt_fl_fmtprog", "rt_fl_gcstats", "rt_fl_profile", "rt_fl_profjson", "rt_fl_sbworker", "rt_fl_compd", "rt_fl_notypecheck"}, "rt_vcf_next"), label("rt_vcf_unknown"), xaRtEmitVcfWriteOnto("rt_msg_vcf_err", nil), xaRtEmitVcfWriteOnto("rt_msg_vcf_unk", nil), xaRtEmitVcfWriteOnto(-24, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_unk2", nil), xaRtEmitVcfTailOnto)
}

// Emit the exit_group(2) failure exit for invalid runtime CLI flags.
func xaRtEmitVcfTailOnto(acc any) any {
	return xaAsm(acc, jmp("rt_vcf_exit"), label("rt_vcf_exit"), movRi(0, 231), movRi(7, 2), syscall(), xaRtEmitVcfValOnto)
}

// value flag: argv[i+1] must exist; skip it
func xaRtEmitVcfValOnto(acc any) any {
	return xaAsm(acc, label("rt_vcf_val"), movRm(0, 5, -8), addRi(0, 1), movRrip(1, "rt_cli_argc"), cmpRr(0, 1), jcc("ge", "rt_vcf_missing"), movMr(5, -8, 0), jmp("rt_vcf_next"), label("rt_vcf_missing"), xaRtEmitVcfWriteOnto("rt_msg_vcf_err", nil), xaRtEmitVcfWriteOnto("rt_msg_vcf_miss", nil), xaRtEmitVcfWriteOnto(-24, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_miss2", nil), jmp("rt_vcf_exit"), xaRtEmitVcfNumOnto)
}

// numeric flags: r10 = max, rsi/rdi preserved through the parse; --gc-size/--gc-thresh max 2^32 (4294967296), --bench max 2^32-1
func xaRtEmitVcfNumOnto(acc any) any {
	return xaAsm(acc, label("rt_vcf_gc"), movRi(10, 4294967296), movRi(11, 0), jmp("rt_vcf_num"), label("rt_vcf_bench"), movRi(10, 4294967295), movRi(11, 1), label("rt_vcf_num"), movMr(5, -32, 11), movRm(0, 5, -8), addRi(0, 1), movRrip(1, "rt_cli_argc"), cmpRr(0, 1), jcc("ge", "rt_vcf_missing"), movMr(5, -8, 0), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 0), movMr(5, -16, 7), xaRtEmitVcfNum2Onto)
}

// Parse up to 18 decimal digits and verify the numeric CLI value is non-empty and <= upper bound r10.
func xaRtEmitVcfNum2Onto(acc any) any {
	return xaAsm(acc, movRi(8, 0), movRi(9, 0), label("rt_vcf_dl"), movzxRx8(0, 7, 9), cmpRi(0, 0), jcc("e", "rt_vcf_dend"), subRi(0, 48), cmpRi(0, 9), jcc("a", "rt_vcf_bad"), addRi(9, 1), cmpRi(9, 18), jcc("a", "rt_vcf_bad"), movRi(11, 10), imulRr(8, 11), addRr(8, 0), jmp("rt_vcf_dl"), label("rt_vcf_dend"), cmpRi(9, 0), jcc("e", "rt_vcf_bad"), cmpRr(8, 10), jcc("a", "rt_vcf_bad"), xaRtEmitVcfBadOnto)
}

// Report out-of-range or non-numeric --gc-size/--gc-thresh/--bench flag values to stderr and exit 2.
func xaRtEmitVcfBadOnto(acc any) any {
	return xaAsm(acc, jmp("rt_vcf_next"), label("rt_vcf_bad"), xaRtEmitVcfWriteOnto("rt_msg_vcf_err", nil), xaRtEmitVcfWriteOnto("rt_msg_vcf_inv", nil), xaRtEmitVcfWriteOnto(-16, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_inv2", nil), xaRtEmitVcfWriteOnto(-24, true), movRm(0, 5, -32), cmpRi(0, 0), jcc("ne", "rt_vcf_bbad"), xaRtEmitVcfWriteOnto("rt_msg_vcf_invgc", nil), jmp("rt_vcf_exit"), label("rt_vcf_bbad"), xaRtEmitVcfWriteOnto("rt_msg_vcf_invb", nil), jmp("rt_vcf_exit"), xaRtEmitVcfFinOnto, xaRtEmitVcfIntOnto)
}

// --int-arg value: optional +/- sign then one or more decimal digits (any length: bigints are parsed later by rt_cstr_to_num)
func xaRtEmitVcfIntOnto(acc any) any {
	return xaAsm(acc, label("rt_vcf_int"), movRm(0, 5, -8), addRi(0, 1), movRrip(1, "rt_cli_argc"), cmpRr(0, 1), jcc("ge", "rt_vcf_missing"), movMr(5, -8, 0), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 0), movMr(5, -16, 7), movRi(9, 0), movzxRx8(0, 7, 9), cmpRi(0, 45), jcc("e", "rt_vcf_isgn"), cmpRi(0, 43), jcc("ne", "rt_vcf_idg"), label("rt_vcf_isgn"), addRi(9, 1), label("rt_vcf_idg"), movRr(8, 9), label("rt_vcf_il"), movzxRx8(0, 7, 9), cmpRi(0, 0), jcc("e", "rt_vcf_iend"), subRi(0, 48), cmpRi(0, 9), jcc("a", "rt_vcf_ibad"), addRi(9, 1), jmp("rt_vcf_il"), label("rt_vcf_iend"), cmpRr(9, 8), jcc("ne", "rt_vcf_next"), label("rt_vcf_ibad"), xaRtEmitVcfWriteOnto("rt_msg_vcf_err", nil), xaRtEmitVcfWriteOnto("rt_msg_vcf_inv", nil), xaRtEmitVcfWriteOnto(-16, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_inv2", nil), xaRtEmitVcfWriteOnto(-24, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_invint", nil), jmp("rt_vcf_exit"))
}

// Advance the CLI validation loop index and return cleanly when all runtime flags pass.
func xaRtEmitVcfFinOnto(acc any) any {
	return xaAsm(acc, label("rt_vcf_next"), movRm(0, 5, -8), addRi(0, 1), movMr(5, -8, 0), jmp("rt_vcf_loop"), label("rt_vcf_done"), movRr(4, 5), pop(5), ret())
}

// Emit Linux ELF _start entry: capture argc/argv/envp, init GC/stack/CPU/CLI, run xa_init_program, freeze consts, dispatch CLI/REPL/daemon, emit stats, exit.
func xaRtEmitStartCliOnto(acc any) any {
	return xaAsm(acc, label("_start"), movRm(7, 4, 0), leaRm(6, 4, 8), movRipr("rt_cli_argc", 7), movRipr("rt_cli_argv", 6), movRr(2, 7), addRi(2, 1), shlRi(2, 3), addRr(2, 6), movRipr("rt_cli_envp", 2), andRi(4, -16), movRi(5, 0), movRi(3, 7), movRi(14, 7), movRi(15, 7), call("rt_prescan_gc_flag"), xaRtEmitSbworkerPreOnto, call("rt_init"), call("rt_init_main_stk"), call("rt_init_env_telemetry"), call("rt_detect_cpu_features"), call("rt_parse_cli_dashdash"), call("xa_init_program"), call("rt_freeze_const_globals"), xaRtEmitSbworkerChkOnto, leaRip(7, "xa_exports_table"), leaRip(6, "rt_cstr_xa_cli_main"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_start_nocli"), movRr(7, 0), movRi(6, 0), movRr(2, 4), call("rt_call_clo"), movRr(14, 0), jmp("rt_start_stats"), label("rt_start_nocli"), call("rt_validate_cli_flags"), call("rt_parse_cli_flags"), xaRtEmitSbworkerDispOnto, movRrip(0, "rt_opt_comp_daemon"), cmpRi(0, 0), jcc("e", "rt_start_chkrepl"), call("rt_run_comp_daemon"), jmp("rt_start_stats"), label("rt_start_chkrepl"), movRrip(0, "rt_opt_repl_init"), cmpRi(0, 0), jcc("e", "rt_start_call"), call("rt_run_repl"), jmp("rt_start_stats"), label("rt_start_call"), call("rt_run_cli_call"), label("rt_start_stats"), movRrip(0, "rt_opt_profile"), movRrip(1, "rt_opt_profjson"), orRr(0, 1), cmpRi(0, 0), jcc("e", "rt_start_gcst"), call("rt_print_profile"), label("rt_start_gcst"), movRrip(0, "rt_opt_gcstats"), cmpRi(0, 0), jcc("e", "rt_start_exit"), call("rt_print_gc_stats"), label("rt_start_exit"), movRi(7, 0), testRi(14, 7), jcc("ne", "rt_start_do_exit"), movRr(7, 14), sarRi(7, 3), label("rt_start_do_exit"), movRi(0, 231), syscall(), xaRtEmitEnvTelemetryOnto, xaRtEmitMainStkOnto, xaRtEmitCliHelpersPart1Onto)
}

// Detect '--sandbox-worker' in argv[1] early before running user program CLI dispatch.
func xaRtEmitSbworkerPreOnto(acc any) any {
	return xaAsm(acc, movRrip(8, "rt_cli_argc"), cmpRi(8, 2), jcc("l", "rt_start_pre_nosbw"), movRrip(9, "rt_cli_argv"), movRm(7, 9, 8), cmpRi(7, 0), jcc("e", "rt_start_pre_nosbw"), leaRip(6, "rt_fl_sbworker"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_start_pre_nosbw"), movRi(0, 1), movRipr("rt_opt_sbworker", 0), label("rt_start_pre_nosbw"))
}

// Jump directly into rt_sandbox_worker_main after program init when launched as an isolated sandbox worker.
func xaRtEmitSbworkerChkOnto(acc any) any {
	return xaAsm(acc, movRrip(0, "rt_opt_sbworker"), cmpRi(0, 0), jcc("e", "rt_start_chkcli"), jmp("rt_sandbox_worker_main"), label("rt_start_chkcli"))
}

// Recognize '--sandbox-worker' inside rt_parse_cli_flags and set rt_opt_sbworker.
func xaRtEmitSbworkerFlagOnto(acc any) any {
	return xaAsm(acc, label("rt_cf_sbworker"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_sbworker"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_skipgc"), movRi(0, 1), movRipr("rt_opt_sbworker", 0), jmp("rt_cf_next"))
}

// Dispatch to rt_sandbox_worker_main if '--sandbox-worker' was parsed by rt_parse_cli_flags.
func xaRtEmitSbworkerDispOnto(acc any) any {
	return xaAsm(acc, movRrip(0, "rt_opt_sbworker"), cmpRi(0, 0), jcc("e", "rt_start_chkcd"), jmp("rt_sandbox_worker_main"), label("rt_start_chkcd"))
}

// Unmap a 32 MiB JIT arena that landed above the 2 GiB RIP-relative window before aborting with JIT OOM.
func xaRtEmitJitUnmapOomOnto(acc any) any {
	return xaAsm(acc, label("rt_rc_jit_unmap_oom"), movRr(7, 0), movRi(6, 33554432), movRi(0, 11), syscall(), jmp("rt_rc_jit_oom"))
}

// Strict decimal parser for --gc-size/--gc-thresh during pre-init prescan (<=4 GiB, ignoring invalid tokens for later validator).
func xaRtEmitPsParseOnto(acc any) any {
	return xaAsm(acc, movRi(0, 0), movRi(1, 0), label("rt_ps_dl"), movzxRx8(2, 7, 1), cmpRi(2, 0), jcc("e", "rt_ps_dend"), subRi(2, 48), cmpRi(2, 9), jcc("a", "rt_ps_next"), addRi(1, 1), cmpRi(1, 18), jcc("a", "rt_ps_next"), movRi(11, 10), imulRr(0, 11), addRr(0, 2), jmp("rt_ps_dl"), label("rt_ps_dend"), cmpRi(1, 0), jcc("e", "rt_ps_next"), movRi(11, 4294967296), cmpRr(0, 11), jcc("a", "rt_ps_next"))
}

// Emit rt_cstr_u64, rt_prescan_gc_flag (pre-init heap sizing), and rt_parse_cli_dashdash (capture user args after '--').
func xaRtEmitCliHelpersPart1Onto(acc any) any {
	return xaAsm(acc, label("rt_cstr_u64"), movRi(0, 0), movRi(1, 0), label("rt_cu_loop"), movzxRx8(2, 7, 1), subRi(2, 48), cmpRi(2, 9), jcc("a", "rt_cu_done"), movRi(11, 10), imulRr(0, 11), addRr(0, 2), addRi(1, 1), jmp("rt_cu_loop"), label("rt_cu_done"), ret(), label("rt_prescan_gc_flag"), movRrip(8, "rt_cli_argc"), movRrip(9, "rt_cli_argv"), movRi(10, 1), label("rt_ps_loop"), cmpRr(10, 8), jcc("ge", "rt_ps_done"), movRx64(7, 9, 10), leaRip(6, "rt_fl_dashdash"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("ne", "rt_ps_done"), movRx64(7, 9, 10), leaRip(6, "rt_fl_gcsize"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("ne", "rt_ps_hit"), movRx64(7, 9, 10), leaRip(6, "rt_fl_gcthresh"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_ps_next"), label("rt_ps_hit"), addRi(10, 1), cmpRr(10, 8), jcc("ge", "rt_ps_done"), movRx64(7, 9, 10), xaRtEmitPsParseOnto, cmpRi(0, 65536), jcc("ae", "rt_ps_set"), movRi(0, 65536), label("rt_ps_set"), addRi(0, 4095), andRi(0, -4096), movRipr("rt_semi_size", 0), label("rt_ps_next"), addRi(10, 1), jmp("rt_ps_loop"), label("rt_ps_done"), ret(), label("rt_parse_cli_dashdash"), xaRtProWith(4, 16), movRrip(8, "rt_cli_argc"), movRrip(9, "rt_cli_argv"), movRi(10, 1), label("rt_dd_find"), cmpRr(10, 8), jcc("ge", "rt_dd_done"), movRx64(7, 9, 10), leaRip(6, "rt_fl_dashdash"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("ne", "rt_dd_build"), addRi(10, 1), jmp("rt_dd_find"), label("rt_dd_build"), addRi(10, 1), movMr(5, -48, 10), movRr(1, 8), subRi(1, 1), movMr(5, -56, 1), movRi(0, 7), movMr(5, -40, 0), label("rt_dd_bloop"), movRm(1, 5, -56), movRm(2, 5, -48), cmpRr(1, 2), jcc("l", "rt_dd_store"), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), call("rt_str_from_cstr"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), movRm(1, 5, -56), subRi(1, 1), movMr(5, -56, 1), jmp("rt_dd_bloop"), label("rt_dd_store"), movRm(0, 5, -40), movRipr("rt_user_cli_list", 0), label("rt_dd_done"), xaRtEpiOnto, xaRtEmitCliFlagsOnto)
}

// Emit rt_parse_cli_flags handling --call, --arg, and --int-arg.
func xaRtEmitCliFlagsOnto(acc any) any {
	return xaAsm(acc, label("rt_parse_cli_flags"), xaRtProWith(5, 16), movRi(0, 7), movMr(5, -40, 0), movRi(1, 1), movMr(5, -56, 1), label("rt_cf_loop"), movRm(1, 5, -56), movRrip(8, "rt_cli_argc"), cmpRr(1, 8), jcc("ge", "rt_cf_done"), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_dashdash"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("ne", "rt_cf_done"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_call"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_arg"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_call_cstr", 0), jmp("rt_cf_next"), label("rt_cf_arg"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_arg"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_intarg"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), call("rt_str_from_cstr"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), jmp("rt_cf_next"), label("rt_cf_intarg"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_intarg"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_args"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), push(7), call("rt_cstr_len"), pop(7), movRr(6, 0), call("rt_cstr_to_num"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), jmp("rt_cf_next"), xaRtEmitCliFlagsPart2Onto)
}

// Continue rt_parse_cli_flags handling --args, --file-arg/--file-arg2, --aln-file-arg, and --aln-manifest.
func xaRtEmitCliFlagsPart2Onto(acc any) any {
	return xaAsm(acc, label("rt_cf_args"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_args"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_filearg"), movRm(1, 5, -56), addRi(1, 1), movRrip(8, "rt_cli_argc"), cmpRr(1, 8), jcc("ge", "rt_cfa_bad"), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), call("rt_str_from_cstr"), movRr(7, 0), call("rt_parse_lisp_val"), cmpRi(0, 7), jcc("e", "rt_cf_next"), movRm(1, 0, 15), cmpRi(1, 7), jcc("ne", "rt_cfa_bad"), movRm(0, 0, 7), movMr(5, -48, 0), label("rt_cfa_loop"), movRm(0, 5, -48), cmpRi(0, 7), jcc("e", "rt_cf_next"), movRr(1, 0), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_cfa_bad"), movRm(7, 0, 7), movRm(2, 0, 15), movMr(5, -48, 2), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), jmp("rt_cfa_loop"), label("rt_cfa_bad"), leaRip(7, "rt_msg_cli_args"), jmp("rt_fatal"), label("rt_cf_filearg"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_filearg"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("ne", "rt_cf_fado"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_filearg2"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_lisparg"), label("rt_cf_fado"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), call("rt_read_cstr_file"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), jmp("rt_cf_next"), label("rt_cf_lisparg"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_lisparg"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_lispman"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), call("rt_read_cstr_file"), movRr(7, 0), call("rt_parse_lisp"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), jmp("rt_cf_next"), label("rt_cf_lispman"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_lispman"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_out"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), call("rt_load_lisp_manifest"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), jmp("rt_cf_next"), xaRtEmitCliFlagsPart3Onto)
}

// Complete rt_parse_cli_flags handling --out*, --jit-aln, --repl-*, --script-file, --raw, --format-program, --bench, --gc-stats, --profile, and --compile-daemon.
func xaRtEmitCliFlagsPart3Onto(acc any) any {
	return xaAsm(acc, label("rt_cf_out"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_out"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_outelf"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_out_cstr", 0), jmp("rt_cf_next"), label("rt_cf_outelf"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_outelf"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_outelfraw"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_outelf_cstr", 0), jmp("rt_cf_next"), label("rt_cf_outelfraw"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_outelfraw"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_jitlisp"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_outelfraw_cstr", 0), jmp("rt_cf_next"), label("rt_cf_jitlisp"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_jitlisp"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_rinit"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_jitlisp_cstr", 0), jmp("rt_cf_next"), label("rt_cf_rinit"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_rinit"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_rstep"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_repl_init", 0), jmp("rt_cf_next"), label("rt_cf_rstep"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_rstep"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_rreply"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_repl_step", 0), jmp("rt_cf_next"), label("rt_cf_rreply"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_rreply"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_tsep"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_repl_reply", 0), jmp("rt_cf_next"), label("rt_cf_tsep"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_tsep"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_sfile"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_turn_sep", 0), jmp("rt_cf_next"), label("rt_cf_sfile"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_sfile"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_raw"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(0, 9, 1), movRipr("rt_opt_script_file", 0), jmp("rt_cf_next"), label("rt_cf_raw"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_raw"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_fmtp"), movRi(0, 1), movRipr("rt_opt_raw", 0), jmp("rt_cf_next"), label("rt_cf_fmtp"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_fmtprog"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_bench"), movRi(0, 1), movRipr("rt_opt_fmtprog", 0), jmp("rt_cf_next"), label("rt_cf_bench"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_bench"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_gcs"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), call("rt_cstr_u64"), movRipr("rt_opt_bench", 0), jmp("rt_cf_next"), label("rt_cf_gcs"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_gcstats"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_prof"), movRi(0, 1), movRipr("rt_opt_gcstats", 0), jmp("rt_cf_next"), label("rt_cf_prof"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_profile"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_profjson"), movRi(0, 1), movRipr("rt_opt_profile", 0), jmp("rt_cf_next"), label("rt_cf_compd"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_compd"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_sbworker"), movRi(0, 1), movRipr("rt_opt_comp_daemon", 0), jmp("rt_cf_next"), xaRtEmitSbworkerFlagOnto, label("rt_cf_skipgc"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_gcsize"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("ne", "rt_cf_skip1"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_gcthresh"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_next"), label("rt_cf_skip1"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), label("rt_cf_next"), movRm(1, 5, -56), addRi(1, 1), movMr(5, -56, 1), jmp("rt_cf_loop"), label("rt_cf_done"), movRm(7, 5, -40), call("rt_b_reverse"), movRipr("rt_cli_call_args", 0), xaRtEpiOnto, xaRtEmitCliDispatchOnto)
}

// Emit --profile-json flag, rt_find_export, rt_build_jit_symalist, and rt_run_cli_call (direct or --jit-aln W^X JIT execution with --bench timing).
func xaRtEmitCliDispatchOnto(acc any) any {
	return xaAsm(acc, label("rt_cf_profjson"), movRm(1, 5, -56), movRrip(9, "rt_cli_argv"), movRx64(7, 9, 1), leaRip(6, "rt_fl_profjson"), call("rt_cstr_eq"), cmpRi(0, 0), jcc("e", "rt_cf_compd"), movRi(0, 1), movRipr("rt_opt_profile", 0), movRipr("rt_opt_profjson", 0), jmp("rt_cf_next"), label("rt_find_export"), movRr(8, 7), movRr(9, 6), label("rt_fe_loop"), movRm(7, 8, 0), cmpRi(7, 0), jcc("e", "rt_fe_miss"), movRr(6, 9), push(8), push(9), call("rt_cstr_eq"), pop(9), pop(8), cmpRi(0, 0), jcc("ne", "rt_fe_hit"), addRi(8, 24), jmp("rt_fe_loop"), label("rt_fe_hit"), movRm(0, 8, 8), addRi(0, 4), ret(), label("rt_fe_miss"), movRi(0, 0), ret(), label("rt_build_jit_symalist"), xaRtProWith(5, 16), movRi(0, 7), movMr(5, -40, 0), movMr(5, -48, 0), leaRip(1, "rt_jit_symtab"), movMr(5, -56, 1), label("rt_bjs_loop"), movRm(1, 5, -56), movRm(7, 1, 0), cmpRi(7, 0), jcc("e", "rt_bjs_done"), call("rt_str_from_cstr"), movMr(5, -48, 0), movRm(1, 5, -56), movRm(6, 1, 8), shlRi(6, 3), addRi(1, 16), movMr(5, -56, 1), movRm(7, 5, -48), call("rt_b_cons"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), jmp("rt_bjs_loop"), label("rt_bjs_done"), movRm(0, 5, -40), xaRtEpiOnto, label("rt_run_cli_call"), movRrip(0, "rt_opt_call_cstr"), cmpRi(0, 0), jcc("ne", "rt_rc_go"), ret(), label("rt_rc_go"), xaRtProWith(9, 64), movRi(0, 0), movMr(5, -104, 0), movRrip(0, "rt_opt_jitlisp_cstr"), cmpRi(0, 0), jcc("ne", "rt_rc_jit_setup"), leaRip(7, "xa_exports_table"), movRrip(6, "rt_opt_call_cstr"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rc_notfound"), movMr(5, -40, 0), jmp("rt_rc_run_clo"), label("rt_rc_notfound"), leaRip(7, "rt_msg_bad_call"), jmp("rt_fatal"), xaRtEmitJitUnmapOomOnto, label("rt_rc_jit_oom"), leaRip(7, "rt_msg_jit_oom"), jmp("rt_fatal"), label("rt_rc_jit_setup"), movRrip(7, "rt_opt_jitlisp_cstr"), call("rt_read_cstr_file"), movRr(7, 0), call("rt_parse_lisp"), movMr(5, -64, 0), label("rt_rc_jit_mmap"), movRi(0, 9), movRi(7, 0), movRi(6, 33554432), movRi(2, 3), movRi(10, 98), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_rc_jit_oom"), movRi(1, 2147483648), cmpRr(0, 1), jcc("ae", "rt_rc_jit_unmap_oom"), movMr(5, -104, 0), call("rt_build_jit_symalist"), movMr(5, -72, 0), movRm(7, 5, -104), shlRi(7, 3), movRi(6, 7), call("rt_b_cons"), movMr(5, -80, 0), movRm(7, 5, -72), movRm(6, 5, -80), call("rt_b_cons"), movMr(5, -80, 0), movRm(7, 5, -64), movRm(6, 5, -80), call("rt_b_cons"), movMr(5, -80, 0), leaRip(7, "xa_exports_table"), leaRip(6, "rt_name_jit_comp"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rc_notfound"), movRr(7, 0), movRm(6, 5, -80), call("rt_apply_list"), movMr(5, -80, 0), movRr(11, 0), movRm(0, 11, 7), sarRi(0, 3), cmpRi(0, 33554408), jcc("a", "rt_rc_jit_oom"), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), movMr(5, -128, 0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), movMr(5, -120, 0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), movMr(5, -112, 0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), push(0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), push(0), movRm(11, 11, 15), movRm(6, 11, 7), movRm(7, 5, -104), xaRtEmitUnpackJit32Onto, movRi(0, 10), movRm(7, 5, -104), movRm(6, 5, -128), movRi(2, 5), syscall(), cmpRi(0, 0), jcc("l", "rt_rc_jit_oom"), pop(1), pop(0), movGsr(280, 0), movGsr(288, 1), movRm(0, 5, -112), movGsr(296, 0), movRm(11, 5, -120), movGsr(304, 11), callR(11), movRm(7, 5, -112), movRrip(6, "rt_opt_call_cstr"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rc_notfound"), movMr(5, -40, 0), label("rt_rc_run_clo"), movRrip(1, "rt_opt_bench"), cmpRi(1, 0), jcc("g", "rt_rc_havei"), movRi(1, 1), label("rt_rc_havei"), movMr(5, -88, 1), movMr(5, -96, 1), movRrip(0, "rt_opt_bench"), cmpRi(0, 0), jcc("le", "rt_rc_bloop"), movRi(0, 228), movRi(7, 1), leaRip(6, "xa_bss_base"), addRi(6, 35584), syscall(), label("rt_rc_bloop"), movRm(7, 5, -40), movRrip(6, "rt_cli_call_args"), call("rt_apply_list"), movMr(5, -48, 0), movRm(1, 5, -96), subRi(1, 1), movMr(5, -96, 1), cmpRi(1, 0), jcc("g", "rt_rc_bloop"), movRrip(0, "rt_opt_bench"), cmpRi(0, 0), jcc("le", "rt_rc_output"), movRi(0, 228), movRi(7, 1), leaRip(6, "xa_bss_base"), addRi(6, 35600), syscall(), leaRip(8, "xa_bss_base"), addRi(8, 35584), movRm(0, 8, 16), movRm(1, 8, 0), subRr(0, 1), movRi(2, 1000000000), imulRr(0, 2), movRm(1, 8, 24), addRr(0, 1), movRm(1, 8, 8), subRr(0, 1), movRm(1, 5, -88), movRi(2, 1000), imulRr(1, 2), movRi(2, 0), divR(1), movRi(1, 1000), movRi(2, 0), divR(1), push(2), push(0), movRi(7, 2), leaRip(6, "rt_msg_bench_pfx"), call("rt_write_cstr"), pop(6), movRi(7, 2), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_dot"), call("rt_write_cstr"), pop(6), movRi(7, 2), movRi(2, 3), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), xaRtEmitCliOutputOnto)
}

// Emit rt_run_cli_call output formatting (ELF raw/hex, program format, raw string, or S-exp to stdout/--out), JIT unmap, and rt_print_gc_stats.
func xaRtEmitCliOutputOnto(acc any) any {
	return xaAsm(acc, label("rt_rc_output"), movRrip(7, "rt_opt_outelfraw_cstr"), cmpRi(7, 0), jcc("e", "rt_rc_chkhex"), movRm(6, 5, -48), call("rt_write_elf_raw"), jmp("rt_rc_exit"), label("rt_rc_chkhex"), movRrip(7, "rt_opt_outelf_cstr"), cmpRi(7, 0), jcc("e", "rt_rc_fmt"), movRm(6, 5, -48), call("rt_write_elf_hex"), jmp("rt_rc_exit"), label("rt_rc_fmt"), movRrip(0, "rt_opt_fmtprog"), cmpRi(0, 0), jcc("e", "rt_rc_chkraw"), movRm(7, 5, -48), call("xfn___xa_format_program"), movMr(5, -56, 0), jmp("rt_rc_emit_raw"), label("rt_rc_chkraw"), movRrip(0, "rt_opt_raw"), cmpRi(0, 0), jcc("e", "rt_rc_sexp"), movRm(0, 5, -48), movRr(1, 0), andRi(1, 7), cmpRi(1, 2), jcc("ne", "rt_rc_sexp"), movMr(5, -56, 0), jmp("rt_rc_emit_raw"), label("rt_rc_sexp"), movRm(7, 5, -48), call("rt_b_format_sexp"), movMr(5, -56, 0), movRrip(7, "rt_opt_out_cstr"), cmpRi(7, 0), jcc("ne", "rt_rc_wfile"), movRm(8, 5, -56), movRm(2, 8, 6), leaRm(6, 8, 14), movRi(7, 1), call("rt_write_all"), movRi(7, 1), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), jmp("rt_rc_exit"), label("rt_rc_emit_raw"), movRrip(7, "rt_opt_out_cstr"), cmpRi(7, 0), jcc("ne", "rt_rc_wfile"), movRm(8, 5, -56), movRm(2, 8, 6), leaRm(6, 8, 14), movRi(7, 1), call("rt_write_all"), jmp("rt_rc_exit"), label("rt_rc_wfile"), movRm(8, 5, -56), movRm(2, 8, 6), leaRm(6, 8, 14), movRi(1, 420), call("rt_write_cstr_file"), label("rt_rc_exit"), movRm(7, 5, -104), cmpRi(7, 0), jcc("e", "rt_rc_done_epi"), movRi(0, 0), movGsr(280, 0), movGsr(288, 0), movGsr(296, 0), movGsr(304, 0), movRi(0, 11), movRi(6, 33554432), syscall(), label("rt_rc_done_epi"), xaRtEpiOnto, label("rt_print_gc_stats"), push(5), movRr(5, 4), movRi(7, 2), leaRip(6, "rt_msg_gc_pfx"), call("rt_write_cstr"), movRi(7, 2), movRgs(6, 144), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_gc_peak"), call("rt_write_cstr"), movRi(7, 2), movRgs(6, 192), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_gc_alloc"), call("rt_write_cstr"), movRi(7, 2), movRgs(6, 176), movRr(0, 12), movRgs(1, 16), subRr(0, 1), addRr(6, 0), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_gc_minor"), call("rt_write_cstr"), movRi(7, 2), movRgs(6, 152), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_gc_major"), call("rt_write_cstr"), movRi(7, 2), movRgs(6, 160), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_gc_wswept"), call("rt_write_cstr"), movRi(7, 2), movRgs(6, 168), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), pop(5), ret())
}

// Emit rt_load_lisp_manifest: read newline-delimited file paths (skipping blanks and '#' comments), parse each, and concatenate forms.
func xaRtEmitManifestReplPart1Onto(acc any) any {
	return xaAsm(acc, label("rt_load_lisp_manifest"), xaRtProWith(7, 32), call("rt_read_cstr_file"), movMr(5, -40, 0), movRm(1, 0, 6), movMr(5, -80, 1), movRi(0, 0), movMr(5, -72, 0), label("rt_lm_loop"), movRm(1, 5, -72), movRm(2, 5, -80), cmpRr(1, 2), jcc("ae", "rt_lm_done"), movMr(5, -88, 1), movRm(8, 5, -40), leaRm(8, 8, 14), label("rt_lm_scan"), cmpRr(1, 2), jcc("ae", "rt_lm_eol"), movzxRx8(0, 8, 1), cmpRi(0, 10), jcc("e", "rt_lm_eol"), addRi(1, 1), jmp("rt_lm_scan"), label("rt_lm_eol"), movMr(5, -96, 1), cmpRr(1, 2), jcc("ae", "rt_lm_stpos"), addRi(1, 1), label("rt_lm_stpos"), movMr(5, -72, 1), movRm(9, 5, -88), movRm(10, 5, -96), label("rt_lm_tl"), cmpRr(9, 10), jcc("ae", "rt_lm_loop"), movzxRx8(0, 8, 9), cmpRi(0, 32), jcc("e", "rt_lm_tli"), cmpRi(0, 9), jcc("e", "rt_lm_tli"), cmpRi(0, 13), jcc("ne", "rt_lm_tr"), label("rt_lm_tli"), addRi(9, 1), jmp("rt_lm_tl"), label("rt_lm_tr"), cmpRr(10, 9), jcc("be", "rt_lm_loop"), movRr(11, 10), subRi(11, 1), movzxRx8(0, 8, 11), cmpRi(0, 32), jcc("e", "rt_lm_trd"), cmpRi(0, 9), jcc("e", "rt_lm_trd"), cmpRi(0, 13), jcc("ne", "rt_lm_chk"), label("rt_lm_trd"), subRi(10, 1), jmp("rt_lm_tr"), label("rt_lm_chk"), movzxRx8(0, 8, 9), cmpRi(0, 35), jcc("e", "rt_lm_loop"), movRm(7, 5, -40), movRr(6, 9), shlRi(6, 3), movRr(2, 10), shlRi(2, 3), call("rt_b_substring"), movMr(5, -64, 0), movRr(7, 0), call("rt_b_read_file"), movRr(7, 0), call("rt_parse_lisp"), movMr(5, -56, 0), label("rt_lm_floop"), movRm(0, 5, -56), movRr(1, 0), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_lm_loop"), movRm(7, 0, 7), movRm(2, 0, 15), movMr(5, -56, 2), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), jmp("rt_lm_floop"), label("rt_lm_done"), movRm(7, 5, -48), call("rt_b_reverse"), xaRtEpiOnto, xaRtEmitManifestReplPart2Onto)
}

// Emit rt_run_repl setup, init-closure invocation, 64 KiB/1 MiB buffer mmaps, and single-line or --turn-sep multi-line reading.
func xaRtEmitManifestReplPart2Onto(acc any) any {
	return xaAsm(acc, label("rt_run_repl"), xaRtProWith(9, 96), leaRip(7, "xa_exports_table"), movRrip(6, "rt_opt_repl_init"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rp_badfn"), movMr(5, -80, 0), leaRip(7, "xa_exports_table"), movRrip(6, "rt_opt_repl_step"), cmpRi(6, 0), jcc("e", "rt_rp_badfn"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rp_badfn"), movMr(5, -48, 0), movRrip(6, "rt_opt_repl_reply"), cmpRi(6, 0), jcc("e", "rt_rp_doinit"), leaRip(7, "xa_exports_table"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rp_badfn"), movMr(5, -56, 0), label("rt_rp_doinit"), movRm(7, 5, -80), movRi(6, 7), call("rt_apply_list"), movMr(5, -40, 0), movRi(0, 0), movMr(5, -88, 0), movMr(5, -96, 0), movMr(5, -128, 0), movMr(5, -144, 0), movMr(5, -152, 0), movRrip(7, "rt_opt_script_file"), cmpRi(7, 0), jcc("e", "rt_rp_mmaps"), movRi(0, 2), movRi(6, 0), movRi(2, 0), syscall(), cmpRi(0, 0), jcc("l", "rt_io_err"), movMr(5, -88, 0), label("rt_rp_mmaps"), movRi(0, 9), movRi(7, 0), movRi(6, 65536), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), movMr(5, -104, 0), movRi(0, 9), movRi(7, 0), movRi(6, 1048576), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), movMr(5, -112, 0), movRi(0, 9), movRi(7, 0), movRi(6, 65536), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), movMr(5, -136, 0), label("rt_rp_turn"), movRi(0, 0), movMr(5, -120, 0), movRrip(0, "rt_opt_turn_sep"), cmpRi(0, 0), jcc("e", "rt_rp_single"), label("rt_rp_seploop"), call("rt_repl_readline"), cmpRi(0, 0), jcc("ge", "rt_rp_chksep"), movRi(1, 1), movMr(5, -128, 1), movRm(1, 5, -120), cmpRi(1, 0), jcc("e", "rt_rp_cleanup"), jmp("rt_rp_proc"), label("rt_rp_chksep"), push(0), movRm(7, 5, -104), movRrip(6, "rt_opt_turn_sep"), call("rt_cstr_eq"), pop(1), cmpRi(0, 0), jcc("ne", "rt_rp_proc"), movRm(8, 5, -120), movRm(7, 5, -112), addRr(7, 8), cmpRi(8, 0), jcc("e", "rt_rp_cp"), cmpRi(8, 1048570), jcc("ae", "rt_rp_seploop"), movRi(2, 10), movMr8(7, 0, 2), addRi(7, 1), addRi(8, 1), label("rt_rp_cp"), movRr(2, 8), addRr(2, 1), cmpRi(2, 1048570), jcc("ae", "rt_rp_seploop"), movRm(6, 5, -104), repMovsb(), movMr(5, -120, 2), jmp("rt_rp_seploop"), label("rt_rp_single"), call("rt_repl_readline"), cmpRi(0, 0), jcc("l", "rt_rp_cleanup"), movMr(5, -120, 0), movRr(1, 0), movRm(7, 5, -112), movRm(6, 5, -104), repMovsb(), xaRtEmitManifestReplPart3Onto)
}

// Emit REPL whitespace trimming, quit/exit commands, step/reply dispatch, framed or raw turn emission, cleanup, and buffered rt_repl_getc/readline.
func xaRtEmitManifestReplPart3Onto(acc any) any {
	return xaAsm(acc, label("rt_rp_proc"), movRm(8, 5, -112), movRi(9, 0), movRm(10, 5, -120), label("rt_rp_tl"), cmpRr(9, 10), jcc("ae", "rt_rp_empty"), movzxRx8(0, 8, 9), cmpRi(0, 32), jcc("e", "rt_rp_tli"), cmpRi(0, 9), jcc("e", "rt_rp_tli"), cmpRi(0, 10), jcc("e", "rt_rp_tli"), cmpRi(0, 13), jcc("ne", "rt_rp_tr"), label("rt_rp_tli"), addRi(9, 1), jmp("rt_rp_tl"), label("rt_rp_tr"), cmpRr(10, 9), jcc("be", "rt_rp_empty"), movRr(11, 10), subRi(11, 1), movzxRx8(0, 8, 11), cmpRi(0, 32), jcc("e", "rt_rp_trd"), cmpRi(0, 9), jcc("e", "rt_rp_trd"), cmpRi(0, 10), jcc("e", "rt_rp_trd"), cmpRi(0, 13), jcc("ne", "rt_rp_nonempty"), label("rt_rp_trd"), subRi(10, 1), jmp("rt_rp_tr"), label("rt_rp_empty"), movRm(0, 5, -128), cmpRi(0, 0), jcc("ne", "rt_rp_cleanup"), jmp("rt_rp_turn"), label("rt_rp_nonempty"), subRr(10, 9), movMr(5, -160, 9), movMr(5, -168, 10), movRrip(0, "rt_opt_turn_sep"), cmpRi(0, 0), jcc("ne", "rt_rp_chkquit"), movzxRx8(0, 8, 9), cmpRi(0, 35), jcc("e", "rt_rp_turn"), label("rt_rp_chkquit"), cmpRi(10, 4), jcc("ne", "rt_rp_exec"), addRr(8, 9), movzxRm8(0, 8, 0), orRi(0, 32), movzxRm8(1, 8, 1), orRi(1, 32), movzxRm8(2, 8, 2), orRi(2, 32), movzxRm8(11, 8, 3), orRi(11, 32), cmpRi(2, 105), jcc("ne", "rt_rp_exec"), cmpRi(11, 116), jcc("ne", "rt_rp_exec"), cmpRi(0, 113), jcc("ne", "rt_rp_chkexit"), cmpRi(1, 117), jcc("e", "rt_rp_cleanup"), label("rt_rp_chkexit"), cmpRi(0, 101), jcc("ne", "rt_rp_exec"), cmpRi(1, 120), jcc("e", "rt_rp_cleanup"), label("rt_rp_exec"), movRm(7, 5, -112), movRm(9, 5, -160), addRr(7, 9), movRm(6, 5, -168), call("rt_str_from_buf"), movMr(5, -64, 0), movRm(7, 5, -40), movRi(6, 7), call("rt_b_cons"), movMr(5, -80, 0), movRm(7, 5, -64), movRm(6, 5, -80), call("rt_b_cons"), movMr(5, -80, 0), movRm(7, 5, -48), movRr(6, 0), call("rt_apply_list"), movMr(5, -40, 0), movRm(7, 5, -56), cmpRi(7, 7), jcc("e", "rt_rp_noreply"), movRm(7, 5, -40), movRi(6, 7), call("rt_b_cons"), movMr(5, -80, 0), movRm(7, 5, -56), movRr(6, 0), call("rt_apply_list"), movMr(5, -72, 0), jmp("rt_rp_fmt"), label("rt_rp_noreply"), movRm(0, 5, -40), movMr(5, -72, 0), label("rt_rp_fmt"), movRm(0, 5, -72), movRr(1, 0), andRi(1, 7), cmpRi(1, 2), jcc("e", "rt_rp_emit"), movRr(7, 0), call("rt_b_format_sexp"), movMr(5, -72, 0), label("rt_rp_emit"), movRm(0, 5, -96), addRi(0, 1), movMr(5, -96, 0), movRrip(1, "rt_opt_raw"), cmpRi(1, 0), jcc("ne", "rt_rp_emit_raw"), movRi(7, 1), leaRip(6, "rt_msg_turn_h1"), call("rt_write_cstr"), movRi(7, 1), movRm(6, 5, -96), movRi(2, 1), call("rt_write_u64"), movRi(7, 1), leaRip(6, "rt_msg_turn_h2"), call("rt_write_cstr"), movRm(8, 5, -72), movRm(2, 8, 6), leaRm(6, 8, 14), movRi(7, 1), call("rt_write_all"), movRi(7, 1), leaRip(6, "rt_msg_turn_e1"), call("rt_write_cstr"), movRi(7, 1), movRm(6, 5, -96), movRi(2, 1), call("rt_write_u64"), movRi(7, 1), leaRip(6, "rt_msg_turn_h2"), call("rt_write_cstr"), jmp("rt_rp_after"), label("rt_rp_emit_raw"), movRm(8, 5, -72), movRm(2, 8, 6), leaRm(6, 8, 14), movRi(7, 1), call("rt_write_all"), movRi(7, 1), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), label("rt_rp_after"), movRm(0, 5, -128), cmpRi(0, 0), jcc("e", "rt_rp_turn"), label("rt_rp_cleanup"), movRi(0, 11), movRm(7, 5, -104), movRi(6, 65536), syscall(), movRi(0, 11), movRm(7, 5, -112), movRi(6, 1048576), syscall(), movRi(0, 11), movRm(7, 5, -136), movRi(6, 65536), syscall(), movRm(7, 5, -88), cmpRi(7, 0), jcc("e", "rt_rp_exit"), movRi(0, 3), syscall(), label("rt_rp_exit"), xaRtEpiOnto, label("rt_rp_badfn"), leaRip(7, "rt_msg_bad_call"), jmp("rt_fatal"), label("rt_repl_getc"), movRm(1, 5, -144), movRm(2, 5, -152), cmpRr(1, 2), jcc("b", "rt_rgc_have"), movRm(7, 5, -88), movRm(6, 5, -136), movRi(2, 65536), movRi(0, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_rgc_eof"), movMr(5, -152, 0), movRi(1, 0), movMr(5, -144, 1), label("rt_rgc_have"), movRm(6, 5, -136), movzxRx8(0, 6, 1), addRi(1, 1), movMr(5, -144, 1), ret(), label("rt_rgc_eof"), movRi(0, -1), ret(), label("rt_repl_readline"), movRm(8, 5, -104), movRi(9, 0), movRi(10, 0), label("rt_rrl_loop"), call("rt_repl_getc"), cmpRi(0, 0), jcc("l", "rt_rrl_eof"), movRi(10, 1), cmpRi(0, 10), jcc("e", "rt_rrl_end"), cmpRi(9, 65534), jcc("ae", "rt_rrl_loop"), movXr8(8, 9, 0), addRi(9, 1), jmp("rt_rrl_loop"), label("rt_rrl_eof"), cmpRi(10, 0), jcc("ne", "rt_rrl_end"), movRi(0, -1), ret(), label("rt_rrl_end"), cmpRi(9, 0), jcc("le", "rt_rrl_nul"), movRr(1, 9), subRi(1, 1), movzxRx8(2, 8, 1), cmpRi(2, 13), jcc("ne", "rt_rrl_nul"), movRr(9, 1), label("rt_rrl_nul"), movRi(2, 0), movXr8(8, 9, 2), movRr(0, 9), ret())
}

// Unpack compiled JIT chunks into a 32 MiB arena and fail via rt_rc_jit_oom on unpack error.
func xaRtEmitUnpackJit32Onto(acc any) any {
	return xaAsm(acc, movRr(2, 7), addRi(2, 33554432), call("rt_unpack_chunks"), cmpRi(0, 0), jcc("ne", "rt_rc_jit_oom"))
}

// |name| symbol literal (token start only): same escapes as a string literal, ended by an unescaped bar;
// the unescaped bytes are interned exactly like (sym "name").
func xaRtPlBarDisp(acc any) any {
	buf := xaOp2("cmp-ri", 0, 124, acc)
	return xaOp2("jcc", "e", "rt_pl_bar", buf)
}

// Scan a |...| escaped symbol token in rt_parse_lisp until the closing unescaped '|', flagging any backslash escapes.
func xaRtEmitPlBarOnto(acc any) any {
	return xaAsm(acc, label("rt_pl_bar"), addRi(9, 1), movMr(5, -160, 9), movRi(11, 0), label("rt_pl_bsloop"), cmpRr(9, 10), jcc("ae", "rt_pl_err_ubar"), movzxRx8(0, 8, 9), cmpRi(0, 124), jcc("e", "rt_pl_bsend"), cmpRi(0, 92), jcc("ne", "rt_pl_bsinc"), movRi(11, 1), addRi(9, 2), jmp("rt_pl_bsloop"), label("rt_pl_bsinc"), addRi(9, 1), jmp("rt_pl_bsloop"), xaRtEmitPlBar2Onto)
}

// Fast-path slice an unescaped |...| symbol token via substring before interning.
func xaRtEmitPlBar2Onto(acc any) any {
	return xaAsm(acc, label("rt_pl_bsend"), movRr(2, 9), addRi(9, 1), movMr(5, -152, 9), cmpRi(11, 0), jcc("ne", "rt_pl_bsunesc"), movRm(7, 5, -40), movRm(6, 5, -160), shlRi(6, 3), shlRi(2, 3), call("rt_b_substring"), jmp("rt_pl_bsfin"), xaRtEmitPlBar3Onto)
}

// Allocate a string buffer for unescaping a |...| symbol token containing backslash sequences.
func xaRtEmitPlBar3Onto(acc any) any {
	return xaAsm(acc, label("rt_pl_bsunesc"), movRm(7, 5, -152), subRi(7, 1), movRm(6, 5, -160), subRr(7, 6), addRi(7, 24), andRi(7, -8), call("rt_alloc"), movRm(10, 5, -152), subRi(10, 1), movRm(9, 5, -160), movRr(2, 10), subRr(2, 9), addRi(2, 24), andRi(2, -8), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(8, 5, -40), leaRm(8, 8, 14), leaRm(7, 0, 16), movRi(1, 0), xaRtEmitPlBar4Onto)
}

// Decode \n/\t/\r/escaped bytes inside |...| symbol tokens, NUL-terminate, intern via string->symbol, and attach.
func xaRtEmitPlBar4Onto(acc any) any {
	__th_1 := acc
	__th_2 := xaOp1("label", "rt_pl_bsul", __th_1)
	__th_3 := xaOp2("cmp-rr", 9, 10, __th_2)
	__th_4 := xaOp2("jcc", "ae", "rt_pl_bsud", __th_3)
	__th_5 := xaOp3("movzx-rx8", 2, 8, 9, __th_4)
	__th_6 := xaOp2("add-ri", 9, 1, __th_5)
	__th_7 := xaOp2("cmp-ri", 2, 92, __th_6)
	__th_8 := xaOp2("jcc", "ne", "rt_pl_bsust", __th_7)
	__th_9 := xaOp3("movzx-rx8", 2, 8, 9, __th_8)
	__th_10 := xaOp2("add-ri", 9, 1, __th_9)
	__th_11 := xaOp2("cmp-ri", 2, 110, __th_10)
	__th_12 := xaOp2("jcc", "ne", "rt_pl_bsu1", __th_11)
	__th_13 := xaOp2("mov-ri", 2, 10, __th_12)
	__th_14 := xaOp1("jmp", "rt_pl_bsust", __th_13)
	__th_15 := xaOp1("label", "rt_pl_bsu1", __th_14)
	__th_16 := xaOp2("cmp-ri", 2, 116, __th_15)
	__th_17 := xaOp2("jcc", "ne", "rt_pl_bsu2", __th_16)
	__th_18 := xaOp2("mov-ri", 2, 9, __th_17)
	__th_19 := xaOp1("jmp", "rt_pl_bsust", __th_18)
	__th_20 := xaOp1("label", "rt_pl_bsu2", __th_19)
	__th_21 := xaOp2("cmp-ri", 2, 114, __th_20)
	__th_22 := xaOp2("jcc", "ne", "rt_pl_bsust", __th_21)
	__th_23 := xaOp2("mov-ri", 2, 13, __th_22)
	__th_24 := xaOp1("label", "rt_pl_bsust", __th_23)
	__th_25 := xaOp3("mov-xr8", 7, 1, 2, __th_24)
	__th_26 := xaOp2("add-ri", 1, 1, __th_25)
	__th_27 := xaOp1("jmp", "rt_pl_bsul", __th_26)
	__th_28 := xaOp1("label", "rt_pl_bsud", __th_27)
	__th_29 := xaOp3("mov-mr", 0, 8, 1, __th_28)
	__th_30 := xaOp2("mov-ri", 2, 0, __th_29)
	__th_31 := xaOp3("mov-xr8", 7, 1, 2, __th_30)
	__th_32 := xaOp2("add-ri", 0, 2, __th_31)
	__th_33 := xaOp3("mov-mr", 5, -88, 0, __th_32)
	__th_34 := xaOp1("label", "rt_pl_bsfin", __th_33)
	__th_35 := xaOp2("mov-rr", 7, 0, __th_34)
	__th_36 := xaOp1("call", "rt_b_string_to_symbol", __th_35)
	__th_37 := xaOp3("mov-mr", 5, -88, 0, __th_36)
	return xaOp1("jmp", "rt_pl_attach", __th_37)
}

// Define rt_parse_lisp_core entry validating that input source is a tag-2 string.
func xaRtEmitPlArgchkOnto(acc any) any {
	return xaAsm(acc, label("rt_parse_lisp_core"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"))
}

// Run generational write-barrier check (rt_vec_rem_chk) on a freshly constructed literal vector in rt_parse_lisp_val.
func xaRtEmitPlVremOnto(acc any) any {
	buf := xaAsm(acc, movRr(7, 0))
	return xaAsm(buf, call("rt_vec_rem_chk"))
}

// Emit rt_parse_lisp / rt_parse_lisp_val: iterative stack-machine S-expression reader handling whitespace, comments, quotes, lists, and #( vectors.
func xaRtEmitFastParserPart1Onto(acc any) any {
	return xaAsm(acc, label("rt_parse_lisp"), movRi(6, 0), jmp("rt_parse_lisp_core"), label("rt_parse_lisp_val"), movRi(6, 1), xaRtEmitPlArgchkOnto, xaRtProWith(15, 48), movMr(5, -40, 7), movMr(5, -136, 6), movRm(0, 7, 6), movMr(5, -144, 0), movRi(0, 0), movMr(5, -152, 0), movMr(5, -168, 0), leaRip(7, "rt_sym_quote_cstr"), movRi(6, 5), call("rt_intern_buf"), movMr(5, -64, 0), leaRip(7, "rt_sym_dot_cstr"), movRi(6, 1), call("rt_intern_buf"), movMr(5, -72, 0), leaRip(7, "rt_sym_veclit_cstr"), movRi(6, 12), call("rt_intern_buf"), movMr(5, -80, 0), leaRip(7, "rt_sym_qq_cstr"), movRi(6, 10), call("rt_intern_buf"), movMr(5, -104, 0), leaRip(7, "rt_sym_unq_cstr"), movRi(6, 7), call("rt_intern_buf"), movMr(5, -112, 0), leaRip(7, "rt_sym_unqs_cstr"), movRi(6, 16), call("rt_intern_buf"), movMr(5, -120, 0), movRm(8, 5, -40), leaRm(8, 8, 14), movRm(10, 5, -144), cmpRi(10, 2), jcc("b", "rt_pl_loop"), movzxRm8(0, 8, 0), cmpRi(0, 35), jcc("ne", "rt_pl_loop"), movzxRm8(0, 8, 1), cmpRi(0, 33), jcc("ne", "rt_pl_loop"), movRi(9, 2), label("rt_pl_shebang"), cmpRr(9, 10), jcc("ae", "rt_pl_shebang_done"), movzxRx8(0, 8, 9), addRi(9, 1), cmpRi(0, 10), jcc("ne", "rt_pl_shebang"), label("rt_pl_shebang_done"), movMr(5, -152, 9), label("rt_pl_loop"), call("rt_sandbox_tick"), movRm(8, 5, -40), leaRm(8, 8, 14), movRm(9, 5, -152), movRm(10, 5, -144), label("rt_pl_ws"), cmpRr(9, 10), jcc("ae", "rt_pl_eof"), movzxRx8(0, 8, 9), cmpRi(0, 32), jcc("e", "rt_pl_ws_inc"), cmpRi(0, 9), jcc("e", "rt_pl_ws_inc"), cmpRi(0, 10), jcc("e", "rt_pl_ws_inc"), cmpRi(0, 13), jcc("e", "rt_pl_ws_inc"), cmpRi(0, 59), jcc("e", "rt_pl_cmt"), cmpRi(0, 39), jcc("e", "rt_pl_quote"), cmpRi(0, 96), jcc("e", "rt_pl_qq"), cmpRi(0, 44), jcc("e", "rt_pl_unq"), cmpRi(0, 40), jcc("e", "rt_pl_lparen"), cmpRi(0, 41), jcc("e", "rt_pl_rparen"), cmpRi(0, 34), jcc("e", "rt_pl_dquote"), xaRtPlBarDisp, cmpRi(0, 35), jcc("ne", "rt_pl_atom_go"), movRr(11, 9), addRi(11, 1), cmpRr(11, 10), jcc("ae", "rt_pl_atom_go"), movzxRx8(2, 8, 11), cmpRi(2, 40), jcc("ne", "rt_pl_atom_go"), addRi(9, 2), movMr(5, -152, 9), movRi(11, 2), jmp("rt_pl_open"), label("rt_pl_ws_inc"), addRi(9, 1), jmp("rt_pl_ws"), label("rt_pl_cmt"), addRi(9, 1), cmpRr(9, 10), jcc("ae", "rt_pl_eof"), movzxRx8(0, 8, 9), cmpRi(0, 10), jcc("ne", "rt_pl_cmt"), addRi(9, 1), jmp("rt_pl_ws"), label("rt_pl_quote"), addRi(9, 1), movMr(5, -152, 9), movRm(7, 5, -64), jmp("rt_pl_push_pfx"), label("rt_pl_qq"), addRi(9, 1), movMr(5, -152, 9), movRm(7, 5, -104), jmp("rt_pl_push_pfx"), label("rt_pl_unq"), addRi(9, 1), cmpRr(9, 10), jcc("ae", "rt_pl_unq_plain"), movzxRx8(2, 8, 9), cmpRi(2, 64), jcc("ne", "rt_pl_unq_plain"), addRi(9, 1), movMr(5, -152, 9), movRm(7, 5, -120), jmp("rt_pl_push_pfx"), label("rt_pl_unq_plain"), movMr(5, -152, 9), movRm(7, 5, -112), label("rt_pl_push_pfx"), movRm(6, 5, -128), call("rt_b_cons"), movMr(5, -128, 0), jmp("rt_pl_loop"), label("rt_pl_lparen"), addRi(9, 1), movMr(5, -152, 9), movRi(11, 1), label("rt_pl_open"), movMr(5, -160, 11), movRm(7, 5, -168), shlRi(7, 3), movRm(6, 5, -128), call("rt_b_cons"), movRr(6, 0), movRm(7, 5, -56), call("rt_b_cons"), movRr(7, 0), movRm(6, 5, -48), call("rt_b_cons"), movMr(5, -48, 0), movRi(0, 7), movMr(5, -56, 0), movMr(5, -128, 0), movRm(11, 5, -160), movMr(5, -168, 11), jmp("rt_pl_loop"), xaRtEmitFastParserPart2Onto)
}

// Emit closing ')' (dotted pairs, vector literals), string literals with unescaping, atoms (t, nil, fixnum/BigInt, symbols), and quote-prefix attachment.
func xaRtEmitFastParserPart2Onto(acc any) any {
	return xaAsm(acc, label("rt_pl_rparen"), addRi(9, 1), movMr(5, -152, 9), movRm(0, 5, -48), cmpRi(0, 7), jcc("e", "rt_pl_err_unexp"), movRm(0, 5, -128), cmpRi(0, 7), jcc("ne", "rt_pl_err_dang"), movRm(0, 5, -168), andRi(0, 3), cmpRi(0, 2), jcc("e", "rt_pl_clvec"), movRm(0, 5, -168), testRi(0, 8), jcc("e", "rt_pl_clrev"), movRm(8, 5, -56), movRr(1, 8), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_pl_clrev"), movRm(9, 8, 15), movRr(1, 9), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_pl_clrev"), movRm(10, 9, 15), movRr(1, 10), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_pl_clrev"), movRm(11, 9, 7), movRm(2, 5, -72), cmpRr(11, 2), jcc("ne", "rt_pl_clrev"), movRm(0, 8, 7), movMr(5, -88, 0), movMr(5, -96, 10), label("rt_pl_dotl"), movRm(8, 5, -96), movRr(1, 8), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_pl_popfr"), movRm(7, 8, 7), movRm(2, 8, 15), movMr(5, -96, 2), movRm(6, 5, -88), call("rt_b_cons"), movMr(5, -88, 0), jmp("rt_pl_dotl"), label("rt_pl_clrev"), movRm(7, 5, -56), call("rt_b_reverse"), movMr(5, -88, 0), jmp("rt_pl_popfr"), label("rt_pl_clvec"), movRm(0, 5, -168), testRi(0, 8), jcc("ne", "rt_pl_vdoterr"), movRm(0, 5, -136), cmpRi(0, 0), jcc("ne", "rt_pl_mkvec"), movRm(7, 5, -56), call("rt_b_reverse"), movRr(6, 0), movRm(7, 5, -80), call("rt_b_cons"), movMr(5, -88, 0), jmp("rt_pl_popfr"), label("rt_pl_mkvec"), movRm(8, 5, -56), movRi(9, 0), label("rt_pl_vcnt"), movRr(1, 8), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_pl_valloc"), addRi(9, 1), movRm(8, 8, 15), jmp("rt_pl_vcnt"), label("rt_pl_valloc"), movMr(5, -160, 9), movRr(7, 9), shlRi(7, 3), addRi(7, 16), call("rt_alloc"), movRm(9, 5, -160), movRr(2, 9), shlRi(2, 3), addRi(2, 16), shlRi(2, 8), orRi(2, 104), movMr(0, 0, 2), movMr(0, 8, 9), movRm(8, 5, -56), leaRm(10, 0, 16), label("rt_pl_vfill"), cmpRi(9, 0), jcc("le", "rt_pl_vdone"), subRi(9, 1), movRm(11, 8, 7), movXr64(10, 9, 11), movRm(8, 8, 15), jmp("rt_pl_vfill"), label("rt_pl_vdone"), xaRtEmitPlVremOnto, movMr(5, -88, 0), label("rt_pl_popfr"), movRm(8, 5, -48), movRm(9, 8, 15), movMr(5, -48, 9), movRm(9, 8, 7), movRm(10, 9, 7), movMr(5, -56, 10), movRm(10, 9, 15), movRm(11, 10, 7), sarRi(11, 3), movMr(5, -168, 11), movRm(11, 10, 15), movMr(5, -128, 11), jmp("rt_pl_attach"), label("rt_pl_dquote"), addRi(9, 1), movMr(5, -160, 9), movRi(11, 0), label("rt_pl_sloop"), cmpRr(9, 10), jcc("ae", "rt_pl_err_ustr"), movzxRx8(0, 8, 9), cmpRi(0, 34), jcc("e", "rt_pl_send"), cmpRi(0, 92), jcc("ne", "rt_pl_sinc"), movRi(11, 1), addRi(9, 2), jmp("rt_pl_sloop"), label("rt_pl_sinc"), addRi(9, 1), jmp("rt_pl_sloop"), label("rt_pl_send"), movRr(2, 9), addRi(9, 1), movMr(5, -152, 9), cmpRi(11, 0), jcc("ne", "rt_pl_sunesc"), movRm(7, 5, -40), movRm(6, 5, -160), shlRi(6, 3), shlRi(2, 3), call("rt_b_substring"), movMr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_sunesc"), movRm(7, 5, -152), subRi(7, 1), movRm(6, 5, -160), subRr(7, 6), addRi(7, 24), andRi(7, -8), call("rt_alloc"), movRm(10, 5, -152), subRi(10, 1), movRm(9, 5, -160), movRr(2, 10), subRr(2, 9), addRi(2, 24), andRi(2, -8), shlRi(2, 8), orRi(2, 16), movMr(0, 0, 2), movRm(8, 5, -40), leaRm(8, 8, 14), leaRm(7, 0, 16), movRi(1, 0), label("rt_pl_sul"), cmpRr(9, 10), jcc("ae", "rt_pl_sud"), movzxRx8(2, 8, 9), addRi(9, 1), cmpRi(2, 92), jcc("ne", "rt_pl_sust"), movzxRx8(2, 8, 9), addRi(9, 1), cmpRi(2, 110), jcc("ne", "rt_pl_su1"), movRi(2, 10), jmp("rt_pl_sust"), label("rt_pl_su1"), cmpRi(2, 116), jcc("ne", "rt_pl_su2"), movRi(2, 9), jmp("rt_pl_sust"), label("rt_pl_su2"), cmpRi(2, 114), jcc("ne", "rt_pl_sust"), movRi(2, 13), label("rt_pl_sust"), movXr8(7, 1, 2), addRi(1, 1), jmp("rt_pl_sul"), label("rt_pl_sud"), movMr(0, 8, 1), movRi(2, 0), movXr8(7, 1, 2), addRi(0, 2), movMr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_atom_go"), movMr(5, -160, 9), label("rt_pl_aloop"), cmpRr(9, 10), jcc("ae", "rt_pl_aend"), movzxRx8(0, 8, 9), cmpRi(0, 32), jcc("e", "rt_pl_aend"), cmpRi(0, 9), jcc("e", "rt_pl_aend"), cmpRi(0, 10), jcc("e", "rt_pl_aend"), cmpRi(0, 13), jcc("e", "rt_pl_aend"), cmpRi(0, 40), jcc("e", "rt_pl_aend"), cmpRi(0, 41), jcc("e", "rt_pl_aend"), cmpRi(0, 59), jcc("e", "rt_pl_aend"), cmpRi(0, 34), jcc("e", "rt_pl_aend"), cmpRi(0, 39), jcc("e", "rt_pl_aend"), cmpRi(0, 44), jcc("e", "rt_pl_aend"), cmpRi(0, 96), jcc("e", "rt_pl_aend"), addRi(9, 1), jmp("rt_pl_aloop"), label("rt_pl_aend"), movMr(5, -152, 9), movRm(11, 5, -160), movRr(6, 9), subRr(6, 11), movRr(7, 8), addRr(7, 11), cmpRi(6, 1), jcc("ne", "rt_pl_chknil"), movzxRm8(0, 7, 0), orRi(0, 32), cmpRi(0, 116), jcc("ne", "rt_pl_chknum"), movRrip(0, "rt_val_t"), movMr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_chknil"), cmpRi(6, 3), jcc("ne", "rt_pl_chknum"), movzxRm8(0, 7, 0), orRi(0, 32), cmpRi(0, 110), jcc("ne", "rt_pl_chknum"), movzxRm8(0, 7, 1), orRi(0, 32), cmpRi(0, 105), jcc("ne", "rt_pl_chknum"), movzxRm8(0, 7, 2), orRi(0, 32), cmpRi(0, 108), jcc("ne", "rt_pl_chknum"), movRi(0, 7), movMr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_chknum"), movRi(1, 0), movRi(11, 0), movzxRm8(2, 7, 0), cmpRi(2, 45), jcc("ne", "rt_pl_nloop0"), cmpRi(6, 1), jcc("le", "rt_pl_sym"), movRi(11, 1), movRi(1, 1), label("rt_pl_nloop0"), movRi(0, 0), movRi(10, 10), label("rt_pl_nloop"), cmpRr(1, 6), jcc("ae", "rt_pl_ndone"), movzxRx8(2, 7, 1), subRi(2, 48), cmpRi(2, 9), jcc("a", "rt_pl_fchk"), imulRr(0, 10), addRr(0, 2), addRi(1, 1), jmp("rt_pl_nloop"), label("rt_pl_ndone"), cmpRi(6, 18), jcc("a", "rt_pl_nbig"), cmpRi(11, 0), jcc("e", "rt_pl_ntag"), negR(0), label("rt_pl_ntag"), shlRi(0, 3), movMr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_nbig"), movRm(7, 5, -40), movRm(6, 5, -160), shlRi(6, 3), movRm(2, 5, -152), shlRi(2, 3), call("rt_b_substring"), movRr(7, 0), call("rt_b_string_to_number"), movMr(5, -88, 0), jmp("rt_pl_attach"), label("rt_pl_sym"), xaRtPlDotmark, call("rt_intern_buf"), movMr(5, -88, 0), label("rt_pl_attach"), movRm(1, 5, -128), cmpRi(1, 7), jcc("e", "rt_pl_atpush"), movRm(0, 5, -168), andRi(0, -33), movMr(5, -168, 0), movRm(7, 1, 7), movRm(2, 1, 15), movMr(5, -128, 2), movMr(5, -96, 7), movRm(7, 5, -88), movRi(6, 7), call("rt_b_cons"), movRr(6, 0), movRm(7, 5, -96), call("rt_b_cons"), movMr(5, -88, 0), movRi(0, 7), movMr(5, -96, 0), jmp("rt_pl_attach"), label("rt_pl_atpush"), xaRtPlFlagupd, movRm(7, 5, -88), movRm(6, 5, -56), call("rt_b_cons"), movMr(5, -56, 0), jmp("rt_pl_loop"), xaRtEmitPlBarOnto, label("rt_pl_eof"), movRm(0, 5, -48), cmpRi(0, 7), jcc("ne", "rt_pl_err_uncl"), movRm(0, 5, -128), cmpRi(0, 7), jcc("ne", "rt_pl_err_uncl"), movRm(7, 5, -56), call("rt_b_reverse"), xaRtEpiOnto, xaRtPlErrmsgs, label("rt_pl_vdoterr"), leaRip(7, "rt_msg_parse_vdot"), jmp("rt_fatal"), label("rt_pl_err"), leaRip(7, "rt_msg_parse_err"), jmp("rt_fatal"), xaRtEmitPlFchkOnto)
}

// f64 literal tokens: reached when the integer scan of an atom hits a non-digit. rdi = token ptr, rsi = token length.
// Grammar [+-]? D+ ( "." D+ )? ( [eE] [+-]? D+ )? with a fraction or an exponent; a match becomes (f64 "<token>")
// through rt_b_f64 (correctly rounded), anything else is interned as a symbol exactly as before.
// Scan zero or more contiguous ASCII decimal digits in the native reader's f64 literal recognizer.
func xaRtEmitPlFdigOnto(acc any, tag any) any {
	lp := alCat("rt_pl_fdl", tag)
	en := alCat("rt_pl_fde", tag)
	return xaAsm(acc, label(lp), cmpRr(1, 6), jcc("ae", en), movzxRx8(2, 7, 1), subRi(2, 48), cmpRi(2, 9), jcc("a", en), addRi(1, 1), jmp(lp), label(en))
}

// Validate the [+-]? D+ ('.' D+)? prefix of an f64 literal token in rt_parse_lisp before checking optional exponent.
func xaRtEmitPlFchkOnto(acc any) any {
	buf := xaAsm(acc, label("rt_pl_fchk"), movRi(1, 0), movRi(0, 0), movzxRm8(2, 7, 0), cmpRi(2, 45), jcc("e", "rt_pl_fsg"), cmpRi(2, 43), jcc("ne", "rt_pl_fi"), label("rt_pl_fsg"), addRi(1, 1), label("rt_pl_fi"), movRr(11, 1))
	buf_2 := xaRtEmitPlFdigOnto(buf, "a")
	buf_3 := xaAsm(buf_2, cmpRr(1, 11), jcc("e", "rt_pl_sym"), cmpRr(1, 6), jcc("ae", "rt_pl_fe"), movzxRx8(2, 7, 1), cmpRi(2, 46), jcc("ne", "rt_pl_fe"), addRi(1, 1), movRr(11, 1))
	buf_4 := xaRtEmitPlFdigOnto(buf_3, "b")
	return xaAsm(buf_4, cmpRr(1, 11), jcc("e", "rt_pl_sym"), movRi(0, 1), xaRtEmitPlFchkExpOnto)
}

// Validate the optional [eE][+-]? D+ exponent suffix of an f64 literal token, falling back to symbol interning on mismatch.
func xaRtEmitPlFchkExpOnto(acc any) any {
	buf := xaAsm(acc, label("rt_pl_fe"), cmpRr(1, 6), jcc("ae", "rt_pl_fdone"), movzxRx8(2, 7, 1), orRi(2, 32), cmpRi(2, 101), jcc("ne", "rt_pl_sym"), addRi(1, 1), cmpRr(1, 6), jcc("ae", "rt_pl_sym"), movzxRx8(2, 7, 1), cmpRi(2, 45), jcc("e", "rt_pl_fesg"), cmpRi(2, 43), jcc("ne", "rt_pl_fed"), label("rt_pl_fesg"), addRi(1, 1), label("rt_pl_fed"), movRr(11, 1))
	buf_2 := xaRtEmitPlFdigOnto(buf, "c")
	return xaAsm(buf_2, cmpRr(1, 11), jcc("e", "rt_pl_sym"), cmpRr(1, 6), jcc("ne", "rt_pl_sym"), movRi(0, 1), xaRtEmitPlFchkFinOnto)
}

// Convert a matched f64 literal token substring to a boxed f64 via rt_b_f64 and attach it to the active parser frame.
func xaRtEmitPlFchkFinOnto(acc any) any {
	return xaAsm(acc, label("rt_pl_fdone"), cmpRi(0, 0), jcc("e", "rt_pl_sym"), movRm(7, 5, -40), movRm(6, 5, -160), shlRi(6, 3), movRm(2, 5, -152), shlRi(2, 3), call("rt_b_substring"), movRr(7, 0), call("rt_b_f64"), movMr(5, -88, 0), jmp("rt_pl_attach"))
}

// Clear multi-value return count (TLS[216]) and extra-value GC root slots (TLS[232..256]) across sandbox/JIT boundaries.
func xaRtEmitSbClearMvOnto(acc any) any {
	return xaAsm(acc, movRi(8, 0), movGsr(216, 8), movRi(8, 7), movGsr(232, 8), movGsr(240, 8), movGsr(248, 8), movGsr(256, 8))
}

// Evacuate any actor selective-receive stash (TLS[65480]) pointing into an expiring 32 MiB JIT arena before unmapping it.
func xaRtEmitJitcEvacStashOnto(acc any) any {
	return xaAsm(acc, movRgs(7, 65480), cmpRi(7, 7), jcc("e", "rt_jc_st_ok"), movRm(6, 5, -88), movRr(2, 6), addRi(2, 33554432), xaRtEmitJevCallResetOnto, movGsr(65480, 0), label("rt_jc_st_ok"))
}

// Charge evacuation byte budget via rt_jev_charge_r11 before allocating a heap copy during JIT/sandbox result evacuation.
func xaRtEmitJevAllocRdiOnto(acc any) any {
	return xaAsm(acc, movRr(11, 7), call("rt_jev_charge_r11"), call("rt_alloc"))
}

// Charge 24 bytes against the evacuation memory budget before consing a copied pair.
func xaRtEmitJevConsChargeOnto(acc any) any {
	return xaAsm(acc, movRi(11, 24), call("rt_jev_charge_r11"), call("rt_b_cons"))
}

// Charge aligned string object bytes against the evacuation memory budget before copying a JIT-arena string.
func xaRtEmitJevStrChargeOnto(acc any) any {
	return xaAsm(acc, movRr(11, 6), addRi(11, 24), andRi(11, -8), call("rt_jev_charge_r11"))
}

// Emit rt_jev_charge_r11: enforce the sandbox evacuation byte cap in TLS[65528] so hostile return DAGs cannot amplify memory.
func xaRtEmitJevChargeFnOnto(acc any) any {
	return xaAsm(acc, label("rt_jev_charge_r11"), movRgs(0, 65528), cmpRi(0, 0), jcc("e", "rt_jev_chg_ok"), cmpRr(11, 0), jcc("ae", "rt_jev_err"), subRr(0, 11), movGsr(65528, 0), label("rt_jev_chg_ok"), ret(), label("rt_jev_err"), jmp("rt_sandbox_mem_err"))
}

// Emit rt_jev_memo_end: reset evacuation depth, unmap the open-addressed memo hash table (TLS[69632]), and clear its GC-rooted vector.
func xaRtEmitJevMemoEndOnto(acc any) any {
	return xaAsm(acc, label("rt_jev_memo_end"), push(8), movRi(8, 0), movGsr(448, 8), movRgs(8, 69632), cmpRi(8, 0), jcc("ne", "rt_jev_me_free"), pop(8), ret(), label("rt_jev_me_free"), push(0), push(1), push(2), push(6), push(7), push(9), push(10), push(11), movRr(7, 8), movRgs(6, 69640), movRi(0, 0), movGsr(69632, 0), movGsr(69640, 0), movRi(1, 7), movGsr(69648, 1), cmpRi(6, 0), jcc("be", "rt_jev_me_pop"), movRi(0, 11), syscall(), label("rt_jev_me_pop"), pop(11), pop(10), pop(9), pop(7), pop(6), pop(2), pop(1), pop(0), pop(8), ret())
}

// Emit rt_jev_memo_sync: rebuild evacuation memo hash keys from the GC-rooted key/val vector whenever minor+major GC count advances.
func xaRtEmitJevMemoSyncOnto(acc any) any {
	return xaAsm(acc, label("rt_jev_memo_sync"), movRgs(0, 152), movRgs(1, 160), addRr(0, 1), movRm(2, 7, 32), cmpRr(0, 2), jcc("e", "rt_jev_ms_ret"), movRr(11, 0), movRm(1, 7, 0), shlRi(1, 1), leaRm(8, 7, 48), movRi(9, 0), movRi(10, 0), label("rt_jev_ms_zloop"), cmpRr(9, 1), jcc("ae", "rt_jev_ms_zdone"), movXr64(8, 9, 10), addRi(9, 1), jmp("rt_jev_ms_zloop"), label("rt_jev_ms_zdone"), movRm(0, 7, 16), cmpRi(0, 0), jcc("be", "rt_jev_ms_setep"), movRgs(6, 69648), leaRm(6, 6, 11), movRm(10, 7, 0), subRi(10, 1), movRi(9, 0), label("rt_jev_ms_iloop"), movRm(0, 7, 16), cmpRr(9, 0), jcc("ae", "rt_jev_ms_setep"), movRr(2, 9), shlRi(2, 1), movRx64(2, 6, 2), movRr(0, 2), shrRi(0, 3), movRr(1, 0), shrRi(1, 30), xorRr(0, 1), movRi(1, alBigInt("11400714819323198485")), imulRr(0, 1), andRr(0, 10), label("rt_jev_ms_probe"), movRr(1, 0), shlRi(1, 1), movRx64(1, 8, 1), cmpRi(1, 0), jcc("e", "rt_jev_ms_ins"), addRi(0, 1), andRr(0, 10), jmp("rt_jev_ms_probe"), label("rt_jev_ms_ins"), shlRi(0, 1), movXr64(8, 0, 2), addRi(0, 1), movRr(1, 9), addRi(1, 1), movXr64(8, 0, 1), addRi(9, 1), jmp("rt_jev_ms_iloop"), label("rt_jev_ms_setep"), movMr(7, 32, 11), label("rt_jev_ms_ret"), ret())
}

// Emit rt_jev_memo_get: look up a source pointer in the GC-epoch-synced evacuation memo table to preserve sharing and break cycles.
func xaRtEmitJevMemoGetOnto(acc any) any {
	return xaAsm(acc, label("rt_jev_memo_get"), movRgs(8, 69632), cmpRi(8, 0), jcc("ne", "rt_jev_mg_has"), movRi(0, 7), movRi(2, 0), ret(), label("rt_jev_mg_has"), movRgs(0, 152), movRgs(1, 160), addRr(0, 1), movRm(2, 8, 32), cmpRr(0, 2), jcc("e", "rt_jev_mg_sync"), push(7), movRr(7, 8), call("rt_jev_memo_sync"), pop(7), movRgs(8, 69632), label("rt_jev_mg_sync"), movRm(10, 8, 0), subRi(10, 1), leaRm(8, 8, 48), movRr(0, 7), shrRi(0, 3), movRr(1, 0), shrRi(1, 30), xorRr(0, 1), movRi(1, alBigInt("11400714819323198485")), imulRr(0, 1), andRr(0, 10), label("rt_jev_mg_probe"), movRr(1, 0), shlRi(1, 1), movRx64(9, 8, 1), cmpRi(9, 0), jcc("e", "rt_jev_mg_miss"), cmpRr(9, 7), jcc("e", "rt_jev_mg_hit"), addRi(0, 1), andRr(0, 10), jmp("rt_jev_mg_probe"), label("rt_jev_mg_hit"), addRi(1, 1), movRx64(0, 8, 1), subRi(0, 1), shlRi(0, 1), addRi(0, 1), movRgs(9, 69648), leaRm(9, 9, 11), movRx64(0, 9, 0), movRi(2, 1), ret(), label("rt_jev_mg_miss"), movRi(0, 7), movRi(2, 0), ret())
}

// Grow the evacuation memo's GC-rooted pair vector and double/rehash the mmap'd hash table when load reaches 50%.
func xaRtEmitJevMemoPutGrowOnto(acc any) any {
	return xaAsm(acc, movRgs(8, 69632), movRm(9, 8, 16), movRm(10, 8, 24), cmpRr(9, 10), jcc("b", "rt_jev_mp_vvok"), shlRi(10, 1), movMr(5, -56, 10), movRr(7, 10), shlRi(7, 4), addRi(7, 16), movMr(5, -64, 7), call("rt_alloc"), movRm(1, 5, -56), shlRi(1, 1), movRm(2, 5, -64), shlRi(2, 8), orRi(2, 104), movMr(0, 0, 2), movMr(0, 8, 1), movRi(8, 0), movRi(9, 7), leaRm(10, 0, 16), label("rt_jev_mp_zg"), cmpRr(8, 1), jcc("ae", "rt_jev_mp_zdg"), movXr64(10, 8, 9), addRi(8, 1), jmp("rt_jev_mp_zg"), label("rt_jev_mp_zdg"), movMr(5, -64, 0), movRgs(8, 69632), movRm(9, 8, 16), shlRi(9, 1), movMr(5, -80, 9), movRi(8, 0), movMr(5, -72, 8), label("rt_jev_mp_cp"), movRm(8, 5, -72), movRm(9, 5, -80), cmpRr(8, 9), jcc("ae", "rt_jev_mp_cpd"), movRgs(10, 69648), leaRm(10, 10, 11), movRx64(6, 10, 8), movRm(11, 5, -64), leaRm(11, 11, 16), movRr(1, 8), shlRi(1, 3), addRr(11, 1), movRr(7, 11), call("rt_rem_slot"), movRm(8, 5, -72), addRi(8, 1), movMr(5, -72, 8), jmp("rt_jev_mp_cp"), label("rt_jev_mp_cpd"), movRm(0, 5, -64), addRi(0, 5), movGsr(69648, 0), movRgs(8, 69632), movRm(9, 5, -56), movMr(8, 24, 9), label("rt_jev_mp_vvok"), movRgs(7, 69632), call("rt_jev_memo_sync"), movRgs(8, 69632), movRm(9, 8, 0), movRm(10, 8, 8), shlRi(10, 1), cmpRr(10, 9), jcc("b", "rt_jev_mp_htok"), shlRi(9, 1), movMr(5, -56, 9), movRgs(6, 69640), movMr(5, -64, 6), shlRi(6, 1), movMr(5, -72, 6), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, -4096), jcc("a", "rt_gc_oom"), movRr(6, 0), movRgs(7, 69632), movRm(1, 5, -56), movMr(6, 0, 1), movRm(2, 7, 8), movMr(6, 8, 2), movRm(2, 7, 16), movMr(6, 16, 2), movRm(2, 7, 24), movMr(6, 24, 2), movRm(2, 7, 32), movMr(6, 32, 2), movRi(2, 0), movMr(6, 40, 2), leaRm(8, 7, 48), leaRm(9, 6, 48), movRr(10, 1), subRi(10, 1), movRi(11, 0), label("rt_jev_mp_rh"), movRm(0, 7, 0), cmpRr(11, 0), jcc("ae", "rt_jev_mp_rhd"), movRr(2, 11), shlRi(2, 1), movRx64(2, 8, 2), cmpRi(2, 0), jcc("e", "rt_jev_mp_rhn"), movRr(0, 2), shrRi(0, 3), movRr(1, 0), shrRi(1, 30), xorRr(0, 1), movRi(1, alBigInt("11400714819323198485")), imulRr(0, 1), andRr(0, 10), label("rt_jev_mp_rhp"), movRr(1, 0), shlRi(1, 1), movRx64(1, 9, 1), cmpRi(1, 0), jcc("e", "rt_jev_mp_rhi"), addRi(0, 1), andRr(0, 10), jmp("rt_jev_mp_rhp"), label("rt_jev_mp_rhi"), shlRi(0, 1), movXr64(9, 0, 2), movRr(1, 11), shlRi(1, 1), addRi(1, 1), movRx64(1, 8, 1), addRi(0, 1), movXr64(9, 0, 1), label("rt_jev_mp_rhn"), addRi(11, 1), jmp("rt_jev_mp_rh"), label("rt_jev_mp_rhd"), push(6), movRm(6, 5, -64), movRi(0, 11), syscall(), pop(6), movGsr(69632, 6), movRm(1, 5, -72), movGsr(69640, 1))
}

// Emit rt_jev_memo_put: lazily allocate and update the GC-safe evacuation memo table (4 KiB mmap + rooted value vector).
func xaRtEmitJevMemoPutOnto(acc any) any {
	return xaAsm(acc, label("rt_jev_memo_put"), xaRtProWith(5, 32), movMr(5, -40, 7), movMr(5, -48, 6), movRgs(8, 69632), cmpRi(8, 0), jcc("ne", "rt_jev_mp_have_ht"), movRi(0, 9), movRi(7, 0), movRi(6, 4096), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, -4096), jcc("a", "rt_gc_oom"), movRi(1, 128), movMr(0, 0, 1), movRi(1, 0), movMr(0, 8, 1), movMr(0, 16, 1), movRi(1, 64), movMr(0, 24, 1), movRgs(1, 152), movRgs(2, 160), addRr(1, 2), movMr(0, 32, 1), movRi(1, 0), movMr(0, 40, 1), movGsr(69632, 0), movRi(1, 4096), movGsr(69640, 1), movRi(7, 1040), call("rt_alloc"), movRi(2, 266344), movMr(0, 0, 2), movRi(1, 128), movMr(0, 8, 1), movRi(8, 0), movRi(9, 7), leaRm(10, 0, 16), label("rt_jev_mp_z0"), cmpRr(8, 1), jcc("ae", "rt_jev_mp_zd0"), movXr64(10, 8, 9), addRi(8, 1), jmp("rt_jev_mp_z0"), label("rt_jev_mp_zd0"), addRi(0, 5), movGsr(69648, 0), label("rt_jev_mp_have_ht"), xaRtEmitJevMemoPutGrowOnto, label("rt_jev_mp_htok"), movRm(7, 5, -40), movRgs(8, 69632), movRm(10, 8, 0), subRi(10, 1), leaRm(9, 8, 48), movRr(0, 7), shrRi(0, 3), movRr(1, 0), shrRi(1, 30), xorRr(0, 1), movRi(1, alBigInt("11400714819323198485")), imulRr(0, 1), andRr(0, 10), label("rt_jev_mp_pr"), movRr(1, 0), shlRi(1, 1), movRx64(2, 9, 1), cmpRi(2, 0), jcc("e", "rt_jev_mp_ins"), cmpRr(2, 7), jcc("e", "rt_jev_mp_upd"), addRi(0, 1), andRr(0, 10), jmp("rt_jev_mp_pr"), label("rt_jev_mp_upd"), addRi(1, 1), movRx64(0, 9, 1), subRi(0, 1), shlRi(0, 1), addRi(0, 1), shlRi(0, 3), movRgs(8, 69648), leaRm(8, 8, 11), addRr(8, 0), movRr(7, 8), movRm(6, 5, -48), call("rt_rem_slot"), xaRtEpiOnto, label("rt_jev_mp_ins"), movMr(5, -72, 0), movRm(9, 8, 16), movMr(5, -80, 9), movRgs(10, 69648), leaRm(10, 10, 11), shlRi(9, 4), addRr(10, 9), movRr(7, 10), movRm(6, 5, -40), call("rt_rem_slot"), movRgs(10, 69648), leaRm(10, 10, 19), movRm(9, 5, -80), shlRi(9, 4), addRr(10, 9), movRr(7, 10), movRm(6, 5, -48), call("rt_rem_slot"), movRgs(8, 69632), leaRm(9, 8, 48), movRm(0, 5, -72), shlRi(0, 1), movRm(7, 5, -40), movXr64(9, 0, 7), addRi(0, 1), movRm(1, 5, -80), addRi(1, 1), movXr64(9, 0, 1), movMr(8, 16, 1), movRm(2, 8, 8), addRi(2, 1), movMr(8, 8, 2), xaRtEpiOnto)
}

// Assemble the GC-aware open-addressed memo table used by rt_jit_evacuate_val to evacuate DAGs and cycles safely.
func xaRtEmitJevMemoOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtEmitJevMemoEndOnto(__th_1)
	__th_3 := xaRtEmitJevMemoSyncOnto(__th_2)
	__th_4 := xaRtEmitJevMemoGetOnto(__th_3)
	return xaRtEmitJevMemoPutOnto(__th_4)
}

// Emit evacuation recursion depth guards (cap 256), closure rejection (rt_jev_clo), and BigInt evacuation (rt_jev_big).
func xaRtEmitJevHelpersOnto(acc any) any {
	return xaAsm(xaRtEmitJevMemoOnto(xaRtEmitJevChargeFnOnto(acc)), label("rt_jev_depth_inc"), movRgs(0, 448), addRi(0, 1), cmpRi(0, 256), jcc("be", "rt_jev_di_ok"), movRi(0, 0), movGsr(448, 0), call("rt_jev_memo_end"), jmp("rt_err_depth"), label("rt_jev_di_ok"), movGsr(448, 0), ret(), label("rt_jev_depth_dec"), movRgs(1, 448), cmpRi(1, 0), jcc("le", "rt_jev_dd_ret"), subRi(1, 1), movGsr(448, 1), label("rt_jev_dd_ret"), ret(), label("rt_jev_clo"), leaRip(7, "rt_msg_clo_jit"), jmp("rt_fatal"), label("rt_jev_big"), movRr(8, 7), subRi(8, 6), cmpRr(8, 6), jcc("b", "rt_jev_same"), cmpRr(8, 2), jcc("ae", "rt_jev_same"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmpRi(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), xaRtProWith(5, 16), movMr(5, -40, 7), movRm(7, 7, -6), shrRi(7, 8), movMr(5, -56, 7), xaRtEmitJevAllocRdiOnto, movRm(6, 5, -40), subRi(6, 6), movRr(7, 0), movRm(1, 5, -56), shrRi(1, 3), repMovsq(), addRi(0, 6), movMr(5, -48, 0), movRm(7, 5, -40), movRr(6, 0), call("rt_jev_memo_put"), movRm(0, 5, -48), xaRtEpiOnto)
}

// Emit JIT-arena evacuation for raw tag-5 boxes (f64, pid, typed vecs) and single-pointer tag-5 boxes (cells, slices, structs, futures).
func xaRtEmitJevBoxesOnto(acc any) any {
	return xaAsm(acc, label("rt_jev_rawbox"), movRr(8, 7), subRi(8, 5), cmpRr(8, 6), jcc("b", "rt_jev_same"), cmpRr(8, 2), jcc("ae", "rt_jev_same"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmpRi(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), xaRtProWith(5, 16), movMr(5, -40, 7), movRm(7, 7, -5), shrRi(7, 8), movMr(5, -56, 7), xaRtEmitJevAllocRdiOnto, movRm(6, 5, -40), subRi(6, 5), movRr(7, 0), movRm(1, 5, -56), shrRi(1, 3), repMovsq(), addRi(0, 5), movMr(5, -48, 0), movRm(7, 5, -40), movRr(6, 0), call("rt_jev_memo_put"), movRm(0, 5, -48), xaRtEpiOnto, label("rt_jev_tagbox"), xaRtEmitJevProIncOnto(6, 40), movMr(5, -40, 7), movMr(5, -64, 6), movMr(5, -72, 2), movRr(8, 7), subRi(8, 5), cmpRr(8, 6), jcc("b", "rt_jev_tb_gc"), cmpRr(8, 2), jcc("ae", "rt_jev_tb_gc"), movRm(7, 7, -5), shrRi(7, 8), movMr(5, -80, 7), xaRtEmitJevAllocRdiOnto, movRm(6, 5, -40), subRi(6, 5), movRr(7, 0), movRm(1, 5, -80), shrRi(1, 3), repMovsq(), movRi(1, 7), movMr(0, 8, 1), addRi(0, 5), movMr(5, -48, 0), movRm(7, 5, -40), movRr(6, 0), call("rt_jev_memo_put"), movRm(8, 5, -40), movRm(7, 8, 3), movRm(6, 5, -64), movRm(2, 5, -72), call("rt_jev_rec"), movRm(7, 5, -48), addRi(7, 3), movRr(6, 0), call("rt_rem_slot"), movRm(0, 5, -48), xaRtEmitJevEpiDecOnto, label("rt_jev_tb_gc"), movRm(7, 7, 3), call("rt_jev_rec"), movMr(5, -56, 0), movRm(8, 5, -40), movRm(9, 8, 3), cmpRr(0, 9), jcc("ne", "rt_jev_tb_copy"), movRr(7, 8), movRr(6, 8), call("rt_jev_memo_put"), movRm(0, 5, -40), xaRtEmitJevEpiDecOnto, label("rt_jev_tb_copy"), movRm(7, 8, -5), shrRi(7, 8), movMr(5, -80, 7), xaRtEmitJevAllocRdiOnto, movRm(6, 5, -40), subRi(6, 5), movRr(7, 0), movRm(1, 5, -80), shrRi(1, 3), repMovsq(), movRi(1, 7), movMr(0, 8, 1), addRi(0, 5), movMr(5, -48, 0), leaRm(7, 0, 3), movRm(6, 5, -56), call("rt_rem_slot"), movRm(7, 5, -40), movRm(6, 5, -48), call("rt_jev_memo_put"), movRm(0, 5, -48), xaRtEmitJevEpiDecOnto)
}

// Dispatch tag-5 boxes, tag-4 closures (forbidden), and tag-6 BigInts inside rt_jev_rec.
func xaRtEmitJevDispatchOnto(acc any) any {
	return xaAsm(acc, jcc("e", "rt_jev_tag5"), cmpRi(0, 4), jcc("e", "rt_jev_clo"), cmpRi(0, 6), jcc("e", "rt_jev_big"))
}

// Route tag-5 subtypes to raw-box copy or memoized compound evacuation (vec, hnode, map, cell, raw structs, future, slice).
func xaRtEmitJevTag5ExtOnto(acc any) any {
	return xaAsm(acc, cmpRi(0, 56), jcc("e", "rt_jev_rawbox"), cmpRi(0, 72), jcc("e", "rt_jev_rawbox"), cmpRi(0, 88), jcc("e", "rt_jev_rawbox"), cmpRi(0, 136), jcc("e", "rt_jev_rawbox"), cmpRi(0, 184), jcc("e", "rt_jev_rawbox"), cmpRi(0, 216), jcc("e", "rt_jev_rawbox"), cmpRi(0, 248), jcc("e", "rt_jev_rawbox"), cmpRi(0, 104), jcc("e", "rt_jev_t5_memo"), cmpRi(0, 232), jcc("e", "rt_jev_t5_memo"), cmpRi(0, 168), jcc("e", "rt_jev_t5_memo"), cmpRi(0, 40), jcc("e", "rt_jev_t5_memo"), cmpRi(0, 120), jcc("e", "rt_jev_t5_memo"), cmpRi(0, 152), jcc("e", "rt_jev_t5_memo"), cmpRi(0, 176), jcc("e", "rt_jev_t5_memo"), cmpRi(0, 200))
}

// Open a GC-scannable evacuation frame and increment the 256-deep evacuation recursion counter.
func xaRtEmitJevProIncOnto(nslots any, raw any, acc any) any {
	buf := xaRtProWith(nslots, raw, acc)
	return xaAsm(buf, call("rt_jev_depth_inc"))
}

// Decrement the evacuation recursion counter and return from an evacuation helper frame.
func xaRtEmitJevEpiDecOnto(acc any) any {
	buf := xaAsm(acc, call("rt_jev_depth_dec"))
	return xaRtEpiOnto(buf)
}

// Clear multi-value roots and evacuation caps/depth, then invoke rt_jit_evacuate_val for an unrestricted JIT call.
func xaRtEmitJevCallResetOnto(acc any) any {
	return xaAsm(acc, xaRtEmitSbClearMvOnto, movRi(0, 0), movGsr(448, 0), movGsr(472, 0), movGsr(65528, 0), call("rt_jit_evacuate_val"))
}

// Set node-visit (64K..4M) and byte (<=16 MiB) evacuation budgets in TLS[472]/TLS[65528] for sandbox return evacuation.
func xaRtEmitJevCallCappedOnto(acc any) any {
	return xaAsm(acc, movRi(0, 0), movGsr(448, 0), movRm(0, 5, -120), shrRi(0, 3), movRi(11, 65536), cmpRr(0, 11), jcc("ae", "rt_jevc_bmin"), movRr(0, 11), label("rt_jevc_bmin"), movRi(11, 4194304), cmpRr(0, 11), jcc("be", "rt_jevc_bmax"), movRr(0, 11), label("rt_jevc_bmax"), movGsr(472, 0), movRm(0, 5, -120), movRi(11, 16777216), cmpRr(0, 11), jcc("be", "rt_jevc_bok"), movRr(0, 11), label("rt_jevc_bok"), addRi(0, 1), movGsr(65528, 0), call("rt_jit_evacuate_val"), movRi(1, 0), movGsr(472, 1), movGsr(65528, 1))
}

// Optimistically walk cons-list spines without copying until a JIT-arena cell or modified car is encountered, memoizing clean prefixes.
func xaRtEmitJevPairCleanOnto(acc any) any {
	return xaAsm(acc, xaRtEmitJevProIncOnto(10, 40), movMr(5, -40, 7), movMr(5, -48, 7), movMr(5, -96, 6), movMr(5, -104, 2), movRi(0, 0), movMr(5, -112, 0), movMr(5, -120, 0), label("rt_jevp_c_loop"), movRm(8, 5, -48), movRr(0, 8), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_jevp_c_tail"), movRr(9, 8), subRi(9, 1), movRm(6, 5, -96), cmpRr(9, 6), jcc("b", "rt_jevp_c_chk_memo"), movRm(2, 5, -104), cmpRr(9, 2), jcc("b", "rt_jevp_dirty"), label("rt_jevp_c_chk_memo"), movRm(0, 5, -112), cmpRi(0, 0), jcc("e", "rt_jevp_c_car"), movRr(7, 8), call("rt_jev_memo_get"), cmpRi(2, 0), jcc("ne", "rt_jevp_c_mhit"), label("rt_jevp_c_car"), movRm(8, 5, -48), movRm(7, 8, 7), movRm(6, 5, -96), movRm(2, 5, -104), call("rt_jev_rec"), movRm(8, 5, -48), movRm(9, 8, 7), cmpRr(0, 9), jcc("ne", "rt_jevp_c_car_dirty"), movRm(1, 5, -112), addRi(1, 1), movMr(5, -112, 1), movRm(9, 8, 15), movMr(5, -48, 9), jmp("rt_jevp_c_loop"), label("rt_jevp_c_car_dirty"), movMr(5, -56, 0), movRi(1, 1), movMr(5, -120, 1), jmp("rt_jevp_dirty"), label("rt_jevp_c_mhit"), movMr(5, -56, 0), movRm(8, 5, -48), cmpRr(0, 8), jcc("e", "rt_jevp_c_same_walk"), jmp("rt_jevp_c_copy_link"), label("rt_jevp_c_tail"), movRm(7, 5, -48), movRm(6, 5, -96), movRm(2, 5, -104), call("rt_jev_rec"), movMr(5, -56, 0), movRm(8, 5, -48), cmpRr(0, 8), jcc("ne", "rt_jevp_c_copy_link"), label("rt_jevp_c_same_walk"), movRm(8, 5, -40), movMr(5, -80, 8), movRi(0, 0), movMr(5, -128, 0), label("rt_jevp_cs_lp"), movRm(0, 5, -128), movRm(1, 5, -112), cmpRr(0, 1), jcc("ae", "rt_jevp_cs_ret"), movRm(7, 5, -80), movRr(6, 7), call("rt_jev_memo_put"), movRm(8, 5, -80), movRm(9, 8, 15), movMr(5, -80, 9), movRm(0, 5, -128), addRi(0, 1), movMr(5, -128, 0), jmp("rt_jevp_cs_lp"), label("rt_jevp_cs_ret"), movRm(0, 5, -40), xaRtEmitJevEpiDecOnto)
}

// Clone clean prefix cells and iteratively evacuate remaining dirty cons-list spines with memoization and write barriers.
func xaRtEmitJevPairDirtyOnto(acc any) any {
	return xaAsm(acc, label("rt_jevp_c_copy_link"), movRi(0, 2), movMr(5, -120, 0), label("rt_jevp_dirty"), movRm(8, 5, -40), movMr(5, -80, 8), movRi(0, 0), movMr(5, -128, 0), label("rt_jevp_pf_lp"), movRm(0, 5, -128), movRm(1, 5, -112), cmpRr(0, 1), jcc("ae", "rt_jevp_pf_done"), movRi(11, 24), call("rt_jev_charge_r11"), movRm(8, 5, -80), movRm(7, 8, 7), movRi(6, 7), call("rt_b_cons"), movMr(5, -88, 0), movRm(7, 5, -80), movRr(6, 0), call("rt_jev_memo_put"), movRm(0, 5, -88), movRm(8, 5, -72), cmpRi(8, 7), jcc("ne", "rt_jevp_pf_link"), movMr(5, -64, 0), jmp("rt_jevp_pf_adv"), label("rt_jevp_pf_link"), leaRm(7, 8, 15), movRr(6, 0), call("rt_rem_slot"), label("rt_jevp_pf_adv"), movRm(0, 5, -88), movMr(5, -72, 0), movRm(8, 5, -80), movRm(9, 8, 15), movMr(5, -80, 9), movRm(0, 5, -128), addRi(0, 1), movMr(5, -128, 0), jmp("rt_jevp_pf_lp"), label("rt_jevp_pf_done"), movRm(0, 5, -120), cmpRi(0, 2), jcc("e", "rt_jevp_link_ret"), cmpRi(0, 0), jcc("e", "rt_jevp_d_loop"), movRi(11, 24), call("rt_jev_charge_r11"), movRm(7, 5, -56), movRi(6, 7), call("rt_b_cons"), movMr(5, -88, 0), movRm(7, 5, -48), movRr(6, 0), call("rt_jev_memo_put"), movRm(0, 5, -88), movRm(8, 5, -72), cmpRi(8, 7), jcc("ne", "rt_jevp_de_link"), movMr(5, -64, 0), jmp("rt_jevp_de_adv"), label("rt_jevp_de_link"), leaRm(7, 8, 15), movRr(6, 0), call("rt_rem_slot"), label("rt_jevp_de_adv"), movRm(0, 5, -88), movMr(5, -72, 0), movRm(8, 5, -48), movRm(9, 8, 15), movMr(5, -48, 9), label("rt_jevp_d_loop"), movRm(8, 5, -48), movRr(0, 8), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_jevp_d_tail"), movRr(7, 8), call("rt_jev_memo_get"), cmpRi(2, 0), jcc("e", "rt_jevp_d_miss"), movMr(5, -56, 0), jmp("rt_jevp_link_ret"), label("rt_jevp_d_miss"), movRi(11, 24), call("rt_jev_charge_r11"), movRi(7, 7), movRi(6, 7), call("rt_b_cons"), movMr(5, -88, 0), movRm(7, 5, -48), movRr(6, 0), call("rt_jev_memo_put"), movRm(0, 5, -88), movRm(8, 5, -72), cmpRi(8, 7), jcc("ne", "rt_jevp_dm_link"), movMr(5, -64, 0), jmp("rt_jevp_dm_car"), label("rt_jevp_dm_link"), leaRm(7, 8, 15), movRr(6, 0), call("rt_rem_slot"), label("rt_jevp_dm_car"), movRm(0, 5, -88), movMr(5, -72, 0), movRm(8, 5, -48), movRm(7, 8, 7), movRm(6, 5, -96), movRm(2, 5, -104), call("rt_jev_rec"), movRm(7, 5, -88), addRi(7, 7), movRr(6, 0), call("rt_rem_slot"), movRm(8, 5, -48), movRm(9, 8, 15), movMr(5, -48, 9), jmp("rt_jevp_d_loop"), label("rt_jevp_d_tail"), movRm(7, 5, -48), movRm(6, 5, -96), movRm(2, 5, -104), call("rt_jev_rec"), movMr(5, -56, 0), label("rt_jevp_link_ret"), movRm(0, 5, -56), movRm(8, 5, -72), cmpRi(8, 7), jcc("ne", "rt_jevp_lr_rem"), movMr(5, -64, 0), jmp("rt_jevp_lr_done"), label("rt_jevp_lr_rem"), leaRm(7, 8, 15), movRr(6, 0), call("rt_rem_slot"), label("rt_jevp_lr_done"), movRm(0, 5, -64), xaRtEmitJevEpiDecOnto)
}

// Combine clean-spine fast path and dirty-spine cloning for iterative cons-list evacuation.
func xaRtEmitJevPairBodyOnto(acc any) any {
	return xaRtEmitJevPairDirtyOnto(xaRtEmitJevPairCleanOnto(acc))
}

// Mirror the outer JIT globals range into TLS[480..488] on nested xa-jit-call so GC still scans outer globals.
func xaRtEmitJitcSave480Onto(acc any) any {
	return xaAsm(acc, movRi(9, 0), movMr(5, -160, 9), movRgs(8, 480), cmpRi(8, 0), jcc("ne", "rt_jitc_keep480"), movRm(8, 5, -120), movGsr(480, 8), movRm(8, 5, -128), movGsr(488, 8), movRi(9, 1), movMr(5, -160, 9), label("rt_jitc_keep480"))
}

// Clear the secondary JIT globals root range TLS[480..488] if installed by the current xa-jit-call frame.
func xaRtEmitJitcRst480Onto(acc any) any {
	return xaAsm(acc, movRm(9, 5, -160), cmpRi(9, 0), jcc("e", "rt_jitc_skipclr480"), movRi(9, 0), movGsr(480, 9), movGsr(488, 9), label("rt_jitc_skipclr480"))
}

// Push a newly mmap'd 32 MiB JIT arena onto the per-thread TLS[400] arena chain for GC root scanning and error cleanup.
func xaRtEmitJitSetGs400Onto(acc any) any {
	return xaAsm(acc, movMr(5, -88, 0), movRi(8, 0), movMr(0, 33554408, 8), movMr(0, 33554416, 8), movRgs(8, 400), movMr(5, -152, 8), movMr(0, 33554424, 8), movGsr(400, 0))
}

// Record a JIT arena's user-globals [start, end) pointers in its trailer words (+33554408/+33554416) for GC scanning.
func xaRtEmitJitStoreArenaGOnto(off any, acc any) any {
	return xaAsm(acc, movRm(8, 5, off), movMr(8, 33554408, 0), movMr(8, 33554416, 1))
}

// Unmap the active 32 MiB JIT arena and pop it from the per-thread TLS[400] chain.
func xaRtEmitJitRstGs400Onto(acc any) any {
	return xaAsm(acc, syscall(), movRm(8, 5, -152), movGsr(400, 8))
}

// Decrement the evacuation node-visit budget in TLS[472] and unwind with sandbox memory error if exhausted.
func xaRtEmitJevBudChkOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 472), cmpRi(0, 0), jcc("e", "rt_jev_bud_ok"), subRi(0, 1), cmpRi(0, 0), jcc("le", "rt_sandbox_mem_err"), movGsr(472, 0), label("rt_jev_bud_ok"))
}

// Verify the target export name argument to xa-jit-call is a tag-2 string.
func xaRtEmitJitcFnchkOnto(acc any) any {
	return xaAsm(acc, movRr(0, 6), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_sb_fn_notstr"))
}

// Reject target function names containing embedded NUL bytes in xa-jit-call.
func xaRtEmitJitcFnNonulOnto(acc any) any {
	buf := xaAsm(acc, movRm(7, 5, -48))
	return xaAsm(buf, call("rt_check_no_nul"))
}

// Evacuate a HAMT map wrapper and its root trie node out of an expiring JIT arena (copying lazily only if needed).
func xaRtEmitJevMapOnto(acc any) any {
	return xaAsm(acc, xaRtEmitJevProIncOnto(6, 24), movMr(5, -40, 7), movMr(5, -64, 6), movMr(5, -72, 2), movRr(8, 7), subRi(8, 5), cmpRr(8, 6), jcc("b", "rt_jev_m_gc"), cmpRr(8, 2), jcc("ae", "rt_jev_m_gc"), movRi(7, 24), xaRtEmitJevAllocRdiOnto, movRi(2, 6312), movMr(0, 0, 2), movRm(8, 5, -40), movRm(2, 8, 3), movMr(0, 8, 2), movRi(2, 7), movMr(0, 16, 2), addRi(0, 5), movMr(5, -56, 0), movRm(7, 5, -40), movRr(6, 0), call("rt_jev_memo_put"), movRm(8, 5, -40), movRm(7, 8, 11), movRm(6, 5, -64), movRm(2, 5, -72), call("rt_jev_rec"), movRm(7, 5, -56), addRi(7, 11), movRr(6, 0), call("rt_rem_slot"), movRm(0, 5, -56), xaRtEmitJevEpiDecOnto, label("rt_jev_m_gc"), movRm(7, 7, 11), call("rt_jev_rec"), movMr(5, -48, 0), movRm(8, 5, -40), movRm(9, 8, 11), cmpRr(0, 9), jcc("ne", "rt_jev_mnew"), movRr(7, 8), movRr(6, 8), call("rt_jev_memo_put"), movRm(0, 5, -40), xaRtEmitJevEpiDecOnto, label("rt_jev_mnew"), movRi(7, 24), xaRtEmitJevAllocRdiOnto, movRi(2, 6312), movMr(0, 0, 2), movRm(8, 5, -40), movRm(2, 8, 3), movMr(0, 8, 2), movRi(2, 7), movMr(0, 16, 2), addRi(0, 5), movMr(5, -56, 0), leaRm(7, 0, 11), movRm(6, 5, -48), call("rt_rem_slot"), movRm(7, 5, -40), movRm(6, 5, -56), call("rt_jev_memo_put"), movRm(0, 5, -56), xaRtEmitJevEpiDecOnto)
}

// Evacuate vectors and HAMT interior nodes out of a JIT arena using lazy copy-on-change and memoization.
func xaRtEmitJevVhOnto(acc any) any {
	return xaAsm(acc, label("rt_jev_hnode"), xaRtEmitJevProIncOnto(7, 64), movMr(5, -40, 7), movMr(5, -48, 7), movMr(5, -72, 6), movMr(5, -80, 2), movRm(1, 7, -5), movMr(5, -120, 1), movRm(8, 7, 3), movMr(5, -128, 8), shrRi(1, 8), subRi(1, 16), shrRi(1, 3), movMr(5, -88, 1), shlRi(1, 3), addRi(1, 16), movMr(5, -96, 1), jmp("rt_jev_vh_common"), label("rt_jev_vec"), xaRtEmitJevProIncOnto(7, 64), movMr(5, -40, 7), movMr(5, -48, 7), movMr(5, -72, 6), movMr(5, -80, 2), movRm(1, 7, 3), movMr(5, -88, 1), movMr(5, -128, 1), shlRi(1, 3), addRi(1, 16), movMr(5, -96, 1), shlRi(1, 8), orRi(1, 104), movMr(5, -120, 1), label("rt_jev_vh_common"), movRi(0, 0), movMr(5, -112, 0), movRm(8, 5, -40), subRi(8, 5), movRm(6, 5, -72), cmpRr(8, 6), jcc("b", "rt_jev_vh_loop_init"), movRm(2, 5, -80), cmpRr(8, 2), jcc("ae", "rt_jev_vh_loop_init"), movRm(7, 5, -96), xaRtEmitJevAllocRdiOnto, movRm(1, 5, -120), movMr(0, 0, 1), movRm(1, 5, -128), movMr(0, 8, 1), movRm(1, 5, -88), movRi(8, 0), movRi(9, 7), leaRm(10, 0, 16), label("rt_jev_vh_z0"), cmpRr(8, 1), jcc("ae", "rt_jev_vh_zd0"), movXr64(10, 8, 9), addRi(8, 1), jmp("rt_jev_vh_z0"), label("rt_jev_vh_zd0"), addRi(0, 5), movMr(5, -48, 0), movRi(1, 1), movMr(5, -112, 1), movRm(7, 5, -40), movRr(6, 0), call("rt_jev_memo_put"), label("rt_jev_vh_loop_init"), movRi(0, 0), movMr(5, -104, 0), label("rt_jev_vh_loop"), movRm(8, 5, -104), movRm(1, 5, -88), cmpRr(8, 1), jcc("ae", "rt_jev_vh_ret"), movRm(9, 5, -40), leaRm(9, 9, 11), movRx64(7, 9, 8), movRm(6, 5, -72), movRm(2, 5, -80), call("rt_jev_rec"), movMr(5, -56, 0), movRm(8, 5, -112), cmpRi(8, 0), jcc("ne", "rt_jev_vh_write"), movRm(9, 5, -40), leaRm(9, 9, 11), movRm(10, 5, -104), movRx64(9, 9, 10), cmpRr(0, 9), jcc("e", "rt_jev_vh_next"), movRm(7, 5, -96), xaRtEmitJevAllocRdiOnto, movRm(1, 5, -120), movMr(0, 0, 1), movRm(1, 5, -128), movMr(0, 8, 1), movRm(1, 5, -88), movRi(8, 0), movRi(9, 7), leaRm(10, 0, 16), label("rt_jev_vh_zg"), cmpRr(8, 1), jcc("ae", "rt_jev_vh_zdg"), movXr64(10, 8, 9), addRi(8, 1), jmp("rt_jev_vh_zg"), label("rt_jev_vh_zdg"), addRi(0, 5), movMr(5, -48, 0), movRi(1, 1), movMr(5, -112, 1), movRi(0, 0), movMr(5, -120, 0), label("rt_jev_vh_cp"), movRm(8, 5, -120), movRm(1, 5, -104), cmpRr(8, 1), jcc("ae", "rt_jev_vh_write"), movRm(9, 5, -40), leaRm(9, 9, 11), movRx64(6, 9, 8), movRm(10, 5, -48), leaRm(10, 10, 11), shlRi(8, 3), addRr(10, 8), movRr(7, 10), call("rt_rem_slot"), movRm(8, 5, -120), addRi(8, 1), movMr(5, -120, 8), jmp("rt_jev_vh_cp"), label("rt_jev_vh_write"), movRm(8, 5, -104), movRm(9, 5, -48), leaRm(9, 9, 11), shlRi(8, 3), addRr(9, 8), movRr(7, 9), movRm(6, 5, -56), call("rt_rem_slot"), label("rt_jev_vh_next"), movRm(8, 5, -104), addRi(8, 1), movMr(5, -104, 8), jmp("rt_jev_vh_loop"), label("rt_jev_vh_ret"), movRm(8, 5, -40), subRi(8, 5), movRm(6, 5, -72), cmpRr(8, 6), jcc("b", "rt_jev_vh_mput"), movRm(2, 5, -80), cmpRr(8, 2), jcc("b", "rt_jev_vh_done"), label("rt_jev_vh_mput"), movRm(7, 5, -40), movRm(6, 5, -48), call("rt_jev_memo_put"), label("rt_jev_vh_done"), movRm(0, 5, -48), xaRtEmitJevEpiDecOnto)
}

// Emit rt_jit_evacuate_val and rt_b_xa_jit_call: compile forms into a W^X 32 MiB arena (<2 GiB), run export, evacuate result, and unmap.
func xaRtEmitJitCallOnto(acc any) any {
	return xaAsm(acc, xaRtEmitJevHelpersOnto, xaRtEmitJevBoxesOnto, label("rt_jit_evacuate_val"), movRr(0, 7), andRi(0, 7), cmpRi(0, 0), jcc("e", "rt_jev_same"), cmpRi(0, 7), jcc("e", "rt_jev_same"), cmpRi(0, 3), jcc("e", "rt_jev_same"), xaRtProWith(4, 8), call("rt_jev_rec"), movMr(5, -40, 0), call("rt_jev_memo_end"), movRm(0, 5, -40), xaRtEpiOnto, label("rt_jev_rec"), movRr(0, 7), andRi(0, 7), cmpRi(0, 0), jcc("e", "rt_jev_same"), cmpRi(0, 7), jcc("e", "rt_jev_same"), cmpRi(0, 3), jcc("e", "rt_jev_same"), xaRtEmitJevBudChkOnto, movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("e", "rt_jev_str"), cmpRi(0, 1), jcc("e", "rt_jev_p_entry"), cmpRi(0, 5), xaRtEmitJevDispatchOnto, movRr(0, 7), ret(), label("rt_jev_str"), movRr(8, 7), subRi(8, 2), cmpRr(8, 6), jcc("b", "rt_jev_same"), cmpRr(8, 2), jcc("ae", "rt_jev_same"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmpRi(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), xaRtProWith(5, 0), movMr(5, -40, 7), movRm(6, 7, 6), leaRm(7, 7, 14), xaRtEmitJevStrChargeOnto, call("rt_str_from_buf"), movMr(5, -48, 0), movRm(7, 5, -40), movRr(6, 0), call("rt_jev_memo_put"), movRm(0, 5, -48), xaRtEpiOnto, label("rt_jev_same"), movRr(0, 7), label("rt_jev_ret_rax"), ret(), label("rt_jev_p_entry"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmpRi(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), label("rt_jev_pair"), xaRtEmitJevPairBodyOnto, label("rt_jev_tag5"), movRm(0, 7, -5), andRi(0, 248), xaRtEmitJevTag5ExtOnto, jcc("ne", "rt_jev_same"), label("rt_jev_t5_memo"), push(7), push(6), push(2), call("rt_jev_memo_get"), cmpRi(2, 0), pop(2), pop(6), pop(7), jcc("ne", "rt_jev_ret_rax"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 104), jcc("e", "rt_jev_vec"), cmpRi(0, 232), jcc("e", "rt_jev_hnode"), cmpRi(0, 168), jcc("ne", "rt_jev_tagbox"), xaRtEmitJevMapOnto, xaRtEmitJevVhOnto, label("rt_b_xa_jit_call"), xaRtEmitJcSbChkOnto, xaRtEmitJitcFnchkOnto, xaRtProWith(9, 80), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -56, 2), movRi(0, 0), movRipr("rt_flag_pure_binary", 0), xaRtEmitJitcFnNonulOnto, movRi(0, 9), movRi(7, 0), movRi(6, 33554432), movRi(2, 3), movRi(10, 98), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_rc_jit_oom"), movRi(1, 2147483648), cmpRr(0, 1), jcc("ae", "rt_rc_jit_unmap_oom"), xaRtEmitJitSetGs400Onto, call("rt_build_jit_symalist"), movMr(5, -64, 0), movRm(7, 5, -88), shlRi(7, 3), movRi(6, 7), call("rt_b_cons"), movMr(5, -72, 0), movRm(7, 5, -64), movRm(6, 5, -72), call("rt_b_cons"), movMr(5, -72, 0), movRm(7, 5, -40), movRm(6, 5, -72), call("rt_b_cons"), movMr(5, -72, 0), leaRip(7, "xa_exports_table"), leaRip(6, "rt_name_jit_comp"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_err_nojit"), movRr(7, 0), movRm(6, 5, -72), call("rt_apply_list"), movMr(5, -72, 0), movRr(11, 0), movRm(0, 11, 7), sarRi(0, 3), cmpRi(0, 33554408), jcc("a", "rt_rc_jit_oom"), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), movMr(5, -112, 0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), movMr(5, -104, 0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), movMr(5, -96, 0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), push(0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), push(0), movRm(11, 11, 15), movRm(6, 11, 7), movRm(7, 5, -88), xaRtEmitUnpackJit32Onto, movRi(0, 10), movRm(7, 5, -88), movRm(6, 5, -112), movRi(2, 5), syscall(), cmpRi(0, 0), jcc("l", "rt_rc_jit_oom"), movRgs(8, 280), movMr(5, -120, 8), movRgs(8, 288), movMr(5, -128, 8), movRgs(8, 296), movMr(5, -136, 8), movRgs(8, 304), movMr(5, -144, 8), xaRtEmitJitcSave480Onto, pop(1), pop(0), movGsr(280, 0), movGsr(288, 1), xaRtEmitJitStoreArenaGOnto(-88), movRm(0, 5, -96), movGsr(296, 0), movRm(11, 5, -104), movGsr(304, 11), callR(11), movRm(7, 5, -96), movRm(6, 5, -48), leaRm(6, 6, 14), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rc_notfound"), movRr(7, 0), movRm(6, 5, -56), call("rt_apply_list"), movMr(5, -80, 0), movRr(7, 0), movRm(6, 5, -88), movRr(2, 6), addRi(2, 33554432), xaRtEmitJevCallResetOnto, movMr(5, -80, 0), xaRtEmitJitcEvacStashOnto, movRm(8, 5, -120), movGsr(280, 8), movRm(8, 5, -128), movGsr(288, 8), movRm(8, 5, -136), movGsr(296, 8), movRm(8, 5, -144), xaRtEmitJitcRst480Onto, movGsr(304, 8), movRi(0, 11), movRm(7, 5, -88), movRi(6, 33554432), xaRtEmitJitRstGs400Onto, movRm(0, 5, -80), xaRtEpiOnto)
}

// Emit rt_write_json_cstr, rt_print_profile (top-25 RDTSC table in text or JSON), and rt_run_comp_daemon (persistent prefix-cached compiler server).
func xaRtEmitProfileDaemonOnto(acc any) any {
	return xaAsm(acc, label("rt_write_json_cstr"), xaRtProWith(3, 48), movMr(5, -40, 7), movMr(5, -48, 6), movRi(0, 0), movMr(5, -56, 0), movMr(5, -64, 0), label("rt_wjc_loop"), movRm(8, 5, -48), movRm(9, 5, -64), movzxRx8(0, 8, 9), cmpRi(0, 0), jcc("e", "rt_wjc_end"), cmpRi(0, 34), jcc("e", "rt_wjc_esc"), cmpRi(0, 92), jcc("e", "rt_wjc_esc"), cmpRi(0, 32), jcc("b", "rt_wjc_ctrl"), cmpRi(0, 127), jcc("e", "rt_wjc_ctrl"), addRi(9, 1), movMr(5, -64, 9), jmp("rt_wjc_loop"), label("rt_wjc_ctrl"), movRm(10, 5, -56), movRr(2, 9), subRr(2, 10), cmpRi(2, 0), jcc("le", "rt_wjc_cq"), movRm(7, 5, -40), movRr(6, 8), addRr(6, 10), call("rt_write_all"), label("rt_wjc_cq"), movRm(8, 5, -48), movRm(9, 5, -64), movzxRx8(0, 8, 9), movRi(1, 92), movMr8(5, -72, 1), movRi(1, 117), movMr8(5, -71, 1), movRi(1, 48), movMr8(5, -70, 1), movMr8(5, -69, 1), movRr(1, 0), shrRi(1, 4), andRi(1, 15), cmpRi(1, 10), jcc("b", "rt_wjc_hi_d"), addRi(1, 39), label("rt_wjc_hi_d"), addRi(1, 48), movMr8(5, -68, 1), movRr(1, 0), andRi(1, 15), cmpRi(1, 10), jcc("b", "rt_wjc_lo_d"), addRi(1, 39), label("rt_wjc_lo_d"), addRi(1, 48), movMr8(5, -67, 1), movRm(7, 5, -40), leaRm(6, 5, -72), movRi(2, 6), call("rt_write_all"), jmp("rt_wjc_next"), label("rt_wjc_esc"), movRm(10, 5, -56), movRr(2, 9), subRr(2, 10), cmpRi(2, 0), jcc("le", "rt_wjc_escout"), movRm(7, 5, -40), movRr(6, 8), addRr(6, 10), call("rt_write_all"), label("rt_wjc_escout"), movRm(8, 5, -48), movRm(9, 5, -64), movzxRx8(0, 8, 9), cmpRi(0, 34), jcc("ne", "rt_wjc_escbs"), leaRip(6, "rt_msg_profj_esc_q"), jmp("rt_wjc_escdone"), label("rt_wjc_escbs"), leaRip(6, "rt_msg_profj_esc_bs"), label("rt_wjc_escdone"), movRm(7, 5, -40), call("rt_write_cstr"), label("rt_wjc_next"), movRm(9, 5, -64), addRi(9, 1), movMr(5, -64, 9), movMr(5, -56, 9), jmp("rt_wjc_loop"), label("rt_wjc_end"), movRm(10, 5, -56), movRr(2, 9), subRr(2, 10), cmpRi(2, 0), jcc("le", "rt_wjc_done"), movRm(7, 5, -40), movRr(6, 8), addRr(6, 10), call("rt_write_all"), label("rt_wjc_done"), xaRtEpiOnto, label("rt_print_profile"), xaRtProWith(3, 32), movRi(0, 0), movMr(5, -56, 0), movRrip(1, "rt_opt_profjson"), cmpRi(1, 0), jcc("ne", "rt_prof_jhdr"), leaRip(8, "xa_prof_table"), movRm(0, 8, 0), cmpRi(0, 0), jcc("e", "rt_prof_done"), movRi(7, 2), leaRip(6, "rt_msg_prof_hdr"), call("rt_write_cstr"), jmp("rt_prof_init"), label("rt_prof_jhdr"), movRi(7, 2), leaRip(6, "rt_msg_profj_hdr"), call("rt_write_cstr"), leaRip(8, "xa_prof_table"), movRm(0, 8, 0), cmpRi(0, 0), jcc("e", "rt_prof_end_chk"), label("rt_prof_init"), movRi(0, 0), movMr(5, -40, 0), label("rt_prof_top"), movRm(0, 5, -40), cmpRi(0, 25), jcc("ae", "rt_prof_end_chk"), leaRip(8, "xa_prof_table"), movRi(9, 0), movRi(10, -1), label("rt_prof_scan"), movRm(0, 8, 0), cmpRi(0, 0), jcc("e", "rt_prof_emit"), movRm(1, 8, 8), cmpRi(1, 0), jcc("le", "rt_prof_snxt"), movRm(2, 8, 16), cmpRr(2, 10), jcc("le", "rt_prof_snxt"), movRr(10, 2), movRr(9, 8), label("rt_prof_snxt"), addRi(8, 24), jmp("rt_prof_scan"), label("rt_prof_emit"), cmpRi(9, 0), jcc("e", "rt_prof_end_chk"), movMr(5, -48, 9), movRrip(0, "rt_opt_profjson"), cmpRi(0, 0), jcc("ne", "rt_prof_emit_json"), movRi(7, 2), leaRip(6, "rt_msg_bt_at"), call("rt_write_cstr"), movRm(9, 5, -48), movRi(7, 2), movRm(6, 9, 0), call("rt_write_cstr"), movRi(7, 2), leaRip(6, "rt_msg_prof_calls"), call("rt_write_cstr"), movRm(9, 5, -48), movRi(7, 2), movRm(6, 9, 8), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_prof_cyc"), call("rt_write_cstr"), movRm(9, 5, -48), movRi(7, 2), movRm(6, 9, 16), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), jmp("rt_prof_clear"), label("rt_prof_emit_json"), movRm(0, 5, -56), cmpRi(0, 0), jcc("e", "rt_pej_item"), movRi(7, 2), leaRip(6, "rt_msg_profj_comma"), call("rt_write_cstr"), label("rt_pej_item"), movRm(0, 5, -56), addRi(0, 1), movMr(5, -56, 0), movRi(7, 2), leaRip(6, "rt_msg_profj_fn"), call("rt_write_cstr"), movRm(9, 5, -48), movRi(7, 2), movRm(6, 9, 0), call("rt_write_json_cstr"), movRi(7, 2), leaRip(6, "rt_msg_profj_calls"), call("rt_write_cstr"), movRm(9, 5, -48), movRi(7, 2), movRm(6, 9, 8), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_profj_cyc"), call("rt_write_cstr"), movRm(9, 5, -48), movRi(7, 2), movRm(6, 9, 16), movRi(2, 1), call("rt_write_u64"), movRi(7, 2), leaRip(6, "rt_msg_profj_rbrace"), call("rt_write_cstr"), label("rt_prof_clear"), movRm(9, 5, -48), movRi(0, 0), movMr(9, 8, 0), movRm(0, 5, -40), addRi(0, 1), movMr(5, -40, 0), jmp("rt_prof_top"), label("rt_prof_end_chk"), movRrip(0, "rt_opt_profjson"), cmpRi(0, 0), jcc("e", "rt_prof_done"), movRi(7, 2), leaRip(6, "rt_msg_profj_end"), call("rt_write_cstr"), label("rt_prof_done"), xaRtEpiOnto, label("rt_run_comp_daemon"), xaRtProWith(10, 32), leaRip(7, "xa_exports_table"), leaRip(6, "rt_name_pfx_build"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rp_badfn"), movRr(7, 0), movRi(6, 7), call("rt_apply_list"), movMr(5, -40, 0), leaRip(7, "xa_exports_table"), leaRip(6, "rt_name_comp_pfx"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rp_badfn"), movMr(5, -88, 0), label("rt_cd_loop"), call("rt_b_read_line"), cmpRi(0, 7), jcc("e", "rt_cd_done"), movMr(5, -48, 0), movRm(10, 0, 6), cmpRi(10, 0), jcc("e", "rt_cd_loop"), movMr(5, -112, 10), leaRm(8, 0, 14), movzxRm8(2, 8, 0), cmpRi(2, 113), jcc("e", "rt_cd_done"), movRi(11, 0), cmpRi(2, 109), jcc("ne", "rt_cd_sm"), movRi(11, 1), label("rt_cd_sm"), movMr(5, -120, 11), movRi(9, 0), label("rt_cd_s1"), cmpRr(9, 10), jcc("ae", "rt_cd_loop"), movzxRx8(2, 8, 9), cmpRi(2, 9), jcc("e", "rt_cd_f1"), cmpRi(2, 32), jcc("e", "rt_cd_f1"), addRi(9, 1), jmp("rt_cd_s1"), label("rt_cd_f1"), movMr(5, -96, 9), addRi(9, 1), label("rt_cd_s2"), cmpRr(9, 10), jcc("ae", "rt_cd_loop"), movzxRx8(2, 8, 9), cmpRi(2, 9), jcc("e", "rt_cd_f2"), cmpRi(2, 32), jcc("e", "rt_cd_f2"), addRi(9, 1), jmp("rt_cd_s2"), label("rt_cd_f2"), movMr(5, -104, 9), movRm(7, 5, -48), movRm(6, 5, -96), addRi(6, 1), shlRi(6, 3), movRr(2, 9), shlRi(2, 3), call("rt_b_substring"), movMr(5, -56, 0), movRm(7, 5, -48), movRm(6, 5, -104), addRi(6, 1), shlRi(6, 3), movRm(2, 5, -112), shlRi(2, 3), call("rt_b_substring"), movMr(5, -64, 0), movRm(0, 5, -120), cmpRi(0, 0), jcc("ne", "rt_cd_man"), movRm(7, 5, -56), call("rt_b_read_file"), movRr(7, 0), call("rt_parse_lisp"), movMr(5, -72, 0), jmp("rt_cd_comp"), label("rt_cd_man"), movRm(7, 5, -56), leaRm(7, 7, 14), call("rt_load_lisp_manifest"), movMr(5, -72, 0), label("rt_cd_comp"), movRm(7, 5, -40), movRi(6, 7), call("rt_b_cons"), movRr(6, 0), movRm(7, 5, -72), call("rt_b_cons"), movRr(6, 0), movRm(7, 5, -88), call("rt_apply_list"), movMr(5, -80, 0), movRm(7, 5, -64), leaRm(7, 7, 14), movRr(6, 0), call("rt_write_elf_raw"), movRi(7, 1), leaRip(6, "rt_msg_ok_pfx"), call("rt_write_cstr"), movRm(8, 5, -64), movRm(2, 8, 6), leaRm(6, 8, 14), movRi(7, 1), call("rt_write_all"), movRi(7, 1), leaRip(6, "rt_msg_nl"), call("rt_write_cstr"), jmp("rt_cd_loop"), label("rt_cd_done"), xaRtEpiOnto)
}

// Emit rt_alloc_slow's normal path: retry nursery bump after rt_gc, allocate >half-nursery objects directly in old space, and re-cap sandbox r13.
func xaRtEmitAllocSlowNormOnto(acc any) any {
	return xaAsm(acc, label("rt_as_normal"), movRgs(0, 32), shrRi(0, 1), cmpRr(7, 0), jcc("a", "rt_alloc_large"), xaRtEmitArenaGrowOnto, label("rt_alloc_retry"), movRm(7, 5, -40), call("rt_gc"), movRm(7, 5, -40), movRr(0, 12), addRr(0, 7), cmpRr(0, 13), jcc("a", "rt_alloc_retry"), movRr(1, 12), movRr(12, 0), movRr(0, 1), jmp("rt_as_done"), label("rt_alloc_large"), movRm(7, 5, -40), movRgs(1, 56), addRr(1, 7), movRgs(2, 48), cmpRr(1, 2), jcc("be", "rt_al_bump"), call("rt_gc"), movRm(7, 5, -40), label("rt_al_bump"), movRgs(0, 56), movRr(1, 0), addRr(1, 7), movGsr(56, 1), movRgs(2, 176), addRr(2, 7), movGsr(176, 2), label("rt_as_done"), movRgs(1, 320), cmpRi(1, 2), jcc("ne", "rt_as_epi"), label("rt_as_sb_cap"), movGsr(368, 13), movGsr(408, 12), movRr(1, 13), subRr(1, 12), movRgs(2, 336), cmpRr(1, 2), jcc("be", "rt_as_epi"), movRr(13, 12), addRr(13, 2), label("rt_as_epi"), xaRtEpiOnto)
}

// with-arena region growth: when the main-thread nursery is exhausted while a with-arena frame is open (outside the
// sandbox), raise the young-space end TLS[24] and r13 by one nursery size (capped at rt_nur_rsv_end) and retry the
// bump instead of collecting, so the scope's temporaries are never copied and its O(1) exit reset stays valid. Once
// the reservation is used up this falls through to the normal GC; the outermost scope's reset or the next GC shrinks
// the nursery back (xa-rt-emit-arena-exit-shrink-onto, xa-rt-emit-gc-nursery-shrink-onto).
func xaRtEmitArenaGrowOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 65496), cmpRi(0, 0), jcc("e", "rt_alloc_retry"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_alloc_retry"), movRgs(0, 16), movRrip(1, "rt_nur_rsv_base"), cmpRr(0, 1), jcc("ne", "rt_alloc_retry"), movRrip(1, "rt_nur_rsv_end"), movRgs(0, 24), cmpRr(0, 1), jcc("ae", "rt_alloc_retry"), movRgs(2, 32), addRr(0, 2), cmpRr(0, 1), cmovcc("a", 0, 1), movGsr(24, 0), movRr(13, 0), movRm(7, 5, -40), movRr(0, 12), addRr(0, 7), cmpRr(0, 13), jcc("a", "rt_alloc_retry"), movRr(1, 12), movRr(12, 0), movRr(0, 1), jmp("rt_as_done"))
}

// After a collection of the main-thread nursery (r14 = its base), drop any with-arena growth: young space ends again
// at base + TLS[32] (r15 and TLS[24]); everything that lived in the grown part has just been promoted. Skipped while a
// sandbox is active (TLS[320] = 2): its exit restores r13 from TLS[368], saved against the unshrunk TLS[24].
func xaRtEmitGcNurseryShrinkOnto(lbl any, acc any) any {
	return xaAsm(acc, movRrip(0, "rt_nur_rsv_base"), cmpRr(0, 14), jcc("ne", lbl), movRgs(0, 320), cmpRi(0, 2), jcc("e", lbl), movRgs(15, 32), addRr(15, 14), movGsr(24, 15), label(lbl))
}

// Probe thread stack limit TLS[504] at the entry of rt_alloc_slow before opening a GC frame.
func xaRtEmitAllocSlowStkchkOnto(acc any) any {
	return xaAsm(acc, label("rt_alloc_slow"), movRgs(0, 504), cmpRi(0, 0), jcc("e", "rt_as_stkok"), cmpRr(4, 0), jcc("be", "rt_sb_stack_err"), label("rt_as_stkok"))
}

// Emit rt_alloc_slow: enforce sandbox remaining memory budget (TLS[336]) before falling through to GC or large-object old-space allocation.
func xaRtEmitAllocSlowOnto(acc any) any {
	return xaAsm(acc, xaRtEmitAllocSlowStkchkOnto, xaRtProWith(3, 16), movMr(5, -40, 7), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_as_normal"), cmpRi(7, 0), jcc("l", "rt_sandbox_mem_err"), movRr(1, 12), movRgs(8, 408), subRr(1, 8), movRgs(2, 336), cmpRr(1, 2), jcc("a", "rt_sandbox_mem_err"), subRr(2, 1), cmpRr(7, 2), jcc("a", "rt_sandbox_mem_err"), subRr(2, 7), movGsr(336, 2), movRgs(13, 368), movRr(8, 13), subRr(8, 12), cmpRr(7, 8), jcc("a", "rt_as_normal"), movRr(0, 12), addRr(12, 7), jmp("rt_as_sb_cap"), xaRtEmitAllocSlowNormOnto)
}

// AUTHORITATIVE per-thread TLS (gs) layout. One mmap of xa-rt-tls-size bytes per thread (main, actor, pool worker via
// rt_init_thread_tls; TCP accept/reader threads in xa_rt_actors map the same size), gs:0 = block base.
//   [0..511]        fixed slots (heap/GC/sandbox/actor/io state; all 64 words are in use, plus the mv-root slots)
//   [512..8703]     extra call arguments (max 1030 args)
//   [8704..63391]   catch-return record table, 32-byte records (prev, rbp, rsp, handler); records are linked by prev, and
//                   after the last record of this segment (63360) the next one goes to the overflow segment at 66624
//                   (see below). gs:208 = innermost record, 0 = none. User catch-return / xa-try / xa-jit-sandbox
//                   records stop at the end of this segment (1709 records, the documented limit: error "Catch-return nesting
//                   depth exceeded"); task barriers (rt_call_clo_task) alone may continue into the overflow segment
//   [63392..63399]  actor error hook (rt_actor_catch or 0)
//   [63400..63407]  sandbox sort-keys function pointer (map-keys in a sandbox, installed by xa_init_program)
//   [63408..63423]  reserved
//   [63424..65471]  arena stack, 64 x 32 bytes
//   [65472..65535]  sandbox stack limit (65472), arena/fd/sandbox fields 65480..65528
//   [65536..66559]  error-message scratch buffer, 1024 bytes (xa-rt-ef-buf)
//   [66560..66623]  error-message scratch words (xa-rt-ef-st/ld n = 0..7)
//   [66624..69631]  catch-return overflow segment, 94 records (see above)
//   [69632..69639]  jev_ht_ptr (raw mmap pointer for rt_jit_evacuate_val memo table, 0 when inactive)
//   [69640..69647]  jev_ht_bytes (raw mmap byte size for jev_ht_ptr, 0 when inactive)
//   [69648..69655]  jev_vals_vec (GC-rooted val vector for jev memo entries, 7=nil when inactive)
//   [69656..69663]  xfer_unwind_img (task-value image rt_fatal frees when it unwinds out of an unpack, 0 when none)
//   [69664..73727]  reserved
// The error scratch and the sort-keys pointer used to sit INSIDE the catch-return table (60416..61471, 61472), so a
// catch-return nest deeper than ~1616 had its records overwritten by error-message bytes (segfault / jump to message
// bytes). The sort-keys pointer now lives in the spare words of the actor-hook slot (inside the old 64 KiB core, which
// keeps compiler-generated code that runs inside a stage-1 compiler built by the previous compiler valid), the error
// scratch past the old block; the table keeps its documented maximum depth of 1709.
// xa-rt-tls-size checks the ordering below whenever the runtime is emitted, so a future overlap fails the build.
// Byte offset (65536) of the 1024-byte per-thread error-formatting scratch buffer in TLS.
func xaRtTlsErrbufOff() any {
	return 65536
}

// Byte offset (66560) of the 8 error-formatting scratch qwords in TLS.
func xaRtTlsEfwOff() any {
	return 66560
}

// Byte offset (63400) of the sandbox map-keys sorter function pointer in TLS.
func xaRtTlsSortkeysOff() any {
	return 63400
}

// Compile-time assertion proving all fixed, call-arg, catch-return, arena, scratch, overflow, and jev TLS regions are non-overlapping within 73728 bytes.
func xaRtTlsLayoutOk() any {
	return (((512 + 8192) <= 8704) && ((8704 + (32 * 1709)) <= 63392) && ((63392 + 8) <= xaRtTlsSortkeysOff()) && ((xaRtTlsSortkeysOff() + 8) <= 63424) && ((63424 + (64 * 32)) <= 65472) && (65536 <= xaRtTlsErrbufOff()) && ((xaRtTlsErrbufOff() + 1024) <= xaRtTlsEfwOff()) && ((xaRtTlsEfwOff() + 64) <= 66624) && ((66624 + (32 * 94)) <= 69632) && ((69632 + 24) <= 69656) && ((69656 + 8) <= 73728))
}

// Return the verified per-thread TLS mmap size (73728 bytes), failing compilation if TLS regions overlap.
func xaRtTlsSize() any {
	if alTruthy(xaRtTlsLayoutOk()) {
		return 73728
	} else {
		panic("Compiler error: TLS layout areas overlap")
	}
}

// Emit rt_fatal entry: clean up jev memo table and redirect to sandbox/try unwind (TLS[320]!=0) or actor crash hook (TLS[63392]!=0).
func xaRtEmitFatalEntryOnto(acc any) any {
	return xaAsm(acc, label("rt_fatal"), call("rt_jev_memo_end"), call("rt_xfer_unwind_end"), movRgs(0, 320), cmpRi(0, 0), jcc("ne", "rt_sb_unwind_cstr"), movRgs(0, 63392), cmpRi(0, 0), jcc("ne", "rt_actor_catch"))
}

// Emit rt_b_error entry: route user (error ...) calls to sandbox/try unwind or actor crash handler before normal stderr exit.
func xaRtEmitErrorEntryOnto(acc any) any {
	return xaAsm(acc, label("rt_b_error"), movRgs(0, 320), cmpRi(0, 0), jcc("ne", "rt_b_error_sb"), movRgs(0, 63392), cmpRi(0, 0), jcc("e", "rt_b_error_normal"), call("rt_jev_memo_end"), jmp("rt_actor_catch"), label("rt_b_error_normal"))
}

// Close any open file descriptor tracked in TLS[65520] during sandbox/try unwinding to prevent fd leaks.
func xaRtEmitSbCloseFdOnto(acc any) any {
	return xaAsm(acc, movRgs(8, 65520), cmpRi(8, 0), jcc("e", "rt_sbl_fd_ok"), push(7), movRi(9, 0), movGsr(65520, 9), subRi(8, 1), movRr(7, 8), movRi(0, 3), syscall(), pop(7), label("rt_sbl_fd_ok"))
}

// Release a thread-pool level spinlock during unwind if its ownership bit is set in TLS[432].
func xaRtEmitSblPoolBitOnto(bit any, next_lbl any, off any, acc any) any {
	return xaAsm(acc, testRi(8, bit), jcc("e", next_lbl), leaRip(9, "xa_bss_base"), addRi(9, 46592), movRi(10, 0), movMr(9, off, 10))
}

// Release all tracked runtime spinlocks (perm/sym/pool), clear depth/guard TLS fields, unmap scratch buffers, and close tracked fds on unwind.
func xaRtEmitSbUnlockLocksOnto(acc any) any {
	return xaAsm(acc, movRgs(8, 432), cmpRi(8, 0), jcc("e", "rt_sbl_clr"), testRi(8, 1), jcc("e", "rt_sbl_chk2"), leaRip(9, "rt_perm_lock"), movRi(10, 0), movMr(9, 0, 10), label("rt_sbl_chk2"), testRi(8, 2), jcc("e", "rt_sbl_chk4"), leaRip(9, "rt_sym_lock"), movRi(10, 0), movMr(9, 0, 10), label("rt_sbl_chk4"), xaRtEmitSblPoolBitOnto(4, "rt_sbl_chk8", 40), label("rt_sbl_chk8"), xaRtEmitSblPoolBitOnto(8, "rt_sbl_clr", 2176), label("rt_sbl_clr"), movRi(9, 0), movGsr(432, 9), movGsr(440, 9), movGsr(448, 9), movGsr(456, 9), movGsr(464, 9), movGsr(472, 9), movGsr(496, 9), movGsr(504, 9), movGsr(65512, 9), movGsr(65528, 9), xaRtEmitSbClearMvOnto, movRgs(8, 88), cmpRi(8, 0), jcc("e", "rt_sbl_s2n_ok"), push(7), push(6), push(2), movRr(7, 8), movRgs(6, 312), movRi(9, 0), movGsr(88, 9), movGsr(312, 9), movRi(0, 11), syscall(), pop(2), pop(6), pop(7), label("rt_sbl_s2n_ok"), xaRtEmitSbCloseFdOnto)
}

// Emit stack-overflow/cap/limit unwind stubs, rt_sandbox_tick (fuel decrement + stack probe), and rt_sb_chk_cap (capability bitmask check).
func xaRtEmitSbGuardsOnto(acc any) any {
	return xaAsm(acc, label("rt_sb_stack_err"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_sb_stack_err_sb"), leaRip(7, "rt_msg_stack_overflow"), jmp("rt_fatal"), label("rt_sb_stack_err_sb"), leaRip(7, "rt_msg_sb_stack"), jmp("rt_sb_unwind_cstr"), label("rt_sb_cap_err"), leaRip(7, "rt_msg_sb_cap"), jmp("rt_sb_unwind_cstr"), label("rt_sb_bad_lim"), leaRip(7, "rt_msg_sb_lim"), jmp("rt_sb_unwind_cstr"), label("rt_sandbox_tick"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_sbt_stk"), movRgs(0, 328), subRi(0, 1), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_sbt_stk"), movRgs(0, 504), cmpRi(0, 0), jcc("e", "rt_sbt_ok"), cmpRr(4, 0), jcc("be", "rt_sb_stack_err"), label("rt_sbt_ok"), ret(), label("rt_sb_chk_cap"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_sbcc_ok"), testRr(1, 1), jcc("e", "rt_sb_cap_err"), movRgs(0, 496), andRr(0, 1), cmpRr(0, 1), jcc("ne", "rt_sb_cap_err"), label("rt_sbcc_ok"), ret(), xaRtEmitSbParseCapsOnto)
}

// Parse short capability token names (io=1, fs=6, net=16, jit=0) into sandbox capability bitmasks.
func xaRtEmitSbCapTokOnto(acc any) any {
	return xaAsm(acc, label("rt_sb_parse_cap_tok"), cmpRi(6, 2), jcc("ne", "rt_sbct_3"), movzxRm8(0, 7, 0), movzxRm8(1, 7, 1), cmpRi(0, 105), jcc("ne", "rt_sbct_fs"), cmpRi(1, 111), jcc("ne", "rt_sbct_0"), movRi(0, 1), ret(), label("rt_sbct_fs"), cmpRi(0, 102), jcc("ne", "rt_sbct_0"), cmpRi(1, 115), jcc("ne", "rt_sbct_0"), movRi(0, 6), ret(), label("rt_sbct_3"), cmpRi(6, 3), jcc("ne", "rt_sbct_4"), movzxRm8(0, 7, 0), movzxRm8(1, 7, 1), movzxRm8(2, 7, 2), cmpRi(0, 110), jcc("ne", "rt_sbct_jit"), cmpRi(1, 101), jcc("ne", "rt_sbct_0"), cmpRi(2, 116), jcc("ne", "rt_sbct_0"), movRi(0, 16), ret(), label("rt_sbct_jit"), cmpRi(0, 106), jcc("ne", "rt_sbct_0"), cmpRi(1, 105), jcc("ne", "rt_sbct_0"), cmpRi(2, 116), jcc("ne", "rt_sbct_0"), movRi(0, 0), ret(), xaRtEmitSbCapTok2Onto)
}

// Parse 4..6-char capability token names (exec=8, fs-ro=2, fs-rw=6, actors=32) into sandbox capability bitmasks.
func xaRtEmitSbCapTok2Onto(acc any) any {
	return xaAsm(acc, label("rt_sbct_4"), cmpRi(6, 4), jcc("ne", "rt_sbct_5"), movzxRm8(0, 7, 0), cmpRi(0, 101), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 1), cmpRi(0, 120), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 2), cmpRi(0, 101), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 3), cmpRi(0, 99), jcc("ne", "rt_sbct_0"), movRi(0, 8), ret(), label("rt_sbct_5"), cmpRi(6, 5), jcc("ne", "rt_sbct_6"), movzxRm8(0, 7, 0), cmpRi(0, 102), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 1), cmpRi(0, 115), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 2), cmpRi(0, 45), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 3), cmpRi(0, 114), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 4), cmpRi(0, 111), jcc("ne", "rt_sbct_fsrw"), movRi(0, 2), ret(), label("rt_sbct_fsrw"), cmpRi(0, 119), jcc("ne", "rt_sbct_0"), movRi(0, 6), ret(), label("rt_sbct_6"), cmpRi(6, 6), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 0), cmpRi(0, 97), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 1), cmpRi(0, 99), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 2), cmpRi(0, 116), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 3), cmpRi(0, 111), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 4), cmpRi(0, 114), jcc("ne", "rt_sbct_0"), movzxRm8(0, 7, 5), cmpRi(0, 115), jcc("ne", "rt_sbct_0"), movRi(0, 32), ret(), label("rt_sbct_0"), movRi(0, 0), ret())
}

// Recognize wildcard capability strings "*" and "all" as full mask 63.
func xaRtEmitSbIsAllOnto(acc any) any {
	return xaAsm(acc, label("rt_sb_is_all_str"), movRm(8, 7, 6), cmpRi(8, 1), jcc("ne", "rt_sbia_chk3"), movzxRm8(0, 7, 14), cmpRi(0, 42), jcc("ne", "rt_sbia_no"), movRi(0, 63), ret(), label("rt_sbia_chk3"), cmpRi(8, 3), jcc("ne", "rt_sbia_no"), movzxRm8(0, 7, 14), cmpRi(0, 97), jcc("ne", "rt_sbia_no"), movzxRm8(0, 7, 15), cmpRi(0, 108), jcc("ne", "rt_sbia_no"), movzxRm8(0, 7, 16), cmpRi(0, 108), jcc("ne", "rt_sbia_no"), movRi(0, 63), ret(), label("rt_sbia_no"), movRi(0, 0), ret())
}

// Emit rt_sb_parse_cap_str (comma-separated string) and rt_sb_parse_caps (nil, string, symbol, or list -> bitmask).
func xaRtEmitSbParseCapsOnto(acc any) any {
	return xaAsm(xaRtEmitSbCapTokOnto(acc), xaRtEmitSbIsAllOnto, label("rt_sb_parse_cap_str"), movRm(8, 7, 6), leaRm(9, 7, 14), movRi(10, 0), movRi(11, 0), label("rt_sbpcs_loop"), cmpRr(10, 8), jcc("ae", "rt_sbpcs_done"), movRr(7, 9), addRr(7, 10), movRr(6, 10), label("rt_sbpcs_scan"), cmpRr(10, 8), jcc("ae", "rt_sbpcs_tok"), movzxRx8(0, 9, 10), cmpRi(0, 44), jcc("e", "rt_sbpcs_tok"), addRi(10, 1), jmp("rt_sbpcs_scan"), label("rt_sbpcs_tok"), movRr(1, 10), subRr(1, 6), movRr(6, 1), call("rt_sb_parse_cap_tok"), orRr(11, 0), cmpRr(10, 8), jcc("ae", "rt_sbpcs_done"), addRi(10, 1), jmp("rt_sbpcs_loop"), label("rt_sbpcs_done"), movRr(0, 11), ret(), label("rt_sb_parse_caps"), cmpRi(7, 7), jcc("e", "rt_sbpc_zero"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("e", "rt_sbpc_sole_str"), cmpRi(0, 3), jcc("ne", "rt_sbpc_lst"), movRm(7, 7, 5), label("rt_sbpc_sole_str"), call("rt_sb_is_all_str"), cmpRi(0, 0), jcc("ne", "rt_sbpc_ret"), jmp("rt_sb_parse_cap_str"), label("rt_sbpc_ret"), ret(), label("rt_sbpc_lst"), cmpRi(0, 1), jcc("ne", "rt_sbpc_zero"), movRm(8, 7, 15), cmpRi(8, 7), jcc("ne", "rt_sbpc_lst_multi"), movRm(7, 7, 7), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("e", "rt_sbpc_lst1_str"), cmpRi(0, 3), jcc("ne", "rt_sbpc_zero"), movRm(7, 7, 5), label("rt_sbpc_lst1_str"), call("rt_sb_is_all_str"), cmpRi(0, 0), jcc("ne", "rt_sbpc_ret"), movRm(6, 7, 6), leaRm(7, 7, 14), jmp("rt_sb_parse_cap_tok"), label("rt_sbpc_lst_multi"), push(5), movRr(5, 4), push(3), push(14), movRr(3, 7), movRi(14, 0), label("rt_sbpc_lloop"), movRr(0, 3), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_sbpc_ldone"), movRm(7, 3, 7), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("e", "rt_sbpc_lstr"), cmpRi(0, 3), jcc("ne", "rt_sbpc_lnext"), movRm(7, 7, 5), label("rt_sbpc_lstr"), movRm(6, 7, 6), leaRm(7, 7, 14), call("rt_sb_parse_cap_tok"), orRr(14, 0), label("rt_sbpc_lnext"), movRm(3, 3, 15), jmp("rt_sbpc_lloop"), label("rt_sbpc_ldone"), movRr(0, 14), pop(14), pop(3), movRr(4, 5), pop(5), ret(), label("rt_sbpc_zero"), movRi(0, 0), ret())
}

// Emit rt_sandbox_fuel_err, rt_sandbox_mem_err, rt_b_error_sb, and rt_sb_unwind_common (restore frame/regs/locks/arenas, format error, longjmp).
func xaRtEmitSandboxUnwindOnto(acc any) any {
	return xaAsm(acc, xaRtEmitSbGuardsOnto, label("rt_sandbox_fuel_err"), leaRip(7, "rt_msg_sb_fuel"), jmp("rt_sb_unwind_cstr"), label("rt_sandbox_mem_err"), movRi(0, 1), movGsr(424, 0), leaRip(7, "rt_msg_sb_mem"), jmp("rt_sb_unwind_cstr"), label("rt_sb_unwind_cstr"), movRi(6, 0), jmp("rt_sb_unwind_common"), label("rt_b_error_sb"), cmpRi(7, 0), jcc("g", "rt_bersb_arg"), leaRip(7, "rt_msg_sb_err"), jmp("rt_sb_unwind_cstr"), label("rt_bersb_arg"), movRm(7, 6, 0), movRi(6, 1), label("rt_sb_unwind_common"), call("rt_jev_memo_end"), movGsr(416, 12), movRgs(0, 320), movRr(2, 0), movRi(1, 0), movGsr(320, 1), movGsr(200, 1), movGsr(xaRtTlsSortkeysOff(), 1), cmpRi(0, 2), jcc("ne", "rt_sbu_r13ok"), movRgs(13, 368), label("rt_sbu_r13ok"), xaRtEmitSbUnlockLocksOnto, movRgs(5, 344), movRgs(4, 352), xaRtEmitSbUnwPickStkOnto, movRm(3, 5, -16), movRm(14, 5, -24), movRm(15, 5, -32), xaRtEmitSbUnwindArenaOnto, cmpRi(6, 0), jcc("ne", "rt_bersb_fmt"), call("rt_str_from_cstr"), jmp("rt_sb_do_longjmp"), label("rt_bersb_fmt"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("e", "rt_bersb_isstr"), cmpRi(2, 2), jcc("ne", "rt_bersb_dofmt"), cmpRi(0, 0), jcc("e", "rt_bersb_dofmt"), cmpRi(0, 3), jcc("e", "rt_bersb_dofmt"), cmpRi(0, 7), jcc("e", "rt_bersb_dofmt"), leaRip(7, "rt_msg_sb_err"), call("rt_str_from_cstr"), jmp("rt_sb_do_longjmp"), label("rt_bersb_dofmt"), call("rt_b_format_sexp"), jmp("rt_sb_do_longjmp"), label("rt_bersb_isstr"), movRr(0, 7), label("rt_sb_do_longjmp"), movRgs(4, 352), movRgs(11, 360), jmpR(11))
}

// Verify a sandbox limit argument is a fixnum (else rt_ux_notnum) and untag it.
func xaRtEmitSbChkfixSarOnto(acc any) any {
	return xaAsm(acc, testRi(0, 7), jcc("ne", "rt_ux_notnum"), sarRi(0, 3))
}

// Zero the sandbox execution-phase flag ([rbp-224]) and stats-captured flag ([rbp-280]) on sandbox entry.
func xaRtEmitSbInitModesOnto(acc any) any {
	buf := xaAsm(acc, movMr(5, -224, 0))
	return xaAsm(buf, movMr(5, -280, 0))
}

// Snapshot sandbox telemetry stats once on normal completion and mark [rbp-280] captured.
func xaRtEmitSbSetCapturedOnto(acc any) any {
	return xaAsm(acc, call("rt_sb_capture_stats"), movRi(0, 1), movMr(5, -280, 0))
}

// Capture sandbox telemetry stats on unwind only if not already captured before post-run evacuation.
func xaRtEmitSbCatchStatsChkOnto(acc any) any {
	return xaAsm(acc, movRm(0, 5, -280), cmpRi(0, 0), jcc("ne", "rt_sb_catch_nostats"), call("rt_sb_capture_stats"))
}

// Execute clock_gettime(CLOCK_MONOTONIC) for sandbox timing, returning 0 on kernel error.
func xaRtEmitSbNowChkOnto(acc any) any {
	return xaAsm(acc, syscall(), cmpRi(0, 0), jcc("ge", "rt_sbnn_ok"), movRi(0, 0), ret(), label("rt_sbnn_ok"))
}

// Save caller TLS[480..488] and mirror outer JIT globals there so GC preserves them while sandbox installs its own JIT globals.
func xaRtEmitSbMirror480Onto(acc any) any {
	return xaAsm(acc, movRgs(9, 480), movMr(5, -288, 9), movRgs(8, 488), movMr(5, -296, 8), cmpRi(9, 0), jcc("ne", "rt_sb_keep480"), movRm(8, 5, -168), movGsr(480, 8), movRm(8, 5, -176), movGsr(488, 8), label("rt_sb_keep480"))
}

// Tighten active stack limit TLS[504] to max(rsp - 1 MiB, thread floor TLS[65504], existing TLS[504]) for bounded recursion.
func xaRtEmitClampFloorOnto(pfx any, acc any) any {
	lnbor := alCat(pfx, "_nbor")
	lno65504 := alCat(pfx, "_no65504")
	lno504 := alCat(pfx, "_no504")
	return xaAsm(acc, movRr(0, 4), subRi(0, 1048576), jcc("ae", lnbor), movRi(0, 0), label(lnbor), movRgs(1, 65504), cmpRi(1, 0), jcc("e", lno65504), cmpRr(0, 1), jcc("ae", lno65504), movRr(0, 1), label(lno65504), movRgs(1, 504), cmpRi(1, 0), jcc("e", lno504), cmpRr(0, 1), jcc("ae", lno504), movRr(0, 1), label(lno504), movGsr(504, 0))
}

// Save caller JIT chain, stack limit, arena depth, and actor receive stash across a sandbox invocation.
func xaRtEmitSbSave400Onto(acc any) any {
	return xaAsm(acc, movRgs(8, 400), movMr(5, -304, 8), movRgs(8, 504), movMr(5, -312, 8), movRgs(8, 65496), movMr(5, -320, 8), movRgs(8, 65480), movMr(5, -96, 8), movRi(8, 7), movGsr(65480, 8))
}

// Restore the caller's saved actor receive stash into TLS[65480] after leaving a sandbox.
func xaRtEmitSbRstStashOnto(acc any) any {
	return xaAsm(acc, movRm(8, 5, -96), movGsr(65480, 8), movRi(8, 7), movMr(5, -96, 8))
}

// Link the sandbox's newly mapped 32 MiB JIT arena onto TLS[400] so GC scans and unwinds track it.
func xaRtEmitSbLink400Onto(acc any) any {
	return xaAsm(acc, movMr(5, -136, 0), movRi(8, 0), movMr(0, 33554408, 8), movMr(0, 33554416, 8), movRm(8, 5, -304), movMr(0, 33554424, 8), movGsr(400, 0))
}

// Parse capability bitmask into TLS[496], activate the dedicated sandbox stack limit TLS[65472]->TLS[504], and arm mode 2.
func xaRtEmitSbEnterGuardsOnto(acc any) any {
	return xaAsm(acc, movRm(7, 5, -64), call("rt_sb_parse_caps"), movGsr(496, 0), movRgs(0, 65472), movGsr(504, 0), movRi(0, 2))
}

// Clear sandbox capability mask TLS[496], restore host stack limit TLS[504], and downgrade TLS[320] to mode 1 during evacuation.
func xaRtEmitSbExitGuardsOnto(acc any) any {
	return xaAsm(acc, movRi(1, 0), movGsr(496, 1), movRm(1, 5, -312), movGsr(504, 1), movRi(1, 1))
}

// Restore the caller's prior JIT arena chain head (TLS[400]) and stack floor (TLS[504]).
func xaRtEmitSbRst400Onto(acc any) any {
	return xaAsm(acc, movRm(8, 5, -304), movGsr(400, 8), movRm(8, 5, -312), movGsr(504, 8))
}

// Restore the caller's saved secondary JIT globals root range in TLS[480..488].
func xaRtEmitSbRst480Onto(acc any) any {
	return xaAsm(acc, movRm(9, 5, -288), movGsr(480, 9), movRm(9, 5, -296), movGsr(488, 9))
}

// Validate and clamp sandbox memory (<=64 MiB), fuel (<=1e9), and NUL-free target function name string.
func xaRtEmitSbValidateArgsOnto(acc any) any {
	return xaAsm(acc, movRm(0, 5, -120), xaRtEmitSbChkfixSarOnto, cmpRi(0, 0), jcc("le", "rt_sb_bad_lim"), movRi(1, 67108864), cmpRr(0, 1), jcc("le", "rt_sb_mb_ok"), movRr(0, 1), label("rt_sb_mb_ok"), movMr(5, -120, 0), movRm(0, 5, -128), xaRtEmitSbChkfixSarOnto, cmpRi(0, 0), jcc("le", "rt_sb_bad_lim"), movRi(1, 1000000000), cmpRr(0, 1), jcc("le", "rt_sb_ms_ok"), movRr(0, 1), label("rt_sb_ms_ok"), movMr(5, -128, 0), movRm(7, 5, -48), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_sb_fn_notstr"), call("rt_check_no_nul"))
}

// Emit rt_b_xa_jit_sandbox / rt_b_xa_jit_sandbox_stats entry: reject nesting, save host state, arm mode-1 catch frame, validate limits, map 32 MiB JIT arena.
func xaRtEmitSandboxPart1Onto(acc any) any {
	return xaAsm(acc, label("rt_b_xa_jit_sandbox"), movRi(10, 0), jmp("rt_sb_common"), label("rt_b_xa_jit_sandbox_stats"), movRi(10, 1), label("rt_sb_common"), cmpRi(7, 6), jcc("ne", "rt_sb_bad_arity"), movRgs(0, 320), cmpRi(0, 0), jcc("ne", "rt_sb_nested_sb_err"), xaRtProWith(13, 208), movMr(5, -216, 10), movRi(0, 0), movRipr("rt_flag_pure_binary", 0), xaRtEmitSbInitModesOnto, movGsr(424, 0), movGsr(65528, 0), movGsr(416, 12), movRm(0, 6, 0), movMr(5, -40, 0), movRm(0, 6, 8), movMr(5, -48, 0), movRm(0, 6, 16), movMr(5, -56, 0), movRm(0, 6, 24), movMr(5, -64, 0), movRm(0, 6, 32), movMr(5, -120, 0), movRm(0, 6, 40), movMr(5, -128, 0), movRm(0, 5, -216), cmpRi(0, 0), jcc("e", "rt_sb_t0_compile_skip"), call("rt_sb_now_ns"), movMr(5, -232, 0), label("rt_sb_t0_compile_skip"), movRgs(8, 280), movMr(5, -168, 8), movRgs(8, 288), movMr(5, -176, 8), xaRtEmitSbMirror480Onto, movRgs(8, 296), movMr(5, -184, 8), movRgs(8, 304), movMr(5, -192, 8), movRgs(8, 208), movMr(5, -200, 8), movRgs(8, 224), movMr(5, -208, 8), movRi(0, 0), movMr(5, -136, 0), xaRtEmitSbSave400Onto, xaRtEmitSbClearMvOnto, movGsr(344, 5), movGsr(352, 4), leaRip(0, "rt_sb_catch"), movGsr(360, 0), movGsr(376, 3), movGsr(384, 14), movGsr(392, 15), xaRtEmitClampFloorOnto("rt_sbcf"), movRi(0, 1), movGsr(320, 0), xaRtEmitSbValidateArgsOnto, movRi(0, 9), movRi(7, 0), movRi(6, 33554432), movRi(2, 3), movRi(10, 98), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_rc_jit_oom"), movRi(1, 2147483648), cmpRr(0, 1), jcc("ae", "rt_rc_jit_unmap_oom"), xaRtEmitSbLink400Onto, xaRtEmitSbStackSetupOnto)
}

// Compile sandboxed forms via xa-jit-compile-sandbox, unpack W^X pages, push catch-return barrier, cap r13/fuel/caps, and enter mode 2.
func xaRtEmitSandboxPart2Onto(acc any) any {
	return xaAsm(acc, call("rt_build_jit_symalist"), movMr(5, -72, 0), movRm(7, 5, -64), movRi(6, 7), call("rt_b_cons"), movMr(5, -80, 0), movRm(7, 5, -136), shlRi(7, 3), movRm(6, 5, -80), call("rt_b_cons"), movMr(5, -80, 0), movRm(7, 5, -72), movRm(6, 5, -80), call("rt_b_cons"), movMr(5, -80, 0), movRm(7, 5, -40), movRm(6, 5, -80), call("rt_b_cons"), movMr(5, -80, 0), movRi(0, 7), movMr(5, -72, 0), leaRip(7, "xa_exports_table"), leaRip(6, "rt_name_jit_sb"), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_err_nojit"), movRr(7, 0), movRm(6, 5, -80), call("rt_apply_list"), movMr(5, -80, 0), movRr(11, 0), movRm(0, 11, 7), sarRi(0, 3), cmpRi(0, 33554408), jcc("a", "rt_rc_jit_oom"), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), movMr(5, -144, 0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), movMr(5, -152, 0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), movMr(5, -160, 0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), push(0), movRm(11, 11, 15), movRm(0, 11, 7), sarRi(0, 3), push(0), movRm(11, 11, 15), movRm(6, 11, 7), movRm(7, 5, -136), xaRtEmitUnpackJit32Onto, movRi(0, 10), movRm(7, 5, -136), movRm(6, 5, -144), movRi(2, 5), syscall(), cmpRi(0, 0), jcc("l", "rt_rc_jit_oom"), pop(1), pop(0), movGsr(280, 0), movGsr(288, 1), xaRtEmitJitStoreArenaGOnto(-136), movRm(0, 5, -160), movGsr(296, 0), movRm(11, 5, -152), movGsr(304, 11), movRi(0, 7), movMr(5, -80, 0), call("rt_catch_barrier"), movRm(0, 5, -128), movGsr(328, 0), movRm(0, 5, -120), movGsr(336, 0), movGsr(368, 13), movGsr(408, 12), movRr(1, 13), subRr(1, 12), cmpRr(1, 0), jcc("be", "rt_sb_cap_ok"), movRr(13, 12), addRr(13, 0), label("rt_sb_cap_ok"), movRi(0, 1), movMr(5, -224, 0), movRm(0, 5, -216), cmpRi(0, 0), jcc("e", "rt_sb_t0_exec_skip"), call("rt_sb_now_ns"), movMr(5, -232, 0), label("rt_sb_t0_exec_skip"), xaRtEmitSbClearMvOnto, xaRtEmitSbEnterGuardsOnto, movGsr(320, 0), xaRtEmitSandboxPart3Onto)
}

// Invoke sandboxed export, release sandbox stack/arenas, capture stats, evacuate return value under caps, unmap JIT arena, and build #(ok val ...).
func xaRtEmitSandboxPart3Onto(acc any) any {
	return xaAsm(acc, movRm(6, 5, -48), leaRm(6, 6, 14), movRm(7, 5, -160), call("rt_find_export"), cmpRi(0, 0), jcc("e", "rt_rc_notfound"), movRm(11, 5, -152), movMr(5, -152, 0), callR(11), movRm(7, 5, -152), movRm(6, 5, -56), call("rt_apply_list"), movGsr(416, 12), xaRtEmitSbExitGuardsOnto, movGsr(320, 1), movRgs(13, 368), movMr(5, -80, 0), xaRtEmitSbClearMvOnto, xaRtEmitSbNormRelOnto, movRm(0, 5, -216), cmpRi(0, 0), jcc("e", "rt_sb_norm_nostats"), xaRtEmitSbSetCapturedOnto, label("rt_sb_norm_nostats"), movRm(7, 5, -80), movRm(6, 5, -136), movRr(2, 6), addRi(2, 33554432), xaRtEmitJevCallCappedOnto, movMr(5, -80, 0), movRm(8, 5, -168), movGsr(280, 8), movRm(8, 5, -176), movGsr(288, 8), movRm(8, 5, -184), movGsr(296, 8), movRm(8, 5, -192), movGsr(304, 8), movRm(8, 5, -200), movGsr(208, 8), movRm(8, 5, -208), xaRtEmitSbRst480Onto, movGsr(224, 8), movRi(8, 0), movGsr(320, 8), movGsr(200, 8), movRi(0, 11), movRm(7, 5, -136), movRi(6, 33554432), syscall(), movRi(0, 0), xaRtEmitSbRst400Onto, movMr(5, -136, 0), leaRip(7, "rt_sym_ok_cstr"), movRi(6, 2), call("rt_intern_buf"), movMr(5, -88, 0), jmp("rt_sb_mk_vec_ret"), xaRtEmitSandboxCatchOnto)
}

// Loop header in rt_sb_catch walking every JIT arena pushed since sandbox entry for evacuation and munmap.
func xaRtEmitSbCatchJstartOnto(acc any) any {
	return xaAsm(acc, label("rt_sb_catch_jloop"), movRgs(8, 400), cmpRi(8, 0), jcc("e", "rt_sb_catch_nojit"), movRm(9, 5, -304), cmpRr(8, 9), jcc("e", "rt_sb_catch_nojit"))
}

// Unmap a popped 32 MiB JIT arena during sandbox error cleanup and continue draining the arena chain.
func xaRtEmitSbCatchMunmapJmpOnto(acc any) any {
	return xaAsm(acc, movRi(0, 11), movRi(6, 33554432), syscall(), jmp("rt_sb_catch_jloop"))
}

// Emit rt_sb_catch (unwind arenas/stack/JIT maps, restore host TLS) and result vector builders (#(ok/err val) or 5-tuple stats vector).
func xaRtEmitSandboxCatchOnto(acc any) any {
	return xaAsm(acc, label("rt_sb_catch"), movRm(3, 5, -16), movRm(14, 5, -24), movRm(15, 5, -32), movMr(5, -80, 0), xaRtEmitSbClearMvOnto, movRi(8, 0), movGsr(65528, 8), xaRtEmitSbRstStashOnto, movRi(0, 7), movMr(5, -72, 0), call("rt_sb_stk_release"), xaRtEmitSbCatchArenaOnto, movRm(0, 5, -216), cmpRi(0, 0), jcc("e", "rt_sb_catch_nostats"), xaRtEmitSbCatchStatsChkOnto, label("rt_sb_catch_nostats"), xaRtEmitSbCatchJstartOnto, cmpRi(8, 0), jcc("e", "rt_sb_catch_nojit"), movRm(7, 5, -80), movRr(6, 8), movRr(2, 8), addRi(2, 33554432), xaRtEmitJevCallResetOnto, movMr(5, -80, 0), movRgs(7, 400), movRm(9, 7, 33554424), movGsr(400, 9), xaRtEmitSbCatchMunmapJmpOnto, label("rt_sb_catch_nojit"), movRi(0, 0), xaRtEmitSbRst400Onto, movMr(5, -136, 0), movRm(8, 5, -168), movGsr(280, 8), movRm(8, 5, -176), movGsr(288, 8), movRm(8, 5, -184), movGsr(296, 8), movRm(8, 5, -192), movGsr(304, 8), movRm(8, 5, -200), movGsr(208, 8), movRm(8, 5, -208), xaRtEmitSbRst480Onto, movGsr(224, 8), movRi(8, 0), movGsr(200, 8), leaRip(7, "rt_sym_err_cstr"), movRi(6, 3), call("rt_intern_buf"), movMr(5, -88, 0), label("rt_sb_mk_vec_ret"), movRm(0, 5, -216), cmpRi(0, 0), jcc("ne", "rt_sb_mk_vec_5"), movRi(7, 32), call("rt_alloc"), movRi(2, 8296), movMr(0, 0, 2), movRi(1, 2), movMr(0, 8, 1), movRm(8, 5, -88), movMr(0, 16, 8), movRm(9, 5, -80), movMr(0, 24, 9), movRr(7, 0), call("rt_vec_rem_chk"), xaRtEpiOnto, label("rt_sb_mk_vec_5"), movRm(7, 5, -240), call("rt_i64_to_val"), movMr(5, -96, 0), movRm(7, 5, -248), call("rt_i64_to_val"), movMr(5, -104, 0), movRm(7, 5, -256), call("rt_i64_to_val"), movMr(5, -112, 0), movRi(7, 56), call("rt_alloc"), movRi(2, 14440), movMr(0, 0, 2), movRi(1, 5), movMr(0, 8, 1), movRm(8, 5, -88), movMr(0, 16, 8), movRm(8, 5, -80), movMr(0, 24, 8), movRm(8, 5, -96), movMr(0, 32, 8), movRm(8, 5, -104), movMr(0, 40, 8), movRm(8, 5, -112), movMr(0, 48, 8), movRr(7, 0), call("rt_vec_rem_chk"), xaRtEpiOnto, label("rt_sb_bad_arity"), leaRip(7, "rt_msg_sb_arity"), jmp("rt_fatal"), label("rt_sb_nested_err"), leaRip(7, "rt_msg_sb_err"), jmp("rt_fatal"), label("rt_sb_fn_notstr"), leaRip(7, "rt_msg_not_str"), jmp("rt_fatal"), xaRtEmitSandboxStatsHelpersOnto)
}

// Emit rt_sb_now_ns (CLOCK_MONOTONIC ns) and rt_sb_capture_stats (elapsed ns, fuel consumed, memory bytes used).
func xaRtEmitSandboxStatsHelpersOnto(acc any) any {
	return xaAsm(acc, label("rt_sb_now_ns"), movRi(7, 1), leaRm(6, 5, -272), movRi(0, 228), xaRtEmitSbNowChkOnto, movRm(0, 5, -272), movRi(1, 1000000000), imulRr(0, 1), movRm(2, 5, -264), addRr(0, 2), ret(), label("rt_sb_capture_stats"), call("rt_sb_now_ns"), movRm(1, 5, -232), subRr(0, 1), cmpRi(0, 0), jcc("ge", "rt_sbcs_ns_ok"), movRi(0, 0), label("rt_sbcs_ns_ok"), movMr(5, -256, 0), movRm(0, 5, -224), cmpRi(0, 0), jcc("ne", "rt_sbcs_exec"), movMr(5, -240, 0), movMr(5, -248, 0), ret(), label("rt_sbcs_exec"), movRm(0, 5, -128), movRgs(1, 328), subRr(0, 1), cmpRi(0, 0), jcc("ge", "rt_sbcs_st_ok"), movRi(0, 0), label("rt_sbcs_st_ok"), movMr(5, -240, 0), movRm(2, 5, -120), movRgs(1, 424), cmpRi(1, 0), jcc("e", "rt_sbcs_mem_calc"), movRr(0, 2), jmp("rt_sbcs_mem_st"), label("rt_sbcs_mem_calc"), movRgs(0, 416), movRgs(1, 408), subRr(0, 1), movRgs(1, 336), subRr(1, 0), movRr(0, 2), subRr(0, 1), cmpRi(0, 0), jcc("ge", "rt_sbcs_mem_hi"), movRi(0, 0), label("rt_sbcs_mem_hi"), cmpRr(0, 2), jcc("le", "rt_sbcs_mem_st"), movRr(0, 2), label("rt_sbcs_mem_st"), movMr(5, -248, 0), ret())
}

// Save caller JIT globals/exports/chain before entering xa-try (live actor receive stash TLS[65480] is preserved/evacuated on unwind).
func xaRtEmitTrySaveJitOnto(acc any) any {
	return xaAsm(acc, movRgs(8, 280), movMr(5, -64, 8), movRgs(8, 288), movMr(5, -72, 8), movRgs(8, 296), movMr(5, -80, 8), movRgs(8, 304), movMr(5, -88, 8), movRgs(8, 480), movMr(5, -120, 8), movRgs(8, 488), movMr(5, -128, 8), movRgs(8, 400), movMr(5, -112, 8))
}

// Restore caller JIT pointers and evacuate/unmap any 32 MiB JIT arenas abandoned by an error inside xa-try.
func xaRtEmitTryCatchJitOnto(acc any) any {
	return xaAsm(acc, movRm(8, 5, -64), movGsr(280, 8), movRm(8, 5, -72), movGsr(288, 8), movRm(8, 5, -80), movGsr(296, 8), movRm(8, 5, -88), movGsr(304, 8), movRm(8, 5, -120), movGsr(480, 8), movRm(8, 5, -128), movGsr(488, 8), label("rt_try_jit_loop"), movRgs(8, 400), cmpRi(8, 0), jcc("e", "rt_try_nojit"), movRm(9, 5, -112), cmpRr(8, 9), jcc("e", "rt_try_nojit"), movRgs(7, 65480), cmpRi(7, 7), jcc("e", "rt_try_jit_st_ok"), movRr(6, 8), movRr(2, 8), addRi(2, 33554432), xaRtEmitJevCallResetOnto, movGsr(65480, 0), label("rt_try_jit_st_ok"), movRgs(8, 400), movRm(7, 5, -40), movRr(6, 8), movRr(2, 8), addRi(2, 33554432), xaRtEmitJevCallResetOnto, movMr(5, -40, 0), movRgs(7, 400), movRm(9, 7, 33554424), movGsr(400, 9), movRi(0, 11), movRi(6, 33554432), syscall(), jmp("rt_try_jit_loop"), label("rt_try_nojit"), movRm(8, 5, -112), movGsr(400, 8))
}

// Emit rt_catch_barrier / rt_catch_barrier_task (isolate return-val frames) and rt_b_xa_try (mode-3 error trap returning #(ok v) or #(err msg)).
func xaRtEmitXaTryOnto(acc any) any {
	return xaAsm(acc, label("rt_catch_barrier"), push(3), movRi(3, 63392), jmp("rt_cbar_body"), label("rt_catch_barrier_task"), push(3), movRi(3, 69632), label("rt_cbar_body"), push(0), push(1), push(2), movRgs(1, 208), cmpRi(1, 0), jcc("e", "rt_cbar_zero"), leaRm(2, 1, 32), movRgs(0, 0), addRi(0, 63392), cmpRr(2, 0), jcc("ne", "rt_cbar_nj"), cmpRi(3, 63392), jcc("e", "rt_err_catch_depth"), movRgs(2, 0), addRi(2, 66624), jmp("rt_cbar_push"), label("rt_cbar_nj"), movRgs(0, 0), addRr(0, 3), cmpRr(2, 0), jcc("ae", "rt_err_catch_depth"), jmp("rt_cbar_push"), label("rt_cbar_zero"), movRgs(2, 0), addRi(2, 8704), label("rt_cbar_push"), movMr(2, 0, 1), movMr(2, 8, 5), movMr(2, 16, 4), leaRip(0, "rt_bad_ret"), movMr(2, 24, 0), movGsr(208, 2), pop(2), pop(1), pop(0), pop(3), ret(), label("rt_b_xa_try"), movRgs(0, 320), cmpRi(0, 0), jcc("e", "rt_try_mode_ok"), cmpRi(0, 3), jcc("ne", "rt_sb_nested_try_err"), label("rt_try_mode_ok"), movRr(0, 7), andRi(0, 7), cmpRi(0, 4), jcc("ne", "rt_try_notfn"), movRgs(0, 504), cmpRr(4, 0), jcc("be", "rt_sb_stack_err"), xaRtProWith(6, 168), movMr(5, -40, 7), xaRtEmitTrySaveJitOnto, movRgs(8, 208), movMr(5, -96, 8), movRgs(8, 224), movMr(5, -104, 8), movRgs(8, 504), movMr(5, -136, 8), movRgs(8, 320), movMr(5, -144, 8), movRgs(8, 344), movMr(5, -152, 8), movRgs(8, 352), movMr(5, -160, 8), movRgs(8, 360), movMr(5, -168, 8), movRgs(8, 376), movMr(5, -176, 8), movRgs(8, 384), movMr(5, -184, 8), movRgs(8, 392), movMr(5, -192, 8), movRgs(8, 496), movMr(5, -200, 8), movRgs(8, xaRtTlsSortkeysOff()), movMr(5, -208, 8), movRgs(8, 65528), movMr(5, -216, 8), call("rt_catch_barrier"), movGsr(344, 5), movGsr(352, 4), leaRip(0, "rt_try_catch"), movGsr(360, 0), movGsr(376, 3), movGsr(384, 14), movGsr(392, 15), xaRtEmitClampFloorOnto("rt_tryf"), movRi(0, 3), movGsr(320, 0), movRm(7, 5, -40), movRi(6, 0), movRr(2, 4), call("rt_call_clo"), movRm(8, 5, -144), movGsr(320, 8), movRm(8, 5, -152), movGsr(344, 8), movRm(8, 5, -160), movGsr(352, 8), movRm(8, 5, -168), movGsr(360, 8), movRm(8, 5, -176), movGsr(376, 8), movRm(8, 5, -184), movGsr(384, 8), movRm(8, 5, -192), movGsr(392, 8), movRm(8, 5, -200), movGsr(496, 8), movRm(8, 5, -208), movGsr(xaRtTlsSortkeysOff(), 8), movRm(8, 5, -216), movGsr(65528, 8), movRi(8, 0), movGsr(200, 8), movRm(8, 5, -136), movGsr(504, 8), movRm(8, 5, -96), movGsr(208, 8), movRm(8, 5, -104), movGsr(224, 8), movMr(5, -40, 0), leaRip(7, "rt_sym_ok_cstr"), movRi(6, 2), call("rt_intern_buf"), movMr(5, -48, 0), jmp("rt_try_mkvec"), label("rt_try_catch"), movMr(5, -40, 0), movRm(8, 5, -144), movGsr(320, 8), movRm(8, 5, -152), movGsr(344, 8), movRm(8, 5, -160), movGsr(352, 8), movRm(8, 5, -168), movGsr(360, 8), movRm(8, 5, -176), movGsr(376, 8), movRm(8, 5, -184), movGsr(384, 8), movRm(8, 5, -192), movGsr(392, 8), movRm(8, 5, -200), movGsr(496, 8), movRm(8, 5, -208), movGsr(xaRtTlsSortkeysOff(), 8), movRm(8, 5, -216), movGsr(65528, 8), movRi(8, 0), movGsr(200, 8), movRm(8, 5, -96), movGsr(208, 8), movRm(8, 5, -104), movGsr(224, 8), movRm(8, 5, -136), movGsr(504, 8), xaRtEmitTryCatchJitOnto, leaRip(7, "rt_sym_err_cstr"), movRi(6, 3), call("rt_intern_buf"), movMr(5, -48, 0), label("rt_try_mkvec"), movRi(7, 32), call("rt_alloc"), movRi(2, 8296), movMr(0, 0, 2), movRi(1, 2), movMr(0, 8, 1), movRm(8, 5, -48), movMr(0, 16, 8), movRm(9, 5, -40), movMr(0, 24, 9), movRr(7, 0), call("rt_vec_rem_chk"), xaRtEpiOnto, label("rt_try_notfn"), leaRip(7, "rt_msg_bad_try"), jmp("rt_fatal"))
}

// Assemble the complete W^X JIT sandbox, stack-guard, unwind, and xa-try runtime subsystem.
func xaRtEmitSandboxAllOnto(acc any) any {
	__th_1 := xaRtEmitSbStackOnto(acc)
	__th_2 := xaRtEmitSandboxUnwindOnto(__th_1)
	__th_3 := xaRtEmitSandboxPart1Onto(__th_2)
	return xaRtEmitXaTryOnto(__th_3)
}

// ---- Sandbox stack budget (security): dedicated 16 MiB mmap'd sandbox stack with a 64 KiB PROT_NONE
// guard + 64 KiB reserve; gs:[65472] = lowest permitted rsp (0 outside a sandbox).
// Emit .data error message strings for forbidden sandbox nesting and disallowed xa-jit-call/xa-try inside sandboxes.
func xaRtEmitSbStackDataOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataCstr("rt_msg_sb_jitcall", "xa-jit-call is not allowed inside a sandbox", __th_1)
	__th_3 := xaRtDataCstr("rt_msg_sb_nested", "xa-jit-sandbox cannot be nested inside a sandbox or xa-try", __th_2)
	return xaRtDataCstr("rt_msg_sb_try", "xa-try is not available inside a sandbox", __th_3)
}

// Emit sandbox stack/nesting error unwind trampolines and include rt_sb_stkchk / rt_sb_stk_release.
func xaRtEmitSbStackOnto(acc any) any {
	return xaAsm(acc, label("rt_sandbox_stack_err"), leaRip(7, "rt_msg_sb_stack"), jmp("rt_sb_unwind_cstr"), label("rt_jc_sb_forbid"), leaRip(7, "rt_msg_sb_jitcall"), jmp("rt_sb_unwind_cstr"), label("rt_sb_nested_sb_err"), leaRip(7, "rt_msg_sb_nested"), jmp("rt_fatal"), label("rt_sb_nested_try_err"), leaRip(7, "rt_msg_sb_try"), jmp("rt_fatal"), xaRtEmitSbStackHelpersOnto)
}

// rt_sb_stkchk: register-preserving stack-limit probe (flags clobbered): sandbox limit gs:[65472] (message "Sandbox stack limit exceeded") and the thread limit gs:[504] (rt_sb_stack_err); no-op while both are 0.
// rt_sb_stk_release: unmap the sandbox stack (if any) and clear gs:[65472]; clobbers rax/rcx/rsi/rdi/r11.
func xaRtEmitSbStackHelpersOnto(acc any) any {
	return xaAsm(acc, label("rt_sb_stkchk"), push(0), movRgs(0, 65472), cmpRr(4, 0), pop(0), jcc("b", "rt_sandbox_stack_err"), push(0), movRgs(0, 504), cmpRr(4, 0), pop(0), jcc("be", "rt_sb_stack_err"), ret(), label("rt_sb_stk_release"), movRgs(0, 65472), cmpRi(0, 0), jcc("e", "rt_sbsr_ret"), movRi(1, 0), movGsr(65472, 1), movGsr(xaRtTlsSortkeysOff(), 1), movRr(7, 0), subRi(7, 131072), movRi(6, 16777216), movRi(0, 11), syscall(), label("rt_sbsr_ret"), ret())
}

// Sandbox entry: mmap the sandbox stack, publish its limit (gs:[65472] & gs:[504]), protect the guard,
// switch rsp onto it, then run the (compile + execute) phases of rt_b_xa_jit_sandbox there.
func xaRtEmitSbStackSetupOnto(acc any) any {
	return xaAsm(acc, movRi(0, 9), movRi(7, 0), movRi(6, 16777216), movRi(2, 3), movRi(10, 16418), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_rc_jit_oom"), movRr(7, 0), movRr(1, 0), addRi(1, 131072), movGsr(65472, 1), movGsr(504, 1), movGsr(xaRtTlsSortkeysOff(), 9), movRi(6, 65536), movRi(2, 0), movRi(0, 10), syscall(), cmpRi(0, 0), jcc("l", "rt_rc_jit_oom"), movRgs(0, 65472), addRi(0, 16646128), movRr(4, 0), xaRtEmitSandboxPart2Onto)
}

// Normal sandbox exit: back to the host stack (rbp - 320 matching xa-rt-pro-with 13 208), unmap the sandbox stack.
func xaRtEmitSbNormRelOnto(acc any) any {
	return xaAsm(acc, movRr(4, 5), subRi(4, 320), call("rt_sb_stk_release"), xaRtEmitSbNormArenaOnto, xaRtEmitSbRstStashOnto)
}

// Unwind: while the sandbox stack is live, format the error message on its (abandoned, empty) top so that
// the recursion checks stay meaningful; the host rsp is reinstated right before the longjmp.
func xaRtEmitSbUnwPickStkOnto(acc any) any {
	return xaAsm(acc, movRgs(8, 65472), cmpRi(8, 0), jcc("e", "rt_sbu_hoststk"), addRi(8, 16646128), movRr(4, 8), label("rt_sbu_hoststk"))
}

// xa-jit-call is refused while sandboxed code runs (gs:[320] == 2): a derived compile would escape caps/pure/fuel.
func xaRtEmitJcSbChkOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_jc_sb_forbid"))
}

// The low 12 bits identify the descriptor. The remaining bits carry its generation.
// Pinning holds the registry lock while obtaining a close-on-exec duplicate.
func xaRtEmitUxFdHelpersOnto(acc any) any {
	return xaAsm(acc, label("rt_ux_sb_chk"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_io_err"), ret(), label("rt_ux_fd_publish"), cmpRi(7, 4096), jcc("ae", "rt_ux_publish_close"), movRr(10, 7), leaRip(7, "rt_ux_fd_lock"), call("rt_act_spin_lock"), movRrip(0, "rt_ux_fd_generation"), movRi(1, 281474976710655), cmpRr(0, 1), jcc("ae", "rt_ux_publish_full"), addRi(0, 1), movRipr("rt_ux_fd_generation", 0), shlRi(0, 12), orRr(0, 10), leaRip(8, "rt_unix_fd_tab"), movXr64(8, 10, 0), shlRi(0, 3), jmp("rt_ux_unlock_return"), label("rt_ux_publish_full"), call("rt_act_spin_unlock"), movRr(7, 10), label("rt_ux_publish_close"), movRi(0, 3), syscall(), jmp("rt_ret_nil"), label("rt_ux_fd_pin"), movRi(2, 0), jmp("rt_ux_fd_get"), label("rt_ux_fd_remove"), movRi(2, 1), label("rt_ux_fd_get"), cmpRi(7, 4096), jcc("l", "rt_ux_fd_missing"), movRr(10, 7), andRi(10, 4095), movRr(1, 7), leaRip(7, "rt_ux_fd_lock"), call("rt_act_spin_lock"), leaRip(8, "rt_unix_fd_tab"), movRx64(0, 8, 10), cmpRr(0, 1), jcc("ne", "rt_ux_fd_unlock_missing"), cmpRi(2, 0), jcc("e", "rt_ux_dup"), movRi(0, 0), movXr64(8, 10, 0), movRr(0, 10), jmp("rt_ux_unlock_return"), label("rt_ux_dup"), push(6), movRr(7, 10), movRi(6, 1030), movRi(0, 72), syscall(), pop(6), jmp("rt_ux_unlock_return"), label("rt_ux_fd_unlock_missing"), movRi(0, -1), label("rt_ux_unlock_return"), leaRip(7, "rt_ux_fd_lock"), jmp("rt_act_spin_unlock"), label("rt_ux_fd_missing"), movRi(0, -1), ret())
}

// Verify socket(2) succeeded and its fd fits in the 4096-entry rt_unix_fd_tab registry.
func xaRtEmitUxSockStoreChkOnto(acc any) any {
	return xaAsm(acc, jcc("l", "rt_ux_ret_nil"), movMr(5, -48, 0), cmpRi(0, 4096), jcc("ae", "rt_ux_close_nil"))
}

// Retry connect(2) on EINTR (-4) for Unix-domain client connections.
func xaRtEmitUxcSyscallOnto(acc any) any {
	return xaAsm(acc, label("rt_uxc_conn"), syscall(), cmpRi(0, -4), jcc("ne", "rt_uxc_conn_done"), movRm(7, 5, -48), leaRm(6, 5, -176), movRi(2, 110), movRi(0, 42), jmp("rt_uxc_conn"), label("rt_uxc_conn_done"))
}

// Retry accept4(SOCK_CLOEXEC) on EINTR (-4) for Unix-domain server accept.
func xaRtEmitUxaSyscallOnto(acc any) any {
	return xaAsm(acc, label("rt_uxa_loop"), syscall(), cmpRi(0, -4), jcc("ne", "rt_uxa_done"), movRi(6, 0), movRi(2, 0), movRi(10, 524288), movRi(0, 288), jmp("rt_uxa_loop"), label("rt_uxa_done"))
}

// Bind failures never own the pathname. Later failures clean up only the
// socket inode observed after bind. The caller controls the socket directory;
// lstat and unlink are separate syscalls.
func xaRtEmitUxListenOnto(acc any) any {
	return xaAsm(acc, label("rt_b_unix_listen"), call("rt_ux_sb_chk"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), movRm(1, 7, 6), cmpRi(1, 1), jcc("l", "rt_ret_nil"), cmpRi(1, 107), jcc("g", "rt_ret_nil"), call("rt_check_no_nul"), xaRtProWith(4, 296), movMr(5, -40, 7), movRi(7, 1), movRi(6, 524289), movRi(2, 0), movRi(0, 41), syscall(), cmpRi(0, 0), xaRtEmitUxSockStoreChkOnto, movRm(7, 5, -40), leaRm(8, 5, -176), call("rt_unix_fill_sockaddr"), movRm(7, 5, -48), leaRm(6, 5, -176), movRi(2, 110), movRi(0, 49), syscall(), cmpRi(0, 0), jcc("l", "rt_ux_close_nil"), call("rt_uxl_stat"), cmpRi(0, 0), jcc("l", "rt_ux_close_nil"), movRm(0, 5, -320), movMr(5, -56, 0), movRm(0, 5, -312), movMr(5, -64, 0), movRm(7, 5, -40), leaRm(7, 7, 14), movRi(6, 384), movRi(0, 90), syscall(), cmpRi(0, 0), jcc("l", "rt_uxl_unlink_close"), movRm(7, 5, -48), movRi(6, 16), movRi(0, 50), syscall(), cmpRi(0, 0), jcc("l", "rt_uxl_unlink_close"), movRm(7, 5, -48), call("rt_ux_fd_publish"), cmpRi(0, 7), jcc("e", "rt_uxl_publish_failed"), xaRtEpiOnto, label("rt_uxl_publish_failed"), call("rt_uxl_unlink_owned"), jmp("rt_ux_ret_nil"), label("rt_uxl_unlink_close"), call("rt_uxl_unlink_owned"), jmp("rt_ux_close_nil"), label("rt_uxl_unlink_owned"), call("rt_uxl_stat"), cmpRi(0, 0), jcc("l", "rt_uxl_unlink_done"), movRm(0, 5, -320), movRm(1, 5, -56), cmpRr(0, 1), jcc("ne", "rt_uxl_unlink_done"), movRm(0, 5, -312), movRm(1, 5, -64), cmpRr(0, 1), jcc("ne", "rt_uxl_unlink_done"), movRm(7, 5, -40), leaRm(7, 7, 14), movRi(0, 87), syscall(), label("rt_uxl_unlink_done"), ret(), label("rt_uxl_stat"), movRm(7, 5, -40), leaRm(7, 7, 14), leaRm(6, 5, -320), movRi(0, 6), syscall(), cmpRi(0, 0), jcc("l", "rt_uxl_stat_done"), movRm(0, 5, -296), andRi(0, 61440), cmpRi(0, 49152), jcc("e", "rt_uxl_stat_done"), movRi(0, -1), label("rt_uxl_stat_done"), ret())
}

// Emit rt_ux_notnum, rt_unix_fill_sockaddr (AF_UNIX path copy), rt_b_unix_listen, and rt_b_unix_connect.
func xaRtEmitUnixSocketsOnto(acc any) any {
	return xaAsm(xaRtEmitUxFdHelpersOnto(acc), label("rt_ux_notnum"), leaRip(7, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_unix_fill_sockaddr"), movRi(1, 0), movRi(9, 0), label("rt_ufs_zloop"), cmpRi(1, 14), jcc("ae", "rt_ufs_copy"), movXr64(8, 1, 9), addRi(1, 1), jmp("rt_ufs_zloop"), label("rt_ufs_copy"), movRi(9, 1), movMr(8, 0, 9), movRm(1, 7, 6), leaRm(6, 7, 14), leaRm(7, 8, 2), repMovsb(), movRi(2, 0), movMr8(7, 0, 2), ret(), xaRtEmitUxListenOnto, label("rt_b_unix_connect"), call("rt_ux_sb_chk"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), movRm(1, 7, 6), cmpRi(1, 1), jcc("l", "rt_ret_nil"), cmpRi(1, 107), jcc("g", "rt_ret_nil"), call("rt_check_no_nul"), xaRtProWith(4, 152), movMr(5, -40, 7), movRi(7, 1), movRi(6, 524289), movRi(2, 0), movRi(0, 41), syscall(), cmpRi(0, 0), xaRtEmitUxSockStoreChkOnto, movRm(7, 5, -40), leaRm(8, 5, -176), call("rt_unix_fill_sockaddr"), movRm(7, 5, -48), leaRm(6, 5, -176), movRi(2, 110), movRi(0, 42), xaRtEmitUxcSyscallOnto, cmpRi(0, 0), jcc("l", "rt_ux_close_nil"), movRm(7, 5, -48), call("rt_ux_fd_publish"), xaRtEpiOnto, label("rt_ux_close_nil"), movRm(7, 5, -48), movRi(0, 3), syscall(), label("rt_ux_ret_nil"), movRi(0, 7), xaRtEpiOnto, xaRtEmitUnixSocketsRwOnto)
}

// Emit rt_b_unix_accept: pin listening fd, accept4(SOCK_CLOEXEC), close dup, and publish accepted fd with generation token.
func xaRtEmitUxAcceptOnto(acc any) any {
	return xaAsm(acc, label("rt_b_unix_accept"), call("rt_ux_sb_chk"), testRi(7, 7), jcc("ne", "rt_ux_notnum"), sarRi(7, 3), call("rt_ux_fd_pin"), cmpRi(0, 0), jcc("l", "rt_ret_nil"), movRr(7, 0), push(7), movRi(6, 0), movRi(2, 0), movRi(10, 524288), movRi(0, 288), xaRtEmitUxaSyscallOnto, pop(7), push(0), movRi(0, 3), syscall(), pop(0), cmpRi(0, 0), jcc("l", "rt_ret_nil"), movRr(7, 0), jmp("rt_ux_fd_publish"))
}

// The bounded reader counts raw bytes before LF, including a possible CR.
// It uses nonblocking recv and a monotonic deadline without changing socket flags.
func xaRtEmitUxReadLineOnto(acc any) any {
	return xaAsm(acc, label("rt_b_unix_read_line"), movRi(6, 16777216), movRi(2, -1), jmp("rt_url_prepare"), label("rt_b_unix_read_line_bounded"), movRr(0, 6), orRr(0, 2), testRi(0, 7), jcc("ne", "rt_ux_notnum"), sarRi(6, 3), sarRi(2, 3), cmpRi(6, 1), jcc("l", "rt_prim_oob"), cmpRi(6, 16777216), jcc("g", "rt_prim_oob"), cmpRi(2, 1), jcc("l", "rt_prim_oob"), cmpRi(2, 60000), jcc("g", "rt_prim_oob"), addRi(6, 1), imulRri(2, 2, 1000000), label("rt_url_prepare"), call("rt_ux_sb_chk"), testRi(7, 7), jcc("ne", "rt_ux_notnum"), sarRi(7, 3), xaRtProWith(3, 72), movMr(5, -64, 6), movMr(5, -80, 2), call("rt_ux_fd_pin"), cmpRi(0, 0), jcc("l", "rt_url_nil"), movMr(5, -40, 0), movRm(2, 5, -80), cmpRi(2, 0), jcc("l", "rt_url_map"), movRi(8, 4294967296), orRr(8, 0), movMr(5, -88, 8), call("rt_ux_now_ns"), cmpRi(0, 0), jcc("l", "rt_url_map_failed"), movRm(2, 5, -80), addRr(0, 2), jcc("o", "rt_url_map_failed"), movMr(5, -80, 0), label("rt_url_map"), movRi(7, 0), movRm(6, 5, -64), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), movRi(0, 9), syscall(), cmpRi(0, 0), jcc("l", "rt_url_map_failed"), movMr(5, -48, 0), movRi(0, 0), movMr(5, -56, 0), movMr(5, -72, 0), xaRtEmitUxReadBytesOnto)
}

// Emit blocking/nonblocking byte-read loop with poll timeout and LF detection for Unix-domain line readers.
func xaRtEmitUxReadBytesOnto(acc any) any {
	return xaAsm(acc, label("rt_url_read"), movRm(0, 5, -80), cmpRi(0, 0), jcc("l", "rt_url_args"), call("rt_url_time_left"), label("rt_url_args"), movRm(1, 5, -56), movRm(2, 5, -64), cmpRr(1, 2), jcc("ae", "rt_url_err_nil"), movRm(7, 5, -40), movRm(6, 5, -48), addRr(6, 1), movRi(2, 1), movRm(0, 5, -80), cmpRi(0, 0), jcc("l", "rt_url_blocking"), movRi(10, 64), movRi(8, 0), movRi(9, 0), movRi(0, 45), syscall(), cmpRi(0, -11), jcc("e", "rt_url_poll"), cmpRi(0, 0), jcc("e", "rt_url_err_nil"), jmp("rt_url_read_result"), label("rt_url_blocking"), movRi(0, 0), syscall(), label("rt_url_read_result"), cmpRi(0, -4), jcc("e", "rt_url_read"), cmpRi(0, 0), jcc("l", "rt_url_err_nil"), jcc("e", "rt_url_done"), movRi(8, 1), movMr(5, -72, 8), movRm(1, 5, -56), movRm(6, 5, -48), movzxRx8(2, 6, 1), cmpRi(2, 10), jcc("ne", "rt_url_next"), movRm(0, 5, -80), cmpRi(0, 0), jcc("l", "rt_url_done"), call("rt_url_time_left"), jmp("rt_url_done"), label("rt_url_next"), addRi(1, 1), movMr(5, -56, 1), jmp("rt_url_read"), label("rt_url_poll"), call("rt_url_time_left"), call("rt_ux_poll_with_timeout"), cmpRi(0, -4), jcc("e", "rt_url_read"), cmpRi(0, 0), jcc("g", "rt_url_read"), jmp("rt_url_err_nil"), xaRtEmitUxFinishReadOnto)
}

// Strip optional trailing CR, materialize string from mmap line buffer, unmap buffer, close pinned dup fd, and emit time-left guard.
func xaRtEmitUxFinishReadOnto(acc any) any {
	return xaAsm(acc, label("rt_url_done"), movRm(8, 5, -72), cmpRi(8, 0), jcc("ne", "rt_url_strip"), label("rt_url_err_nil"), call("rt_ux_release_line"), movRi(0, 11), movRm(7, 5, -48), movRm(6, 5, -64), syscall(), movRi(0, 7), xaRtEpiOnto, label("rt_url_strip"), call("rt_ux_release_line"), movRm(1, 5, -56), movRm(7, 5, -48), cmpRi(1, 0), jcc("le", "rt_url_mk"), movRr(2, 1), subRi(2, 1), movzxRx8(9, 7, 2), cmpRi(9, 13), jcc("ne", "rt_url_mk"), movRr(1, 2), label("rt_url_mk"), movRr(6, 1), call("rt_str_from_buf"), push(0), movRi(0, 11), movRm(7, 5, -48), movRm(6, 5, -64), syscall(), pop(0), xaRtEpiOnto, label("rt_url_map_failed"), call("rt_ux_release_line"), label("rt_url_nil"), movRi(0, 7), xaRtEpiOnto, label("rt_ux_release_line"), movRm(7, 5, -40), movRi(0, 3), syscall(), ret(), label("rt_url_time_left"), call("rt_ux_time_left"), cmpRi(0, 0), jcc("le", "rt_url_err_nil"), ret())
}

// Emit rt_ux_time_left, rt_ux_now_ns (CLOCK_MONOTONIC), and rt_ux_poll_with_timeout (round-up ns->ms poll) for bounded Unix socket I/O.
func xaRtEmitUxDeadlineOnto(acc any) any {
	return xaAsm(acc, label("rt_ux_time_left"), call("rt_ux_now_ns"), cmpRi(0, 0), jcc("l", "rt_ux_time_left_return"), movRm(8, 5, -80), subRr(8, 0), movRr(0, 8), label("rt_ux_time_left_return"), ret(), label("rt_ux_now_ns"), movRi(7, 1), leaRm(6, 5, -104), movRi(0, 228), syscall(), cmpRi(0, 0), jcc("l", "rt_ux_clock_return"), movRm(0, 5, -104), imulRri(0, 0, 1000000000), movRm(1, 5, -96), addRr(0, 1), label("rt_ux_clock_return"), ret(), label("rt_ux_poll_with_timeout"), addRi(0, 999999), cqo(), movRi(8, 1000000), idivR(8), movRr(2, 0), leaRm(7, 5, -88), movRi(6, 1), movRi(0, 7), syscall(), ret())
}

// Assemble Unix-domain socket accept, bounded/unbounded line read, deadline helpers, and Alien-S bounded write/close routines.
func xaRtEmitUnixSocketsRwOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtEmitUxAcceptOnto(__th_1)
	__th_3 := xaRtEmitUxReadLineOnto(__th_2)
	__th_4 := xaSysEmitGroup("ux-write-bounded", __th_3)
	__th_5 := xaRtEmitUxDeadlineOnto(__th_4)
	return xaSysEmitGroup("ux-write-close", __th_5)
}

// Emits x86-64 native assembly routines for sys-lstat, sys-readlink, and sys-getcwd.
func xaRtEmitSysP2Onto(acc any) any {
	return xaAsm(acc, label("rt_b_sys_lstat"), movRi(1, 2), call("rt_sb_chk_cap"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), xaRtProWith(4, 168), call("rt_check_no_nul"), leaRm(7, 7, 14), leaRm(6, 5, -208), movRi(0, 6), syscall(), cmpRi(0, 0), jcc("ge", "rt_b_sys_lstat_ok"), cmpRi(0, -2), jcc("e", "rt_b_sys_lstat_nil"), cmpRi(0, -20), jcc("e", "rt_b_sys_lstat_nil"), cmpRi(0, -36), jcc("e", "rt_b_sys_lstat_nil"), jmp("rt_io_err"), label("rt_b_sys_lstat_ok"), leaRm(8, 5, -184), movRi(9, 0), movRx32(1, 8, 9), movRr(2, 1), andRi(2, 61440), movRi(7, 7), cmpRi(2, 16384), jcc("ne", "rt_b_sys_lstat_notdir"), movRrip(7, "rt_val_t"), label("rt_b_sys_lstat_notdir"), movRi(6, 7), call("rt_b_cons"), movMr(5, -40, 0), leaRm(8, 5, -184), movRi(9, 0), movRx32(7, 8, 9), shlRi(7, 3), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), movRm(7, 5, -120), call("rt_i64_to_val"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), movMr(5, -40, 0), movRm(7, 5, -160), call("rt_i64_to_val"), movRr(7, 0), movRm(6, 5, -40), call("rt_b_cons"), xaRtEpiOnto, label("rt_b_sys_lstat_nil"), movRi(0, 7), xaRtEpiOnto, label("rt_b_sys_readlink"), movRi(1, 2), call("rt_sb_chk_cap"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), xaRtProWith(3, 4096), call("rt_check_no_nul"), leaRm(7, 7, 14), leaRm(6, 5, -4128), movRi(2, 4096), movRi(0, 89), syscall(), cmpRi(0, 0), jcc("l", "rt_b_sys_readlink_nil"), cmpRi(0, 4096), jcc("ge", "rt_b_sys_readlink_nil"), movRr(6, 0), leaRm(7, 5, -4128), call("rt_str_from_buf"), xaRtEpiOnto, label("rt_b_sys_readlink_nil"), movRi(0, 7), xaRtEpiOnto, label("rt_b_sys_getcwd"), movRi(1, 2), call("rt_sb_chk_cap"), xaRtProWith(3, 4096), leaRm(7, 5, -4128), movRi(6, 4096), movRi(0, 79), syscall(), cmpRi(0, 2), jcc("l", "rt_b_sys_getcwd_err"), leaRm(7, 5, -4128), movzxRm8(1, 7, 0), cmpRi(1, 47), jcc("ne", "rt_b_sys_getcwd_err"), subRi(0, 1), movRr(6, 0), call("rt_str_from_buf"), xaRtEpiOnto, label("rt_b_sys_getcwd_err"), jmp("rt_io_err"), label("rt_b_write_stdout"), movRi(1, 1), call("rt_sb_chk_cap"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), movRm(2, 7, 6), leaRm(6, 7, 14), movRi(7, 1), call("rt_write_all"), cmpRi(0, 0), jcc("l", "rt_io_err"), movRrip(0, "rt_val_t"), ret())
}

// Emit x86-64 native subprocess pipe helpers: child fd/signal/exec setup for rt_b_proc_spawn.
func xaRtEmitProcSpawnChildOnto(acc any) any {
	return xaAsm(acc, movRi(0, 0), movMr(5, -112, 0), movMr(5, -104, 0), movMr(5, -96, 0), movMr(5, -88, 0), movRi(7, 13), leaRm(6, 5, -112), movRi(2, 0), movRi(10, 8), movRi(0, 13), syscall(), movRi(7, 25), leaRm(6, 5, -112), movRi(2, 0), movRi(10, 8), movRi(0, 13), syscall(), leaRm(8, 5, -56), movRi(9, 0), movRx32(7, 8, 9), cmpRi(7, 0), jcc("ne", "rt_proc_sp_dup_in"), movRi(6, 2), movRi(2, 0), movRi(0, 72), syscall(), jmp("rt_proc_sp_in_ok"), label("rt_proc_sp_dup_in"), movRi(6, 0), movRi(0, 33), syscall(), label("rt_proc_sp_in_ok"), leaRm(8, 5, -64), movRi(9, 1), movRx32(7, 8, 9), cmpRi(7, 1), jcc("ne", "rt_proc_sp_dup_out"), movRi(6, 2), movRi(2, 0), movRi(0, 72), syscall(), jmp("rt_proc_sp_out_ok"), label("rt_proc_sp_dup_out"), movRi(6, 1), movRi(0, 33), syscall(), label("rt_proc_sp_out_ok"), leaRm(8, 5, -56), movRi(9, 0), movRx32(7, 8, 9), call("rt_os_close_gt2"), leaRm(8, 5, -56), movRi(9, 1), movRx32(7, 8, 9), call("rt_os_close_gt2"), leaRm(8, 5, -64), movRi(9, 0), movRx32(7, 8, 9), call("rt_os_close_gt2"), leaRm(8, 5, -64), movRi(9, 1), movRx32(7, 8, 9), call("rt_os_close_gt2"), movRm(8, 5, -2688), movRi(9, 0), label("rt_proc_sp_slash"), movzxRx8(0, 8, 9), cmpRi(0, 0), jcc("e", "rt_proc_sp_path"), cmpRi(0, 47), jcc("e", "rt_proc_sp_verbatim"), addRi(9, 1), cmpRi(9, 480), jcc("g", "rt_proc_sp_cdie"), jmp("rt_proc_sp_slash"), label("rt_proc_sp_verbatim"), movRm(7, 5, -2688), leaRm(6, 5, -2688), movRrip(2, "rt_cli_envp"), movRi(0, 59), syscall(), jmp("rt_proc_sp_cdie"), label("rt_proc_sp_path"), cmpRi(9, 0), jcc("e", "rt_proc_sp_cdie"), leaRip(7, "rt_cstr_pfx_usrbin"), movRm(6, 5, -2688), leaRm(2, 5, -624), leaRm(1, 5, -2688), call("rt_sexec_try_pfx"), leaRip(7, "rt_cstr_pfx_bin"), movRm(6, 5, -2688), leaRm(2, 5, -624), leaRm(1, 5, -2688), call("rt_sexec_try_pfx"), leaRip(7, "rt_cstr_pfx_usrlocbin"), movRm(6, 5, -2688), leaRm(2, 5, -624), leaRm(1, 5, -2688), call("rt_sexec_try_pfx"), label("rt_proc_sp_cdie"), movRm(8, 5, -2688), movRi(9, 0), movRi(10, 0), label("rt_proc_sp_nl"), movzxRx8(0, 8, 9), cmpRi(0, 0), jcc("e", "rt_proc_sp_nl_done"), cmpRi(0, 47), jcc("ne", "rt_proc_sp_nlc"), movRi(10, 1), label("rt_proc_sp_nlc"), addRi(9, 1), jmp("rt_proc_sp_nl"), label("rt_proc_sp_nl_done"), movRi(7, 2), leaRip(6, "rt_msg_pspawn_pre"), movRi(2, 28), movRi(0, 1), syscall(), movRi(7, 2), movRr(6, 8), movRr(2, 9), movRi(0, 1), syscall(), cmpRi(10, 0), jcc("e", "rt_proc_sp_hint"), leaRip(6, "rt_msg_sexec_post2"), movRi(2, 2), jmp("rt_proc_sp_dgw"), label("rt_proc_sp_hint"), leaRip(6, "rt_msg_sexec_post"), movRi(2, 89), label("rt_proc_sp_dgw"), movRi(7, 2), movRi(0, 1), syscall(), movRi(7, 127), movRi(0, 231), syscall())
}

// Emit x86-64 native rt_b_proc_spawn with 64-slot generation-pinned table reservation and zero-leak cleanup.
func xaRtEmitProcSpawnOnto(acc any) any {
	return xaAsm(acc, label("rt_proc_err_handle"), leaRip(7, "rt_msg_proc_handle"), jmp("rt_fatal"), label("rt_proc_err_full"), leaRip(7, "rt_msg_proc_full"), jmp("rt_fatal"), label("rt_b_proc_spawn"), movRi(1, 8), call("rt_sb_chk_cap"), movRr(0, 7), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_err_pair"), xaRtProWith(3, 2720), leaRm(8, 5, -2688), movRi(9, 0), label("rt_proc_sp_avloop"), movRr(0, 7), andRi(0, 7), cmpRi(0, 1), jcc("ne", "rt_proc_sp_avend"), cmpRi(9, 256), jcc("ge", "rt_prim_oob"), movRm(10, 7, 7), movRr(0, 10), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), push(7), push(8), push(9), subRi(4, 8), movRr(7, 10), call("rt_check_no_nul"), addRi(4, 8), pop(9), pop(8), pop(7), movRm(10, 7, 7), leaRm(10, 10, 14), movXr64(8, 9, 10), addRi(9, 1), movRm(7, 7, 15), jmp("rt_proc_sp_avloop"), label("rt_proc_sp_avend"), cmpRi(7, 7), jcc("ne", "rt_err_pair"), movRi(10, 0), movXr64(8, 9, 10), leaRip(7, "rt_proc_lock"), call("rt_act_spin_lock"), leaRip(8, "rt_proc_tab"), movRi(9, 0), label("rt_proc_sp_scan"), movRr(10, 9), shlRi(10, 5), movRr(0, 8), addRr(0, 10), movRm(1, 0, 0), cmpRi(1, 0), jcc("e", "rt_proc_sp_slot_ok"), addRi(9, 1), cmpRi(9, 64), jcc("b", "rt_proc_sp_scan"), label("rt_proc_sp_full_unlock"), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_proc_err_full"), label("rt_proc_sp_slot_ok"), movRrip(2, "rt_proc_generation"), movRi(1, 281474976710655), cmpRr(2, 1), jcc("ae", "rt_proc_sp_full_unlock"), addRi(2, 1), movRipr("rt_proc_generation", 2), shlRi(2, 6), orRr(2, 9), movMr(5, -40, 9), movMr(5, -48, 2), movRi(1, -1), movMr(0, 0, 1), movRi(2, 0), movMr(0, 8, 2), movMr(0, 16, 1), movMr(0, 24, 1), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), leaRm(7, 5, -56), movRi(6, 524288), movRi(0, 293), syscall(), cmpRi(0, 0), jcc("l", "rt_proc_sp_err_slot"), leaRm(7, 5, -64), movRi(6, 524288), movRi(0, 293), syscall(), cmpRi(0, 0), jcc("l", "rt_proc_sp_err_p1"), movRi(0, 57), syscall(), cmpRi(0, 0), jcc("l", "rt_proc_sp_err_p2"), cmpRi(0, 0), jcc("ne", "rt_proc_sp_parent"), xaRtEmitProcSpawnChildOnto, label("rt_proc_sp_err_p2"), leaRm(8, 5, -64), movRi(9, 0), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRm(8, 5, -64), movRi(9, 1), movRx32(7, 8, 9), movRi(0, 3), syscall(), label("rt_proc_sp_err_p1"), leaRm(8, 5, -56), movRi(9, 0), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRm(8, 5, -56), movRi(9, 1), movRx32(7, 8, 9), movRi(0, 3), syscall(), label("rt_proc_sp_err_slot"), leaRip(7, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(9, 5, -40), shlRi(9, 5), leaRip(8, "rt_proc_tab"), addRr(8, 9), movRi(0, 0), movMr(8, 0, 0), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_io_err"), label("rt_proc_sp_parent"), movMr(5, -72, 0), leaRm(8, 5, -56), movRi(9, 0), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRm(8, 5, -64), movRi(9, 1), movRx32(7, 8, 9), movRi(0, 3), syscall(), leaRm(8, 5, -56), movRi(9, 1), movRx32(0, 8, 9), movMr(5, -80, 0), leaRm(8, 5, -64), movRi(9, 0), movRx32(0, 8, 9), movMr(5, -88, 0), leaRip(7, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(9, 5, -40), shlRi(9, 5), leaRip(8, "rt_proc_tab"), addRr(8, 9), movRm(0, 5, -72), movMr(8, 8, 0), movRm(0, 5, -80), movMr(8, 16, 0), movRm(0, 5, -88), movMr(8, 24, 0), movRm(0, 5, -48), movMr(8, 0, 0), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(0, 5, -48), shlRi(0, 3), xaRtEpiOnto)
}

// Emit x86-64 native rt_b_proc_write, rt_b_proc_read_line, and rt_b_proc_wait over the generation-pinned process table.
// proc-read-line raises the 16 MiB overflow error again on a handle whose out_r carries the bit-32 poison flag.
func xaRtEmitProcIoWaitOnto(acc any) any {
	return xaAsm(acc, label("rt_b_proc_write"), movRi(1, 8), call("rt_sb_chk_cap"), movRr(0, 7), testRi(0, 7), jcc("ne", "rt_proc_err_handle"), sarRi(7, 3), cmpRi(7, 64), jcc("l", "rt_proc_err_handle"), cmpRi(6, 7), jcc("e", "rt_proc_wr_eof"), movRr(0, 6), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_os_notstr"), xaRtProWith(3, 32), movMr(5, -64, 7), leaRm(8, 6, 14), movMr(5, -48, 8), movRm(9, 6, 6), movMr(5, -56, 9), leaRip(7, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8, 5, -64), movRr(9, 8), andRi(9, 63), shlRi(9, 5), leaRip(10, "rt_proc_tab"), addRr(10, 9), movRm(0, 10, 0), cmpRr(0, 8), jcc("ne", "rt_proc_wr_bad_unlock"), movRm(7, 10, 16), cmpRi(7, 0), jcc("l", "rt_proc_wr_closed_unlock"), movRi(6, 1030), movRi(2, 0), movRi(0, 72), syscall(), movMr(5, -40, 0), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(0, 5, -40), cmpRi(0, 0), jcc("l", "rt_io_err"), label("rt_proc_wr_loop"), movRm(2, 5, -56), cmpRi(2, 0), jcc("le", "rt_proc_wr_ok"), movRm(7, 5, -40), movRm(6, 5, -48), movRi(0, 1), syscall(), cmpRi(0, -4), jcc("e", "rt_proc_wr_loop"), cmpRi(0, 0), jcc("le", "rt_proc_wr_err"), movRm(8, 5, -48), addRr(8, 0), movMr(5, -48, 8), movRm(8, 5, -56), subRr(8, 0), movMr(5, -56, 8), jmp("rt_proc_wr_loop"), label("rt_proc_wr_ok"), movRm(7, 5, -40), movRi(0, 3), syscall(), movRrip(0, "rt_val_t"), xaRtEpiOnto, label("rt_proc_wr_err"), movRm(7, 5, -40), movRi(0, 3), syscall(), jmp("rt_io_err"), label("rt_proc_wr_bad_unlock"), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_proc_err_handle"), label("rt_proc_wr_closed_unlock"), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_io_err"), label("rt_proc_wr_eof"), xaRtProWith(3, 16), movMr(5, -40, 7), leaRip(7, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8, 5, -40), movRr(9, 8), andRi(9, 63), shlRi(9, 5), leaRip(10, "rt_proc_tab"), addRr(10, 9), movRm(0, 10, 0), cmpRr(0, 8), jcc("ne", "rt_proc_wr_bad_unlock"), movRm(2, 10, 16), movRi(1, -1), movMr(10, 16, 1), movMr(5, -48, 2), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(7, 5, -48), cmpRi(7, 0), jcc("l", "rt_proc_wr_eof_done"), movRi(0, 3), syscall(), label("rt_proc_wr_eof_done"), movRrip(0, "rt_val_t"), xaRtEpiOnto, label("rt_b_proc_read_line"), movRi(1, 8), call("rt_sb_chk_cap"), movRr(0, 7), testRi(0, 7), jcc("ne", "rt_proc_err_handle"), sarRi(7, 3), cmpRi(7, 64), jcc("l", "rt_proc_err_handle"), xaRtProWith(3, 16), movMr(5, -40, 7), movMr(5, -48, 7), leaRip(7, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8, 5, -40), movRr(9, 8), andRi(9, 63), shlRi(9, 5), leaRip(10, "rt_proc_tab"), addRr(10, 9), movRm(0, 10, 0), cmpRr(0, 8), jcc("ne", "rt_proc_wr_bad_unlock"), movRm(7, 10, 24), cmpRi(7, 0), jcc("l", "rt_proc_wr_closed_unlock"), movRr(0, 7), shrRi(0, 32), cmpRi(0, 0), jcc("ne", "rt_proc_rd_poison_unlock"), movRi(6, 1030), movRi(2, 0), movRi(0, 72), syscall(), movMr(5, -40, 0), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(7, 5, -40), cmpRi(7, 0), jcc("l", "rt_io_err"), movRr(8, 7), addRi(8, 1), movGsr(65520, 8), movRm(6, 5, -48), call("rt_fd_read_line"), movRr(14, 0), movRi(8, 0), movGsr(65520, 8), movRm(7, 5, -40), movRi(0, 3), syscall(), movRr(0, 14), xaRtEpiOnto, label("rt_proc_rd_poison_unlock"), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), leaRip(7, "rt_msg_rl_toolarge"), jmp("rt_fatal"), xaRtEmitProcWaitOnto)
}

// Emit rt_b_proc_wait: reserve the slot (handle -1), close the child's stdin, drain its stdout to EOF through a reused
// 2 KiB stack buffer (no SIGPIPE for a still-writing child), reap with wait4, then close stdout and free the slot.
func xaRtEmitProcWaitOnto(acc any) any {
	return xaAsm(acc, label("rt_b_proc_wait"), movRi(1, 8), call("rt_sb_chk_cap"), movRr(0, 7), testRi(0, 7), jcc("ne", "rt_proc_err_handle"), sarRi(7, 3), cmpRi(7, 64), jcc("l", "rt_proc_err_handle"), xaRtProWith(3, 2096), movMr(5, -40, 7), leaRip(7, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8, 5, -40), movRr(9, 8), andRi(9, 63), shlRi(9, 5), leaRip(10, "rt_proc_tab"), addRr(10, 9), movRm(0, 10, 0), cmpRr(0, 8), jcc("ne", "rt_proc_wr_bad_unlock"), movMr(5, -72, 10), movRm(1, 10, 8), movMr(5, -40, 1), movRm(1, 10, 16), movMr(5, -48, 1), movRm(1, 10, 24), cmpRi(1, 0), jcc("l", "rt_proc_wt_or_ok"), andRi(1, 2147483647), label("rt_proc_wt_or_ok"), movMr(5, -56, 1), movRi(1, -1), movMr(10, 0, 1), movMr(10, 16, 1), movMr(10, 24, 1), movRi(1, 0), movMr(10, 8, 1), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(7, 5, -48), cmpRi(7, 0), jcc("l", "rt_proc_wt_drain"), movRi(0, 3), syscall(), label("rt_proc_wt_drain"), movRm(7, 5, -56), cmpRi(7, 0), jcc("l", "rt_proc_wt_wait"), leaRm(6, 5, -2128), movRi(2, 2048), movRi(0, 0), syscall(), cmpRi(0, -4), jcc("e", "rt_proc_wt_drain"), cmpRi(0, 0), jcc("g", "rt_proc_wt_drain"), label("rt_proc_wt_wait"), movRi(0, 0), movMr(5, -64, 0), label("rt_proc_wt_w4"), movRm(7, 5, -40), leaRm(6, 5, -64), movRi(2, 0), movRi(10, 0), movRi(0, 61), syscall(), cmpRi(0, -4), jcc("e", "rt_proc_wt_w4"), movMr(5, -80, 0), movRm(7, 5, -56), cmpRi(7, 0), jcc("l", "rt_proc_wt_rel"), movRi(0, 3), syscall(), label("rt_proc_wt_rel"), leaRip(7, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(10, 5, -72), movRi(1, 0), movMr(10, 0, 1), leaRip(7, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(0, 5, -80), cmpRi(0, 0), jcc("l", "rt_io_err"), movRm(0, 5, -64), andRi(0, 65535), movRr(1, 0), andRi(1, 127), cmpRi(1, 0), jcc("ne", "rt_proc_wt_sig"), shrRi(0, 8), andRi(0, 255), jmp("rt_proc_wt_ret"), label("rt_proc_wt_sig"), movRr(0, 1), addRi(0, 128), label("rt_proc_wt_ret"), shlRi(0, 3), xaRtEpiOnto)
}

// Assemble OS builtins (Alien-S os-cold group: env/clock/exec/fs), Unix sockets, and streaming proc-* pipe builtins.
func xaRtEmitOsBuiltinsOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaSysEmitGroup("os-cold", __th_1)
	__th_3 := xaRtEmitUnixSocketsOnto(__th_2)
	__th_4 := xaRtEmitSysP2Onto(__th_3)
	__th_5 := xaRtEmitProcSpawnOnto(__th_4)
	return xaRtEmitProcIoWaitOnto(__th_5)
}

// Unwind any active with-arena frames above the target rbp when unwinding outside a dedicated sandbox stack.
func xaRtEmitSbUnwindArenaOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 65472), cmpRi(0, 0), jcc("ne", "rt_sbu_noarena"), movRgs(0, 65496), cmpRi(0, 0), jcc("e", "rt_sbu_noarena"), push(7), push(6), push(2), subRi(4, 8), movRr(7, 5), movRi(6, 0), call("rt_arena_unwind_to"), addRi(4, 8), pop(2), pop(6), pop(7), label("rt_sbu_noarena"))
}

// Unwind any with-arena frames leaked inside a failed sandbox invocation and mark the enclosing arena dirty.
func xaRtEmitSbCatchArenaOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 65496), movRm(7, 5, -320), cmpRr(0, 7), jcc("be", "rt_sbc_noarena"), movRi(6, 1), call("rt_arena_unwind_to_depth"), label("rt_sbc_noarena"))
}

// Unwind any with-arena frames left open at normal sandbox exit without dirtying outer arenas.
func xaRtEmitSbNormArenaOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 65496), movRm(7, 5, -320), cmpRr(0, 7), jcc("be", "rt_sbnr_noarena"), movRi(6, 0), call("rt_arena_unwind_to_depth"), label("rt_sbnr_noarena"))
}

// Emit rt_gc_sync_arenas: rebase every active arena frame's nursery mark to the fresh nursery base after GC.
func xaRtEmitGcSyncArenasOnto(acc any) any {
	return xaAsm(acc, label("rt_gc_sync_arenas"), movRgs(0, 65496), cmpRi(0, 0), jcc("e", "rt_gcsa_done"), movGsr(65488, 14), movRgs(1, 0), addRi(1, 63424), movRi(2, 0), label("rt_gcsa_loop"), cmpRr(2, 0), jcc("ae", "rt_gcsa_done"), movMr(1, 0, 14), addRi(1, 32), addRi(2, 1), jmp("rt_gcsa_loop"), label("rt_gcsa_done"), ret())
}

// Emit rt_old_alloc: bump-allocate directly in old space (triggering major GC if full) for arena-escaping value evacuation.
func xaRtEmitOldAllocOnto(acc any) any {
	return xaAsm(acc, label("rt_old_alloc"), cmpRi(7, 536870912), jcc("a", "rt_prim_oob"), movRgs(0, 56), movRr(1, 0), addRr(1, 7), movRgs(2, 48), cmpRr(1, 2), jcc("a", "rt_oa_slow"), movGsr(56, 1), movRgs(8, 176), addRr(8, 7), movGsr(176, 8), ret(), label("rt_oa_slow"), xaRtProWith(3, 16), movMr(5, -40, 7), movRi(7, -1), call("rt_gc"), movRm(7, 5, -40), movRgs(0, 56), movRr(1, 0), addRr(1, 7), movRgs(2, 48), cmpRr(1, 2), jcc("a", "rt_io_err"), movGsr(56, 1), movRgs(8, 176), addRr(8, 7), movGsr(176, 8), xaRtEpiOnto)
}

// Emit rt_arena_enter: push a 32-byte arena frame (nursery mark, GC count, catch-return ptr, rbp) onto TLS+63424 (max depth 64).
func xaRtEmitArenaEnterOnto(acc any) any {
	return xaAsm(acc, label("rt_arena_enter"), movRgs(0, 65496), cmpRi(0, 64), jcc("ae", "rt_err_arena_depth"), movRr(1, 0), shlRi(1, 5), movRgs(2, 0), addRr(1, 2), leaRm(1, 1, 63424), movMr(1, 0, 12), movRgs(2, 144), movMr(1, 8, 2), movRgs(2, 208), shlRi(2, 1), movMr(1, 16, 2), movMr(1, 24, 5), movGsr(65488, 12), addRi(0, 1), movGsr(65496, 0), movRi(0, 7), ret())
}

// Emit rt_arena_unwind_to_depth: truncate the arena stack to a saved depth and optionally mark the outer arena dirty.
func xaRtEmitArenaUnwindDepthOnto(acc any) any {
	return xaAsm(acc, label("rt_arena_unwind_to_depth"), movRgs(0, 65496), cmpRr(0, 7), jcc("be", "rt_aud_ret"), movGsr(65496, 7), cmpRi(7, 0), jcc("ne", "rt_aud_outer"), movRi(10, 0), movGsr(65488, 10), ret(), label("rt_aud_outer"), movRr(1, 7), subRi(1, 1), shlRi(1, 5), movRgs(8, 0), addRr(1, 8), leaRm(1, 1, 63424), movRm(10, 1, 0), movGsr(65488, 10), cmpRi(6, 0), jcc("e", "rt_aud_ret"), movRm(10, 1, 16), orRi(10, 1), movMr(1, 16, 10), label("rt_aud_ret"), ret())
}

// Emit rt_arena_unwind_to: pop arena frames belonging to unwound stack/catch-return frames and dirty the surviving outer arena.
func xaRtEmitArenaUnwindOnto(acc any) any {
	return xaAsm(acc, label("rt_arena_unwind_to"), movRgs(0, 65496), movRgs(8, 0), addRi(8, 63424), label("rt_auw_loop"), cmpRi(0, 0), jcc("be", "rt_auw_done"), movRr(1, 0), subRi(1, 1), shlRi(1, 5), addRr(1, 8), movRm(10, 1, 24), cmpRr(10, 7), jcc("b", "rt_auw_pop"), jcc("a", "rt_auw_mark_outer"), cmpRi(6, 0), jcc("e", "rt_auw_mark_outer"), movRm(11, 1, 16), shrRi(11, 1), cmpRr(11, 6), jcc("b", "rt_auw_mark_outer"), label("rt_auw_pop"), subRi(0, 1), jmp("rt_auw_loop"), label("rt_auw_mark_outer"), movRm(11, 1, 16), orRi(11, 1), movMr(1, 16, 11), movRm(10, 1, 0), jmp("rt_auw_store"), label("rt_auw_done"), movRi(10, 0), label("rt_auw_store"), movGsr(65496, 0), movGsr(65488, 10), ret(), xaRtEmitArenaUnwindDepthOnto)
}

// When the outermost with-arena has exited (depth now 0) outside the sandbox and r12 is at or below the main nursery's
// base + TLS[32], drop any region growth (TLS[24] = r13 = that soft end, only when TLS[24] is above it), so code after
// the scope does not inherit the grown nursery. Scratch registers ra/rb only; lbl must be unique. Error unwinds
// (rt_arena_unwind_to*) leave the shrink to the next GC, which keeps r13 consistent with the sandbox's saved TLS[368].
func xaRtEmitArenaExitShrinkOnto(lbl any, ra any, rb any, acc any) any {
	return xaAsm(acc, movRgs(ra, 65496), cmpRi(ra, 0), jcc("ne", lbl), movRgs(ra, 320), cmpRi(ra, 2), jcc("e", lbl), movRgs(ra, 16), movRrip(rb, "rt_nur_rsv_base"), cmpRr(ra, rb), jcc("ne", lbl), movRgs(rb, 32), addRr(ra, rb), cmpRr(12, ra), jcc("a", lbl), movRgs(rb, 24), cmpRr(rb, ra), jcc("be", lbl), movGsr(24, ra), movRr(13, ra), label(lbl))
}

// Emit rt_arena_do_reset: rewind bump pointer r12 back to the arena mark, charging sandbox used bytes before reclaiming nursery space.
func xaRtEmitArenaResetOnto(acc any) any {
	return xaAsm(acc, label("rt_arena_do_reset"), movRgs(1, 320), cmpRi(1, 2), jcc("e", "rt_drst_sb"), movRr(12, 7), xaRtEmitArenaExitShrinkOnto("rt_drst_nshr", 1, 2), ret(), label("rt_drst_sb"), movRgs(2, 408), cmpRr(12, 2), jcc("be", "rt_drst_set408"), movRr(8, 12), subRr(8, 2), movRgs(9, 336), cmpRr(8, 9), jcc("a", "rt_drst_mem_err"), subRr(9, 8), movGsr(336, 9), label("rt_drst_set408"), movGsr(408, 7), movRr(12, 7), movRgs(13, 368), movRgs(8, 336), movRr(9, 13), subRr(9, 12), cmpRr(8, 9), jcc("ae", "rt_drst_done"), movRr(13, 12), addRr(13, 8), label("rt_drst_done"), ret(), label("rt_drst_mem_err"), movRi(9, 0), movGsr(336, 9), jmp("rt_sandbox_mem_err"))
}

// Emit rt_arena_evac_copy: Cheney-copy an arena-allocated object into old space via rt_old_alloc with forwarding pointers.
func xaRtEmitArenaEvacOnto(acc any) any {
	return xaAsm(acc, label("rt_arena_evac_copy"), movRr(0, 7), testRi(7, 7), jcc("e", "rt_aev_ret"), movRr(1, 7), andRi(1, 7), cmpRi(1, 7), jcc("e", "rt_aev_ret"), movRr(6, 7), andRi(6, -8), cmpRr(6, 14), jcc("b", "rt_aev_ret"), cmpRr(6, 15), jcc("ae", "rt_aev_ret"), movRm(2, 6, 0), testRi(2, 7), jcc("e", "rt_aev_move"), movRr(0, 2), ret(), label("rt_aev_move"), movRr(8, 2), shrRi(8, 8), push(6), push(8), push(1), movRr(7, 8), call("rt_old_alloc"), pop(10), pop(8), pop(6), movRr(9, 6), movRr(2, 0), movRr(7, 0), movRr(1, 8), shrRi(1, 3), repMovsq(), movRr(0, 2), orRr(0, 10), movMr(9, 0, 0), label("rt_aev_ret"), ret(), xaRtEmitArenaScanOnto)
}

// Emit rt_arena_scan_range: evacuate every pointer slot in an evacuated old-space object and record write barriers via rt_rem_slot.
func xaRtEmitArenaScanOnto(acc any) any {
	return xaAsm(acc, label("rt_arena_scan_range"), label("rt_asr_loop"), cmpRr(11, 10), jcc("ae", "rt_asr_done"), push(10), push(11), subRi(4, 8), movRm(7, 11, 0), call("rt_arena_evac_copy"), movRm(7, 4, 8), movRr(6, 0), call("rt_rem_slot"), addRi(4, 8), pop(11), pop(10), addRi(11, 8), jmp("rt_asr_loop"), label("rt_asr_done"), ret())
}

// Emit rt_arena_exit entry: bypass arena rewind (marking outer arena dirty) when returning multiple values.
func xaRtEmitArenaExitMvOnto(acc any) any {
	return xaAsm(acc, label("rt_arena_exit"), leaRm(10, 4, 8), movRgs(9, 224), cmpRr(9, 10), jcc("ne", "rt_ae_single"), movRgs(9, 216), cmpRi(9, 1), jcc("le", "rt_ae_single"), label("rt_arena_exit_mv"), movRgs(0, 65496), cmpRi(0, 0), jcc("e", "rt_ae_mv_ret"), subRi(0, 1), movGsr(65496, 0), cmpRi(0, 0), jcc("e", "rt_ae_mv_zmark"), movRr(10, 0), shlRi(10, 5), movRgs(11, 0), addRr(11, 10), leaRm(11, 11, 63424), movRm(9, 11, -32), movGsr(65488, 9), movRm(9, 11, -16), orRi(9, 1), movMr(11, -16, 9), jmp("rt_ae_mv_ret"), label("rt_ae_mv_zmark"), movRi(9, 0), movGsr(65488, 9), xaRtEmitArenaExitShrinkOnto("rt_ae_mv_nshr", 9, 10), label("rt_ae_mv_ret"), movRr(0, 7), ret(), label("rt_ae_single"))
}

// Emit rt_arena_exit: pop arena frame, fast-reset r12 if clean and return value is outside arena, or evacuate return graph if inside.
func xaRtEmitArenaExitOnto(acc any) any {
	return xaAsm(acc, xaRtEmitArenaExitMvOnto, movRgs(0, 65496), cmpRi(0, 0), jcc("ne", "rt_ae_pop"), movRr(0, 7), ret(), label("rt_ae_pop"), subRi(0, 1), movGsr(65496, 0), movRr(1, 0), shlRi(1, 5), movRgs(8, 0), addRr(8, 1), leaRm(8, 8, 63424), movRm(9, 8, 0), movRm(10, 8, 8), movRm(11, 8, 16), cmpRi(0, 0), jcc("e", "rt_ae_zero_mark"), movRm(1, 8, -32), jmp("rt_ae_set_mark"), label("rt_ae_zero_mark"), movRi(1, 0), label("rt_ae_set_mark"), movGsr(65488, 1), testRi(11, 1), jcc("e", "rt_ae_chk_gc"), cmpRi(0, 0), jcc("e", "rt_ae_ret_unchanged"), movRm(1, 8, -16), orRi(1, 1), movMr(8, -16, 1), jmp("rt_ae_ret_unchanged"), label("rt_ae_chk_gc"), movRgs(1, 144), cmpRr(10, 1), jcc("ne", "rt_ae_ret_unchanged"), cmpRr(12, 9), jcc("be", "rt_ae_ret_unchanged"), testRi(7, 7), jcc("e", "rt_ae_fast_reset"), movRr(1, 7), andRi(1, 7), cmpRi(1, 7), jcc("e", "rt_ae_fast_reset"), movRr(2, 7), andRi(2, -8), cmpRr(2, 9), jcc("b", "rt_ae_fast_reset"), cmpRr(2, 12), jcc("ae", "rt_ae_fast_reset"), jmp("rt_ae_evac"), label("rt_ae_fast_reset"), movRr(0, 7), movRr(7, 9), jmp("rt_arena_do_reset"), label("rt_ae_ret_unchanged"), xaRtEmitArenaExitShrinkOnto("rt_ae_nshr", 10, 11), movRr(0, 7), ret(), xaRtEmitArenaEvacMainOnto)
}

// Emit rt_ae_evac: trigger major GC if old space lacks room for worst-case arena evacuation, else enter Cheney evacuation.
func xaRtEmitArenaEvacMainOnto(acc any) any {
	return xaAsm(acc, label("rt_ae_evac"), xaRtProWith(4, 40), movMr(5, -40, 7), movMr(5, -48, 9), movMr(5, -56, 12), movRr(14, 9), movRr(15, 12), movRgs(0, 56), movRr(1, 15), subRr(1, 14), addRr(0, 1), movRgs(2, 48), cmpRr(0, 2), jcc("be", "rt_ae_do_evac"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_ae_pf_nogas"), movRgs(0, 408), cmpRr(12, 0), jcc("be", "rt_ae_pf_nogas"), movRr(1, 12), subRr(1, 0), movRgs(8, 336), cmpRr(1, 8), jcc("a", "rt_sandbox_mem_err"), subRr(8, 1), movGsr(336, 8), movGsr(408, 12), label("rt_ae_pf_nogas"), movRi(7, -1), call("rt_gc"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_ae_pf_done"), movGsr(368, 13), movGsr(408, 12), movRr(7, 12), call("rt_arena_do_reset"), label("rt_ae_pf_done"), movRm(0, 5, -40), xaRtEpiOnto, xaRtEmitArenaCheneyOnto)
}

// Emit rt_ae_do_evac: BFS Cheney-scan evacuated return graph in old space, charge sandbox memory, dirty outer arena, and rewind r12.
func xaRtEmitArenaCheneyOnto(acc any) any {
	return xaAsm(acc, label("rt_ae_do_evac"), movRgs(3, 56), movMr(5, -64, 3), movRm(7, 5, -40), call("rt_arena_evac_copy"), movMr(5, -40, 0), label("rt_ae_cheney"), movRgs(1, 56), cmpRr(3, 1), jcc("ae", "rt_ae_evac_done"), movRm(0, 3, 0), movRr(1, 0), shrRi(1, 8), addRr(1, 3), movMr(5, -72, 1), andRi(0, 248), cmpRi(0, 8), jcc("e", "rt_ae_ch_pair"), xaRtEmitSlot8BranchesOnto("rt_ae_ch_cell"), cmpRi(0, 32), jcc("e", "rt_ae_ch_clo"), cmpRi(0, 104), jcc("e", "rt_ae_ch_vec"), cmpRi(0, 168), jcc("e", "rt_ae_ch_s16"), cmpRi(0, 232), jcc("e", "rt_ae_ch_hnode"), movRm(3, 5, -72), jmp("rt_ae_cheney"), label("rt_ae_ch_hnode"), movRm(10, 5, -72), leaRm(11, 3, 16), jmp("rt_ae_ch_scan"), label("rt_ae_ch_vec"), movRm(10, 3, 8), shlRi(10, 3), leaRm(11, 3, 16), addRr(10, 11), jmp("rt_ae_ch_scan"), label("rt_ae_ch_s16"), leaRm(11, 3, 16), leaRm(10, 3, 24), jmp("rt_ae_ch_scan"), label("rt_ae_ch_pair"), leaRm(11, 3, 8), leaRm(10, 3, 24), jmp("rt_ae_ch_scan"), label("rt_ae_ch_cell"), leaRm(11, 3, 8), leaRm(10, 3, 16), jmp("rt_ae_ch_scan"), label("rt_ae_ch_clo"), movRm(10, 3, 24), addRi(10, 1), shlRi(10, 3), leaRm(11, 3, 32), addRr(10, 11), label("rt_ae_ch_scan"), call("rt_arena_scan_range"), movRm(3, 5, -72), jmp("rt_ae_cheney"), label("rt_ae_evac_done"), movRgs(8, 56), movRm(9, 5, -64), subRr(8, 9), movRgs(1, 320), cmpRi(1, 2), jcc("ne", "rt_ae_nosb"), movRgs(9, 336), cmpRr(8, 9), jcc("a", "rt_sandbox_mem_err"), subRr(9, 8), movGsr(336, 9), label("rt_ae_nosb"), movRgs(8, 65496), cmpRi(8, 0), jcc("e", "rt_ae_noouter"), subRi(8, 1), shlRi(8, 5), movRgs(9, 0), addRr(8, 9), leaRm(8, 8, 63424), movRm(9, 8, 16), orRi(9, 1), movMr(8, 16, 9), label("rt_ae_noouter"), movRm(0, 5, -40), movRm(7, 5, -48), call("rt_arena_do_reset"), xaRtEpiOnto)
}

// Assemble the scoped with-arena nursery-rewind and return-value evacuation runtime subsystem.
func xaRtEmitArenaOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtEmitGcSyncArenasOnto(__th_1)
	__th_3 := xaRtEmitOldAllocOnto(__th_2)
	__th_4 := xaRtEmitArenaEnterOnto(__th_3)
	__th_5 := xaRtEmitArenaUnwindOnto(__th_4)
	__th_6 := xaRtEmitArenaResetOnto(__th_5)
	__th_7 := xaRtEmitArenaEvacOnto(__th_6)
	return xaRtEmitArenaExitOnto(__th_7)
}

// Top-level emitter assembling _start/CLI, syscalls, CPUID, perm/2-gen GC, arenas, symbols, strings, file/console I/O, parser, JIT, sandbox, profiler, and OS/Unix sockets.
func xaRtEmitGcioAllOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtEmitStartCliOnto(__th_1)
	__th_3 := xaRtEmitSysHelpersOnto(__th_2)
	__th_4 := xaRtEmitCpuDetectOnto(__th_3)
	__th_5 := xaRtEmitPermAllocOnto(__th_4)
	__th_6 := xaRtEmitGcAllocOnto(__th_5)
	__th_7 := xaRtEmitArenaOnto(__th_6)
	__th_8 := xaRtEmitInitOnto(__th_7)
	__th_9 := xaRtEmitSymbolsOnto(__th_8)
	__th_10 := xaRtEmitStringsOnto(__th_9)
	__th_11 := xaRtEmitStringExtOnto(__th_10)
	__th_12 := xaRtEmitFileIoOnto(__th_11)
	__th_13 := xaRtEmitConsoleIoOnto(__th_12)
	__th_14 := xaRtEmitManifestReplPart1Onto(__th_13)
	__th_15 := xaRtEmitFastParserPart1Onto(__th_14)
	__th_16 := xaRtEmitJitCallOnto(__th_15)
	__th_17 := xaRtEmitSandboxAllOnto(__th_16)
	__th_18 := xaRtEmitProfileDaemonOnto(__th_17)
	return xaRtEmitOsBuiltinsOnto(__th_18)
}

// Non-blocking opens: read-file / write-file open with O_NONBLOCK so that opening a FIFO or device with no peer can never
// hang the host. Sandboxed code keeps the regular-file-only contract (non-regular targets are rejected after fstat);
// unrestricted code gets the blocking mode back via fcntl(F_SETFL, 0) before any I/O on a non-regular file.
func xaRtSbNbFlag(flags any, buf any) any {
	return xaAsm(buf, movRi(6, flags), movRgs(1, 320), cmpRi(1, 2), jcc("ne", alCat("rt_nbf_", alStr(flags))), orRi(6, 2048), label(alCat("rt_nbf_", alStr(flags))))
}

// Clamp each streaming read-file chunk request to at most 64 KiB.
func xaRtRfClamp(buf any) any {
	return xaAsm(buf, cmpRi(2, 65536), jcc("be", "rt_rf_sclamp"), movRi(2, 65536), label("rt_rf_sclamp"))
}

// write frame: fd at [rbp-56]; fstat buffer at [rbp-216] (st_mode at [rbp-192]). Only sandboxed opens are O_NONBLOCK
// (see xa-rt-sb-nb-flag) and must be regular files; unrestricted code keeps the blocking open of FIFOs/devices.
func xaRtWcfNbchk(buf any) any {
	return xaAsm(buf, movRgs(1, 320), cmpRi(1, 2), jcc("ne", "rt_wcf_nb_ok"), movRr(7, 0), leaRm(6, 5, -216), movRi(0, 5), syscall(), cmpRi(0, 0), jcc("l", "rt_wcf_nb_bad"), movRm(1, 5, -192), andRi(1, 61440), cmpRi(1, 32768), jcc("e", "rt_wcf_nb_ok"), label("rt_wcf_nb_bad"), movRm(7, 5, -56), movRi(0, 3), syscall(), jmp("rt_wcfc_err"), label("rt_wcf_nb_ok"), movRm(0, 5, -56))
}

// Heap / nursery / TLS mappings made at thread start are checked (MAP_FAILED = -4095..-1): a failed mapping prints a clear
// message and exits 1 instead of faulting on a wild pointer. rt_init_oom must not touch gs (the TLS block may be the failed map).
func xaRtIttChk(buf any) any {
	return xaAsm(buf, cmpRi(0, -4096), jcc("a", "rt_init_oom"))
}

// Emit rt_init_oom: GS-free stderr OOM exit for failed thread/TLS startup mmaps, followed by rt_apply_tp.
func xaRtEmitInitOomOnto(acc any) any {
	return xaAsm(acc, label("rt_init_oom"), movRi(7, 2), leaRip(6, "rt_msg_init_oom"), movRi(2, 64), movRi(0, 1), syscall(), movRi(7, 1), movRi(0, 231), syscall(), xaRtEmitApplyTpOnto)
}

// Bare "." (an unescaped one-byte token, never |.|) is the dotted-pair marker. Per-frame flags ride in the frame kind
// ([rbp-168]: 1 list / 2 vec): 32 = the token being attached is a bare dot (cleared when it gets quoted), 4 = the item
// attached last was a bare dot, 8 = the one before it was; 64 = an item was already attached, so a bare dot attached while 64 is clear is a LEADING dot and never sets 4 (parse-lisp needs a third item below a penultimate dot, so `#(. 1)` is the symbol `.` then 1, not a dotted vector). A list closes as dotted only when flag 8 is set, i.e. the
// penultimate item is a bare dot; the symbol |.| (and a quoted '.) stays an ordinary element.
func xaRtPlDotmark(acc any) any {
	return xaRtEmitInstsOnto([]any{[]any{"cmp-ri", 6, 1}, []any{"jcc", "ne", "rt_pl_dm1"}, []any{"movzx-rm8", 0, 7, 0}, []any{"cmp-ri", 0, 46}, []any{"jcc", "ne", "rt_pl_dm1"}, []any{"mov-rm", 0, 5, -168}, []any{"or-ri", 0, 32}, []any{"mov-mr", 5, -168, 0}, []any{"label", "rt_pl_dm1"}}, acc)
}

// Shift the native reader's per-frame bare-dot history bits (bit 32->4->8 and bit 64 non-empty) as each item attaches.
func xaRtPlFlagupd(acc any) any {
	return xaRtEmitInstsOnto([]any{[]any{"mov-rm", 0, 5, -168}, []any{"mov-rr", 2, 0}, []any{"and-ri", 2, 67}, []any{"test-ri", 0, 4}, []any{"jcc", "e", "rt_pl_fu1"}, []any{"or-ri", 2, 8}, []any{"label", "rt_pl_fu1"}, []any{"test-ri", 0, 32}, []any{"jcc", "e", "rt_pl_fu2"}, []any{"test-ri", 0, 64}, []any{"jcc", "e", "rt_pl_fu2"}, []any{"or-ri", 2, 4}, []any{"label", "rt_pl_fu2"}, []any{"or-ri", 2, 64}, []any{"mov-mr", 5, -168, 2}}, acc)
}

// Reader error messages, worded exactly like parse-lisp's (xa-std-parse-*). A streaming reader cannot know about a
// later tokenizer error, so for an input with several faults the first fault in source order is the one reported
// (parse-lisp reports tokenizer faults, i.e. unterminated string / |symbol|, before parse faults).
func xaRtPlErrdata(buf any) any {
	return xaRtDataCstr("rt_msg_pl_ubar", "Unterminated |symbol|\n", xaRtDataCstr("rt_msg_pl_ustr", "Unterminated string literal\n", xaRtDataCstr("rt_msg_pl_unexp", "Unexpected ')'\n", xaRtDataCstr("rt_msg_pl_dang", "Dangling quote before ')'\n", xaRtDataCstr("rt_msg_pl_uncl", "Unclosed '(' or '#(' or dangling quote\n", buf)))))
}

// Emit the five native reader fatal error trampolines matching xa-std-parse-* diagnostics.
func xaRtPlErrmsgs(acc any) any {
	return xaRtEmitInstsOnto([]any{[]any{"label", "rt_pl_err_ubar"}, []any{"lea-rip", 7, "rt_msg_pl_ubar"}, []any{"jmp", "rt_fatal"}, []any{"label", "rt_pl_err_ustr"}, []any{"lea-rip", 7, "rt_msg_pl_ustr"}, []any{"jmp", "rt_fatal"}, []any{"label", "rt_pl_err_unexp"}, []any{"lea-rip", 7, "rt_msg_pl_unexp"}, []any{"jmp", "rt_fatal"}, []any{"label", "rt_pl_err_dang"}, []any{"lea-rip", 7, "rt_msg_pl_dang"}, []any{"jmp", "rt_fatal"}, []any{"label", "rt_pl_err_uncl"}, []any{"lea-rip", 7, "rt_msg_pl_uncl"}, []any{"jmp", "rt_fatal"}}, acc)
}

