// [Alien pure view (ts) | 298 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}

/** Emit n zero-initialized 64-bit .data words (used for rt_hs_slots and rt_conn_pend tables). */
export function xaRtDataHsSlotsOnto(n: unknown, acc: unknown): unknown {
  if (al_equal(n, 0n)) {
    return acc;
  } else {
    return xaRtDataHsSlotsOnto((n - 1n), xaOp1("quad-data", 0n, acc));
  }
}

/**
 * Emit .data globals for randomized hashing, AVX2/FMA detection, TCP backpressure/handshake tables, monitor freelist,
 * Unix fd registry, and the main-thread nursery reservation bounds used for with-arena region growth (0 = none).
 */
export function xaRtEmitExtraScalarsOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtDataQ("rt_hash_seed", 0n, __th_1);
  const __th_3 = xaRtDataQ("rt_has_avx2_fma", 0n, __th_2);
  const __th_4 = xaRtDataQ("rt_has_sha_ni", 0n, __th_3);
  const __th_5 = xaRtDataQ("rt_tcp_conn_cnt", 0n, __th_4);
  const __th_6 = xaRtDataQ("rt_cpend_next", 0n, __th_5);
  const __th_7 = xaRtDataQ("rt_hs_next", 0n, __th_6);
  const __th_8 = xaOp1("label", "rt_hs_slots", __th_7);
  const __th_9 = xaRtDataHsSlotsOnto(32n, __th_8);
  const __th_10 = xaOp1("label", "rt_conn_pend", __th_9);
  const __th_11 = xaRtDataHsSlotsOnto(256n, __th_10);
  const __th_12 = xaRtDataQ("rt_mon_freelist", 0n, __th_11);
  const __th_13 = xaRtDataQ("rt_mon_fl_lock", 0n, __th_12);
  const __th_14 = xaRtDataQ("rt_ux_fd_lock", 0n, __th_13);
  const __th_15 = xaRtDataQ("rt_ux_fd_generation", 0n, __th_14);
  const __th_16 = xaRtDataQ("rt_proc_lock", 0n, __th_15);
  const __th_17 = xaRtDataQ("rt_proc_generation", 0n, __th_16);
  const __th_18 = xaRtDataQ("rt_rl_stdin_poison", 0n, __th_17);
  const __th_19 = xaRtDataQ("rt_flag_pure_binary", 0n, __th_18);
  const __th_20 = xaRtDataQ("rt_nur_rsv_base", 0n, __th_19);
  return xaRtDataQ("rt_nur_rsv_end", 0n, __th_20);
}

/** Emit core runtime .data globals, static GC root range, Unix fd table, and pre-allocated static empty map/strings/t symbol. */
export function xaRtEmitDataScalarsOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtDataQ("rt_val_t", 0n), xaRtDataQ("rt_val_empty_str", 0n), xaRtDataQ("rt_val_nil_str", 0n), xaRtDataQ("rt_val_empty_map", 0n), xaRtDataQ("rt_semi_size", 33554432n), xaRtDataQ("rt_perm_ptr", 0n), xaRtDataQ("rt_perm_end", 0n), xaRtDataQ("rt_perm_lock", 0n), xaRtDataQ("rt_remote_symbol_bytes", 0n), xaRtDataQ("rt_sym_lock", 0n), xaRtDataQ("rt_const_frozen", 0n), xaRtDataQ("rt_multicore_active", 0n), xaRtDataQ("rt_node_id", 0n), xaRtDataQ("rt_next_local_id", 2n), xaRtDataQ("rt_actor_lock", 0n), xaRtDataQ("rt_peer_lock", 0n), xaRtDataQ("rt_listen_fd", -1n), xaRtDataQ("rt_listen_port", 0n), xaRtDataQ("rt_cli_argc", 0n), xaRtDataQ("rt_cli_argv", 0n), xaRtDataQ("rt_cli_envp", 0n), xaRtDataQ("rt_main_stk_limit", 0n), xaRtDataQ("rt_opt_bench", 0n), xaRtDataQ("rt_opt_raw", 0n), xaRtDataQ("rt_opt_fmtprog", 0n), xaRtDataQ("rt_opt_gcstats", 0n), xaRtDataQ("rt_opt_call_cstr", 0n), xaRtDataQ("rt_opt_out_cstr", 0n), xaRtDataQ("rt_opt_outelf_cstr", 0n), xaRtDataQ("rt_opt_outelfraw_cstr", 0n), xaRtDataQ("rt_opt_jitlisp_cstr", 0n), xaRtDataQ("rt_opt_repl_init", 0n), xaRtDataQ("rt_opt_repl_step", 0n), xaRtDataQ("rt_opt_repl_reply", 0n), xaRtDataQ("rt_opt_turn_sep", 0n), xaRtDataQ("rt_opt_script_file", 0n), xaRtDataQ("rt_opt_profile", 0n), xaRtDataQ("rt_opt_profjson", 0n), xaRtDataQ("rt_opt_comp_daemon", 0n), xaRtDataQ("rt_opt_sbworker", 0n), xaRtEmitExtraScalarsOnto, label("rt_unix_fd_tab"), zeroBytes(32768n), align8(), label("rt_proc_tab"), zeroBytes(2048n), align8(), label("rt_static_roots_start"), xaRtDataQ("rt_user_cli_list", 7n), xaRtDataQ("rt_cli_call_args", 7n), label("rt_static_roots_end"), label("rt_map_empty"), quadData(6312n), quadData(0n), quadData(7n), label("rt_str_empty"), quadData(6160n), quadData(0n), zeroBytes(8n), label("rt_str_nil"), quadData(6160n), quadData(3n), ascii("nil"), zeroBytes(5n), label("rt_str_t"), quadData(6160n), quadData(1n), ascii("t"), zeroBytes(7n), label("rt_sym_t"), quadData(8216n), quadData(0n), quadData(0n), quadData(0n), xaRtEmitDataMsgsOnto);
}

/** Emit runtime diagnostic strings, CLI option names, backtrace/profile/REPL templates, type prefixes, and reader symbol literals. */
export function xaRtEmitDataMsgsOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtDataCstr("rt_msg_no_popcnt", "Alien requires a CPU with POPCNT\n", __th_1);
  const __th_3 = xaRtDataCstr("rt_msg_not_num", "Expected integer\n", __th_2);
  const __th_4 = xaRtDataCstr("rt_msg_div_zero", "Division by zero\n", __th_3);
  const __th_5 = xaRtDataCstr("rt_msg_not_pair", "Expected pair\n", __th_4);
  const __th_6 = xaRtDataCstr("rt_msg_not_str", "Expected string\n", __th_5);
  const __th_7 = xaRtDataCstr("rt_msg_not_fn", "Not callable\n", __th_6);
  const __th_8 = xaRtDataCstr("rt_msg_arity", "Arity mismatch\n", __th_7);
  const __th_9 = xaRtDataCstr("rt_msg_oob", "Index out of bounds\n", __th_8);
  const __th_10 = xaRtDataCstr("rt_msg_i32_rng", "i32 element out of range (expected -2147483648..2147483647)\n", __th_9);
  const __th_11 = xaRtDataCstr("rt_msg_u8_rng", "u8 element out of range (expected 0..255)\n", __th_10);
  const __th_12 = xaRtDataCstr("rt_msg_f64_int", "f64->int: value is NaN, infinite, or outside the 64-bit integer range\n", __th_11);
  const __th_13 = xaRtDataCstr("rt_msg_i32add_len", "i32-vec-add length mismatch\n", __th_12);
  const __th_14 = xaRtDataCstr("rt_msg_f32add_len", "f32-vec-add length mismatch\n", __th_13);
  const __th_15 = xaRtDataCstr("rt_msg_io", "File I/O error\n", __th_14);
  const __th_16 = xaRtDataCstr("rt_msg_heap_oom", "Out of memory: heap size limit exceeded or cannot map more heap\n", __th_15);
  const __th_17 = xaRtDataCstr("rt_msg_bad_call", "Unknown exported function\n", __th_16);
  const __th_18 = xaRtDataCstr("rt_msg_err_pfx", "LispError: ", __th_17);
  const __th_19 = xaRtDataCstr("rt_msg_bench_pfx", "BENCH_MS=", __th_18);
  const __th_20 = xaRtDataCstr("rt_msg_gc_pfx", "GC_COLLECTIONS=", __th_19);
  const __th_21 = xaRtDataCstr("rt_msg_gc_peak", " PEAK_LIVE=", __th_20);
  const __th_22 = xaRtDataCstr("rt_msg_gc_alloc", " ALLOC_BYTES=", __th_21);
  const __th_23 = xaRtDataCstr("rt_msg_gc_minor", " MINOR=", __th_22);
  const __th_24 = xaRtDataCstr("rt_msg_gc_major", " MAJOR=", __th_23);
  const __th_25 = xaRtDataCstr("rt_msg_gc_wswept", " WEAK_SWEPT=", __th_24);
  const __th_26 = xaRtDataCstr("rt_msg_nl", "\n", __th_25);
  const __th_27 = xaRtDataCstr("rt_msg_sp", " ", __th_26);
  const __th_28 = xaRtDataCstr("rt_msg_dot", ".", __th_27);
  const __th_29 = xaRtDataCstr("rt_fl_call", "--call", __th_28);
  const __th_30 = xaRtDataCstr("rt_fl_args", "--args", __th_29);
  const __th_31 = xaRtDataCstr("rt_msg_cli_args", "invalid --args: expected exactly one proper list\n", __th_30);
  const __th_32 = xaRtDataCstr("rt_fl_arg", "--arg", __th_31);
  const __th_33 = xaRtDataCstr("rt_fl_intarg", "--int-arg", __th_32);
  const __th_34 = xaRtDataCstr("rt_fl_filearg", "--file-arg", __th_33);
  const __th_35 = xaRtDataCstr("rt_fl_filearg2", "--file-arg2", __th_34);
  const __th_36 = xaRtDataCstr("rt_fl_lisparg", "--aln-file-arg", __th_35);
  const __th_37 = xaRtDataCstr("rt_fl_out", "--out", __th_36);
  const __th_38 = xaRtDataCstr("rt_fl_outelf", "--out-elf-hex", __th_37);
  const __th_39 = xaRtDataCstr("rt_fl_outelfraw", "--out-elf", __th_38);
  const __th_40 = xaRtDataCstr("rt_fl_raw", "--raw", __th_39);
  const __th_41 = xaRtDataCstr("rt_fl_fmtprog", "--format-program", __th_40);
  const __th_42 = xaRtDataCstr("rt_fl_bench", "--bench", __th_41);
  const __th_43 = xaRtDataCstr("rt_fl_gcstats", "--gc-stats", __th_42);
  const __th_44 = xaRtDataCstr("rt_fl_gcsize", "--gc-size", __th_43);
  const __th_45 = xaRtDataCstr("rt_fl_gcthresh", "--gc-thresh", __th_44);
  const __th_46 = xaRtDataCstr("rt_fl_jitlisp", "--jit-aln", __th_45);
  const __th_47 = xaRtDataCstr("rt_fl_lispman", "--aln-manifest", __th_46);
  const __th_48 = xaRtDataCstr("rt_fl_rinit", "--repl-init", __th_47);
  const __th_49 = xaRtDataCstr("rt_fl_rstep", "--repl-step", __th_48);
  const __th_50 = xaRtDataCstr("rt_fl_rreply", "--repl-reply", __th_49);
  const __th_51 = xaRtDataCstr("rt_fl_tsep", "--turn-sep", __th_50);
  const __th_52 = xaRtDataCstr("rt_fl_sfile", "--script-file", __th_51);
  const __th_53 = xaRtDataCstr("rt_msg_bt_hdr", "Backtrace:\n", __th_52);
  const __th_54 = xaRtDataCstr("rt_msg_bt_at", "  at ", __th_53);
  const __th_55 = xaRtDataCstr("rt_msg_bt_top", "<top-level>", __th_54);
  const __th_56 = xaRtDataCstr("rt_msg_turn_h1", "===TURN ", __th_55);
  const __th_57 = xaRtDataCstr("rt_msg_turn_h2", "===\n", __th_56);
  const __th_58 = xaRtDataCstr("rt_msg_turn_e1", "\n===END_TURN ", __th_57);
  const __th_59 = xaRtDataCstr("rt_name_jit_comp", "xa-jit-compile", __th_58);
  const __th_60 = xaRtDataCstr("rt_name_pfx_build", "xa-rt-stream-prefix", __th_59);
  const __th_61 = xaRtDataCstr("rt_name_comp_pfx", "xa-stream-compile-pfx", __th_60);
  const __th_62 = xaRtDataCstr("rt_msg_jit_oom", "JIT mmap/mprotect failed or overflow\n", __th_61);
  const __th_63 = xaRtDataCstr("rt_fl_profile", "--profile", __th_62);
  const __th_64 = xaRtDataCstr("rt_fl_profjson", "--profile-json", __th_63);
  const __th_65 = xaRtDataCstr("rt_fl_compd", "--compile-daemon", __th_64);
  const __th_66 = xaRtDataCstr("rt_fl_sbworker", "--sandbox-worker", __th_65);
  const __th_67 = xaRtDataCstr("rt_fl_notypecheck", "--no-typecheck", __th_66);
  const __th_68 = xaRtDataCstr("rt_msg_prof_hdr", "PROFILE_TOP:\n", __th_67);
  const __th_69 = xaRtDataCstr("rt_msg_prof_calls", " calls=", __th_68);
  const __th_70 = xaRtDataCstr("rt_msg_prof_cyc", " cycles=", __th_69);
  const __th_71 = xaRtDataCstr("rt_msg_profj_hdr", "{\"profile\":[", __th_70);
  const __th_72 = xaRtDataCstr("rt_msg_profj_fn", "{\"fn\":\"", __th_71);
  const __th_73 = xaRtDataCstr("rt_msg_profj_calls", "\",\"calls\":", __th_72);
  const __th_74 = xaRtDataCstr("rt_msg_profj_cyc", ",\"cycles\":", __th_73);
  const __th_75 = xaRtDataCstr("rt_msg_profj_rbrace", "}", __th_74);
  const __th_76 = xaRtDataCstr("rt_msg_profj_comma", ",", __th_75);
  const __th_77 = xaRtDataCstr("rt_msg_profj_end", "]}\n", __th_76);
  const __th_78 = xaRtDataCstr("rt_msg_profj_esc_q", "\\\"", __th_77);
  const __th_79 = xaRtDataCstr("rt_msg_profj_esc_bs", "\\\\", __th_78);
  const __th_80 = xaRtDataCstr("rt_msg_profj_qmark", "?", __th_79);
  const __th_81 = xaRtDataQ("rt_msg_vec_open", 10275n, __th_80);
  const __th_82 = xaRtDataQ("rt_msg_vec_close", 41n, __th_81);
  const __th_83 = xaRtDataCstr("rt_msg_map_pfx", "#<map:", __th_82);
  const __th_84 = xaRtDataCstr("rt_msg_pid_pfx", "#<pid:", __th_83);
  const __th_85 = xaRtDataCstr("rt_msg_i64v_pfx", "#<i64-vec:", __th_84);
  const __th_86 = xaRtDataCstr("rt_msg_f32v_pfx", "#<f32-vec:", __th_85);
  const __th_87 = xaRtDataCstr("rt_msg_i32v_pfx", "#<i32-vec:", __th_86);
  const __th_88 = xaRtDataCstr("rt_msg_f64v_pfx", "#<f64-vec:", __th_87);
  const __th_89 = xaRtDataCstr("rt_msg_u8v_pfx", "#<u8-vec:", __th_88);
  const __th_90 = xaRtDataCstr("rt_msg_gt", ">", __th_89);
  const __th_91 = xaRtDataCstr("rt_msg_not_map", "Expected map\n", __th_90);
  const __th_92 = xaRtDataCstr("rt_msg_not_pid", "Expected pid\n", __th_91);
  const __th_93 = xaRtDataCstr("rt_msg_clone_err", "Actor clone failed\n", __th_92);
  const __th_94 = xaRtDataCstr("rt_msg_net_err", "Network syscall error\n", __th_93);
  const __th_95 = xaRtDataCstr("rt_msg_msg_err", "Unserializable message value\n", __th_94);
  const __th_96 = xaRtDataCstr("rt_sym_down_cstr", "down", __th_95);
  const __th_97 = xaRtDataCstr("rt_sym_normal_cstr", "normal", __th_96);
  const __th_98 = xaRtDataCstr("rt_sym_timeout_cstr", "timeout", __th_97);
  const __th_99 = xaRtDataCstr("rt_sym_ok_cstr", "ok", __th_98);
  const __th_100 = xaRtDataCstr("rt_sym_error_cstr", "error", __th_99);
  const __th_101 = xaRtDataCstr("rt_sym_noproc_cstr", "noproc", __th_100);
  const __th_102 = xaRtPlErrdata(__th_101);
  const __th_103 = xaRtDataCstr("rt_msg_parse_vdot", "Dotted pair syntax not allowed inside vector literal\n", __th_102);
  const __th_104 = xaRtDataCstr("rt_msg_parse_err", "Lisp parse error\n", __th_103);
  const __th_105 = xaRtDataCstr("rt_msg_ok_pfx", "OK ", __th_104);
  const __th_106 = xaRtDataCstr("rt_sym_quote_cstr", "quote", __th_105);
  const __th_107 = xaRtDataCstr("rt_sym_qq_cstr", "quasiquote", __th_106);
  const __th_108 = xaRtDataCstr("rt_sym_unq_cstr", "unquote", __th_107);
  const __th_109 = xaRtDataCstr("rt_sym_unqs_cstr", "unquote-splicing", __th_108);
  const __th_110 = xaRtDataCstr("rt_sym_dot_cstr", ".", __th_109);
  const __th_111 = xaRtDataCstr("rt_sym_veclit_cstr", "__xa_vec_lit", __th_110);
  const __th_112 = xaRtDataCstr("rt_fl_dashdash", "--", __th_111);
  const __th_113 = xaRtDataCstr("rt_cstr_xa_cli_main", "xa-cli-main", __th_112);
  const __th_114 = xaRtDataCstr("rt_cstr_pfx_usrbin", "/usr/bin/", __th_113);
  const __th_115 = xaRtDataCstr("rt_cstr_pfx_bin", "/bin/", __th_114);
  const __th_116 = xaRtDataCstr("rt_cstr_pfx_usrlocbin", "/usr/local/bin/", __th_115);
  const __th_117 = xaRtDataCstr("rt_env_profjson", "ALIEN_PROFILE_JSON=", __th_116);
  const __th_118 = xaRtDataCstr("rt_env_gcstats", "ALIEN_GC_STATS=", __th_117);
  const __th_119 = xaRtDataCstr("rt_env_no_shani", "ALIEN_NO_SHA_NI=", __th_118);
  return xaRtEmitSandboxDataOnto(__th_119);
}

/** Emit sandbox, capability, stack-overflow, file-I/O, and sys-exec error message C strings in .data. */
export function xaRtEmitSandboxDataOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtEmitSbStackDataOnto(__th_1);
  const __th_3 = xaRtDataCstr("rt_name_jit_sb", "xa-jit-compile-sandbox", __th_2);
  const __th_4 = xaRtDataCstr("rt_sym_err_cstr", "err", __th_3);
  const __th_5 = xaRtDataCstr("rt_msg_sb_fuel", "Sandbox fuel limit exceeded", __th_4);
  const __th_6 = xaRtDataCstr("rt_msg_sb_mem", "Sandbox memory limit exceeded", __th_5);
  const __th_7 = xaRtDataCstr("rt_msg_sb_arity", "xa-jit-sandbox expects 6 arguments", __th_6);
  const __th_8 = xaRtDataCstr("rt_msg_sb_err", "Sandbox runtime error", __th_7);
  const __th_9 = xaRtDataCstr("rt_msg_type", "Runtime type error\n", __th_8);
  const __th_10 = xaRtDataCstr("rt_msg_clo_jit", "Cannot return closure from JIT/sandbox\n", __th_9);
  const __th_11 = xaRtDataCstr("rt_msg_bad_ret", "return-val outside catch-return\n", __th_10);
  const __th_12 = xaRtDataCstr("rt_msg_clo_str", "#<fn>", __th_11);
  const __th_13 = xaRtDataCstr("rt_msg_xfer_big", "Task value too large to transfer between threads (over 512 MiB)\n", __th_12);
  const __th_14 = xaRtDataCstr("rt_msg_xfer_cell", "Task value holds a mutable cell and cannot be transferred between threads\n", __th_13);
  const __th_15 = xaRtDataCstr("rt_msg_xfer_bad", "Task value has a corrupt object header\n", __th_14);
  const __th_16 = xaRtDataCstr("rt_msg_sb_ext_fut", "Sandbox error: cannot force external pending future", __th_15);
  const __th_17 = xaRtDataCstr("rt_msg_not_fut", "Expected future\n", __th_16);
  const __th_18 = xaRtDataCstr("rt_msg_fut_str", "#<future>", __th_17);
  const __th_19 = xaRtDataCstr("rt_msg_obj_str", "#<obj>", __th_18);
  const __th_20 = xaRtDataCstr("rt_msg_depth", "Maximum recursion depth exceeded\n", __th_19);
  const __th_21 = xaRtDataCstr("rt_msg_catch_depth", "Catch-return nesting depth exceeded", __th_20);
  const __th_22 = xaRtDataCstr("rt_msg_arena_depth", "with-arena nesting depth exceeded", __th_21);
  const __th_23 = xaRtDataCstr("rt_msg_sb_mmap", "mmap-file not allowed in sandbox", __th_22);
  const __th_24 = xaRtEmitVcfDataOnto(__th_23);
  const __th_25 = xaRtDataCstr("rt_msg_sb_stack", "Sandbox stack limit exceeded", __th_24);
  const __th_26 = xaRtDataCstr("rt_msg_stack_overflow", "Stack overflow\n", __th_25);
  const __th_27 = xaRtDataCstr("rt_msg_mmf_notreg", "mmap-file: not a regular file\n", __th_26);
  const __th_28 = xaRtDataCstr("rt_msg_rf_toolarge", "read-file: input exceeds the 67108864-byte limit for non-regular or unsized files\n", __th_27);
  const __th_29 = xaRtDataCstr("rt_msg_sb_cap", "Capability violation", __th_28);
  const __th_30 = xaRtDataCstr("rt_msg_bad_try", "xa-try expects a 0-arg function\n", __th_29);
  const __th_31 = xaRtDataCstr("rt_msg_ellipsis", "...", __th_30);
  const __th_32 = xaRtDataCstr("rt_msg_sb_lim", "Sandbox invalid limits", __th_31);
  const __th_33 = xaRtDataCstr("rt_msg_unbound", "Unbound variable\n", __th_32);
  const __th_34 = xaRtDataCstr("rt_msg_sexec_post", "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)\n", __th_33);
  const __th_35 = xaRtDataCstr("rt_msg_sexec_post2", "'\n", __th_34);
  const __th_36 = xaRtDataCstr("rt_msg_sexec_pre", "sys-exec: cannot execute '", __th_35);
  const __th_37 = xaRtDataCstr("rt_msg_pspawn_pre", "proc-spawn: cannot execute '", __th_36);
  const __th_38 = xaRtDataCstr("rt_msg_rl_toolarge", "read-line exceeded 16 MiB limit\n", __th_37);
  const __th_39 = xaRtDataCstr("rt_msg_proc_handle", "proc: invalid or closed handle\n", __th_38);
  return xaRtDataCstr("rt_msg_proc_full", "proc-spawn: process table full\n", __th_39);
}

/** Emit runtime error-trampoline labels (type/unbound/bad-ret/depth) and rt_check_no_nul rejecting embedded NUL bytes in OS paths. */
export function xaRtEmitSecHelpersOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_err_type"), leaRip(7n, "rt_msg_type"), jmp("rt_fatal"), label("rt_err_unbound"), leaRip(7n, "rt_msg_unbound"), jmp("rt_fatal"), label("rt_bad_ret"), leaRip(7n, "rt_msg_bad_ret"), jmp("rt_fatal"), label("rt_err_depth"), leaRip(7n, "rt_msg_depth"), jmp("rt_fatal"), label("rt_err_catch_depth"), leaRip(7n, "rt_msg_catch_depth"), jmp("rt_fatal"), label("rt_err_arena_depth"), leaRip(7n, "rt_msg_arena_depth"), jmp("rt_fatal"), label("rt_check_no_nul"), movRm(8n, 7n, 6n), leaRm(9n, 7n, 14n), movRi(1n, 0n), label("rt_cnul_loop"), cmpRr(1n, 8n), jcc("ae", "rt_cnul_ok"), movzxRx8(0n, 9n, 1n), cmpRi(0n, 0n), jcc("e", "rt_io_err"), addRi(1n, 1n), jmp("rt_cnul_loop"), label("rt_cnul_ok"), ret());
}

/** Emit rt_detect_cpu_features: require POPCNT, gate AVX2+FMA into rt_has_avx2_fma, and gate SSSE3+SSE4.1+SHA-NI (unless ALIEN_NO_SHA_NI=1) into rt_has_sha_ni. */
export function xaRtEmitCpuDetectOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_detect_cpu_features"), push(3n), movRi(0n, 0n), movRipr("rt_has_avx2_fma", 0n), movRipr("rt_has_sha_ni", 0n), cpuid(), movRr(8n, 0n), cmpRi(8n, 1n), jcc("b", "rt_cpu_no_popcnt"), movRi(0n, 1n), cpuid(), movRr(9n, 1n), testRi(9n, 8388608n), jcc("e", "rt_cpu_no_popcnt"), cmpRi(8n, 7n), jcc("b", "rt_cpu_done"), movRr(10n, 9n), andRi(10n, 402657280n), cmpRi(10n, 402657280n), jcc("ne", "rt_cpu_chk_shani"), xorRr(1n, 1n), xgetbv(), andRi(0n, 6n), cmpRi(0n, 6n), jcc("ne", "rt_cpu_chk_shani"), movRi(0n, 7n), xorRr(1n, 1n), cpuid(), testRi(3n, 32n), jcc("e", "rt_cpu_chk_shani"), movRi(0n, 1n), movRipr("rt_has_avx2_fma", 0n), label("rt_cpu_chk_shani"), movRr(10n, 9n), andRi(10n, 524800n), cmpRi(10n, 524800n), jcc("ne", "rt_cpu_done"), movRi(0n, 7n), xorRr(1n, 1n), cpuid(), testRi(3n, 536870912n), jcc("e", "rt_cpu_done"), leaRip(7n, "rt_env_no_shani"), movRi(6n, 16n), call("rt_nsec_env_get"), cmpRi(0n, 0n), jcc("e", "rt_cpu_set_shani"), cmpRi(2n, 1n), jcc("ne", "rt_cpu_set_shani"), movzxRm8(0n, 0n, 0n), cmpRi(0n, 49n), jcc("e", "rt_cpu_done"), label("rt_cpu_set_shani"), movRi(0n, 1n), movRipr("rt_has_sha_ni", 0n), label("rt_cpu_done"), pop(3n), ret(), label("rt_cpu_no_popcnt"), pop(3n), leaRip(7n, "rt_msg_no_popcnt"), jmp("rt_fatal"));
}

/** Short-circuit rt_write_all with status 0 once remaining byte count reaches <= 0. */
export function xaRtEmitWallOkChkOnto(acc: unknown): unknown {
  return xaAsm(acc, jcc("g", "rt_wall_go"), movRi(0n, 0n), jmp("rt_wall_done"), label("rt_wall_go"));
}

/** Retry write(2) on EINTR (-4) and return -1 on write errors or zero-byte writes in rt_write_all. */
export function xaRtEmitWallResChkOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, -4n), jcc("e", "rt_wall_loop"), cmpRi(0n, 0n), jcc("g", "rt_wall_adv"), movRi(0n, -1n), jmp("rt_wall_done"), label("rt_wall_adv"));
}

/** Emit zero-libc syscall utilities: rt_write_all, rt_cstr_len, rt_cstr_eq, rt_write_cstr, rt_fatal, backtrace symbolizer, and rt_write_u64. */
export function xaRtEmitSysHelpersOnto(acc: unknown): unknown {
  return xaAsm(xaRtEmitSecHelpersOnto(acc), label("rt_write_all"), push(7n), push(6n), push(2n), label("rt_wall_loop"), cmpRi(2n, 0n), xaRtEmitWallOkChkOnto, movRi(0n, 1n), syscall(), cmpRi(0n, 0n), xaRtEmitWallResChkOnto, addRr(6n, 0n), subRr(2n, 0n), jmp("rt_wall_loop"), label("rt_wall_done"), pop(2n), pop(6n), pop(7n), ret(), label("rt_cstr_len"), movRi(0n, 0n), label("rt_csl_loop"), movzxRx8(1n, 7n, 0n), cmpRi(1n, 0n), jcc("e", "rt_csl_done"), addRi(0n, 1n), jmp("rt_csl_loop"), label("rt_csl_done"), ret(), label("rt_cstr_eq"), movRi(1n, 0n), label("rt_cse_loop"), movzxRx8(0n, 7n, 1n), movzxRx8(2n, 6n, 1n), cmpRr(0n, 2n), jcc("ne", "rt_cse_no"), cmpRi(0n, 0n), jcc("e", "rt_cse_yes"), addRi(1n, 1n), jmp("rt_cse_loop"), label("rt_cse_yes"), movRi(0n, 1n), ret(), label("rt_cse_no"), movRi(0n, 0n), ret(), label("rt_write_cstr"), push(7n), push(6n), movRr(7n, 6n), call("rt_cstr_len"), movRr(2n, 0n), pop(6n), pop(7n), jmp("rt_write_all"), xaRtEmitFatalEntryOnto, push(5n), movRr(5n, 4n), push(7n), movRi(7n, 2n), leaRip(6n, "rt_msg_err_pfx"), call("rt_write_cstr"), movRm(6n, 5n, -8n), movRi(7n, 2n), call("rt_write_cstr"), pop(7n), call("rt_cstr_len"), cmpRi(0n, 0n), jcc("e", "rt_fatal_nl_emit"), subRi(0n, 1n), movzxRx8(1n, 7n, 0n), cmpRi(1n, 10n), jcc("e", "rt_fatal_bt"), label("rt_fatal_nl_emit"), movRi(7n, 2n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), label("rt_fatal_bt"), call("rt_print_backtrace"), movRi(0n, 231n), movRi(7n, 1n), syscall(), label("rt_bt_scan_tbl"), cmpRi(6n, 0n), jcc("e", "rt_btst_ret"), cmpRr(7n, 2n), jcc("ae", "rt_btst_ret"), label("rt_btst_loop"), movRm(10n, 6n, 0n), cmpRi(10n, 0n), jcc("e", "rt_btst_ret"), movRm(11n, 6n, 8n), cmpRi(11n, 0n), jcc("e", "rt_btst_bar"), movRm(11n, 11n, 8n), cmpRr(11n, 7n), jcc("ae", "rt_btst_next"), cmpRr(11n, 8n), jcc("be", "rt_btst_next"), movRr(8n, 11n), movRr(9n, 10n), jmp("rt_btst_next"), label("rt_btst_bar"), movRm(11n, 6n, 16n), cmpRi(11n, 0n), jcc("e", "rt_btst_next"), cmpRr(11n, 7n), jcc("ae", "rt_btst_next"), cmpRr(11n, 8n), jcc("be", "rt_btst_next"), movRr(8n, 11n), movRi(9n, 0n), label("rt_btst_next"), addRi(6n, 24n), jmp("rt_btst_loop"), label("rt_btst_ret"), ret(), label("rt_bt_scan_any"), cmpRi(6n, 0n), jcc("e", "rt_btst_ret"), movRr(1n, 6n), label("rt_bta_end"), movRm(10n, 6n, 0n), cmpRi(10n, 0n), jcc("e", "rt_bta_term"), addRi(6n, 24n), jmp("rt_bta_end"), label("rt_bta_term"), movRm(11n, 6n, 8n), movRi(10n, 1112817986n), cmpRr(11n, 10n), jcc("ne", "rt_bta_orig"), addRi(6n, 24n), jmp("rt_bt_scan_tbl"), label("rt_bta_orig"), movRr(6n, 1n), jmp("rt_bt_scan_tbl"), label("rt_print_backtrace"), push(3n), push(14n), push(15n), movRr(3n, 5n), movRi(14n, 0n), movRi(15n, 0n), label("rt_bt_loop"), cmpRi(3n, 4096n), jcc("b", "rt_bt_done"), cmpRi(14n, 24n), jcc("ae", "rt_bt_done"), movRm(7n, 3n, 8n), movRi(8n, 0n), movRi(9n, 0n), leaRip(6n, "xa_exports_table"), leaRip(2n, "xa_init_program"), call("rt_bt_scan_any"), movRgs(6n, 296n), movRgs(2n, 304n), call("rt_bt_scan_any"), cmpRi(9n, 0n), jcc("e", "rt_bt_next"), cmpRi(15n, 0n), jcc("ne", "rt_bt_prfr"), movRi(15n, 1n), push(9n), movRi(7n, 2n), leaRip(6n, "rt_msg_bt_hdr"), call("rt_write_cstr"), pop(9n), label("rt_bt_prfr"), push(9n), movRi(7n, 2n), leaRip(6n, "rt_msg_bt_at"), call("rt_write_cstr"), pop(6n), movRi(7n, 2n), call("rt_write_cstr"), movRi(7n, 2n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), addRi(14n, 1n), label("rt_bt_next"), movRm(0n, 3n, 0n), cmpRr(0n, 3n), jcc("be", "rt_bt_done"), movRr(3n, 0n), jmp("rt_bt_loop"), label("rt_bt_done"), pop(15n), pop(14n), pop(3n), ret(), label("rt_write_u64"), push(5n), movRr(5n, 4n), subRi(4n, 48n), movMr(5n, -8n, 7n), leaRm(8n, 5n, -16n), movRr(0n, 6n), movRr(9n, 2n), movRi(1n, 10n), movRi(10n, 0n), label("rt_wu_loop"), movRi(2n, 0n), divR(1n), addRi(2n, 48n), subRi(8n, 1n), movMr8(8n, 0n, 2n), addRi(10n, 1n), cmpRi(0n, 0n), jcc("ne", "rt_wu_loop"), cmpRr(10n, 9n), jcc("l", "rt_wu_loop"), movRm(7n, 5n, -8n), movRr(6n, 8n), movRr(2n, 10n), call("rt_write_all"), movRr(4n, 5n), pop(5n), ret());
}

/** Mark rt_perm_lock held in TLS[432] bit 0 and enforce the 512 MiB permanent-allocation size cap. */
export function xaRtEmitPaGotOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pa_got"), movRgs(9n, 432n), orRi(9n, 1n), movGsr(432n, 9n), cmpRi(7n, 536870912n), jcc("be", "rt_pa_szok"), movRi(9n, 0n), movMr(8n, 0n, 9n), movRgs(9n, 432n), andRi(9n, -2n), movGsr(432n, 9n), jmp("rt_prim_oob"), label("rt_pa_szok"));
}

/** Release rt_perm_lock and clear its unwind-tracking bit 0 in TLS[432]. */
export function xaRtEmitPaUnlockOnto(acc: unknown): unknown {
  return xaAsm(acc, movMr(8n, 0n, 9n), movRgs(9n, 432n), andRi(9n, -2n), movGsr(432n, 9n));
}

/** Verify rt_perm_grow's anonymous mmap succeeded, releasing rt_perm_lock before jumping to rt_io_err on failure. */
export function xaRtEmitPgMmapChkOnto(acc: unknown): unknown {
  return xaAsm(acc, syscall(), cmpRi(0n, 0n), jcc("g", "rt_pg_ok"), pop(6n), pop(7n), leaRip(8n, "rt_perm_lock"), movRi(9n, 0n), xaRtEmitPaUnlockOnto, jmp("rt_io_err"), label("rt_pg_ok"));
}

/** Emit rt_perm_alloc: spinlock-serialized bump allocator for immortal non-GC'd runtime objects (grows in >=8 MiB chunks). */
export function xaRtEmitPermAllocOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_perm_alloc"), leaRip(8n, "rt_perm_lock"), label("rt_pa_spin"), movRi(9n, 1n), lockXchgMr(8n, 0n, 9n), cmpRi(9n, 0n), jcc("e", "rt_pa_got"), pause(), jmp("rt_pa_spin"), xaRtEmitPaGotOnto, movRrip(0n, "rt_perm_ptr"), movRr(1n, 0n), addRr(1n, 7n), movRrip(2n, "rt_perm_end"), cmpRr(1n, 2n), jcc("a", "rt_perm_grow"), movRipr("rt_perm_ptr", 1n), movRi(9n, 0n), xaRtEmitPaUnlockOnto, ret(), label("rt_perm_grow"), push(7n), movRi(6n, 8388608n), cmpRr(7n, 6n), jcc("b", "rt_pg_mm"), movRr(6n, 7n), addRi(6n, 4096n), label("rt_pg_mm"), push(6n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtEmitPgMmapChkOnto, pop(6n), pop(7n), addRr(6n, 0n), movRipr("rt_perm_end", 6n), movRr(1n, 0n), addRr(1n, 7n), movRipr("rt_perm_ptr", 1n), leaRip(8n, "rt_perm_lock"), movRi(9n, 0n), xaRtEmitPaUnlockOnto, ret());
}

/** Entry guard for rt_alloc rejecting single-object heap requests above 512 MiB. */
export function xaRtEmitAllocChkOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_alloc"), cmpRi(7n, 536870912n), jcc("a", "rt_prim_oob"));
}

/** Execute an mmap syscall and abort via rt_io_err on negative/zero return. */
export function xaRtEmitMmapChkOnto(acc: unknown): unknown {
  return xaAsm(acc, syscall(), cmpRi(0n, 0n), jcc("le", "rt_io_err"));
}

/** Execute a GC semispace/remset mmap syscall and raise rt_gc_oom on failure. */
export function xaRtEmitGcMmapChkOnto(acc: unknown): unknown {
  return xaAsm(acc, syscall(), cmpRi(0n, 0n), jcc("le", "rt_gc_oom"));
}

/** Mark the active with-arena frame dirty (bit 0 of flags) if a write stores a nursery pointer outside the current arena. */
export function xaRtEmitArenaWriteChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(10n, 65496n), cmpRi(10n, 0n), jcc("e", "rt_cs_noarena"), movRgs(11n, 63424n), cmpRr(2n, 11n), jcc("b", "rt_cs_noarena"), cmpRr(2n, 12n), jcc("ae", "rt_cs_noarena"), movRgs(11n, 65488n), cmpRr(7n, 11n), jcc("b", "rt_cs_dirty"), cmpRr(7n, 12n), jcc("b", "rt_cs_noarena"), label("rt_cs_dirty"), subRi(10n, 1n), shlRi(10n, 5n), movRgs(11n, 0n), leaRm(11n, 11n, 63424n), addRr(11n, 10n), movRm(10n, 11n, 16n), orRi(10n, 1n), movMr(11n, 16n, 10n), label("rt_cs_noarena"));
}

/** Emit fast bump allocator rt_alloc (r12/r13) and generational write barriers rt_cell_set / rt_rem_slot with dynamic remembered-set growth. */
export function xaRtEmitGcAllocOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitAllocChkOnto, movRr(0n, 12n), addRr(0n, 7n), cmpRr(0n, 13n), jcc("a", "rt_alloc_slow"), movRr(1n, 12n), movRr(12n, 0n), movRr(0n, 1n), ret(), xaRtEmitAllocSlowOnto, label("rt_cell_set"), addRi(7n, 3n), label("rt_rem_slot"), movMr(7n, 0n, 6n), movRr(0n, 6n), testRi(6n, 7n), jcc("e", "rt_cs_ret"), movRr(1n, 6n), andRi(1n, 7n), cmpRi(1n, 7n), jcc("e", "rt_cs_ret"), movRr(2n, 6n), andRi(2n, -8n), movRgs(8n, 16n), cmpRr(2n, 8n), jcc("b", "rt_cs_ret"), movRgs(9n, 24n), cmpRr(2n, 9n), jcc("ae", "rt_cs_ret"), xaRtEmitArenaWriteChkOnto, movRr(1n, 7n), cmpRr(1n, 8n), jcc("b", "rt_cs_rec"), cmpRr(1n, 9n), jcc("b", "rt_cs_ret"), label("rt_cs_rec"), movRgs(10n, 128n), movRgs(11n, 136n), cmpRr(10n, 11n), jcc("b", "rt_cs_store"), push(0n), push(1n), shlRi(11n, 1n), push(11n), movRr(6n, 11n), shlRi(6n, 3n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtEmitGcMmapChkOnto, movRr(8n, 0n), movRr(7n, 0n), movRgs(6n, 120n), movRgs(1n, 128n), repMovsq(), push(8n), movRgs(7n, 120n), movRgs(6n, 136n), shlRi(6n, 3n), movRi(0n, 11n), syscall(), pop(8n), pop(11n), movGsr(120n, 8n), movGsr(136n, 11n), pop(1n), pop(0n), movRgs(10n, 128n), label("rt_cs_store"), movRgs(8n, 120n), movXr64(8n, 10n, 1n), addRi(10n, 1n), movGsr(128n, 10n), label("rt_cs_ret"), ret(), xaRtEmitGcCopyOnto);
}

/** Emit the Cheney forwarding-pointer copier for minor and major GC, preserving r11 for the scan cursor. */
export function xaRtEmitGcCopyOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_gc_copy"), movRr(0n, 7n), testRi(7n, 7n), jcc("e", "rt_gcc_ret"), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 7n), jcc("e", "rt_gcc_ret"), movRr(6n, 7n), andRi(6n, -8n), cmpRr(6n, 14n), jcc("b", "rt_gcc_chkold"), cmpRr(6n, 15n), jcc("b", "rt_gcc_in"), label("rt_gcc_chkold"), movRgs(10n, 96n), cmpRi(10n, 0n), jcc("e", "rt_gcc_ret"), movRgs(10n, 40n), cmpRr(6n, 10n), jcc("b", "rt_gcc_ret"), movRgs(10n, 48n), cmpRr(6n, 10n), jcc("ae", "rt_gcc_ret"), label("rt_gcc_in"), movRm(2n, 6n, 0n), testRi(2n, 7n), jcc("e", "rt_gcc_move"), movRr(0n, 2n), ret(), label("rt_gcc_move"), movRr(9n, 6n), movRr(0n, 3n), orRr(0n, 1n), movRr(1n, 2n), shrRi(1n, 11n), cmpRi(1n, 3n), jcc("ne", "rt_gcc_bulk"), movRm(8n, 6n, 8n), movRm(10n, 6n, 16n), movMr(3n, 0n, 2n), movMr(3n, 8n, 8n), movMr(3n, 16n, 10n), addRi(3n, 24n), movMr(9n, 0n, 0n), ret(), label("rt_gcc_bulk"), movRr(7n, 3n), repMovsq(), movRr(3n, 7n), movMr(9n, 0n, 0n), label("rt_gcc_ret"), ret(), xaRtEmitGcMainPart1Onto);
}

/** Emit rt_gc entry: record allocation bytes and choose minor (promote young->old) vs major (grow+mmap new old to-space) collection. */
export function xaRtEmitGcMainPart1Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_gc"), push(5n), movRr(5n, 4n), movRi(0n, 0n), push(0n), push(3n), push(14n), push(15n), subRi(4n, 64n), movMr(5n, -40n, 7n), movRgs(14n, 16n), movRgs(15n, 24n), movRr(0n, 12n), subRr(0n, 14n), movRgs(1n, 176n), addRr(1n, 0n), movGsr(176n, 1n), cmpRi(7n, -1n), jcc("ne", "rt_gc_chkmin"), movRi(7n, 0n), movMr(5n, -40n, 7n), jmp("rt_gc_major"), label("rt_gc_chkmin"), movRgs(1n, 32n), shrRi(1n, 1n), cmpRr(7n, 1n), jcc("a", "rt_gc_major"), movRgs(1n, 56n), addRr(1n, 0n), movRgs(2n, 48n), cmpRr(1n, 2n), jcc("a", "rt_gc_major"), movRi(1n, 0n), movGsr(96n, 1n), movRgs(3n, 56n), movMr(5n, -64n, 3n), movRgs(8n, 40n), movMr(5n, -48n, 8n), jmp("rt_gc_scan_roots"), label("rt_gc_major"), movRi(1n, 1n), movGsr(96n, 1n), movRgs(8n, 56n), movRgs(9n, 40n), subRr(8n, 9n), addRr(8n, 0n), addRr(8n, 7n), addRi(8n, 4096n), movRr(3n, 8n), movRr(9n, 7n), shlRi(9n, 2n), xaRtEmitGcRoomCapOnto("rt_gc_room_mj", 7n, 9n, 10n), cmpRr(9n, 8n), jcc("be", "rt_gc_msz"), movRr(8n, 9n), label("rt_gc_msz"), movRgs(6n, 80n), movRgs(9n, 32n), addRr(6n, 9n), label("rt_gc_growloop"), cmpRr(6n, 8n), jcc("ae", "rt_gc_mmap"), xaRtEmitGcGrowCapOnto, jmp("rt_gc_growloop"), label("rt_gc_mmap"), movMr(5n, -56n, 6n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("g", "rt_gc_mmap_ok"), xaRtEmitGcMmapMinOnto, label("rt_gc_mmap_ok"), movMr(5n, -48n, 0n), movMr(5n, -64n, 0n), movRr(3n, 0n), xaRtEmitGcMainPart2Onto);
}

/**
 * Inside a sandbox (TLS[320] = 2) cap the room register at the request register plus the remaining budget
 * TLS[336]: the sandbox cannot allocate more, so a major GC never maps (or keeps) 4 * request past it. Clobbers rtmp.
 */
export function xaRtEmitGcRoomCapOnto(lbl: unknown, rreq: unknown, rroom: unknown, rtmp: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRgs(rtmp, 320n), cmpRi(rtmp, 2n), jcc("ne", lbl), movRgs(rtmp, 336n), addRr(rtmp, rreq), cmpRr(rroom, rtmp), jcc("be", lbl), movRr(rroom, rtmp), label(lbl));
}

/**
 * The major-GC to-space mmap of [rbp-56] bytes failed (e.g. RLIMIT_AS in a Tier-2 worker): retry with the minimal
 * size, rbx = live + nursery + request + 4096 rounded to 4 KiB, when that is smaller; rt_gc_oom otherwise.
 */
export function xaRtEmitGcMmapMinOnto(acc: unknown): unknown {
  return xaAsm(acc, addRi(3n, 4095n), andRi(3n, -4096n), movRm(6n, 5n, -56n), cmpRr(3n, 6n), jcc("ae", "rt_gc_oom"), movRr(6n, 3n), movMr(5n, -56n, 6n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtEmitGcMmapChkOnto);
}

/** Double major-GC to-space size while enforcing the 4 GiB hard heap ceiling (rt_gc_oom). */
export function xaRtEmitGcGrowCapOnto(acc: unknown): unknown {
  return xaAsm(acc, shlRi(6n, 1n), movRi(10n, 4294967296n), cmpRr(6n, 10n), jcc("a", "rt_gc_oom"));
}

/** Emit rt_gc root scanning: walk GC-tagged stack frames, TLS roots, JIT global chains, static/mutable/unfrozen-const globals, and remembered set. */
export function xaRtEmitGcMainPart2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_gc_scan_roots"), movRm(0n, 5n, 0n), movMr(5n, -72n, 0n), label("rt_gc_frloop"), movRm(0n, 5n, -72n), cmpRi(0n, 0n), jcc("e", "rt_gc_roots_static"), movRm(1n, 0n, -8n), movMr(5n, -88n, 1n), movRi(2n, 1n), movMr(5n, -80n, 2n), label("rt_gc_slloop"), movRm(2n, 5n, -80n), movRm(1n, 5n, -88n), cmpRr(2n, 1n), jcc("g", "rt_gc_frnext"), movRm(11n, 5n, -72n), movRr(0n, 2n), addRi(0n, 1n), shlRi(0n, 3n), subRr(11n, 0n), movRm(7n, 11n, 0n), call("rt_gc_copy"), movMr(11n, 0n, 0n), movRm(2n, 5n, -80n), addRi(2n, 1n), movMr(5n, -80n, 2n), jmp("rt_gc_slloop"), label("rt_gc_frnext"), movRm(0n, 5n, -72n), movRm(0n, 0n, 0n), movMr(5n, -72n, 0n), jmp("rt_gc_frloop"), label("rt_gc_roots_static"), movRgs(11n, 0n), addRi(11n, 232n), leaRm(10n, 11n, 32n), call("rt_gc_scan_range"), movRgs(11n, 0n), addRi(11n, 65480n), leaRm(10n, 11n, 8n), call("rt_gc_scan_range"), movRgs(11n, 0n), addRi(11n, 69648n), leaRm(10n, 11n, 8n), call("rt_gc_scan_range"), movRgs(11n, 280n), movRgs(10n, 288n), cmpRr(11n, 10n), jcc("ae", "rt_gc_nojit"), call("rt_gc_scan_range"), label("rt_gc_nojit"), movRgs(11n, 480n), movRgs(10n, 488n), cmpRr(11n, 10n), jcc("ae", "rt_gc_nojit2"), call("rt_gc_scan_range"), label("rt_gc_nojit2"), xaRtEmitGcJchainOnto, movRgs(10n, 200n), cmpRi(10n, 0n), jcc("le", "rt_gc_chkmain"), movRgs(11n, 0n), addRi(11n, 512n), shlRi(10n, 3n), addRr(10n, 11n), call("rt_gc_scan_range"), label("rt_gc_chkmain"), movRgs(0n, 272n), cmpRi(0n, 0n), jcc("ne", "rt_gc_remscan"), leaRip(11n, "rt_static_roots_start"), leaRip(10n, "rt_static_roots_end"), call("rt_gc_scan_range"), leaRip(11n, "xa_mut_globals_start"), leaRip(10n, "xa_mut_globals_end"), call("rt_gc_scan_range"), movRrip(0n, "rt_const_frozen"), cmpRi(0n, 0n), jcc("ne", "rt_gc_remscan"), leaRip(11n, "xa_const_globals_start"), leaRip(10n, "xa_const_globals_end"), call("rt_gc_scan_range"), label("rt_gc_remscan"), movRgs(0n, 96n), cmpRi(0n, 0n), jcc("ne", "rt_gc_cheney"), movRgs(10n, 128n), cmpRi(10n, 0n), jcc("le", "rt_gc_cheney"), movRgs(11n, 120n), shlRi(10n, 3n), addRr(10n, 11n), label("rt_gc_remloop"), cmpRr(11n, 10n), jcc("ae", "rt_gc_cheney"), movRm(8n, 11n, 0n), push(10n), push(8n), movRm(7n, 8n, 0n), call("rt_gc_copy"), pop(8n), pop(10n), movMr(8n, 0n, 0n), addRi(11n, 8n), jmp("rt_gc_remloop"), xaRtEmitGcMainPart3Onto);
}

/** Walk the per-thread linked list of active 32 MiB JIT arenas (TLS[400]) and scan each arena's live globals range. */
export function xaRtEmitGcJchainOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(8n, 400n), label("rt_gc_jchain_loop"), cmpRi(8n, 0n), jcc("e", "rt_gc_jchain_done"), movRm(11n, 8n, 33554408n), movRm(10n, 8n, 33554416n), cmpRr(11n, 10n), jcc("ae", "rt_gc_jchain_next"), movRgs(9n, 280n), cmpRr(11n, 9n), jcc("e", "rt_gc_jchain_next"), movRgs(9n, 480n), cmpRr(11n, 9n), jcc("e", "rt_gc_jchain_next"), push(8n), push(8n), call("rt_gc_scan_range"), pop(8n), pop(8n), label("rt_gc_jchain_next"), movRm(8n, 8n, 33554424n), jmp("rt_gc_jchain_loop"), label("rt_gc_jchain_done"));
}

/**
 * Adaptively double the young nursery (up to 32 MiB main / 16 MiB pool) after minor GC when live survival exceeds 25% of nursery.
 * Moving the reserved main nursery unmaps its whole with-arena reservation and disables region growth (rt_nur_rsv_* = 0).
 */
export function xaRtEmitGcNurseryGrowOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 272n), cmpRi(0n, 1n), jcc("e", "rt_gc_ng_skip"), movRi(1n, 33554432n), cmpRi(0n, 0n), jcc("e", "rt_gc_ng_cap"), movRi(1n, 16777216n), label("rt_gc_ng_cap"), movRgs(2n, 80n), cmpRr(1n, 2n), jcc("be", "rt_gc_ng_chk"), movRr(1n, 2n), label("rt_gc_ng_chk"), movRgs(6n, 32n), cmpRr(6n, 1n), jcc("ae", "rt_gc_ng_skip"), movRr(7n, 6n), shrRi(7n, 2n), movRgs(8n, 184n), cmpRr(8n, 7n), jcc("be", "rt_gc_ng_skip"), shlRi(6n, 1n), cmpRr(6n, 1n), jcc("be", "rt_gc_ng_mmap"), movRr(6n, 1n), label("rt_gc_ng_mmap"), movMr(5n, -96n, 6n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, -4096n), jcc("a", "rt_gc_ng_skip"), movRr(14n, 0n), movRgs(7n, 16n), movRgs(6n, 32n), movRrip(0n, "rt_nur_rsv_base"), cmpRr(0n, 7n), jcc("ne", "rt_gc_ng_unmap"), movRrip(6n, "rt_nur_rsv_end"), subRr(6n, 7n), movRi(0n, 0n), movRipr("rt_nur_rsv_base", 0n), movRipr("rt_nur_rsv_end", 0n), label("rt_gc_ng_unmap"), movRi(0n, 11n), syscall(), movRm(1n, 5n, -96n), movRr(15n, 14n), addRr(15n, 1n), movGsr(16n, 14n), movGsr(24n, 15n), movGsr(32n, 1n), label("rt_gc_ng_skip"));
}

/** Emit header-subtag comparisons for single-root-at-offset-8 objects (cell 40, sym 24, slice 200, f64s 120, i64s 152, future 176). */
export function xaRtEmitSlot8BranchesOnto(target: unknown, acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, 40n), jcc("e", target), cmpRi(0n, 24n), jcc("e", target), cmpRi(0n, 200n), jcc("e", target), cmpRi(0n, 120n), jcc("e", target), cmpRi(0n, 152n), jcc("e", target), cmpRi(0n, 176n), jcc("e", target));
}

/**
 * Trim the old space a major GC just compacted (base [rbp-48], mapped size [rbp-56], bump rbx) to
 * align_4k(young + max(semi TLS[80], live + room + 4096)), room = 4 * request [rbp-40] (capped inside a sandbox by
 * xa-rt-emit-gc-room-cap-onto), young = max(TLS[32], r15 - r14) after the shrink, and unmap the tail. Major GCs run exactly when the old space is full and size the to-space for that
 * pre-collection occupancy, so keeping the whole mapping doubled the old space on every major GC up to rt_gc_oom.
 * The kept part is at least the semi + nursery base the next to-space starts from, and it still fits the pending
 * request with room for three more (the 4 * request floor rt_gc_major sizes with) plus a whole-nursery promotion.
 * TLS[48]/TLS[72] take the trimmed end.
 */
export function xaRtEmitGcMajorTrimOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, -48n), movRr(0n, 3n), subRr(0n, 8n), movRm(1n, 5n, -40n), movRr(9n, 1n), shlRi(9n, 2n), xaRtEmitGcRoomCapOnto("rt_gc_room_tr", 1n, 9n, 10n), addRr(0n, 9n), addRi(0n, 4096n), movRgs(1n, 80n), cmpRr(0n, 1n), jcc("ae", "rt_gc_trim_sz"), movRr(0n, 1n), label("rt_gc_trim_sz"), movRr(1n, 15n), subRr(1n, 14n), movRgs(2n, 32n), cmpRr(1n, 2n), jcc("ae", "rt_gc_trim_yz"), movRr(1n, 2n), label("rt_gc_trim_yz"), addRr(0n, 1n), addRi(0n, 4095n), andRi(0n, -4096n), movRm(6n, 5n, -56n), cmpRr(0n, 6n), jcc("ae", "rt_gc_trim_done"), subRr(6n, 0n), movRr(7n, 8n), addRr(7n, 0n), movGsr(48n, 7n), movGsr(72n, 7n), movRi(0n, 11n), syscall(), label("rt_gc_trim_done"));
}

/** Emit Cheney BFS heap scan, weak-symbol table sweeping (rt_gc_sweep_weak_syms), stats update, major semispace swap, and rt_gc_scan_range. */
export function xaRtEmitGcMainPart3Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_gc_cheney"), movRm(11n, 5n, -64n), cmpRr(11n, 3n), jcc("ae", "rt_gc_finish"), movRm(0n, 11n, 0n), movRr(1n, 0n), shrRi(1n, 8n), addRr(1n, 11n), movMr(5n, -64n, 1n), andRi(0n, 248n), cmpRi(0n, 8n), jcc("e", "rt_gc_ch_pair"), xaRtEmitSlot8BranchesOnto("rt_gc_ch_cell"), cmpRi(0n, 32n), jcc("e", "rt_gc_ch_clo"), cmpRi(0n, 104n), jcc("e", "rt_gc_ch_vec"), cmpRi(0n, 168n), jcc("e", "rt_gc_ch_s16"), cmpRi(0n, 232n), jcc("e", "rt_gc_ch_hnode"), jmp("rt_gc_cheney"), label("rt_gc_ch_hnode"), movRm(10n, 5n, -64n), addRi(11n, 16n), call("rt_gc_scan_range"), jmp("rt_gc_cheney"), label("rt_gc_ch_vec"), movRm(10n, 11n, 8n), shlRi(10n, 3n), addRi(11n, 16n), addRr(10n, 11n), call("rt_gc_scan_range"), jmp("rt_gc_cheney"), label("rt_gc_ch_s16"), movRm(7n, 11n, 16n), call("rt_gc_copy"), movMr(11n, 16n, 0n), jmp("rt_gc_cheney"), label("rt_gc_ch_pair"), movRm(7n, 11n, 8n), call("rt_gc_copy"), movMr(11n, 8n, 0n), movRm(7n, 11n, 16n), call("rt_gc_copy"), movMr(11n, 16n, 0n), jmp("rt_gc_cheney"), label("rt_gc_ch_cell"), movRm(7n, 11n, 8n), call("rt_gc_copy"), movMr(11n, 8n, 0n), jmp("rt_gc_cheney"), label("rt_gc_ch_clo"), movRm(10n, 11n, 24n), addRi(10n, 1n), shlRi(10n, 3n), addRi(11n, 32n), addRr(10n, 11n), call("rt_gc_scan_range"), jmp("rt_gc_cheney"), label("rt_gc_finish"), movRrip(0n, "rt_multicore_active"), cmpRi(0n, 0n), jcc("ne", "rt_gc_stats_up"), movRgs(0n, 104n), movRgs(1n, 96n), cmpRi(1n, 0n), jcc("e", "rt_gc_chkws"), movRgs(2n, 112n), orRr(0n, 2n), label("rt_gc_chkws"), cmpRi(0n, 0n), jcc("e", "rt_gc_stats_up"), call("rt_gc_sweep_weak_syms"), label("rt_gc_stats_up"), movRi(0n, 0n), movGsr(128n, 0n), movRm(8n, 5n, -48n), movRr(0n, 3n), subRr(0n, 8n), movGsr(184n, 0n), movRgs(1n, 192n), cmpRr(0n, 1n), jcc("be", "rt_gc_nopk"), movGsr(192n, 0n), label("rt_gc_nopk"), movRgs(1n, 144n), addRi(1n, 1n), movGsr(144n, 1n), movRgs(0n, 96n), cmpRi(0n, 0n), jcc("ne", "rt_gc_fin_major"), movRgs(1n, 152n), addRi(1n, 1n), movGsr(152n, 1n), movGsr(56n, 3n), xaRtEmitGcNurseryGrowOnto, xaRtEmitGcNurseryShrinkOnto("rt_gc_nshr_mn"), call("rt_gc_sync_arenas"), movRr(12n, 14n), movRr(13n, 15n), xaRtEpiOnto, label("rt_gc_fin_major"), movRgs(1n, 160n), addRi(1n, 1n), movGsr(160n, 1n), movRgs(7n, 40n), cmpRi(7n, 0n), jcc("e", "rt_gc_swap"), movRgs(6n, 48n), subRr(6n, 7n), movRi(0n, 11n), syscall(), label("rt_gc_swap"), movRm(8n, 5n, -48n), movRm(9n, 5n, -56n), movGsr(40n, 8n), movGsr(64n, 8n), addRr(8n, 9n), movGsr(48n, 8n), movGsr(72n, 8n), movGsr(56n, 3n), movRgs(0n, 184n), shlRi(0n, 1n), movRgs(1n, 80n), label("rt_gc_semiup"), cmpRr(0n, 1n), jcc("b", "rt_gc_semidn"), shlRi(1n, 1n), jmp("rt_gc_semiup"), label("rt_gc_semidn"), movGsr(80n, 1n), xaRtEmitGcNurseryShrinkOnto("rt_gc_nshr_mj"), xaRtEmitGcMajorTrimOnto, call("rt_gc_sync_arenas"), movRr(12n, 14n), movRr(13n, 15n), xaRtEpiOnto, label("rt_gc_sweep_weak_syms"), movRi(9n, 0n), xaRtEmitSymtabBaseOnto(11n), movRi(1n, 0n), movRgs(7n, 40n), movRgs(6n, 48n), label("rt_ws_bkt"), cmpRi(1n, 16384n), jcc("ae", "rt_ws_done"), movRr(8n, 11n), movRm(0n, 8n, 0n), label("rt_ws_walk"), cmpRi(0n, 0n), jcc("e", "rt_ws_bnext"), movRm(2n, 0n, 24n), cmpRr(0n, 14n), jcc("b", "rt_ws_chkold"), cmpRr(0n, 15n), jcc("b", "rt_ws_incol"), label("rt_ws_chkold"), movRgs(10n, 96n), cmpRi(10n, 0n), jcc("e", "rt_ws_keep"), cmpRr(0n, 7n), jcc("b", "rt_ws_keep"), cmpRr(0n, 6n), jcc("ae", "rt_ws_keep"), label("rt_ws_incol"), movRm(10n, 0n, 0n), testRi(10n, 7n), jcc("e", "rt_ws_dead"), andRi(10n, -8n), movMr(8n, 0n, 10n), movMr(10n, 24n, 2n), leaRm(8n, 10n, 24n), movRi(9n, 1n), movRr(0n, 2n), jmp("rt_ws_walk"), label("rt_ws_dead"), movMr(8n, 0n, 2n), movRgs(10n, 168n), addRi(10n, 1n), movGsr(168n, 10n), movRr(0n, 2n), jmp("rt_ws_walk"), label("rt_ws_keep"), leaRm(8n, 0n, 24n), movRr(0n, 2n), jmp("rt_ws_walk"), label("rt_ws_bnext"), addRi(11n, 8n), addRi(1n, 1n), jmp("rt_ws_bkt"), label("rt_ws_done"), movRi(10n, 0n), movGsr(104n, 10n), movRgs(10n, 96n), cmpRi(10n, 0n), jcc("ne", "rt_ws_setold"), cmpRi(9n, 0n), jcc("e", "rt_ws_ret"), label("rt_ws_setold"), movGsr(112n, 9n), label("rt_ws_ret"), ret(), label("rt_gc_scan_range"), label("rt_gcsr_loop"), cmpRr(11n, 10n), jcc("ae", "rt_gcsr_done"), push(10n), movRm(7n, 11n, 0n), call("rt_gc_copy"), pop(10n), movMr(11n, 0n, 0n), addRi(11n, 8n), jmp("rt_gcsr_loop"), label("rt_gcsr_done"), ret());
}

/**
 * Skip the nursery reservation (jump to rt_itt_nmap1) unless getrlimit(res) succeeds with an unlimited soft limit:
 * a finite RLIMIT_AS (9) or RLIMIT_DATA (2, which counts private anonymous mappings) must not be eaten by it.
 */
export function xaRtEmitIttRlimInfOnto(res: unknown, acc: unknown): unknown {
  return xaAsm(acc, subRi(4n, 16n), leaRm(6n, 5n, -64n), movRi(7n, res), movRi(0n, 97n), syscall(), movRm(6n, 5n, -64n), addRi(4n, 16n), cmpRi(0n, 0n), jcc("ne", "rt_itt_nmap1"), cmpRi(6n, -1n), jcc("ne", "rt_itt_nmap1"));
}

/**
 * Map the thread nursery of soft size [rbp-40]; rax = base. The main thread (kind [rbp-16] = 0) first tries to reserve
 * 4x that size as demand-paged MAP_NORESERVE memory and records it in rt_nur_rsv_base/end, so a with-arena scope that
 * outgrows the nursery keeps bump-allocating there (xa-rt-emit-arena-grow-onto) instead of copying its live
 * temporaries in a minor GC. Isolated sandbox workers (rt_opt_sbworker != 0, whose RLIMIT_AS is installed later and
 * whose region growth is disabled), finite RLIMIT_AS/RLIMIT_DATA, or mapping failure fall back to mapping just the
 * nursery with no growth.
 */
export function xaRtEmitIttNurseryMapOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(2n, 5n, -16n), cmpRi(2n, 0n), jcc("ne", "rt_itt_nmap1"), movRrip(2n, "rt_opt_sbworker"), cmpRi(2n, 0n), jcc("ne", "rt_itt_nmap1"), xaRtEmitIttRlimInfOnto(9n), xaRtEmitIttRlimInfOnto(2n), movRm(6n, 5n, -40n), shlRi(6n, 2n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 16418n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, -4096n), jcc("a", "rt_itt_nmap1"), movRipr("rt_nur_rsv_base", 0n), movRm(6n, 5n, -40n), shlRi(6n, 2n), addRr(6n, 0n), movRipr("rt_nur_rsv_end", 6n), jmp("rt_itt_nrsv"), label("rt_itt_nmap1"), movRm(6n, 5n, -40n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), xaRtIttChk, label("rt_itt_nrsv"));
}

/** Emit rt_init_thread_tls (map TLS, nursery, old space, remset; set GS) and rt_init (bootstrap static values, t symbol, and 256 1-byte cached strings). */
export function xaRtEmitInitOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_init_thread_tls"), push(5n), movRr(5n, 4n), subRi(4n, 48n), movMr(5n, -8n, 7n), movMr(5n, -16n, 6n), movMr(5n, -24n, 2n), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, xaRtTlsSize()), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), xaRtIttChk, movMr(5n, -32n, 0n), movRr(6n, 0n), movRi(7n, 4097n), movRi(0n, 158n), syscall(), movRm(0n, 5n, -32n), movGsr(0n, 0n), movRm(0n, 5n, -24n), movGsr(8n, 0n), movRm(0n, 5n, -16n), movGsr(272n, 0n), movRi(1n, 7n), movGsr(232n, 1n), movGsr(240n, 1n), movGsr(248n, 1n), movGsr(256n, 1n), movGsr(65480n, 1n), movGsr(69648n, 1n), movRm(6n, 5n, -8n), movGsr(80n, 6n), movRi(1n, 33554432n), movRm(2n, 5n, -16n), cmpRi(2n, 0n), jcc("e", "rt_itt_nsz"), movRi(1n, 8388608n), cmpRi(2n, 2n), jcc("e", "rt_itt_nsz"), movRi(1n, 262144n), label("rt_itt_nsz"), cmpRr(6n, 1n), jcc("ae", "rt_itt_nmm"), movRr(1n, 6n), label("rt_itt_nmm"), movMr(5n, -40n, 1n), movGsr(32n, 1n), xaRtEmitIttNurseryMapOnto, movRr(12n, 0n), movGsr(16n, 0n), movRm(6n, 5n, -40n), addRr(0n, 6n), movRr(13n, 0n), movGsr(24n, 0n), movRm(6n, 5n, -8n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), xaRtIttChk, movGsr(40n, 0n), movGsr(56n, 0n), movGsr(64n, 0n), movRm(6n, 5n, -8n), addRr(0n, 6n), movGsr(48n, 0n), movGsr(72n, 0n), movRi(6n, 65536n), movRi(11n, 8192n), movRm(2n, 5n, -16n), cmpRi(2n, 0n), jcc("e", "rt_itt_rmm"), movRi(6n, 16384n), movRi(11n, 2048n), cmpRi(2n, 2n), jcc("e", "rt_itt_rmm"), movRi(6n, 4096n), movRi(11n, 512n), label("rt_itt_rmm"), push(11n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), xaRtIttChk, pop(11n), movGsr(120n, 0n), movGsr(136n, 11n), movRi(0n, 0n), movGsr(128n, 0n), movGsr(480n, 0n), movGsr(488n, 0n), movGsr(88n, 0n), movGsr(216n, 0n), movGsr(312n, 0n), movGsr(496n, 0n), movGsr(504n, 0n), movGsr(65472n, 0n), movGsr(65488n, 0n), movGsr(65496n, 0n), movGsr(65504n, 0n), movGsr(65512n, 0n), movGsr(65520n, 0n), movGsr(65528n, 0n), movGsr(69632n, 0n), movGsr(69640n, 0n), movRm(0n, 5n, -32n), movRr(4n, 5n), pop(5n), ret(), label("rt_init"), xaRtProWith(3n, 64n), movRrip(7n, "rt_semi_size"), movRi(6n, 0n), movRi(2n, 1n), xaRtEmitInitSecOnto, leaRip(0n, "rt_map_empty"), addRi(0n, 5n), movRipr("rt_val_empty_map", 0n), leaRip(0n, "rt_str_empty"), addRi(0n, 2n), movRipr("rt_val_empty_str", 0n), leaRip(0n, "rt_str_nil"), addRi(0n, 2n), movRipr("rt_val_nil_str", 0n), leaRip(0n, "rt_str_t"), addRi(0n, 2n), leaRip(1n, "rt_sym_t"), movMr(1n, 8n, 0n), leaRip(7n, "rt_str_t"), addRi(7n, 16n), movRi(6n, 1n), call("rt_hash_lower"), leaRip(1n, "rt_sym_t"), movMr(1n, 16n, 0n), andRi(0n, 16383n), xaRtEmitSymtabBaseOnto(2n), movXr64(2n, 0n, 1n), addRi(1n, 3n), movRipr("rt_val_t", 1n), movRi(7n, 6144n), call("rt_perm_alloc"), leaRip(8n, "xa_bss_base"), addRi(8n, 33280n), movRi(1n, 0n), label("rt_init_csloop"), cmpRi(1n, 256n), jcc("ge", "rt_init_done"), movRi(2n, 6160n), movMr(0n, 0n, 2n), movRi(2n, 1n), movMr(0n, 8n, 2n), movMr8(0n, 16n, 1n), movRi(2n, 0n), movMr8(0n, 17n, 2n), movRr(9n, 0n), addRi(9n, 2n), movXr64(8n, 1n, 9n), addRi(0n, 24n), addRi(1n, 1n), jmp("rt_init_csloop"), label("rt_init_done"), xaRtEpiOnto, xaRtEmitFreezeMulticoreOnto);
}

/** Emit rt_freeze_val (copy graphs to perm heap), rt_freeze_const_globals, and rt_enter_multicore (promote weak symbols to perm before spawning threads). */
export function xaRtEmitFreezeMulticoreOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_freeze_val"), movRr(0n, 7n), testRi(7n, 7n), jcc("e", "rt_fv_ret"), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 7n), jcc("e", "rt_fv_ret"), movRr(6n, 7n), andRi(6n, -8n), movRgs(8n, 16n), cmpRr(6n, 8n), jcc("b", "rt_fv_chkold"), movRgs(8n, 24n), cmpRr(6n, 8n), jcc("b", "rt_fv_do"), label("rt_fv_chkold"), movRgs(8n, 40n), cmpRr(6n, 8n), jcc("b", "rt_fv_ret"), movRgs(8n, 48n), cmpRr(6n, 8n), jcc("ae", "rt_fv_ret"), label("rt_fv_do"), call("rt_sb_stkchk"), push(5n), movRr(5n, 4n), subRi(4n, 48n), movMr(5n, -8n, 6n), movMr(5n, -16n, 1n), movRm(7n, 6n, 0n), shrRi(7n, 8n), movMr(5n, -32n, 7n), call("rt_perm_alloc"), movMr(5n, -24n, 0n), movRr(7n, 0n), movRm(6n, 5n, -8n), movRm(1n, 5n, -32n), shrRi(1n, 3n), repMovsq(), movRm(1n, 5n, -16n), cmpRi(1n, 1n), jcc("e", "rt_fv_pair"), movRm(8n, 5n, -24n), movRm(0n, 8n, 0n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("e", "rt_fv_slots"), cmpRi(0n, 232n), jcc("e", "rt_fv_slots"), cmpRi(0n, 168n), jcc("e", "rt_fv_s16"), xaRtEmitSlot8BranchesOnto("rt_fv_slot8"), cmpRi(0n, 32n), jcc("e", "rt_fv_closure"), jmp("rt_fv_done"), label("rt_fv_slot8"), movRm(7n, 8n, 8n), call("rt_freeze_val"), movRm(8n, 5n, -24n), movMr(8n, 8n, 0n), jmp("rt_fv_done"), label("rt_fv_s16"), movRm(7n, 8n, 16n), call("rt_freeze_val"), movRm(8n, 5n, -24n), movMr(8n, 16n, 0n), jmp("rt_fv_done"), label("rt_fv_pair"), movRm(8n, 5n, -24n), movRm(7n, 8n, 8n), call("rt_freeze_val"), movRm(8n, 5n, -24n), movMr(8n, 8n, 0n), movRm(7n, 8n, 16n), call("rt_freeze_val"), movRm(8n, 5n, -24n), movMr(8n, 16n, 0n), jmp("rt_fv_done"), label("rt_fv_closure"), movRi(0n, 40n), jmp("rt_fv_slots_setup"), label("rt_fv_slots"), movRi(0n, 16n), label("rt_fv_slots_setup"), movMr(5n, -40n, 0n), label("rt_fv_sloop"), movRm(0n, 5n, -40n), movRm(1n, 5n, -32n), cmpRr(0n, 1n), jcc("ae", "rt_fv_done"), movRm(8n, 5n, -24n), addRr(8n, 0n), movRm(7n, 8n, 0n), call("rt_freeze_val"), movRm(8n, 5n, -24n), movRm(1n, 5n, -40n), addRr(8n, 1n), movMr(8n, 0n, 0n), addRi(1n, 8n), movMr(5n, -40n, 1n), jmp("rt_fv_sloop"), label("rt_fv_done"), movRm(0n, 5n, -24n), movRm(1n, 5n, -16n), orRr(0n, 1n), movRr(4n, 5n), pop(5n), label("rt_fv_ret"), ret(), label("rt_freeze_const_globals"), movRrip(0n, "rt_const_frozen"), cmpRi(0n, 0n), jcc("ne", "rt_fcg_ret"), push(5n), movRr(5n, 4n), subRi(4n, 16n), leaRip(0n, "xa_const_globals_start"), leaRip(1n, "xa_const_globals_end"), movMr(5n, -8n, 0n), movMr(5n, -16n, 1n), label("rt_fcg_loop"), movRm(8n, 5n, -8n), movRm(9n, 5n, -16n), cmpRr(8n, 9n), jcc("ae", "rt_fcg_done"), movRm(7n, 8n, 0n), call("rt_freeze_val"), movRm(8n, 5n, -8n), movMr(8n, 0n, 0n), addRi(8n, 8n), movMr(5n, -8n, 8n), jmp("rt_fcg_loop"), label("rt_fcg_done"), movRi(0n, 1n), movRipr("rt_const_frozen", 0n), movRr(4n, 5n), pop(5n), label("rt_fcg_ret"), ret(), label("rt_enter_multicore"), movRrip(0n, "rt_multicore_active"), cmpRi(0n, 0n), jcc("ne", "rt_em_fastret"), movRgs(0n, 104n), movRgs(1n, 112n), orRr(0n, 1n), cmpRi(0n, 0n), jcc("e", "rt_em_mark"), xaRtProWith(3n, 48n), movRi(7n, -1n), call("rt_gc"), movRi(0n, 0n), movMr(5n, -40n, 0n), label("rt_em_bkt"), movRm(1n, 5n, -40n), cmpRi(1n, 16384n), jcc("ae", "rt_em_rewrite"), xaRtEmitSymtabBaseOnto(8n), shlRi(1n, 3n), addRr(8n, 1n), movMr(5n, -48n, 8n), movRm(0n, 8n, 0n), movMr(5n, -56n, 0n), label("rt_em_walk"), movRm(9n, 5n, -56n), cmpRi(9n, 0n), jcc("e", "rt_em_bnext"), movRm(10n, 9n, 24n), movMr(5n, -64n, 10n), movRgs(11n, 40n), cmpRr(9n, 11n), jcc("b", "rt_em_keep"), movRgs(11n, 48n), cmpRr(9n, 11n), jcc("ae", "rt_em_keep"), movRm(7n, 9n, 8n), call("rt_freeze_val"), movMr(5n, -72n, 0n), movRi(7n, 32n), call("rt_perm_alloc"), movRm(9n, 5n, -56n), movRi(2n, 8216n), movMr(0n, 0n, 2n), movRm(2n, 5n, -72n), movMr(0n, 8n, 2n), movRm(2n, 9n, 16n), movMr(0n, 16n, 2n), movRm(10n, 5n, -64n), movMr(0n, 24n, 10n), movRm(8n, 5n, -48n), movMr(8n, 0n, 0n), movRr(2n, 0n), addRi(2n, 3n), movMr(9n, 0n, 2n), leaRm(8n, 0n, 24n), movMr(5n, -48n, 8n), movMr(5n, -56n, 10n), jmp("rt_em_walk"), label("rt_em_keep"), leaRm(8n, 9n, 24n), movMr(5n, -48n, 8n), movRm(10n, 5n, -64n), movMr(5n, -56n, 10n), jmp("rt_em_walk"), label("rt_em_bnext"), movRm(1n, 5n, -40n), addRi(1n, 1n), movMr(5n, -40n, 1n), jmp("rt_em_bkt"), label("rt_em_rewrite"), movRi(0n, 0n), movGsr(104n, 0n), movGsr(112n, 0n), movRi(7n, -1n), call("rt_gc"), movRi(0n, 1n), movRipr("rt_multicore_active", 0n), xaRtEpiOnto, label("rt_em_mark"), movRi(0n, 1n), movRipr("rt_multicore_active", 0n), label("rt_em_fastret"), ret());
}

/** Initialize main-thread TLS, ignore SIGPIPE via rt_sigaction(13), and seed rt_hash_seed from getrandom(318). */
export function xaRtEmitInitSecOnto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_init_thread_tls"), movRi(0n, 1n), movMr(5n, -80n, 0n), movRi(0n, 0n), movMr(5n, -72n, 0n), movMr(5n, -64n, 0n), movMr(5n, -56n, 0n), movRi(7n, 13n), leaRm(6n, 5n, -80n), movRi(2n, 0n), movRi(10n, 8n), movRi(0n, 13n), syscall(), movRi(0n, -7046029254386353131n), movMr(5n, -48n, 0n), leaRm(7n, 5n, -48n), movRi(6n, 8n), movRi(2n, 0n), movRi(0n, 318n), syscall(), movRm(0n, 5n, -48n), movRipr("rt_hash_seed", 0n));
}

/** Initialize the 64-bit FNV-1a offset basis XORed with per-process randomized rt_hash_seed. */
export function xaRtEmitFnvInitOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, -3750763034362895579n), movRrip(8n, "rt_hash_seed"), xorRr(0n, 8n));
}

/** Record rt_sym_lock ownership in TLS[432] bit 1 before re-probing the intern table under multicore. */
export function xaRtEmitSymLockMarkOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_int_recheck"), movRgs(9n, 432n), orRi(9n, 2n), movGsr(432n, 9n));
}

/** Release rt_sym_lock and clear its unwind-tracking bit 1 in TLS[432]. */
export function xaRtEmitSymUnlockOnto(acc: unknown): unknown {
  return xaAsm(acc, movMr(8n, 0n, 9n), movRgs(9n, 432n), andRi(9n, -3n), movGsr(432n, 9n));
}

/** Charge new remote symbols under the existing symbol-table lock. */
export function xaRtEmitRemoteSymbolBudgetOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 65512n), cmpRi(0n, 0n), jcc("e", "rt_int_remote_ok"), movRr(2n, 7n), addRi(2n, 24n), andRi(2n, -8n), addRi(2n, 32n), movRrip(1n, "rt_remote_symbol_bytes"), addRr(2n, 1n), cmpRi(2n, 8388608n), jcc("be", "rt_int_remote_charge"), leaRip(8n, "rt_sym_lock"), movRi(9n, 0n), xaRtEmitSymUnlockOnto, jmp("rt_act_err_msg"), label("rt_int_remote_charge"), movRipr("rt_remote_symbol_bytes", 2n), label("rt_int_remote_ok"));
}

/** Enforce symbol length (<=16 MiB), remote symbol budget, and sandbox 1 KiB / 16x-weighted memory quota before allocating a new symbol. */
export function xaRtEmitIntSbChkOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_int_new"), movRm(7n, 5n, -48n), cmpRi(7n, 16777216n), jcc("be", "rt_int_sb_lenok"), movRm(1n, 5n, -72n), cmpRi(1n, 0n), jcc("e", "rt_prim_oob"), leaRip(8n, "rt_sym_lock"), movRi(9n, 0n), xaRtEmitSymUnlockOnto, jmp("rt_prim_oob"), label("rt_int_sb_lenok"), xaRtEmitRemoteSymbolBudgetOnto, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_int_sb_ok"), cmpRi(7n, 1024n), jcc("a", "rt_int_sb_fail"), addRi(7n, 24n), andRi(7n, -8n), addRi(7n, 32n), shlRi(7n, 4n), movRr(10n, 12n), movRgs(11n, 408n), subRr(10n, 11n), movRgs(2n, 336n), cmpRr(10n, 2n), jcc("a", "rt_int_sb_fail"), movRr(11n, 2n), subRr(11n, 10n), cmpRr(7n, 11n), jcc("a", "rt_int_sb_fail"), subRr(2n, 7n), movGsr(336n, 2n), movRgs(10n, 408n), addRr(10n, 2n), cmpRr(10n, 13n), jcc("ae", "rt_int_sb_ok"), movRr(13n, 10n), jmp("rt_int_sb_ok"), label("rt_int_sb_fail"), movRm(1n, 5n, -72n), cmpRi(1n, 0n), jcc("e", "rt_sandbox_mem_err"), leaRip(8n, "rt_sym_lock"), movRi(9n, 0n), xaRtEmitSymUnlockOnto, jmp("rt_sandbox_mem_err"), label("rt_int_sb_ok"));
}

/** Load the base address of the 16,384-bucket global symbol hash table at xa_bss_base + 49152. */
export function xaRtEmitSymtabBaseOnto(reg: unknown, acc: unknown): unknown {
  return xaAsm(acc, leaRip(reg, "xa_bss_base"), addRi(reg, 49152n));
}

/** Fold one ASCII-lowercased byte into the FNV-1a hash accumulator in rax. */
export function xaRtEmitHashLowerStepOnto(mix_lbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, movzxRx8(2n, 7n, 1n), movRr(9n, 2n), subRi(9n, 65n), cmpRi(9n, 26n), jcc("ae", mix_lbl), addRi(2n, 32n), label(mix_lbl), xorRr(0n, 2n), imulRr(0n, 8n), addRi(1n, 1n));
}

/** Hash 8 pure-ASCII bytes per iteration using branchless SWAR A-Z lowercasing (falls back to byte loop if high bit set). */
export function xaRtEmitHashLowerSwarOnto(pfx: unknown, acc: unknown): unknown {
  const qloop = (pfx + "_qloop");
  return xaAsm(acc, label(qloop), movRr(9n, 6n), subRr(9n, 1n), cmpRi(9n, 8n), jcc("b", (pfx + "_loop")), movRr(2n, 7n), addRr(2n, 1n), movRm(2n, 2n, 0n), testRr(2n, 10n), jcc("ne", (pfx + "_bchunk")), movRi(9n, 4557430888798830399n), addRr(9n, 2n), movRi(11n, 2676586395008836901n), addRr(11n, 2n), xorRr(9n, 11n), andRr(9n, 10n), shrRi(9n, 2n), orRr(2n, 9n), movRrip(9n, "rt_hash_seed"), xorRr(2n, 9n), movRi(11n, -1800455987208640293n), xorRr(0n, 11n), mulR(2n), xorRr(0n, 2n), addRi(1n, 8n), jmp(qloop));
}

/** Byte-by-byte fallback for an 8-byte chunk containing non-ASCII bytes (>=0x80) during case-insensitive symbol hashing. */
export function xaRtEmitHashLowerBchunkOnto(pfx: unknown, acc: unknown): unknown {
  const bcloop = (pfx + "_bcloop");
  return xaAsm(acc, label((pfx + "_bchunk")), leaRm(11n, 1n, 8n), label(bcloop), xaRtEmitHashLowerStepOnto((pfx + "_bcmix")), cmpRr(1n, 11n), jcc("b", bcloop), jmp((pfx + "_qloop")));
}

/** Hash the trailing <8 bytes of a symbol name case-insensitively. */
export function xaRtEmitHashLowerTailOnto(pfx: unknown, acc: unknown): unknown {
  const loop_lbl = (pfx + "_loop");
  const done_lbl = (pfx + "_done");
  return xaAsm(acc, label(loop_lbl), cmpRr(1n, 6n), jcc("ae", done_lbl), xaRtEmitHashLowerStepOnto((pfx + "_mix")), jmp(loop_lbl), label(done_lbl));
}

/** Enforce sandbox 1 KiB symbol-hash length cap and charge 1 fuel unit per 64 bytes hashed. */
export function xaRtEmitHashSbChkOnto(pfx: unknown, acc: unknown): unknown {
  const oklbl = (pfx + "_sbok");
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", oklbl), cmpRi(6n, 1024n), jcc("a", "rt_sandbox_mem_err"), movRr(8n, 6n), shrRi(8n, 6n), addRi(8n, 1n), movRgs(0n, 328n), subRr(0n, 8n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label(oklbl));
}

/** Avalanche-finalize the FNV-1a hash so low bucket-index bits mix all 8-byte SWAR lanes. */
export function xaRtEmitHashFinalOnto(acc: unknown): unknown {
  return xaAsm(acc, movRr(2n, 0n), shrRi(2n, 32n), xorRr(0n, 2n), movRi(8n, -4658895280553007687n), imulRr(0n, 8n), movRr(2n, 0n), shrRi(2n, 29n), xorRr(0n, 2n));
}

/** Emit the complete sandbox-checked, seeded, SWAR-accelerated case-insensitive hash pipeline. */
export function xaRtEmitHashLowerBodyOnto(pfx: unknown, acc: unknown): unknown {
  return xaAsm(xaRtEmitHashSbChkOnto(pfx, acc), xaRtEmitFnvInitOnto, movRi(8n, 1099511628211n), movRi(1n, 0n), cmpRi(6n, 8n), jcc("b", (pfx + "_loop")), movRi(10n, -9187201950435737472n), xaRtEmitHashLowerSwarOnto(pfx), xaRtEmitHashLowerBchunkOnto(pfx), xaRtEmitHashLowerTailOnto(pfx), xaRtEmitHashFinalOnto);
}

/** Emit rt_hash_lower: callable case-insensitive string hash routine for symbol interning. */
export function xaRtEmitHashLowerOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_hash_lower"), xaRtEmitHashLowerBodyOnto("rt_hl"), ret());
}

/**
 * Compare candidate symbol bytes (rdi) against interned lowercase string (rsi) of length r11 using branchless
 * unrolled exact-match fast paths (0..3 bytes, 4..7 u32+overlap, 8..16 qword+overlap, >16 qword loop+overlap)
 * with ASCII case-folding byte fallback only on uppercase input or hash collision.
 */
export function xaRtEmitIntFastCmpOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(11n, 8n), jcc("b", "rt_int_fast_lt8"), movRm(0n, 7n, 0n), movRm(2n, 6n, 0n), cmpRr(0n, 2n), jcc("ne", "rt_int_fast_ci0"), cmpRi(11n, 8n), jcc("e", "rt_int_fast_found"), cmpRi(11n, 16n), jcc("be", "rt_int_fast_qtail"), movRi(1n, 8n), label("rt_int_fast_qloop"), movRr(0n, 11n), subRr(0n, 1n), cmpRi(0n, 8n), jcc("b", "rt_int_fast_qtail"), movRr(0n, 7n), addRr(0n, 1n), movRm(0n, 0n, 0n), movRr(2n, 6n), addRr(2n, 1n), movRm(2n, 2n, 0n), cmpRr(0n, 2n), jcc("ne", "rt_int_fast_cmp"), addRi(1n, 8n), jmp("rt_int_fast_qloop"), label("rt_int_fast_qtail"), leaRm(1n, 11n, -8n), movRr(0n, 7n), addRr(0n, 1n), movRm(0n, 0n, 0n), movRr(2n, 6n), addRr(2n, 1n), movRm(2n, 2n, 0n), cmpRr(0n, 2n), jcc("e", "rt_int_fast_found"), jmp("rt_int_fast_cmp"), label("rt_int_fast_lt8"), cmpRi(11n, 4n), jcc("b", "rt_int_fast_lt4"), movRm32(0n, 7n, 0n), movRm32(2n, 6n, 0n), cmpRr(0n, 2n), jcc("ne", "rt_int_fast_ci0"), cmpRi(11n, 4n), jcc("e", "rt_int_fast_found"), leaRm(1n, 11n, -4n), movRr(0n, 7n), addRr(0n, 1n), movRm32(0n, 0n, 0n), movRr(2n, 6n), addRr(2n, 1n), movRm32(2n, 2n, 0n), cmpRr(0n, 2n), jcc("e", "rt_int_fast_found"), jmp("rt_int_fast_ci0"), label("rt_int_fast_lt4"), cmpRi(11n, 0n), jcc("e", "rt_int_fast_found"), movzxRm8(0n, 7n, 0n), movzxRm8(2n, 6n, 0n), cmpRr(0n, 2n), jcc("ne", "rt_int_fast_ci0"), cmpRi(11n, 1n), jcc("e", "rt_int_fast_found"), movzxRm8(0n, 7n, 1n), movzxRm8(2n, 6n, 1n), cmpRr(0n, 2n), jcc("ne", "rt_int_fast_ci0"), cmpRi(11n, 2n), jcc("e", "rt_int_fast_found"), movzxRm8(0n, 7n, 2n), movzxRm8(2n, 6n, 2n), cmpRr(0n, 2n), jcc("e", "rt_int_fast_found"), label("rt_int_fast_ci0"), movRi(1n, 0n), label("rt_int_fast_cmp"), cmpRr(1n, 11n), jcc("ae", "rt_int_fast_found"), movzxRx8(0n, 7n, 1n), movzxRx8(2n, 6n, 1n), cmpRr(0n, 2n), jcc("e", "rt_int_fast_cnext"), subRi(0n, 65n), cmpRi(0n, 26n), jcc("ae", "rt_int_fast_next"), addRi(0n, 97n), cmpRr(0n, 2n), jcc("ne", "rt_int_fast_next"), label("rt_int_fast_cnext"), addRi(1n, 1n), jmp("rt_int_fast_cmp"));
}

/** Emit rt_intern_buf: lock-free read fast path over the 16,384-bucket symbol table with spinlock-serialized permanent insertion on miss. */
export function xaRtEmitSymbolsOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitHashLowerOnto, label("rt_intern_buf"), xaRtEmitHashLowerBodyOnto("rt_ib_hl"), movRr(11n, 6n), movRr(10n, 0n), movRr(9n, 0n), andRi(9n, 16383n), xaRtEmitSymtabBaseOnto(2n), movRx64(8n, 2n, 9n), label("rt_int_fast_walk"), cmpRi(8n, 0n), jcc("e", "rt_int_miss_slow"), movRm(0n, 8n, 16n), cmpRr(0n, 10n), jcc("ne", "rt_int_fast_next"), movRm(2n, 8n, 8n), movRm(0n, 2n, 6n), cmpRr(0n, 11n), jcc("ne", "rt_int_fast_next"), leaRm(6n, 2n, 14n), xaRtEmitIntFastCmpOnto, label("rt_int_fast_found"), movRr(0n, 8n), addRi(0n, 3n), ret(), label("rt_int_fast_next"), call("rt_sandbox_tick"), movRm(8n, 8n, 24n), jmp("rt_int_fast_walk"), label("rt_int_miss_slow"), xaRtProWith(3n, 48n), movMr(5n, -40n, 7n), movMr(5n, -48n, 11n), movMr(5n, -56n, 10n), movMr(5n, -64n, 9n), movRrip(0n, "rt_multicore_active"), movMr(5n, -72n, 0n), cmpRi(0n, 0n), jcc("e", "rt_int_new"), leaRip(8n, "rt_sym_lock"), label("rt_int_spin"), movRi(9n, 1n), lockXchgMr(8n, 0n, 9n), cmpRi(9n, 0n), jcc("e", "rt_int_recheck"), pause(), jmp("rt_int_spin"), xaRtEmitSymLockMarkOnto, xaRtEmitSymtabBaseOnto(2n), movRm(1n, 5n, -64n), movRx64(8n, 2n, 1n), label("rt_int_walk"), cmpRi(8n, 0n), jcc("e", "rt_int_new"), movRm(9n, 8n, 16n), movRm(10n, 5n, -56n), cmpRr(9n, 10n), jcc("ne", "rt_int_next"), movRm(9n, 8n, 8n), movRm(10n, 9n, 6n), movRm(11n, 5n, -48n), cmpRr(10n, 11n), jcc("ne", "rt_int_next"), movRm(7n, 5n, -40n), leaRm(6n, 9n, 14n), movRi(1n, 0n), label("rt_int_cmp"), cmpRr(1n, 11n), jcc("ae", "rt_int_found"), movzxRx8(0n, 7n, 1n), cmpRi(0n, 65n), jcc("b", "rt_int_c2"), cmpRi(0n, 90n), jcc("a", "rt_int_c2"), addRi(0n, 32n), label("rt_int_c2"), movzxRx8(2n, 6n, 1n), cmpRr(0n, 2n), jcc("ne", "rt_int_next"), addRi(1n, 1n), jmp("rt_int_cmp"), label("rt_int_found"), movRr(0n, 8n), addRi(0n, 3n), jmp("rt_int_ret"), label("rt_int_next"), call("rt_sandbox_tick"), movRm(8n, 8n, 24n), jmp("rt_int_walk"), xaRtEmitIntSbChkOnto, movRm(7n, 5n, -48n), addRi(7n, 24n), andRi(7n, -8n), push(7n), call("rt_perm_alloc"), pop(2n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(11n, 5n, -48n), movMr(0n, 8n, 11n), movRm(7n, 5n, -40n), leaRm(6n, 0n, 16n), movRi(1n, 0n), label("rt_int_cpl"), cmpRr(1n, 11n), jcc("ae", "rt_int_cpend"), movzxRx8(2n, 7n, 1n), cmpRi(2n, 65n), jcc("b", "rt_int_cps"), cmpRi(2n, 90n), jcc("a", "rt_int_cps"), addRi(2n, 32n), label("rt_int_cps"), movXr8(6n, 1n, 2n), addRi(1n, 1n), jmp("rt_int_cpl"), label("rt_int_cpend"), movRi(2n, 0n), movXr8(6n, 11n, 2n), addRi(0n, 2n), push(0n), movRi(7n, 32n), call("rt_perm_alloc"), pop(9n), movRi(2n, 8216n), movMr(0n, 0n, 2n), movMr(0n, 8n, 9n), movRm(2n, 5n, -56n), movMr(0n, 16n, 2n), xaRtEmitSymtabBaseOnto(2n), movRm(1n, 5n, -64n), movRx64(8n, 2n, 1n), movMr(0n, 24n, 8n), movXr64(2n, 1n, 0n), addRi(0n, 3n), label("rt_int_ret"), movRm(1n, 5n, -72n), cmpRi(1n, 0n), jcc("e", "rt_int_ep"), leaRip(8n, "rt_sym_lock"), movRi(9n, 0n), xaRtEmitSymUnlockOnto, label("rt_int_ep"), xaRtEpiOnto);
}

/** Emit rt_memcpy_fast (XMM-clean GPR rep movsq/16B-unrolled/overlapping 8B/4B/byte), rt_str_from_buf (cached 0/1-byte strings), and rt_str_from_cstr. */
export function xaRtEmitStringsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_memcpy_fast"), cmpRi(1n, 16n), jcc("ae", "rt_mcp_ge16"), cmpRi(1n, 8n), jcc("b", "rt_mcp_lt8"), movRm(2n, 6n, 0n), movMr(7n, 0n, 2n), addRr(6n, 1n), addRr(7n, 1n), movRm(2n, 6n, -8n), movMr(7n, -8n, 2n), xorRr(1n, 1n), ret(), label("rt_mcp_lt8"), cmpRi(1n, 4n), jcc("b", "rt_mcp_lt4"), movRm32(2n, 6n, 0n), movMr32(7n, 0n, 2n), addRr(6n, 1n), addRr(7n, 1n), movRm32(2n, 6n, -4n), movMr32(7n, -4n, 2n), xorRr(1n, 1n), ret(), label("rt_mcp_lt4"), cmpRi(1n, 0n), jcc("e", "rt_mcp_done"), movzxRm8(2n, 6n, 0n), movMr8(7n, 0n, 2n), cmpRi(1n, 1n), jcc("e", "rt_mcp_adv"), movzxRm8(2n, 6n, 1n), movMr8(7n, 1n, 2n), cmpRi(1n, 2n), jcc("e", "rt_mcp_adv"), movzxRm8(2n, 6n, 2n), movMr8(7n, 2n, 2n), label("rt_mcp_adv"), addRr(6n, 1n), addRr(7n, 1n), xorRr(1n, 1n), label("rt_mcp_done"), ret(), label("rt_mcp_ge16"), cmpRi(1n, 64n), jcc("b", "rt_mcp_16"), movRr(2n, 1n), andRi(2n, 7n), shrRi(1n, 3n), repMovsq(), cmpRi(2n, 0n), jcc("e", "rt_mcp_done"), addRr(6n, 2n), addRr(7n, 2n), movRm(2n, 6n, -8n), movMr(7n, -8n, 2n), ret(), label("rt_mcp_16"), movRm(2n, 6n, 0n), movMr(7n, 0n, 2n), movRm(2n, 6n, 8n), movMr(7n, 8n, 2n), addRi(6n, 16n), addRi(7n, 16n), subRi(1n, 16n), cmpRi(1n, 16n), jcc("ae", "rt_mcp_16"), cmpRi(1n, 0n), jcc("e", "rt_mcp_done"), cmpRi(1n, 8n), jcc("be", "rt_mcp_tail8"), movRm(2n, 6n, 0n), movMr(7n, 0n, 2n), label("rt_mcp_tail8"), addRr(6n, 1n), addRr(7n, 1n), movRm(2n, 6n, -8n), movMr(7n, -8n, 2n), xorRr(1n, 1n), ret(), label("rt_str_from_buf"), cmpRi(6n, 0n), jcc("ne", "rt_sfb_chk1"), movRrip(0n, "rt_val_empty_str"), ret(), label("rt_sfb_chk1"), cmpRi(6n, 1n), jcc("ne", "rt_sfb_alloc"), movzxRm8(1n, 7n, 0n), leaRip(2n, "xa_bss_base"), addRi(2n, 33280n), movRx64(0n, 2n, 1n), ret(), label("rt_sfb_alloc"), xaRtProWith(3n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRr(7n, 6n), addRi(7n, 24n), andRi(7n, -8n), movMr(5n, -56n, 7n), call("rt_alloc"), movRm(2n, 5n, -56n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(1n, 5n, -48n), movMr(0n, 8n, 1n), leaRm(7n, 0n, 16n), movRm(6n, 5n, -40n), call("rt_memcpy_fast"), movRi(2n, 0n), movMr8(7n, 0n, 2n), addRi(0n, 2n), xaRtEpiOnto, label("rt_str_from_cstr"), push(7n), call("rt_cstr_len"), pop(7n), movRr(6n, 0n), jmp("rt_str_from_buf"), xaRtEmitStringBuiltinsOnto);
}

/** Verify register holds a tag-2 string or abort via rt_cca_notstr. */
export function xaRtEmitChkStrRegOnto(reg: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRr(0n, reg), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_cca_notstr"));
}

/** Verify register holds a tag-0 fixnum or abort via rt_ux_notnum. */
export function xaRtEmitChkFixRegOnto(reg: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, testRi(reg, 7n));
  return xaAsm(buf, jcc("ne", "rt_ux_notnum"));
}

/** Emit callable rt_check_string helper validating tag-2 string in rdi (else rt_os_notstr). */
export function xaRtEmitCheckStringOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_check_string"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), ret());
}

/** Emit rt_b_char_code: return first byte of string as fixnum, or 0 for empty string. */
export function xaRtEmitCcBodyOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_char_code"), xaRtEmitChkStrRegOnto(7n), movRm(0n, 7n, 6n), cmpRi(0n, 0n), jcc("le", "rt_cc_empty"), movzxRm8(0n, 7n, 14n), shlRi(0n, 3n), ret(), label("rt_cc_empty"), movRi(0n, 0n));
}

/** Emit rt_b_string_ref entry type guards validating string rdi and fixnum index rsi. */
export function xaRtEmitSrefChkOnto(acc: unknown): unknown {
  const buf = xaRtEmitChkStrRegOnto(7n, xaAsm(acc, label("rt_b_string_ref")));
  return xaRtEmitChkFixRegOnto(6n, buf);
}

/** Bounds-check resolved string index against [0, len) or abort via rt_cca_oob. */
export function xaRtEmitSrefOobOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sref_pos"), cmpRi(6n, 0n), jcc("l", "rt_cca_oob"), cmpRr(6n, 1n), jcc("ge", "rt_cca_oob"));
}

/** Validate tag-3 symbol in rdi for rt_b_symbol_to_string (else rt_err_type). */
export function xaRtEmitSymChkOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sym2s_ok"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 3n), jcc("ne", "rt_err_type"));
}

/** Enforce the 64 MiB combined string-length limit in rt_str_append2 before allocation. */
export function xaRtEmitSa2CapOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sa2_go"), cmpRi(1n, 67108864n), jcc("a", "rt_err_str_big"), cmpRi(2n, 67108864n), jcc("a", "rt_err_str_big"), addRr(1n, 2n), cmpRi(1n, 67108864n), jcc("a", "rt_err_str_big"));
}

/** Validate each string argument and accumulate total length under the 64 MiB cap in rt_b_string_append. */
export function xaRtEmitBsaItemChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRx64(8n, 6n, 1n), xaRtEmitChkStrRegOnto(8n), movRm(9n, 8n, 6n), cmpRi(9n, 67108864n), jcc("a", "rt_err_str_big"), addRr(2n, 9n), cmpRi(2n, 67108864n), jcc("a", "rt_err_str_big"));
}

/** Route string->symbol to permanent interning when multicore or a with-arena frame is active (avoiding weak-sym arena dangling refs). */
export function xaRtEmitWsymArenaChkOnto(acc: unknown): unknown {
  return xaAsm(acc, jcc("ne", "rt_wsym_perm"), movRgs(0n, 65496n), cmpRi(0n, 0n), jcc("e", "rt_wsym_st"), label("rt_wsym_perm"));
}

/** Emit string-length, char-code, string-ref, string->symbol (with single-threaded GC-collectible weak symbols), and symbol->string. */
export function xaRtEmitStringBuiltinsOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitCheckStringOnto, label("rt_b_string_length"), xaRtEmitChkStrRegOnto(7n), movRm(0n, 7n, 6n), shlRi(0n, 3n), ret(), xaRtEmitCcBodyOnto, ret(), xaRtEmitSrefChkOnto, sarRi(6n, 3n), movRm(1n, 7n, 6n), cmpRi(6n, 0n), jcc("ge", "rt_sref_pos"), addRr(6n, 1n), xaRtEmitSrefOobOnto, leaRm(2n, 7n, 14n), movzxRx8(1n, 2n, 6n), leaRip(2n, "xa_bss_base"), addRi(2n, 33280n), movRx64(0n, 2n, 1n), ret(), label("rt_b_string_to_symbol"), xaRtEmitChkStrRegOnto(7n), movRrip(0n, "rt_multicore_active"), cmpRi(0n, 0n), xaRtEmitWsymArenaChkOnto, movRm(6n, 7n, 6n), leaRm(7n, 7n, 14n), jmp("rt_intern_buf"), label("rt_wsym_st"), xaRtProWith(5n, 32n), movMr(5n, -40n, 7n), movRm(6n, 7n, 6n), leaRm(7n, 7n, 14n), call("rt_hash_lower"), movMr(5n, -56n, 0n), movRr(1n, 0n), andRi(1n, 16383n), movMr(5n, -64n, 1n), xaRtEmitSymtabBaseOnto(2n), movRx64(8n, 2n, 1n), label("rt_wsym_walk"), cmpRi(8n, 0n), jcc("e", "rt_wsym_new"), movRm(9n, 8n, 16n), movRm(10n, 5n, -56n), cmpRr(9n, 10n), jcc("ne", "rt_wsym_next"), movRm(9n, 8n, 8n), movRm(10n, 9n, 6n), movRm(7n, 5n, -40n), movRm(11n, 7n, 6n), cmpRr(10n, 11n), jcc("ne", "rt_wsym_next"), leaRm(7n, 7n, 14n), leaRm(6n, 9n, 14n), movRi(1n, 0n), label("rt_wsym_cmp"), cmpRr(1n, 11n), jcc("ae", "rt_wsym_found"), movzxRx8(0n, 7n, 1n), cmpRi(0n, 65n), jcc("b", "rt_wsym_c2"), cmpRi(0n, 90n), jcc("a", "rt_wsym_c2"), addRi(0n, 32n), label("rt_wsym_c2"), movzxRx8(2n, 6n, 1n), cmpRr(0n, 2n), jcc("ne", "rt_wsym_next"), addRi(1n, 1n), jmp("rt_wsym_cmp"), label("rt_wsym_found"), movRr(0n, 8n), addRi(0n, 3n), xaRtEpiOnto, label("rt_wsym_next"), call("rt_sandbox_tick"), movRm(8n, 8n, 24n), jmp("rt_wsym_walk"), label("rt_wsym_new"), movRm(8n, 5n, -40n), movRm(7n, 8n, 6n), cmpRi(7n, 0n), jcc("ne", "rt_wsym_allocs"), movRrip(0n, "rt_val_empty_str"), movMr(5n, -48n, 0n), jmp("rt_wsym_mknode"), label("rt_wsym_allocs"), addRi(7n, 24n), andRi(7n, -8n), movMr(5n, -72n, 7n), call("rt_alloc"), movRm(2n, 5n, -72n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(8n, 5n, -40n), movRm(11n, 8n, 6n), movMr(0n, 8n, 11n), leaRm(7n, 8n, 14n), leaRm(6n, 0n, 16n), movRi(1n, 0n), label("rt_wsym_cpl"), cmpRr(1n, 11n), jcc("ae", "rt_wsym_cpend"), movzxRx8(2n, 7n, 1n), cmpRi(2n, 65n), jcc("b", "rt_wsym_cps"), cmpRi(2n, 90n), jcc("a", "rt_wsym_cps"), addRi(2n, 32n), label("rt_wsym_cps"), movXr8(6n, 1n, 2n), addRi(1n, 1n), jmp("rt_wsym_cpl"), label("rt_wsym_cpend"), movRi(2n, 0n), movXr8(6n, 11n, 2n), addRi(0n, 2n), movMr(5n, -48n, 0n), label("rt_wsym_mknode"), movRi(7n, 32n), call("rt_alloc"), movRi(2n, 8216n), movMr(0n, 0n, 2n), movRm(9n, 5n, -48n), movMr(0n, 8n, 9n), movRm(2n, 5n, -56n), movMr(0n, 16n, 2n), xaRtEmitSymtabBaseOnto(2n), movRm(1n, 5n, -64n), movRx64(8n, 2n, 1n), movMr(0n, 24n, 8n), movXr64(2n, 1n, 0n), movRi(2n, 1n), movGsr(104n, 2n), addRi(0n, 3n), xaRtEpiOnto, label("rt_b_symbol_to_string"), cmpRi(7n, 7n), jcc("ne", "rt_sym2s_ok"), movRrip(0n, "rt_val_nil_str"), ret(), xaRtEmitSymChkOnto, movRm(0n, 7n, 5n), ret(), xaRtEmitStringAllocOpsOnto);
}

/** Emit inline sandbox fuel charge of (lreg >> 6) + 1 (clobbering rax and sreg), trapping when fuel < 0. */
export function xaRtEmitStrFuelOnto(lreg: unknown, sreg: unknown, oklbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", oklbl), movRr(sreg, lreg), shrRi(sreg, 6n), addRi(sreg, 1n), movRgs(0n, 328n), subRr(0n, sreg), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label(oklbl));
}

/** Emit inline sandbox fuel charge of (lreg >> 6) (clobbering rax and sreg), trapping when fuel < 0. */
export function xaRtEmitStrFuelBytesOnto(lreg: unknown, sreg: unknown, oklbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", oklbl), movRr(sreg, lreg), shrRi(sreg, 6n), movRgs(0n, 328n), subRr(0n, sreg), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label(oklbl));
}

/** Emit rt_b_substring with Python-style bounds, frameless 0/1-byte/full-string zero-copy, and nursery bump-alloc fast paths. */
export function xaRtEmitStringAllocOpsOnto(acc: unknown): unknown {
  return xaAsm(xaRtEmitChkFixRegOnto(6n, xaRtEmitChkStrRegOnto(7n, xaAsm(acc, label("rt_b_substring")))), xaRtEmitChkFixRegOnto(2n), movRm(8n, 7n, 6n), sarRi(6n, 3n), sarRi(2n, 3n), cmpRi(6n, 0n), jcc("ge", "rt_sub_s1"), addRr(6n, 8n), cmpRi(6n, 0n), jcc("ge", "rt_sub_s1"), movRi(6n, 0n), label("rt_sub_s1"), cmpRr(6n, 8n), jcc("le", "rt_sub_e0"), movRr(6n, 8n), label("rt_sub_e0"), cmpRi(2n, 0n), jcc("ge", "rt_sub_e1"), addRr(2n, 8n), cmpRi(2n, 0n), jcc("ge", "rt_sub_e1"), movRi(2n, 0n), label("rt_sub_e1"), cmpRr(2n, 8n), jcc("le", "rt_sub_len"), movRr(2n, 8n), label("rt_sub_len"), subRr(2n, 6n), cmpRi(2n, 0n), jcc("g", "rt_sub_chk1"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_sub_emp_sbok"), call("rt_sandbox_tick"), label("rt_sub_emp_sbok"), movRrip(0n, "rt_val_empty_str"), ret(), label("rt_sub_chk1"), cmpRi(2n, 1n), jcc("ne", "rt_sub_chkfull"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_sub_one_sbok"), call("rt_sandbox_tick"), label("rt_sub_one_sbok"), leaRm(8n, 7n, 14n), movzxRx8(1n, 8n, 6n), leaRip(2n, "xa_bss_base"), addRi(2n, 33280n), movRx64(0n, 2n, 1n), ret(), label("rt_sub_chkfull"), cmpRi(6n, 0n), jcc("ne", "rt_sub_alloc"), cmpRr(2n, 8n), jcc("ne", "rt_sub_alloc"), xaRtEmitStrFuelOnto(2n, 9n, "rt_sub_full_sbok"), movRr(0n, 7n), ret(), label("rt_sub_alloc"), xaRtEmitStrFuelOnto(2n, 9n, "rt_sub_sbok"), movRr(9n, 2n), addRi(9n, 24n), andRi(9n, -8n), movRr(10n, 12n), addRr(10n, 9n), cmpRr(10n, 13n), jcc("a", "rt_sub_slow"), movRr(0n, 12n), movRr(12n, 10n), movRr(11n, 9n), shlRi(11n, 8n), orRi(11n, 16n), movMr(0n, 0n, 11n), movMr(0n, 8n, 2n), movRr(1n, 2n), leaRm(8n, 7n, 14n), addRr(6n, 8n), leaRm(7n, 0n, 16n), call("rt_memcpy_fast"), movRi(2n, 0n), movMr8(7n, 0n, 2n), addRi(0n, 2n), ret(), label("rt_sub_slow"), xaRtProWith(4n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), movMr(5n, -64n, 9n), movRr(7n, 9n), call("rt_alloc"), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(1n, 5n, -56n), movMr(0n, 8n, 1n), leaRm(7n, 0n, 16n), movRm(6n, 5n, -40n), leaRm(6n, 6n, 14n), movRm(8n, 5n, -48n), addRr(6n, 8n), call("rt_memcpy_fast"), movRi(2n, 0n), movMr8(7n, 0n, 2n), addRi(0n, 2n), xaRtEpiOnto, xaRtEmitStringDowncaseAppendOnto);
}

/** Emit rt_b_string_downcase (ASCII A-Z), binary rt_str_append2, and variadic rt_b_string_append. */
export function xaRtEmitStringDowncaseAppendOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_string_downcase"), xaRtEmitChkStrRegOnto(7n), movRm(1n, 7n, 6n), xaRtEmitStrFuelOnto(1n, 8n, "rt_sdc_sbok"), cmpRi(1n, 0n), jcc("ne", "rt_sdc_go"), movRrip(0n, "rt_val_empty_str"), ret(), label("rt_sdc_go"), leaRm(6n, 7n, 14n), movRr(8n, 1n), cmpRi(8n, 8n), jcc("b", "rt_sdc_sc1"), movRi(9n, -9187201950435737472n), movRi(10n, 4557430888798830399n), movRi(11n, 2676586395008836901n), label("rt_sdc_sc8"), movRm(0n, 6n, 0n), testRr(0n, 9n), jcc("ne", "rt_sdc_sc1"), movRr(2n, 0n), addRr(0n, 10n), addRr(2n, 11n), xorRr(0n, 2n), testRr(0n, 9n), jcc("ne", "rt_sdc_alloc"), addRi(6n, 8n), subRi(8n, 8n), cmpRi(8n, 8n), jcc("ae", "rt_sdc_sc8"), label("rt_sdc_sc1"), cmpRi(8n, 0n), jcc("e", "rt_sdc_same"), movzxRm8(0n, 6n, 0n), subRi(0n, 65n), cmpRi(0n, 26n), jcc("b", "rt_sdc_alloc"), addRi(6n, 1n), subRi(8n, 1n), jmp("rt_sdc_sc1"), label("rt_sdc_same"), movRr(0n, 7n), ret(), label("rt_sdc_alloc"), xaRtProWith(4n, 16n), movMr(5n, -40n, 7n), movRr(7n, 1n), addRi(7n, 24n), andRi(7n, -8n), movMr(5n, -48n, 7n), call("rt_alloc"), movRm(2n, 5n, -48n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(7n, 5n, -40n), movRm(8n, 7n, 6n), movMr(0n, 8n, 8n), leaRm(6n, 7n, 14n), leaRm(9n, 0n, 16n), movRi(1n, 0n), label("rt_sdc_loop"), cmpRr(1n, 8n), jcc("ae", "rt_sdc_done"), movzxRx8(2n, 6n, 1n), cmpRi(2n, 65n), jcc("b", "rt_sdc_st"), cmpRi(2n, 90n), jcc("a", "rt_sdc_st"), addRi(2n, 32n), label("rt_sdc_st"), movXr8(9n, 1n, 2n), addRi(1n, 1n), jmp("rt_sdc_loop"), label("rt_sdc_done"), movRi(2n, 0n), movXr8(9n, 8n, 2n), addRi(0n, 2n), xaRtEpiOnto, label("rt_str_append2"), xaRtEmitChkStrRegOnto(7n), xaRtEmitChkStrRegOnto(6n), xaRtProWith(5n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRm(1n, 7n, 6n), cmpRi(1n, 0n), jcc("ne", "rt_sa2_c2"), call("rt_sandbox_tick"), movRr(0n, 6n), xaRtEpiOnto, label("rt_sa2_c2"), movRm(2n, 6n, 6n), cmpRi(2n, 0n), jcc("ne", "rt_sa2_go"), call("rt_sandbox_tick"), movRr(0n, 7n), xaRtEpiOnto, xaRtEmitSa2CapOnto, xaRtEmitStrFuelOnto(1n, 8n, "rt_sa2_sbok"), movMr(5n, -56n, 1n), movRr(7n, 1n), addRi(7n, 24n), andRi(7n, -8n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(2n, 5n, -56n), movMr(0n, 8n, 2n), leaRm(7n, 0n, 16n), movRm(8n, 5n, -40n), movRm(1n, 8n, 6n), leaRm(6n, 8n, 14n), call("rt_memcpy_fast"), movRm(8n, 5n, -48n), movRm(1n, 8n, 6n), leaRm(6n, 8n, 14n), call("rt_memcpy_fast"), movRi(2n, 0n), movMr8(7n, 0n, 2n), addRi(0n, 2n), xaRtEpiOnto, label("rt_b_string_append"), xaRtProWith(3n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_bsa_sb1"), movRr(8n, 7n), addRi(8n, 1n), movRgs(0n, 328n), subRr(0n, 8n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label("rt_bsa_sb1"), movRi(1n, 0n), movRi(2n, 0n), label("rt_bsa_sum"), cmpRr(1n, 7n), jcc("ge", "rt_bsa_alloc"), xaRtEmitBsaItemChkOnto, addRi(1n, 1n), jmp("rt_bsa_sum"), label("rt_bsa_alloc"), cmpRi(2n, 0n), jcc("ne", "rt_bsa_do"), movRrip(0n, "rt_val_empty_str"), xaRtEpiOnto, label("rt_bsa_do"), xaRtEmitStrFuelBytesOnto(2n, 8n, "rt_bsa_sb2"), movMr(5n, -56n, 2n), movRr(7n, 2n), addRi(7n, 24n), andRi(7n, -8n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(2n, 5n, -56n), movMr(0n, 8n, 2n), leaRm(7n, 0n, 16n), movRm(8n, 5n, -40n), movRm(9n, 5n, -48n), movRi(10n, 0n), label("rt_bsa_cp"), cmpRr(10n, 8n), jcc("ge", "rt_bsa_end"), movRx64(11n, 9n, 10n), movRm(1n, 11n, 6n), leaRm(6n, 11n, 14n), call("rt_memcpy_fast"), addRi(10n, 1n), jmp("rt_bsa_cp"), label("rt_bsa_end"), movRi(2n, 0n), movMr8(7n, 0n, 2n), addRi(0n, 2n), xaRtEpiOnto);
}

/** Charge sandbox fuel (1 unit per 64 bytes) for string-eq-at comparisons. */
export function xaRtEmitSeqaFuelOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_seqa_sbok"), movRr(10n, 9n), shrRi(10n, 6n), addRi(10n, 1n), movRgs(0n, 328n), subRr(0n, 10n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label("rt_seqa_sbok"));
}

/** Validate and untag fixnum index in rsi for rt_b_char_code_at. */
export function xaRtEmitCcaIdxChkOnto(acc: unknown): unknown {
  return xaAsm(acc, testRi(6n, 7n), jcc("ne", "rt_ux_notnum"), sarRi(6n, 3n));
}

/** D1 type guards for the string-family builtins: rax-scratch tag==2 (string) check and fixnum check. */
export function xaRtChkStrOnto(reg: unknown, buf: unknown): unknown {
  return xaAsm(buf, movRr(0n, reg), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_bytes_notstr"));
}

/** Inline tag-0 fixnum type guard aborting via rt_ux_notnum. */
export function xaRtChkFixOnto(reg: unknown, buf: unknown): unknown {
  const b1 = xaAsm(buf, testRi(reg, 7n));
  return xaAsm(b1, jcc("ne", "rt_ux_notnum"));
}

/** Emit char-code-at (negative-index aware), qword-accelerated string-eq-at, sandbox-ticked string-find, and 64 MiB-capped string-join. */
export function xaRtEmitStringExtOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_char_code_at"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_cca_notstr"), xaRtEmitCcaIdxChkOnto, movRm(1n, 7n, 6n), cmpRi(6n, 0n), jcc("ge", "rt_cca_chk"), addRr(6n, 1n), label("rt_cca_chk"), cmpRi(6n, 0n), jcc("l", "rt_cca_oob"), cmpRr(6n, 1n), jcc("ge", "rt_cca_oob"), leaRm(2n, 7n, 14n), movzxRx8(0n, 2n, 6n), shlRi(0n, 3n), ret(), label("rt_cca_notstr"), leaRip(7n, "rt_msg_not_str"), jmp("rt_fatal"), label("rt_cca_oob"), leaRip(7n, "rt_msg_oob"), jmp("rt_fatal"), label("rt_b_string_eq_at"), xaRtEmitChkStrRegOnto(7n), xaRtEmitChkStrRegOnto(2n), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 0n), jcc("e", "rt_seqa_fix"), cmpRi(0n, 6n), jcc("e", "rt_ret_nil"), jmp("rt_ux_notnum"), label("rt_seqa_fix"), sarRi(6n, 3n), cmpRi(6n, 0n), jcc("l", "rt_ret_nil"), movRm(8n, 7n, 6n), movRm(9n, 2n, 6n), movRr(10n, 6n), addRr(10n, 9n), cmpRr(10n, 8n), jcc("a", "rt_ret_nil"), xaRtEmitSeqaFuelOnto, leaRm(7n, 7n, 14n), addRr(7n, 6n), leaRm(6n, 2n, 14n), movRr(8n, 9n), cmpRr(7n, 6n), jcc("e", "rt_ret_t"), jmp("rt_sleq_cmp_bytes"), label("rt_b_string_find"), xaRtEmitChkStrRegOnto(7n), xaRtEmitChkStrRegOnto(6n), xaRtEmitChkFixRegOnto(2n), sarRi(2n, 3n), cmpRi(2n, 0n), jcc("ge", "rt_sfind_s0"), movRi(2n, 0n), label("rt_sfind_s0"), movRm(8n, 7n, 6n), movRm(9n, 6n, 6n), cmpRi(9n, 0n), jcc("ne", "rt_sfind_ne"), cmpRr(2n, 8n), jcc("a", "rt_sfind_miss_sb"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_sfind_ret_s"), call("rt_sandbox_tick"), label("rt_sfind_ret_s"), movRr(0n, 2n), shlRi(0n, 3n), ret(), label("rt_sfind_ne"), movRr(10n, 8n), subRr(10n, 9n), cmpRr(2n, 10n), jcc("g", "rt_sfind_miss_sb"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_sfind_sb"), leaRm(7n, 7n, 14n), leaRm(6n, 6n, 14n), cmpRi(9n, 1n), jcc("ne", "rt_sfind_n2"), movzxRm8(0n, 6n, 0n), movRr(6n, 2n), movRr(2n, 0n), cmpRi(8n, 16n), jcc("l", "rt_bfb_tail"), subRi(4n, 40n), movupdMx(4n, 0n, 0n), movupdMx(4n, 16n, 1n), call("rt_bfb_unsb_go"), movupdXm(0n, 4n, 0n), movupdXm(1n, 4n, 16n), addRi(4n, 40n), ret(), label("rt_sfind_n2"), movRr(8n, 7n), addRr(8n, 10n), movRr(10n, 7n), addRr(10n, 2n), leaRm(11n, 9n, -1n), addRr(11n, 10n), movRr(0n, 8n), subRr(0n, 10n), cmpRi(0n, 15n), jcc("l", "rt_sfind_tail"), subRi(4n, 96n), movupdMx(4n, 0n, 0n), movupdMx(4n, 16n, 1n), movupdMx(4n, 32n, 2n), movupdMx(4n, 48n, 3n), movRi(2n, 72340172838076673n), movzxRm8(0n, 6n, 0n), imulRr(0n, 2n), movqXr(1n, 0n), punpcklqdqXx(1n, 1n), leaRm(1n, 9n, -1n), movzxRx8(0n, 6n, 1n), imulRr(0n, 2n), movqXr(2n, 0n), punpcklqdqXx(2n, 2n), subRi(8n, 15n), label("rt_sfind_sse"), cmpRr(10n, 8n), jcc("a", "rt_sfind_sse_end"), movdquXm(0n, 10n, 0n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), movdquXm(3n, 11n, 0n), pcmpeqbXx(3n, 2n), pmovmskbRx(1n, 3n), andRr(0n, 1n), jcc("ne", "rt_sfind_sse_hit"), addRi(10n, 16n), addRi(11n, 16n), jmp("rt_sfind_sse"), label("rt_sfind_sse_hit"), cmpRi(9n, 2n), jcc("ne", "rt_sfind_vinit"), bsfRr(1n, 0n), addRr(10n, 1n), subRr(10n, 7n), movRr(0n, 10n), shlRi(0n, 3n), jmp("rt_sfind_sse_ret"), label("rt_sfind_vinit"), movMr(4n, 72n, 8n), movMr(4n, 88n, 11n), label("rt_sfind_blp"), bsfRr(1n, 0n), movMr(4n, 80n, 1n), leaRm(2n, 0n, -1n), andRr(0n, 2n), movMr(4n, 64n, 0n), leaRm(2n, 10n, 1n), addRr(2n, 1n), leaRm(1n, 6n, 1n), leaRm(8n, 9n, -2n), label("rt_sfind_v16"), cmpRi(8n, 16n), jcc("b", "rt_sfind_v8"), movdquXm(0n, 2n, 0n), movdquXm(3n, 1n, 0n), pcmpeqbXx(0n, 3n), pmovmskbRx(0n, 0n), cmpRi(0n, 65535n), jcc("ne", "rt_sfind_bnxt"), addRi(2n, 16n), addRi(1n, 16n), subRi(8n, 16n), jmp("rt_sfind_v16"), label("rt_sfind_v8"), cmpRi(8n, 8n), jcc("b", "rt_sfind_v4"), movRm(0n, 2n, 0n), movRm(11n, 1n, 0n), cmpRr(0n, 11n), jcc("ne", "rt_sfind_bnxt"), addRi(2n, 8n), addRi(1n, 8n), subRi(8n, 8n), label("rt_sfind_v4"), cmpRi(8n, 4n), jcc("b", "rt_sfind_v1"), movRm32(0n, 2n, 0n), movRm32(11n, 1n, 0n), cmpRr(0n, 11n), jcc("ne", "rt_sfind_bnxt"), addRi(2n, 4n), addRi(1n, 4n), subRi(8n, 4n), label("rt_sfind_v1"), cmpRi(8n, 0n), jcc("e", "rt_sfind_vhit"), movzxRm8(0n, 2n, 0n), movzxRm8(11n, 1n, 0n), cmpRr(0n, 11n), jcc("ne", "rt_sfind_bnxt"), addRi(2n, 1n), addRi(1n, 1n), subRi(8n, 1n), jmp("rt_sfind_v1"), label("rt_sfind_vhit"), movRm(1n, 4n, 80n), addRr(10n, 1n), subRr(10n, 7n), movRr(0n, 10n), shlRi(0n, 3n), label("rt_sfind_sse_ret"), movupdXm(0n, 4n, 0n), movupdXm(1n, 4n, 16n), movupdXm(2n, 4n, 32n), movupdXm(3n, 4n, 48n), addRi(4n, 96n), ret(), label("rt_sfind_bnxt"), movRm(0n, 4n, 64n), cmpRi(0n, 0n), jcc("ne", "rt_sfind_blp"), movRm(8n, 4n, 72n), movRm(11n, 4n, 88n), addRi(10n, 16n), addRi(11n, 16n), jmp("rt_sfind_sse"), label("rt_sfind_sse_end"), movupdXm(0n, 4n, 0n), movupdXm(1n, 4n, 16n), movupdXm(2n, 4n, 32n), movupdXm(3n, 4n, 48n), addRi(4n, 96n), addRi(8n, 15n), label("rt_sfind_tail"), label("rt_sfind_tlp"), cmpRr(10n, 8n), jcc("a", "rt_sfind_miss"), movzxRm8(0n, 10n, 0n), movzxRm8(2n, 6n, 0n), cmpRr(0n, 2n), jcc("ne", "rt_sfind_tnxt"), leaRm(1n, 9n, -1n), movzxRm8(0n, 11n, 0n), movzxRx8(2n, 6n, 1n), cmpRr(0n, 2n), jcc("ne", "rt_sfind_tnxt"), cmpRi(9n, 2n), jcc("e", "rt_sfind_thit"), movRi(1n, 1n), label("rt_sfind_tv1"), movRr(0n, 9n), subRi(0n, 1n), cmpRr(1n, 0n), jcc("ae", "rt_sfind_thit"), movzxRx8(0n, 10n, 1n), movzxRx8(2n, 6n, 1n), cmpRr(0n, 2n), jcc("ne", "rt_sfind_tnxt"), addRi(1n, 1n), jmp("rt_sfind_tv1"), label("rt_sfind_tnxt"), addRi(10n, 1n), addRi(11n, 1n), jmp("rt_sfind_tlp"), label("rt_sfind_thit"), movRr(0n, 10n), subRr(0n, 7n), shlRi(0n, 3n), ret(), label("rt_sfind_sb"), leaRm(7n, 7n, 14n), leaRm(6n, 6n, 14n), movRr(8n, 7n), addRr(8n, 2n), addRr(10n, 7n), movRr(2n, 7n), movzxRm8(11n, 6n, 0n), call("rt_sandbox_tick"), label("rt_sfind_out"), cmpRr(8n, 10n), jcc("a", "rt_sfind_miss"), movzxRm8(0n, 8n, 0n), cmpRr(0n, 11n), jcc("ne", "rt_sfind_nxt"), movRi(1n, 1n), label("rt_sfind_in"), cmpRr(1n, 9n), jcc("ae", "rt_sfind_hit"), testRi(1n, 63n), jcc("ne", "rt_sfind_itok"), call("rt_sandbox_tick"), label("rt_sfind_itok"), movzxRx8(0n, 8n, 1n), movzxRx8(7n, 6n, 1n), cmpRr(0n, 7n), jcc("ne", "rt_sfind_in_fail"), addRi(1n, 1n), jmp("rt_sfind_in"), label("rt_sfind_in_fail"), call("rt_sandbox_tick"), addRi(8n, 1n), jmp("rt_sfind_out"), label("rt_sfind_nxt"), addRi(8n, 1n), movRr(0n, 8n), subRr(0n, 2n), testRi(0n, 63n), jcc("ne", "rt_sfind_out"), call("rt_sandbox_tick"), jmp("rt_sfind_out"), label("rt_sfind_hit"), movRr(0n, 8n), subRr(0n, 2n), shlRi(0n, 3n), ret(), label("rt_sfind_miss_sb"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_sfind_miss"), call("rt_sandbox_tick"), label("rt_sfind_miss"), movRi(0n, -8n), ret(), label("rt_b_string_join"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), cmpRi(7n, 7n), jcc("ne", "rt_sj_chk_pair"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_sj_ret_emp"), call("rt_sandbox_tick"), label("rt_sj_ret_emp"), movRrip(0n, "rt_val_empty_str"), ret(), label("rt_sj_chk_pair"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_err_pair"), movRm(10n, 7n, 15n), cmpRi(10n, 7n), jcc("ne", "rt_sj_multi"), movRm(11n, 7n, 7n), movRr(0n, 11n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_sj_one_ok"), call("rt_sandbox_tick"), call("rt_sandbox_tick"), label("rt_sj_one_ok"), movRr(0n, 11n), ret(), label("rt_sj_multi"), movRi(8n, 0n), movRi(9n, 0n), movRr(10n, 7n), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_sj_sum_sb_entry"), label("rt_sj_sum"), movRr(1n, 10n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_sj_chk"), xaRtEmitSjElemChkOnto, movRm(2n, 11n, 6n), xaRtEmitSjAddChkOnto, addRi(9n, 1n), movRm(10n, 10n, 15n), jmp("rt_sj_sum"), label("rt_sj_sum_sb_entry"), call("rt_sandbox_tick"), label("rt_sj_sum_sb"), movRr(1n, 10n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_sj_chk"), xaRtEmitSjElemChkOnto, movRm(2n, 11n, 6n), xaRtEmitSjAddChkOnto, addRi(9n, 1n), movRgs(0n, 328n), subRi(0n, 1n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), movRm(10n, 10n, 15n), jmp("rt_sj_sum_sb"), label("rt_sj_chk"), cmpRi(10n, 7n), jcc("ne", "rt_err_pair"), movRm(2n, 6n, 6n), cmpRi(2n, 0n), jcc("e", "rt_sj_nosep_len"), subRi(9n, 1n), xaRtEmitSjMulChkOnto, xaRtEmitSjTotChkOnto, label("rt_sj_nosep_len"), cmpRi(8n, 0n), jcc("e", "rt_sj_ret_emp"), xaRtEmitStrFuelBytesOnto(8n, 9n, "rt_sj_tot_sbok"), movRr(10n, 8n), addRi(10n, 24n), andRi(10n, -8n), movRr(11n, 12n), addRr(11n, 10n), cmpRr(11n, 13n), jcc("a", "rt_sj_slow"), movRr(0n, 12n), movRr(12n, 11n), shlRi(10n, 8n), orRi(10n, 16n), movMr(0n, 0n, 10n), movMr(0n, 8n, 8n), movRr(9n, 6n), movRr(8n, 7n), leaRm(7n, 0n, 16n), movRm(1n, 9n, 6n), cmpRi(1n, 0n), jcc("ne", "rt_sj_fsep"), label("rt_sj_fnosep"), cmpRi(8n, 7n), jcc("e", "rt_sj_fdone"), movRm(11n, 8n, 7n), movRm(1n, 11n, 6n), cmpRi(1n, 8n), jcc("a", "rt_sj_fns_cp"), cmpRi(1n, 4n), jcc("b", "rt_sj_fns_lt4"), leaRm(6n, 11n, 14n), movRm32(2n, 6n, 0n), movMr32(7n, 0n, 2n), addRr(6n, 1n), addRr(7n, 1n), movRm32(2n, 6n, -4n), movMr32(7n, -4n, 2n), jmp("rt_sj_fns_next"), label("rt_sj_fns_lt4"), cmpRi(1n, 0n), jcc("e", "rt_sj_fns_next"), movzxRm8(2n, 11n, 14n), movMr8(7n, 0n, 2n), cmpRi(1n, 1n), jcc("e", "rt_sj_fns_adv"), movzxRm8(2n, 11n, 15n), movMr8(7n, 1n, 2n), cmpRi(1n, 2n), jcc("e", "rt_sj_fns_adv"), movzxRm8(2n, 11n, 16n), movMr8(7n, 2n, 2n), label("rt_sj_fns_adv"), addRr(7n, 1n), jmp("rt_sj_fns_next"), label("rt_sj_fns_cp"), leaRm(6n, 11n, 14n), call("rt_memcpy_fast"), label("rt_sj_fns_next"), movRm(8n, 8n, 15n), jmp("rt_sj_fnosep"), label("rt_sj_fsep"), movRi(10n, 0n), label("rt_sj_fs_lp"), cmpRi(8n, 7n), jcc("e", "rt_sj_fdone"), cmpRi(10n, 0n), jcc("e", "rt_sj_fs_item"), movRm(1n, 9n, 6n), cmpRi(1n, 1n), jcc("ne", "rt_sj_fs_sepcp"), movzxRm8(2n, 9n, 14n), movMr8(7n, 0n, 2n), addRi(7n, 1n), jmp("rt_sj_fs_item"), label("rt_sj_fs_sepcp"), leaRm(6n, 9n, 14n), call("rt_memcpy_fast"), label("rt_sj_fs_item"), movRi(10n, 1n), movRm(11n, 8n, 7n), movRm(1n, 11n, 6n), cmpRi(1n, 0n), jcc("e", "rt_sj_fs_next"), cmpRi(1n, 1n), jcc("ne", "rt_sj_fs_icp"), movzxRm8(2n, 11n, 14n), movMr8(7n, 0n, 2n), addRi(7n, 1n), jmp("rt_sj_fs_next"), label("rt_sj_fs_icp"), leaRm(6n, 11n, 14n), call("rt_memcpy_fast"), label("rt_sj_fs_next"), movRm(8n, 8n, 15n), jmp("rt_sj_fs_lp"), label("rt_sj_fdone"), movRi(2n, 0n), movMr8(7n, 0n, 2n), addRi(0n, 2n), ret(), label("rt_sj_slow"), xaRtProWith(5n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 8n), movMr(5n, -72n, 10n), movRr(7n, 10n), call("rt_alloc"), movRm(2n, 5n, -72n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(2n, 5n, -56n), movMr(0n, 8n, 2n), leaRm(7n, 0n, 16n), movRm(8n, 5n, -40n), movRm(9n, 5n, -48n), movRm(1n, 9n, 6n), cmpRi(1n, 0n), jcc("ne", "rt_sj_ssep"), label("rt_sj_snosep"), cmpRi(8n, 7n), jcc("e", "rt_sj_done"), movRm(11n, 8n, 7n), movRm(1n, 11n, 6n), cmpRi(1n, 0n), jcc("e", "rt_sj_sns_next"), leaRm(6n, 11n, 14n), call("rt_memcpy_fast"), label("rt_sj_sns_next"), movRm(8n, 8n, 15n), jmp("rt_sj_snosep"), label("rt_sj_ssep"), movRi(10n, 0n), label("rt_sj_cp"), cmpRi(8n, 7n), jcc("e", "rt_sj_done"), cmpRi(10n, 0n), jcc("e", "rt_sj_cpitem"), movRm(1n, 9n, 6n), leaRm(6n, 9n, 14n), call("rt_memcpy_fast"), label("rt_sj_cpitem"), movRi(10n, 1n), movRm(11n, 8n, 7n), movRm(1n, 11n, 6n), cmpRi(1n, 0n), jcc("e", "rt_sj_cpnext"), leaRm(6n, 11n, 14n), call("rt_memcpy_fast"), label("rt_sj_cpnext"), movRm(8n, 8n, 15n), jmp("rt_sj_cp"), label("rt_sj_done"), movRi(2n, 0n), movMr8(7n, 0n, 2n), addRi(0n, 2n), xaRtEpiOnto);
}

/** Validate each list element in string-join is a tag-2 string. */
export function xaRtEmitSjElemChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(11n, 10n, 7n), movRr(0n, 11n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"));
}

/** Accumulate element byte lengths in string-join while enforcing the 64 MiB total cap. */
export function xaRtEmitSjAddChkOnto(acc: unknown): unknown {
  return xaAsm(acc, addRr(8n, 2n), cmpRi(8n, 67108864n), jcc("a", "rt_err_str_big"));
}

/** Compute (count-1) * sep_len in string-join with overflow protection under the 64 MiB cap. */
export function xaRtEmitSjMulChkOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(9n, 67108864n), jcc("a", "rt_err_str_big"), cmpRi(2n, 67108864n), jcc("a", "rt_err_str_big"), imulRr(9n, 2n), cmpRi(9n, 67108864n), jcc("a", "rt_err_str_big"));
}

/** Add separator bytes to total string-join length under the 64 MiB cap. */
export function xaRtEmitSjTotChkOnto(acc: unknown): unknown {
  return xaAsm(acc, addRr(8n, 9n), cmpRi(8n, 67108864n), jcc("a", "rt_err_str_big"));
}

/** Validate read-file path is a NUL-free tag-2 string and point rdi at its C-string bytes. */
export function xaRtEmitRfArgchkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), call("rt_check_no_nul"), leaRm(7n, 7n, 14n));
}

/** Cap lseek-sized regular-file reads at 256 MiB, closing the fd on overflow. */
export function xaRtEmitRfLseekChkOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, 268435456n), jcc("be", "rt_rf_sz_ok"), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), jmp("rt_io_err"), label("rt_rf_sz_ok"));
}

/** Pre-check sandbox memory quota before allocating a file-content string, closing the fd on OOM. */
export function xaRtEmitRfSbChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movMr(5n, -64n, 7n), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_rf_sb_ok"), movRr(1n, 12n), movRgs(8n, 408n), subRr(1n, 8n), movRgs(2n, 336n), cmpRr(1n, 2n), jcc("a", "rt_rf_sb_oom"), subRr(2n, 1n), cmpRr(7n, 2n), jcc("be", "rt_rf_sb_ok"), label("rt_rf_sb_oom"), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), jmp("rt_sandbox_mem_err"), label("rt_rf_sb_ok"));
}

/** Track open file fd+1 in TLS[65520] across rt_alloc so a sandbox unwind closes the fd without leaking. */
export function xaRtEmitRfAllocCallOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, -48n), addRi(8n, 1n), movGsr(65520n, 8n), call("rt_alloc"), movRi(8n, 0n), movGsr(65520n, 8n));
}

/** Handle EINTR retry, read error, and early EOF inside rt_read_cstr_file's read loop. */
export function xaRtEmitRfRdchkOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, -4n), jcc("e", "rt_rf_rloop"), cmpRi(0n, 0n), jcc("l", "rt_rf_rderr"), jcc("e", "rt_rf_done"));
}

/** Clear tracked fd slot, close the open file descriptor, and jump to rt_io_err on read failure. */
export function xaRtEmitRfRderrOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_rf_rderr"), movRi(8n, 0n), movGsr(65520n, 8n), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), jmp("rt_io_err"));
}

/**
 * read-file / mmap-file on files whose st_size cannot be trusted (pipes, devices, /proc, empty regular files):
 * read until EOF into an anonymous scratch mapping (64 MiB cap, +1 page to detect overflow), then build the string.
 * Entered with the fd in [rbp-48] from the read-file / mmap-file frames (192 raw bytes: [rbp-80] = mapping, [rbp-56] = length).
 */
export function xaRtEmitRfFstatOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(7n, 5n, -48n), leaRm(6n, 5n, -232n), movRi(0n, 5n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_rf_close_ioerr"), movRm(1n, 5n, -208n), andRi(1n, 61440n), cmpRi(1n, 16384n), jcc("e", "rt_rf_close_ioerr"), movRgs(2n, 320n), xaRtEmitRfFstat2Onto);
}

/** Route sized regular files to exact-size lseek/read, empty/non-regular files to streaming read (or reject non-regular in sandbox). */
export function xaRtEmitRfFstat2Onto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(1n, 32768n), jcc("ne", "rt_rf_fs_nonreg"), movRm(0n, 5n, -184n), cmpRi(0n, 0n), jcc("ne", "rt_rf_fs_sized"), cmpRi(2n, 2n), jcc("e", "rt_rf_empty"), jmp("rt_rf_stream"), label("rt_rf_fs_nonreg"), cmpRi(2n, 2n), jcc("e", "rt_rf_close_ioerr"), jmp("rt_rf_stream"), label("rt_rf_fs_sized"), movRm(0n, 5n, -48n));
}

/** Map a 64 MiB + 4 KiB MAP_NORESERVE scratch buffer for streaming reads of pipes, /proc files, or unsized files. */
export function xaRtEmitRfStream3Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_rf_close_ioerr"), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), jmp("rt_io_err"), label("rt_rf_stream"), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 67112960n), movRi(2n, 3n), movRi(10n, 16418n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_rf_close_ioerr"), movMr(5n, -80n, 0n), movRi(1n, 0n), movMr(5n, -56n, 1n), xaRtEmitRfStream4Onto);
}

/** Read chunks up to 64 KiB into the streaming scratch buffer until EOF or the 64 MiB cap is exceeded. */
export function xaRtEmitRfStream4Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_rf_sloop"), movRm(1n, 5n, -56n), movRi(2n, 67108865n), subRr(2n, 1n), xaRtRfClamp, movRm(6n, 5n, -80n), addRr(6n, 1n), movRm(7n, 5n, -48n), movRi(0n, 0n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_rf_sloop"), cmpRi(0n, 0n), jcc("l", "rt_rf_srderr"), jcc("e", "rt_rf_sdone"), movRm(1n, 5n, -56n), addRr(1n, 0n), movMr(5n, -56n, 1n), cmpRi(1n, 67108864n), jcc("a", "rt_rf_stoolarge"), jmp("rt_rf_sloop"), xaRtEmitRfStream5Onto);
}

/** Close fd, materialize streaming scratch into a heap string, unmap scratch, and emit overflow/non-regular error exits. */
export function xaRtEmitRfStream5Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_rf_sdone"), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), movRm(7n, 5n, -80n), movRm(6n, 5n, -56n), call("rt_str_from_buf"), movMr(5n, -40n, 0n), xaRtEmitRfSunmapOnto, movRm(0n, 5n, -40n), xaRtEpiOnto, label("rt_rf_srderr"), xaRtEmitRfSunmapOnto, jmp("rt_rf_close_ioerr"), label("rt_rf_stoolarge"), xaRtEmitRfSunmapOnto, movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), leaRip(7n, "rt_msg_rf_toolarge"), jmp("rt_fatal"), label("rt_mmf_notreg"), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), leaRip(7n, "rt_msg_mmf_notreg"), jmp("rt_fatal"));
}

/** Unmap the 64 MiB + 4 KiB streaming read scratch buffer. */
export function xaRtEmitRfSunmapOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(7n, 5n, -80n), movRi(6n, 67112960n), movRi(0n, 11n), syscall());
}

/** Emit rt_b_read_file / rt_read_cstr_file (cap-checked, fstat-dispatched, fd-leak-safe) plus rt_io_err and rt_gc_oom stubs. */
export function xaRtEmitFileIoOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_read_file"), movRi(1n, 2n), call("rt_sb_chk_cap"), xaRtEmitRfArgchkOnto, label("rt_read_cstr_file"), xaRtProWith(4n, 192n), movRi(0n, 2n), xaRtSbNbFlag(524288n), movRi(2n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_io_err"), movMr(5n, -48n, 0n), xaRtEmitRfFstatOnto, movRr(7n, 0n), movRi(6n, 0n), movRi(2n, 2n), movRi(0n, 8n), syscall(), cmpRi(0n, 0n), xaRtEmitRfLseekChkOnto, movMr(5n, -56n, 0n), movRm(7n, 5n, -48n), movRi(6n, 0n), movRi(2n, 0n), movRi(0n, 8n), syscall(), movRm(7n, 5n, -56n), cmpRi(7n, 0n), jcc("ne", "rt_rf_alloc"), label("rt_rf_empty"), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), movRrip(0n, "rt_val_empty_str"), xaRtEpiOnto, label("rt_rf_alloc"), addRi(7n, 24n), andRi(7n, -8n), xaRtEmitRfSbChkOnto, xaRtEmitRfAllocCallOnto, movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(1n, 5n, -56n), movMr(0n, 8n, 1n), addRi(0n, 2n), movMr(5n, -40n, 0n), movRi(0n, 0n), movMr(5n, -72n, 0n), label("rt_rf_rloop"), movRm(1n, 5n, -72n), movRm(2n, 5n, -56n), subRr(2n, 1n), cmpRi(2n, 0n), jcc("le", "rt_rf_done"), movRm(6n, 5n, -40n), leaRm(6n, 6n, 14n), addRr(6n, 1n), movRm(7n, 5n, -48n), movRi(0n, 0n), syscall(), xaRtEmitRfRdchkOnto, movRm(1n, 5n, -72n), addRr(1n, 0n), movMr(5n, -72n, 1n), jmp("rt_rf_rloop"), label("rt_rf_done"), movRm(8n, 5n, -40n), movRm(1n, 5n, -72n), movMr(8n, 6n, 1n), leaRm(6n, 8n, 14n), movRi(2n, 0n), movXr8(6n, 1n, 2n), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), movRm(0n, 5n, -40n), xaRtEpiOnto, xaRtEmitRfRderrOnto, label("rt_io_err"), leaRip(7n, "rt_msg_io"), jmp("rt_fatal"), label("rt_gc_oom"), leaRip(7n, "rt_msg_heap_oom"), jmp("rt_fatal"), xaRtEmitMmapFileOnto, xaRtEmitWriteIoOnto);
}

/** Emit rt_b_mmap_file: refuse inside sandbox, open regular files up to 512 MiB, and load contents via exact or streaming read. */
export function xaRtEmitMmapFileOnto(acc: unknown): unknown {
  return xaAsm(xaRtEmitRfStream3Onto(acc), label("rt_b_mmap_file"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_mmf_sb_forbid"), call("rt_check_string"), call("rt_check_no_nul"), leaRm(7n, 7n, 14n), xaRtProWith(4n, 192n), movRi(6n, 526336n), movRi(2n, 0n), movRi(0n, 2n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_io_err"), movMr(5n, -48n, 0n), movRr(7n, 0n), leaRm(6n, 5n, -232n), movRi(0n, 5n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_mmf_err_close"), movRm(1n, 5n, -208n), andRi(1n, 61440n), cmpRi(1n, 32768n), jcc("ne", "rt_mmf_notreg"), movRm(7n, 5n, -184n), cmpRi(7n, 536870888n), jcc("a", "rt_mmf_err_close"), movMr(5n, -56n, 7n), cmpRi(7n, 0n), jcc("e", "rt_rf_stream"), jmp("rt_rf_alloc"), label("rt_mmf_err_close"), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), jmp("rt_io_err"), label("rt_mmf_sb_forbid"), leaRip(7n, "rt_msg_sb_mmap"), jmp("rt_sb_unwind_cstr"));
}

/** Save mode/fchmod flags for rt_write_cstr_file_chk and mask the 12-bit Unix permission mode. */
export function xaRtEmitWcfModePrepOnto(acc: unknown): unknown {
  return xaAsm(acc, movMr(5n, -64n, 1n), movRr(2n, 1n), andRi(2n, 4095n));
}

/** Write full buffer via rt_write_all and optionally apply fchmod(91) (e.g., 0755 for emitted ELF binaries). */
export function xaRtEmitWcfFinishOnto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_write_all"), movMr(5n, -72n, 0n), movRm(6n, 5n, -64n), testRi(6n, 65536n), jcc("e", "rt_wcf_nofch"), andRi(6n, 4095n), movRm(7n, 5n, -56n), movRi(0n, 91n), syscall(), label("rt_wcf_nofch"));
}

/** Return 0 on write success or -1 on error from rt_write_cstr_file_chk. */
export function xaRtEmitWcfRetchkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(0n, 5n, -72n), cmpRi(0n, 0n), jcc("l", "rt_wcfc_err"), movRi(0n, 0n), xaRtEpiOnto, label("rt_wcfc_err"), movRi(0n, -1n), xaRtEpiOnto);
}

/** Validate both path and content arguments to write-file are tag-2 strings with no NUL in path. */
export function xaRtEmitWfArgchkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), call("rt_check_no_nul"), movRm(2n, 6n, 6n));
}

/** Emit rt_unpack_chunks: bounds-checked unpacker expanding packed fixnums, zero-runs, strings, and XAO relocation vectors into a raw byte buffer. */
export function xaRtEmitUnpackChunksOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_unpack_chunks"), movRr(8n, 7n), movRr(11n, 6n), label("rt_raw_loop"), movRr(1n, 11n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_raw_done"), movRm(10n, 11n, 7n), movRm(11n, 11n, 15n), testRi(10n, 7n), jcc("ne", "rt_raw_str"), sarRi(10n, 3n), cmpRi(10n, 0n), jcc("l", "rt_raw_zskip"), movRr(9n, 10n), shrRi(9n, 56n), cmpRi(9n, 7n), jcc("a", "rt_raw_err"), movRr(0n, 2n), subRr(0n, 8n), cmpRr(9n, 0n), jcc("a", "rt_raw_err"), cmpRi(9n, 0n), jcc("e", "rt_raw_loop"), movRr(1n, 9n), shlRi(1n, 3n), movRi(0n, 64n), subRr(0n, 1n), movRr(1n, 0n), shlRcl(10n), shrRcl(10n), movRr(0n, 2n), subRr(0n, 8n), cmpRi(0n, 8n), jcc("b", "rt_raw_bloop"), movMr(8n, 0n, 10n), addRr(8n, 9n), jmp("rt_raw_loop"), label("rt_raw_bloop"), cmpRi(9n, 0n), jcc("e", "rt_raw_loop"), movMr8(8n, 0n, 10n), shrRi(10n, 8n), addRi(8n, 1n), subRi(9n, 1n), jmp("rt_raw_bloop"), label("rt_raw_zskip"), negR(10n), movRr(0n, 2n), subRr(0n, 8n), cmpRr(10n, 0n), jcc("a", "rt_raw_err"), addRr(8n, 10n), jmp("rt_raw_loop"), label("rt_raw_str"), movRr(0n, 10n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_raw_chkvec"), movRm(1n, 10n, 6n), movRr(0n, 2n), subRr(0n, 8n), cmpRr(1n, 0n), jcc("a", "rt_raw_err"), leaRm(6n, 10n, 14n), movRr(7n, 8n), repMovsb(), movRr(8n, 7n), jmp("rt_raw_loop"), label("rt_raw_chkvec"), cmpRi(0n, 5n), jcc("ne", "rt_raw_err"), movRm(0n, 10n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("ne", "rt_raw_err"), movRm(0n, 10n, 3n), cmpRi(0n, 2n), jcc("ne", "rt_raw_err"), movRm(6n, 10n, 11n), movRm(7n, 10n, 19n), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_raw_err"), movRm(0n, 6n, -5n), andRi(0n, 248n), cmpRi(0n, 136n), jcc("ne", "rt_raw_err"), movRm(9n, 6n, 3n), cmpRi(9n, 0n), jcc("l", "rt_raw_err"), cmpRi(9n, 67108864n), jcc("a", "rt_raw_err"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_raw_err"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 136n), jcc("ne", "rt_raw_err"), movRm(10n, 7n, 3n), cmpRi(10n, 0n), jcc("l", "rt_raw_err"), testRi(10n, 1n), jcc("ne", "rt_raw_err"), cmpRi(10n, 67108864n), jcc("a", "rt_raw_err"), push(11n), push(12n), push(13n), leaRm(12n, 6n, 11n), movRr(13n, 9n), leaRm(6n, 7n, 11n), shlRi(10n, 3n), movRr(7n, 6n), addRr(7n, 10n), movRi(11n, 0n), label("rt_raw_vloop"), cmpRr(11n, 13n), jcc("ae", "rt_raw_vdone"), cmpRr(6n, 7n), jcc("ae", "rt_raw_vp_from_pvec"), movRm(10n, 6n, 0n), cmpRr(11n, 10n), jcc("ne", "rt_raw_vp_from_pvec"), movRm(10n, 6n, 8n), addRi(6n, 16n), jmp("rt_raw_vhave_el"), label("rt_raw_vp_from_pvec"), movRx64(10n, 12n, 11n), label("rt_raw_vhave_el"), addRi(11n, 1n), cmpRi(10n, 0n), jcc("l", "rt_raw_vzskip"), movRr(9n, 10n), shrRi(9n, 56n), cmpRi(9n, 7n), jcc("a", "rt_raw_verr"), movRr(0n, 2n), subRr(0n, 8n), cmpRr(9n, 0n), jcc("a", "rt_raw_verr"), cmpRi(9n, 0n), jcc("e", "rt_raw_vloop"), movRr(1n, 9n), shlRi(1n, 3n), movRi(0n, 64n), subRr(0n, 1n), movRr(1n, 0n), shlRcl(10n), shrRcl(10n), movRr(0n, 2n), subRr(0n, 8n), cmpRi(0n, 8n), jcc("b", "rt_raw_vbloop"), movMr(8n, 0n, 10n), addRr(8n, 9n), jmp("rt_raw_vloop"), label("rt_raw_vbloop"), cmpRi(9n, 0n), jcc("e", "rt_raw_vloop"), movMr8(8n, 0n, 10n), shrRi(10n, 8n), addRi(8n, 1n), subRi(9n, 1n), jmp("rt_raw_vbloop"), label("rt_raw_vzskip"), negR(10n), movRr(0n, 2n), subRr(0n, 8n), cmpRr(10n, 0n), jcc("a", "rt_raw_verr"), addRr(8n, 10n), jmp("rt_raw_vloop"), label("rt_raw_vdone"), cmpRr(6n, 7n), jcc("ne", "rt_raw_verr"), pop(13n), pop(12n), pop(11n), jmp("rt_raw_loop"), label("rt_raw_verr"), pop(13n), pop(12n), pop(11n), jmp("rt_raw_err"), label("rt_raw_done"), cmpRi(11n, 7n), jcc("ne", "rt_raw_err"), movRi(0n, 0n), ret(), label("rt_raw_err"), movRi(0n, -1n), ret());
}

/** Write unpacked ELF buffer to disk, unmap the scratch mapping, and abort via rt_io_err on write failure. */
export function xaRtEmitWriteChkUnmapOnto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_write_cstr_file_chk"), movMr(5n, -48n, 0n), movRi(0n, 11n), movRm(7n, 5n, -72n), movRm(6n, 5n, -64n), syscall(), movRm(0n, 5n, -48n), cmpRi(0n, 0n), jcc("l", "rt_io_err"), xaRtEpiOnto);
}

/** Emit rt_write_elf_raw: unpack (totbytes . chunks) into a temporary mmap (<=256 MiB) and write an executable 0755 ELF file. */
export function xaRtEmitWriteElfRawImplOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_write_elf_raw"), xaRtProWith(4n, 32n), movMr(5n, -40n, 6n), movMr(5n, -48n, 7n), movRm(8n, 6n, 7n), testRi(8n, 7n), jcc("ne", "rt_ux_notnum"), sarRi(8n, 3n), cmpRi(8n, 268435456n), jcc("a", "rt_prim_oob"), movMr(5n, -56n, 8n), movRr(6n, 8n), addRi(6n, 4096n), movMr(5n, -64n, 6n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtEmitMmapChkOnto, movMr(5n, -72n, 0n), movRr(7n, 0n), movRm(2n, 5n, -56n), addRr(2n, 7n), movRm(6n, 5n, -40n), movRm(6n, 6n, 15n), call("rt_unpack_chunks"), cmpRi(0n, 0n), jcc("e", "rt_wer_ok"), movRi(0n, 11n), movRm(7n, 5n, -72n), movRm(6n, 5n, -64n), syscall(), jmp("rt_io_err"), label("rt_wer_ok"), movRm(7n, 5n, -48n), movRm(6n, 5n, -72n), movRm(2n, 5n, -56n), movRi(1n, 66029n), xaRtEmitWriteChkUnmapOnto);
}

/** Emit rt_write_cstr_file, rt_write_cstr_file_chk, rt_b_write_file, rt_write_elf_hex (hex->bin 0755 writer), and rt_hex_nib. */
export function xaRtEmitWriteIoOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_write_cstr_file"), call("rt_write_cstr_file_chk"), cmpRi(0n, 0n), jcc("l", "rt_io_err"), movRrip(0n, "rt_val_t"), ret(), label("rt_write_cstr_file_chk"), xaRtProWith(3n, 192n), movMr(5n, -40n, 6n), movMr(5n, -48n, 2n), xaRtEmitWcfModePrepOnto, xaRtSbNbFlag(524865n), movRi(0n, 2n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_wcfc_err"), movMr(5n, -56n, 0n), xaRtWcfNbchk, movRr(7n, 0n), movRm(6n, 5n, -40n), movRm(2n, 5n, -48n), xaRtEmitWcfFinishOnto, movRm(7n, 5n, -56n), movRi(0n, 3n), syscall(), xaRtEmitWcfRetchkOnto, label("rt_b_write_file"), movRi(1n, 4n), call("rt_sb_chk_cap"), xaRtEmitWfArgchkOnto, leaRm(6n, 6n, 14n), leaRm(7n, 7n, 14n), movRi(1n, 420n), jmp("rt_write_cstr_file"), label("rt_append_cstr_file"), call("rt_append_cstr_file_chk"), cmpRi(0n, 0n), jcc("l", "rt_io_err"), movRrip(0n, "rt_val_t"), ret(), label("rt_append_cstr_file_chk"), xaRtProWith(3n, 192n), movMr(5n, -40n, 6n), movMr(5n, -48n, 2n), movRr(2n, 1n), andRi(2n, 4095n), movRi(6n, 656449n), movRgs(1n, 320n), cmpRi(1n, 2n), jcc("ne", "rt_anbf_656449"), orRi(6n, 2048n), label("rt_anbf_656449"), movRi(0n, 2n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_acfc_err"), movMr(5n, -56n, 0n), movRgs(1n, 320n), cmpRi(1n, 2n), jcc("ne", "rt_acf_nb_ok"), movRr(7n, 0n), leaRm(6n, 5n, -216n), movRi(0n, 5n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_acf_nb_bad"), movRm(1n, 5n, -192n), andRi(1n, 61440n), cmpRi(1n, 32768n), jcc("e", "rt_acf_nb_ok"), label("rt_acf_nb_bad"), movRm(7n, 5n, -56n), movRi(0n, 3n), syscall(), jmp("rt_acfc_err"), label("rt_acf_nb_ok"), movRm(7n, 5n, -56n), movRm(6n, 5n, -40n), movRm(2n, 5n, -48n), call("rt_write_all"), movMr(5n, -72n, 0n), movRm(7n, 5n, -56n), movRi(0n, 3n), syscall(), movRm(0n, 5n, -72n), cmpRi(0n, 0n), jcc("l", "rt_acfc_err"), movRi(0n, 0n), xaRtEpiOnto, label("rt_acfc_err"), movRi(0n, -1n), xaRtEpiOnto, label("rt_b_append_file"), movRi(1n, 4n), call("rt_sb_chk_cap"), xaRtEmitWfArgchkOnto, leaRm(6n, 6n, 14n), leaRm(7n, 7n, 14n), movRi(1n, 420n), jmp("rt_append_cstr_file"), label("rt_write_elf_hex"), movRi(1n, 4n), call("rt_sb_chk_cap"), xaRtProWith(4n, 32n), movMr(5n, -40n, 6n), movMr(5n, -48n, 7n), movRm(8n, 6n, 6n), shrRi(8n, 1n), movMr(5n, -56n, 8n), movRr(6n, 8n), addRi(6n, 4096n), movMr(5n, -64n, 6n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtEmitMmapChkOnto, movMr(5n, -72n, 0n), movRm(7n, 5n, -40n), leaRm(7n, 7n, 14n), movRm(8n, 5n, -56n), movRi(1n, 0n), label("rt_hex_dloop"), cmpRr(1n, 8n), jcc("ae", "rt_hex_write"), movRr(9n, 1n), shlRi(9n, 1n), movzxRx8(2n, 7n, 9n), call("rt_hex_nib"), shlRi(2n, 4n), movRr(10n, 2n), addRi(9n, 1n), movzxRx8(2n, 7n, 9n), call("rt_hex_nib"), orRr(10n, 2n), movXr8(0n, 1n, 10n), addRi(1n, 1n), jmp("rt_hex_dloop"), label("rt_hex_write"), movRm(7n, 5n, -48n), movRm(6n, 5n, -72n), movRm(2n, 5n, -56n), movRi(1n, 66029n), xaRtEmitWriteChkUnmapOnto, xaRtEmitUnpackChunksOnto, xaRtEmitWriteElfRawImplOnto, label("rt_hex_nib"), cmpRi(2n, 57n), jcc("a", "rt_hn_alpha"), subRi(2n, 48n), ret(), label("rt_hn_alpha"), orRi(2n, 32n), subRi(2n, 87n), ret());
}

/** Emit rt_b_write_elf_raw builtin wrapper validating FS-write cap, NUL-free path string, and packed-chunk pair. */
export function xaRtEmitWriteElfRawOnto(acc: unknown): unknown {
  return xaAsm(xaAsm(acc, label("rt_b_write_elf_raw"), movRi(1n, 4n)), call("rt_sb_chk_cap"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_err_pair"), call("rt_check_no_nul"), leaRm(7n, 7n, 14n), call("rt_write_elf_raw"), movRrip(0n, "rt_val_t"), ret());
}

/** Handle EINTR retry, EOF, and read errors inside rt_fd_read_line's byte-at-a-time loop. */
export function xaRtEmitRlRdchkOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, -4n), jcc("e", "rt_rl_do_read"), cmpRi(0n, 0n), jcc("e", "rt_rl_done"), cmpRi(0n, 0n), jcc("g", "rt_rl_got"), movRi(8n, 0n), movMr(5n, -56n, 8n), jmp("rt_rl_done"), label("rt_rl_got"));
}

/** Format tag-4 closures as "#<fn>" inside rt_b_format_sexp before checking tag-5 boxes. */
export function xaRtEmitFsCloChkOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, 4n), jcc("ne", "rt_fs_notclo"), leaRip(7n, "rt_msg_clo_str"), jmp("rt_str_from_cstr"), label("rt_fs_notclo"), cmpRi(0n, 5n));
}

/** Dispatch extended tag-5 subtypes (i64s, f32/i32/u8/f64 vecs, futures, or generic #<obj>) in rt_b_format_sexp. */
export function xaRtEmitFsUnkboxOnto(acc: unknown): unknown {
  return xaAsm(acc, jcc("e", "rt_fs_i64s"), cmpRi(0n, 88n), jcc("e", "rt_fs_f32v"), cmpRi(0n, 184n), jcc("e", "rt_fs_i32v"), cmpRi(0n, 248n), jcc("e", "rt_fs_u8v"), cmpRi(0n, 176n), jcc("e", "rt_fs_future"), cmpRi(0n, 56n), jcc("e", "rt_fs_f64v"), leaRip(7n, "rt_msg_obj_str"), jmp("rt_str_from_cstr"), label("rt_fs_future"), leaRip(7n, "rt_msg_fut_str"), jmp("rt_str_from_cstr"));
}

/** Emit a formatting trampoline printing a typed collection as "#<type:len>" via rt_fs_tagcnt. */
export function xaRtEmitFsTagcntHdrOnto(lbl: unknown, msg_lbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), leaRip(6n, msg_lbl), jmp("rt_fs_tagcnt"));
}

/** Check the thread stack limit TLS[504] before recursing in S-expression formatting. */
export function xaRtEmitFsStkchkOnto(oklbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 504n), cmpRi(0n, 0n), jcc("e", oklbl), cmpRr(4n, 0n), jcc("be", "rt_sb_stack_err"), label(oklbl));
}

/** Track vector formatting nesting depth in TLS[448] and reject depth >= 256 inside a sandbox. */
export function xaRtEmitFsvEnterOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitFsStkchkOnto("rt_fsv_stkok"), movRgs(0n, 448n), cmpRi(0n, 256n), jcc("b", "rt_fsv_dok"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_sb_stack_err"), label("rt_fsv_dok"), addRi(0n, 1n), movGsr(448n, 0n));
}

/** Decrement vector formatting nesting depth in TLS[448] upon returning from rt_fs_vec. */
export function xaRtEmitFsvExitOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(1n, 448n), cmpRi(1n, 0n), jcc("le", "rt_fsv_ddec_ok"), subRi(1n, 1n), movGsr(448n, 1n), label("rt_fsv_ddec_ok"));
}

/**
 * Double the active rt_fd_read_line scratch mmap (up to 16 MiB), enforcing Tier-1 sandbox memory budget
 * and updating TLS[88]/TLS[312] before unmapping the old buffer. A full 16 MiB buffer goes to the lookahead instead.
 */
export function xaRtEmitRlGrowOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(2n, 16777216n), jcc("ae", "rt_rl_at_limit"), shlRi(2n, 1n), movMr(5n, -88n, 2n), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_rl_grow_sbok"), movRr(10n, 12n), movRgs(11n, 408n), subRr(10n, 11n), movRgs(11n, 336n), cmpRr(10n, 11n), jcc("a", "rt_rl_grow_sbmem"), subRr(11n, 10n), movRm(0n, 5n, -64n), addRr(0n, 2n), cmpRr(0n, 11n), jcc("a", "rt_rl_grow_sbmem"), label("rt_rl_grow_sbok"), movRi(0n, 9n), movRi(7n, 0n), movRr(6n, 2n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_rl_grow_fail"), movMr(5n, -80n, 0n), movRr(7n, 0n), movRm(6n, 5n, -40n), movRm(1n, 5n, -48n), repMovsb(), movRm(8n, 5n, -80n), movRm(9n, 5n, -88n), movGsr(88n, 8n), movGsr(312n, 9n), movRi(0n, 11n), movRm(7n, 5n, -40n), movRm(6n, 5n, -64n), syscall(), movRm(8n, 5n, -80n), movRm(9n, 5n, -88n), movMr(5n, -40n, 8n), movMr(5n, -64n, 9n));
}

/**
 * Fail closed on a poisoned stdin reader: when ctx [rbp-96] is 0 (stdin) and an earlier read-line overflowed,
 * raise the 16 MiB overflow error again before mapping any buffer so the stream never resyncs onto the tail.
 */
export function xaRtEmitRlEntryChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(0n, 5n, -96n), cmpRi(0n, 0n), jcc("ne", "rt_rl_psn_ok"), movRrip(0n, "rt_rl_stdin_poison"), cmpRi(0n, 0n), jcc("e", "rt_rl_psn_ok"), leaRip(7n, "rt_msg_rl_toolarge"), jmp("rt_fatal"), label("rt_rl_psn_ok"));
}

/**
 * At a full 16 MiB buffer read one lookahead byte into [rbp-104]: EOF or \n accepts the 16 MiB line, \r then
 * EOF or \n accepts it with that CR already stripped, anything else overflows; read errors keep returning nil.
 */
export function xaRtEmitRlLookaheadOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_rl_at_limit"), movRm(7n, 5n, -72n), leaRm(6n, 5n, -104n), movRi(2n, 1n), movRi(0n, 0n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_rl_at_limit"), cmpRi(0n, 0n), jcc("e", "rt_rl_done"), jcc("l", "rt_rl_lim_rderr"), movzxRm8(2n, 5n, -104n), cmpRi(2n, 10n), jcc("e", "rt_rl_done"), cmpRi(2n, 13n), jcc("ne", "rt_rl_too_large"), label("rt_rl_lim_cr"), movRm(7n, 5n, -72n), leaRm(6n, 5n, -104n), movRi(2n, 1n), movRi(0n, 0n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_rl_lim_cr"), cmpRi(0n, 0n), jcc("e", "rt_rl_lim_mk"), jcc("l", "rt_rl_lim_rderr"), movzxRm8(2n, 5n, -104n), cmpRi(2n, 10n), jcc("ne", "rt_rl_too_large"), label("rt_rl_lim_mk"), movRm(1n, 5n, -48n), movRm(7n, 5n, -40n), jmp("rt_rl_mk"), label("rt_rl_lim_rderr"), movRi(8n, 0n), movMr(5n, -56n, 8n), jmp("rt_rl_done"));
}

/**
 * Poison the overflowing stream (buffer already unmapped): ctx 0 sets rt_rl_stdin_poison; a proc handle ctx sets
 * bit 32 of its live slot's out_r field under rt_proc_lock (only if the slot still holds that handle).
 */
export function xaRtEmitRlPoisonOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(0n, 5n, -96n), cmpRi(0n, 0n), jcc("ne", "rt_rl_psn_proc"), movRi(8n, 1n), movRipr("rt_rl_stdin_poison", 8n), jmp("rt_rl_psn_done"), label("rt_rl_psn_proc"), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8n, 5n, -96n), movRr(9n, 8n), andRi(9n, 63n), shlRi(9n, 5n), leaRip(10n, "rt_proc_tab"), addRr(10n, 9n), movRm(0n, 10n, 0n), cmpRr(0n, 8n), jcc("ne", "rt_rl_psn_unlock"), movRm(0n, 10n, 24n), cmpRi(0n, 0n), jcc("l", "rt_rl_psn_unlock"), movRi(9n, 4294967296n), orRr(0n, 9n), movMr(10n, 24n, 0n), label("rt_rl_psn_unlock"), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), label("rt_rl_psn_done"));
}

/**
 * Tier-1 sandbox peak check before rt_str_from_buf: the scratch buffer (cap) is still mapped while the result string
 * ((n + 24) & -8 bytes, n in rcx) is allocated, so require both to fit the remaining budget or unmap and trap.
 */
export function xaRtEmitRlSbpeakOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_rl_peak_ok"), cmpRi(1n, 0n), jcc("le", "rt_rl_peak_ok"), movRr(10n, 12n), movRgs(11n, 408n), subRr(10n, 11n), movRgs(11n, 336n), cmpRr(10n, 11n), jcc("a", "rt_rl_grow_sbmem"), subRr(11n, 10n), leaRm(0n, 1n, 24n), andRi(0n, -8n), movRm(2n, 5n, -64n), addRr(0n, 2n), cmpRr(0n, 11n), jcc("a", "rt_rl_grow_sbmem"), label("rt_rl_peak_ok"));
}

/**
 * Emit rt_b_read_line, shared rt_fd_read_line (dynamic 64 KiB..16 MiB growth), rt_b_cli_args, and rt_b_format_sexp.
 * rt_fd_read_line takes fd in rdi and the poison context in rsi (0 = stdin reader, else the proc handle integer).
 */
export function xaRtEmitConsoleIoOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitWriteElfRawOnto, label("rt_b_read_line"), movRi(1n, 1n), call("rt_sb_chk_cap"), movRi(7n, 0n), movRi(6n, 0n), label("rt_fd_read_line"), xaRtProWith(3n, 80n), movMr(5n, -72n, 7n), movMr(5n, -96n, 6n), xaRtEmitRlEntryChkOnto, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_rl_init_sbok"), movRr(10n, 12n), movRgs(11n, 408n), subRr(10n, 11n), movRgs(11n, 336n), cmpRr(10n, 11n), jcc("a", "rt_sandbox_mem_err"), subRr(11n, 10n), movRi(0n, 65536n), cmpRr(0n, 11n), jcc("a", "rt_sandbox_mem_err"), label("rt_rl_init_sbok"), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 65536n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtEmitMmapChkOnto, movMr(5n, -40n, 0n), movRi(8n, 65536n), movMr(5n, -64n, 8n), movGsr(88n, 0n), movGsr(312n, 8n), movRi(1n, 0n), movMr(5n, -48n, 1n), movMr(5n, -56n, 1n), label("rt_rl_loop"), movRm(1n, 5n, -48n), movRm(2n, 5n, -64n), cmpRr(1n, 2n), jcc("b", "rt_rl_do_read"), xaRtEmitRlGrowOnto, label("rt_rl_do_read"), movRm(1n, 5n, -48n), movRm(6n, 5n, -40n), addRr(6n, 1n), movRm(7n, 5n, -72n), movRi(2n, 1n), movRi(0n, 0n), syscall(), cmpRi(0n, 0n), xaRtEmitRlRdchkOnto, movRi(8n, 1n), movMr(5n, -56n, 8n), movRm(1n, 5n, -48n), movRm(6n, 5n, -40n), movzxRx8(2n, 6n, 1n), cmpRi(2n, 10n), jcc("e", "rt_rl_done"), addRi(1n, 1n), movMr(5n, -48n, 1n), jmp("rt_rl_loop"), xaRtEmitRlLookaheadOnto, label("rt_rl_grow_fail"), movRi(8n, 0n), movGsr(88n, 8n), movGsr(312n, 8n), movRi(0n, 11n), movRm(7n, 5n, -40n), movRm(6n, 5n, -64n), syscall(), jmp("rt_io_err"), label("rt_rl_grow_sbmem"), movRi(8n, 0n), movGsr(88n, 8n), movGsr(312n, 8n), movRi(0n, 11n), movRm(7n, 5n, -40n), movRm(6n, 5n, -64n), syscall(), jmp("rt_sandbox_mem_err"), label("rt_rl_too_large"), movRi(8n, 0n), movGsr(88n, 8n), movGsr(312n, 8n), movRi(0n, 11n), movRm(7n, 5n, -40n), movRm(6n, 5n, -64n), syscall(), xaRtEmitRlPoisonOnto, leaRip(7n, "rt_msg_rl_toolarge"), jmp("rt_fatal"), label("rt_rl_done"), movRm(8n, 5n, -56n), cmpRi(8n, 0n), jcc("ne", "rt_rl_strip"), movRi(8n, 0n), movGsr(88n, 8n), movGsr(312n, 8n), movRi(0n, 11n), movRm(7n, 5n, -40n), movRm(6n, 5n, -64n), syscall(), movRi(0n, 7n), xaRtEpiOnto, label("rt_rl_strip"), movRm(1n, 5n, -48n), movRm(7n, 5n, -40n), cmpRi(1n, 0n), jcc("le", "rt_rl_mk"), movRr(2n, 1n), subRi(2n, 1n), movzxRx8(9n, 7n, 2n), cmpRi(9n, 13n), jcc("ne", "rt_rl_mk"), movRr(1n, 2n), label("rt_rl_mk"), xaRtEmitRlSbpeakOnto, movRr(6n, 1n), call("rt_str_from_buf"), movRr(14n, 0n), movRi(8n, 0n), movGsr(88n, 8n), movGsr(312n, 8n), movRi(0n, 11n), movRm(7n, 5n, -40n), movRm(6n, 5n, -64n), syscall(), movRr(0n, 14n), xaRtEpiOnto, label("rt_b_cli_args"), movRi(1n, 1n), call("rt_sb_chk_cap"), movRrip(0n, "rt_user_cli_list"), ret(), label("rt_b_format_sexp"), xaRtEmitFsStkchkOnto("rt_fs_stkok"), movRr(0n, 7n), andRi(0n, 7n), xaRtEmitFsCloChkOnto, jcc("ne", "rt_fs_std"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("e", "rt_fs_vec"), cmpRi(0n, 168n), jcc("e", "rt_fs_map"), cmpRi(0n, 72n), jcc("e", "rt_fs_pid"), cmpRi(0n, 216n), jcc("e", "rt_b_f64_to_str"), cmpRi(0n, 200n), jcc("e", "rt_fs_slice"), cmpRi(0n, 120n), jcc("e", "rt_fs_f64s"), cmpRi(0n, 136n), jcc("e", "rt_fs_i64v"), cmpRi(0n, 152n), xaRtEmitFsUnkboxOnto, label("rt_fs_std"), jmp("xfn___xa_format_sexp"), label("rt_fs_slice"), call("rt_b_slice_to_string"), movRr(7n, 0n), jmp("xfn___xa_format_sexp"), xaRtEmitFsTagcntHdrOnto("rt_fs_u8v", "rt_msg_u8v_pfx"), xaRtEmitFsTagcntHdrOnto("rt_fs_i32v", "rt_msg_i32v_pfx"), xaRtEmitFsTagcntHdrOnto("rt_fs_f32v", "rt_msg_f32v_pfx"), xaRtEmitFsTagcntHdrOnto("rt_fs_f64v", "rt_msg_f64v_pfx"), label("rt_fs_i64v"), leaRip(6n, "rt_msg_i64v_pfx"), jmp("rt_fs_tagcnt"), label("rt_fs_map"), leaRip(6n, "rt_msg_map_pfx"), label("rt_fs_tagcnt"), xaRtProWith(5n, 16n), movRm(0n, 7n, 3n), movMr(5n, -56n, 0n), movRr(7n, 6n), call("rt_str_from_cstr"), movMr(5n, -40n, 0n), movRm(7n, 5n, -56n), shlRi(7n, 3n), call("rt_b_number_to_string"), movRr(6n, 0n), movRm(7n, 5n, -40n), call("rt_str_append2"), movRr(7n, 0n), leaRip(8n, "xa_bss_base"), addRi(8n, 33776n), movRm(6n, 8n, 0n), call("rt_str_append2"), xaRtEpiOnto, label("rt_fs_pid"), xaRtProWith(5n, 16n), movRm(0n, 7n, 3n), movRr(1n, 0n), shrRi(1n, 32n), movMr(5n, -56n, 1n), shlRi(0n, 32n), shrRi(0n, 32n), movMr(5n, -64n, 0n), leaRip(7n, "rt_msg_pid_pfx"), call("rt_str_from_cstr"), movMr(5n, -40n, 0n), movRm(7n, 5n, -56n), shlRi(7n, 3n), call("rt_b_number_to_string"), movRr(6n, 0n), movRm(7n, 5n, -40n), call("rt_str_append2"), movRr(7n, 0n), leaRip(8n, "xa_bss_base"), addRi(8n, 33648n), movRm(6n, 8n, 0n), call("rt_str_append2"), movMr(5n, -40n, 0n), movRm(7n, 5n, -64n), shlRi(7n, 3n), call("rt_b_number_to_string"), movRr(6n, 0n), movRm(7n, 5n, -40n), call("rt_str_append2"), movRr(7n, 0n), leaRip(8n, "xa_bss_base"), addRi(8n, 33776n), movRm(6n, 8n, 0n), call("rt_str_append2"), xaRtEpiOnto, label("rt_fs_vec"), call("rt_sb_stkchk"), xaRtEmitFsvEnterOnto, xaRtProWith(6n, 16n), movMr(5n, -40n, 7n), movRi(0n, 7n), movMr(5n, -48n, 0n), movRm(1n, 7n, 3n), movMr(5n, -72n, 1n), movRi(0n, 0n), movMr(5n, -64n, 0n), label("rt_fsv_loop"), call("rt_sandbox_tick"), movRm(1n, 5n, -64n), movRm(2n, 5n, -72n), cmpRr(1n, 2n), jcc("ae", "rt_fsv_join"), movRm(8n, 5n, -40n), leaRm(8n, 8n, 11n), movRx64(7n, 8n, 1n), call("rt_b_format_sexp"), movRr(7n, 0n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), movRm(1n, 5n, -64n), addRi(1n, 1n), movMr(5n, -64n, 1n), jmp("rt_fsv_loop"), label("rt_fsv_join"), movRm(7n, 5n, -48n), call("rt_b_reverse"), movRr(7n, 0n), leaRip(8n, "xa_bss_base"), addRi(8n, 33536n), movRm(6n, 8n, 0n), call("rt_b_string_join"), movMr(5n, -56n, 0n), leaRip(7n, "rt_msg_vec_open"), call("rt_str_from_cstr"), movRr(7n, 0n), movRm(6n, 5n, -56n), call("rt_str_append2"), movRr(7n, 0n), leaRip(8n, "xa_bss_base"), addRi(8n, 33608n), movRm(6n, 8n, 0n), call("rt_str_append2"), xaRtEmitFsvExitOnto, xaRtEpiOnto, xaRtEmitFsF64sOnto, xaRtEmitFsI64sOnto, xaRtEmitStdHooksOnto, xaRtEmitPrintErrorOnto);
}

/** Emit sandbox-fuel- and stack-checked entry wrappers for stdlib hooks rt_b_format_program and rt_b_parse_lisp. */
export function xaRtEmitStdHooksOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_format_program"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_fp_go"), movRgs(0n, 504n), cmpRi(0n, 0n), jcc("e", "rt_fp_stkok"), cmpRr(4n, 0n), jcc("be", "rt_sb_stack_err"), label("rt_fp_stkok"), movRr(8n, 7n), movRgs(0n, 328n), subRi(0n, 1n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label("rt_fp_sbl"), movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_fp_go"), movRgs(0n, 328n), subRi(0n, 1n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), movRm(8n, 8n, 15n), jmp("rt_fp_sbl"), label("rt_fp_go"), jmp("xfn___xa_format_program"), label("rt_b_parse_lisp"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_pl_go"), movRgs(0n, 504n), cmpRi(0n, 0n), jcc("e", "rt_pl_stkok"), cmpRr(4n, 0n), jcc("be", "rt_sb_stack_err"), label("rt_pl_stkok"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_pl_go"), movRm(8n, 7n, 6n), addRi(8n, 1n), movRgs(0n, 328n), subRr(0n, 8n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label("rt_pl_go"), jmp("xfn___xa_parse_lisp"));
}

/** Emit rt_fs_f64s: format an unboxed f64 struct record as #(descriptor f0 f1 ...) via Ryu f64->str. */
export function xaRtEmitFsF64sOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_fs_f64s"), xaRtProWith(7n, 16n), movMr(5n, -40n, 7n), movRi(0n, 7n), movMr(5n, -48n, 0n), movRm(1n, 7n, -5n), shrRi(1n, 8n), subRi(1n, 16n), shrRi(1n, 3n), movMr(5n, -72n, 1n), movRi(0n, 0n), movMr(5n, -80n, 0n), movRm(7n, 7n, 3n), call("rt_b_format_sexp"), movRr(7n, 0n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), label("rt_fsf_loop"), movRm(1n, 5n, -80n), movRm(2n, 5n, -72n), cmpRr(1n, 2n), jcc("ae", "rt_fsf_join"), movRm(8n, 5n, -40n), leaRm(8n, 8n, 11n), movRx64(2n, 8n, 1n), call("rt_f64vec_box_r2"), movRr(7n, 0n), call("rt_b_f64_to_str"), movRr(7n, 0n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), movRm(1n, 5n, -80n), addRi(1n, 1n), movMr(5n, -80n, 1n), jmp("rt_fsf_loop"), label("rt_fsf_join"), movRm(7n, 5n, -48n), call("rt_b_reverse"), movRr(7n, 0n), leaRip(8n, "xa_bss_base"), addRi(8n, 33536n), movRm(6n, 8n, 0n), call("rt_b_string_join"), movMr(5n, -56n, 0n), leaRip(7n, "rt_msg_vec_open"), call("rt_str_from_cstr"), movRr(7n, 0n), movRm(6n, 5n, -56n), call("rt_str_append2"), movRr(7n, 0n), leaRip(8n, "xa_bss_base"), addRi(8n, 33608n), movRm(6n, 8n, 0n), call("rt_str_append2"), xaRtEpiOnto);
}

/** Emit rt_fs_i64s: format an unboxed i64 struct record as #(descriptor i0 i1 ...) via rt_i64_to_val. */
export function xaRtEmitFsI64sOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_fs_i64s"), xaRtProWith(7n, 16n), movMr(5n, -40n, 7n), movRi(0n, 7n), movMr(5n, -48n, 0n), movRm(1n, 7n, -5n), shrRi(1n, 8n), subRi(1n, 16n), shrRi(1n, 3n), movMr(5n, -72n, 1n), movRi(0n, 0n), movMr(5n, -80n, 0n), movRm(7n, 7n, 3n), call("rt_b_format_sexp"), movRr(7n, 0n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), label("rt_fsi_loop"), movRm(1n, 5n, -80n), movRm(2n, 5n, -72n), cmpRr(1n, 2n), jcc("ae", "rt_fsf_join"), movRm(8n, 5n, -40n), leaRm(8n, 8n, 11n), movRx64(7n, 8n, 1n), call("rt_i64_to_val"), movRr(7n, 0n), call("rt_b_format_sexp"), movRr(7n, 0n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), movRm(1n, 5n, -80n), addRi(1n, 1n), movMr(5n, -80n, 1n), jmp("rt_fsi_loop"));
}

/** Define rt_b_print (stdout fd 1) and rt_b_print_err (stderr fd 2) entry points with IO capability checks. */
export function xaRtEmitPrintEntryOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_print"), movRi(10n, 1n), jmp("rt_print_fd"), label("rt_b_print_err"), movRi(10n, 2n), label("rt_print_fd"), movRi(1n, 1n), call("rt_sb_chk_cap"));
}

/** Open the GC-scannable print frame and stash the target file descriptor (1 or 2) at [rbp-72]. */
export function xaRtEmitPrintProOnto(acc: unknown): unknown {
  const buf = xaRtProWith(4n, 40n, acc);
  return xaAsm(buf, movMr(5n, -72n, 10n));
}

/** Emit variadic print/print-err (space-separated, newline-terminated) and rt_b_error (prints LispError + backtrace, exits 1). */
export function xaRtEmitPrintErrorOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitPrintEntryOnto, xaRtEmitPrintProOnto, movMr(5n, -48n, 7n), movMr(5n, -56n, 6n), movRi(0n, 7n), movMr(5n, -40n, 0n), movRi(1n, 0n), movMr(5n, -64n, 1n), label("rt_pr_loop"), movRm(1n, 5n, -64n), movRm(2n, 5n, -48n), cmpRr(1n, 2n), jcc("ge", "rt_pr_done"), cmpRi(1n, 0n), jcc("e", "rt_pr_item"), movRm(7n, 5n, -72n), leaRip(6n, "rt_msg_sp"), call("rt_write_cstr"), label("rt_pr_item"), movRm(1n, 5n, -64n), movRm(8n, 5n, -56n), movRx64(7n, 8n, 1n), movMr(5n, -40n, 7n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("e", "rt_pr_wstr"), call("rt_b_format_sexp"), movRr(7n, 0n), label("rt_pr_wstr"), movRm(2n, 7n, 6n), leaRm(6n, 7n, 14n), movRm(7n, 5n, -72n), call("rt_write_all"), movRm(1n, 5n, -64n), addRi(1n, 1n), movMr(5n, -64n, 1n), jmp("rt_pr_loop"), label("rt_pr_done"), movRm(7n, 5n, -72n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), movRm(0n, 5n, -40n), xaRtEpiOnto, xaRtEmitErrorEntryOnto, xaRtProWith(3n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRi(7n, 2n), leaRip(6n, "rt_msg_err_pfx"), call("rt_write_cstr"), movRi(1n, 0n), movMr(5n, -56n, 1n), label("rt_er_loop"), movRm(1n, 5n, -56n), movRm(2n, 5n, -40n), cmpRr(1n, 2n), jcc("ge", "rt_er_done"), cmpRi(1n, 0n), jcc("e", "rt_er_item"), movRi(7n, 2n), leaRip(6n, "rt_msg_sp"), call("rt_write_cstr"), label("rt_er_item"), movRm(1n, 5n, -56n), movRm(8n, 5n, -48n), movRx64(7n, 8n, 1n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("e", "rt_er_wstr"), call("rt_b_format_sexp"), movRr(7n, 0n), label("rt_er_wstr"), movRm(2n, 7n, 6n), leaRm(6n, 7n, 14n), movRi(7n, 2n), call("rt_write_all"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), jmp("rt_er_loop"), label("rt_er_done"), movRi(7n, 2n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), call("rt_print_backtrace"), movRi(0n, 231n), movRi(7n, 1n), syscall());
}

/** Emit rt_init_env_telemetry: enable GC stats or JSON profiling when ALIEN_GC_STATS=1 or ALIEN_PROFILE_JSON=1. */
export function xaRtEmitEnvTelemetryOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_init_env_telemetry"), push(5n), movRr(5n, 4n), leaRip(7n, "rt_env_gcstats"), movRi(6n, 15n), call("rt_nsec_env_get"), cmpRi(0n, 0n), jcc("e", "rt_iet_pchk"), cmpRi(2n, 1n), jcc("ne", "rt_iet_pchk"), movzxRm8(0n, 0n, 0n), cmpRi(0n, 49n), jcc("ne", "rt_iet_pchk"), movRi(0n, 1n), movRipr("rt_opt_gcstats", 0n), label("rt_iet_pchk"), leaRip(7n, "rt_env_profjson"), movRi(6n, 19n), call("rt_nsec_env_get"), cmpRi(0n, 0n), jcc("e", "rt_iet_done"), cmpRi(2n, 1n), jcc("ne", "rt_iet_done"), movzxRm8(0n, 0n, 0n), cmpRi(0n, 49n), jcc("ne", "rt_iet_done"), movRi(0n, 1n), movRipr("rt_opt_profile", 0n), movRipr("rt_opt_profjson", 0n), label("rt_iet_done"), pop(5n), ret());
}

/**
 * Main-thread stack limit: gs:[504] (checked by every function prologue, rt_alloc_slow and the printer)
 * = (top of the initial stack mapping) - min(RLIMIT_STACK, 1 GiB) + reserve; reserve = 256 KiB (size/4 when
 * the stack is < 1 MiB) for runtime routines and the error path. The top comes from AT_EXECFN (the highest
 * string of the initial stack), page-rounded up. Left 0 (unchecked) if getrlimit fails or the limit would
 * lie above the initial rsp. Published in rt_main_stk_limit so sbworker mode can restore it.
 */
export function xaRtEmitMainStkOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_init_main_stk"), push(5n), movRr(5n, 4n), subRi(4n, 16n), movRi(0n, 97n), movRi(7n, 3n), leaRm(6n, 5n, -16n), syscall(), cmpRi(0n, 0n), jcc("ne", "rt_ims_done"), movRm(8n, 5n, -16n), movRi(9n, 1073741824n), cmpRr(8n, 9n), jcc("be", "rt_ims_szok"), movRr(8n, 9n), label("rt_ims_szok"), xaRtEmitMainStk2Onto);
}

/** Walk envp and Linux auxv to locate AT_EXECFN (or estimate from argv) as the top of the initial main-thread stack. */
export function xaRtEmitMainStk2Onto(acc: unknown): unknown {
  return xaAsm(acc, movRrip(0n, "rt_cli_envp"), label("rt_ims_env"), movRm(1n, 0n, 0n), addRi(0n, 8n), cmpRi(1n, 0n), jcc("ne", "rt_ims_env"), label("rt_ims_aux"), movRm(1n, 0n, 0n), movRm(2n, 0n, 8n), addRi(0n, 16n), cmpRi(1n, 31n), jcc("e", "rt_ims_exe"), cmpRi(1n, 0n), jcc("ne", "rt_ims_aux"), movRrip(0n, "rt_cli_argv"), movRr(10n, 8n), shrRi(10n, 2n), addRr(0n, 10n), addRi(0n, 16384n), jmp("rt_ims_top"), label("rt_ims_exe"), label("rt_ims_len"), movzxRm8(1n, 2n, 0n), addRi(2n, 1n), cmpRi(1n, 0n), jcc("ne", "rt_ims_len"), movRr(0n, 2n), label("rt_ims_top"), xaRtEmitMainStk3Onto);
}

/** Compute main-thread stack floor (top - rlimit + reserve) and store it in rt_main_stk_limit, TLS[504], and TLS[65504]. */
export function xaRtEmitMainStk3Onto(acc: unknown): unknown {
  return xaAsm(acc, addRi(0n, 4103n), andRi(0n, -4096n), subRr(0n, 8n), movRi(10n, 262144n), cmpRi(8n, 1048576n), jcc("ae", "rt_ims_rsv"), movRr(10n, 8n), shrRi(10n, 2n), label("rt_ims_rsv"), addRr(0n, 10n), movRrip(1n, "rt_cli_argv"), subRi(1n, 8n), cmpRr(0n, 1n), jcc("ae", "rt_ims_done"), movRipr("rt_main_stk_limit", 0n), movGsr(504n, 0n), movGsr(65504n, 0n), label("rt_ims_done"), movRr(4n, 5n), pop(5n), ret(), xaRtEmitVcfOnto);
}

/**
 * Runtime command-line validation for programs without xa_cli_main (run before rt_parse_cli_flags).
 * Scans argv[1..] up to "--": value flags need a following argument, --gc-size/--gc-thresh/--bench values must be
 * plain decimal integers within range, anything else is an unknown option. Errors go to stderr, exit status 2.
 * Compare current argv token against a list of CLI flag C-strings, jumping to tgt on the first match.
 */
export function xaRtEmitVcfChainOnto(flags: unknown, tgt: unknown, acc: unknown): unknown {
  if ((flags === null)) {
    return acc;
  } else {
    return xaRtEmitVcfChainOnto(tail(flags), tgt, xaAsm(acc, movRm(7n, 5n, -16n), leaRip(6n, head(flags)), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("ne", tgt)));
  }
}

/** Write a CLI validation error fragment (static label or argv slot) to stderr (fd 2). */
export function xaRtEmitVcfWriteOnto(regOrLbl: unknown, isreg: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, movRi(7n, 2n));
  const buf_2 = (al_truthy(isreg) ? xaAsm(buf, movRm(6n, 5n, regOrLbl)) : xaAsm(buf, leaRip(6n, regOrLbl)));
  return xaAsm(buf_2, call("rt_write_cstr"));
}

/** Emit .data error and usage strings for runtime CLI flag validation. */
export function xaRtEmitVcfDataOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtDataCstr("rt_msg_vcf_err", "error: ", __th_1);
  const __th_3 = xaRtDataCstr("rt_msg_vcf_unk", "unknown option '", __th_2);
  const __th_4 = xaRtDataCstr("rt_msg_vcf_unk2", "'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n", __th_3);
  const __th_5 = xaRtDataCstr("rt_msg_vcf_miss", "missing value for '", __th_4);
  const __th_6 = xaRtDataCstr("rt_msg_vcf_miss2", "'\n", __th_5);
  const __th_7 = xaRtDataCstr("rt_msg_vcf_inv", "invalid value '", __th_6);
  const __th_8 = xaRtDataCstr("rt_msg_vcf_inv2", "' for '", __th_7);
  const __th_9 = xaRtDataCstr("rt_msg_vcf_invgc", "': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n", __th_8);
  const __th_10 = xaRtDataCstr("rt_msg_vcf_invint", "': expected an optional sign followed by decimal digits (e.g. -42)\n", __th_9);
  return xaRtDataCstr("rt_msg_vcf_invb", "': expected a decimal integer from 0 to 4294967295\n", __th_10);
}

/** Emit rt_validate_cli_flags loop scanning argv[1..] up to '--' before rt_parse_cli_flags. */
export function xaRtEmitVcfOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_validate_cli_flags"), push(5n), movRr(5n, 4n), subRi(4n, 32n), movRi(0n, 1n), movMr(5n, -8n, 0n), label("rt_vcf_loop"), movRm(0n, 5n, -8n), movRrip(1n, "rt_cli_argc"), cmpRr(0n, 1n), jcc("ge", "rt_vcf_done"), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 0n), movMr(5n, -16n, 7n), movMr(5n, -24n, 7n), leaRip(6n, "rt_fl_dashdash"), xaRtEmitVcfBodyOnto);
}

/** Classify each runtime CLI flag into gc/bench/int/value/boolean buckets or report unknown option and exit 2. */
export function xaRtEmitVcfBodyOnto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("ne", "rt_vcf_done"), xaRtEmitVcfChainOnto(["rt_fl_gcsize", "rt_fl_gcthresh"], "rt_vcf_gc"), xaRtEmitVcfChainOnto(["rt_fl_bench"], "rt_vcf_bench"), xaRtEmitVcfChainOnto(["rt_fl_intarg"], "rt_vcf_int"), xaRtEmitVcfChainOnto(["rt_fl_call", "rt_fl_arg", "rt_fl_args", "rt_fl_filearg", "rt_fl_filearg2", "rt_fl_lisparg", "rt_fl_lispman", "rt_fl_out", "rt_fl_outelf", "rt_fl_outelfraw", "rt_fl_jitlisp", "rt_fl_rinit", "rt_fl_rstep", "rt_fl_rreply", "rt_fl_tsep", "rt_fl_sfile"], "rt_vcf_val"), xaRtEmitVcfChainOnto(["rt_fl_raw", "rt_fl_fmtprog", "rt_fl_gcstats", "rt_fl_profile", "rt_fl_profjson", "rt_fl_sbworker", "rt_fl_compd", "rt_fl_notypecheck"], "rt_vcf_next"), label("rt_vcf_unknown"), xaRtEmitVcfWriteOnto("rt_msg_vcf_err", null), xaRtEmitVcfWriteOnto("rt_msg_vcf_unk", null), xaRtEmitVcfWriteOnto(-24n, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_unk2", null), xaRtEmitVcfTailOnto);
}

/** Emit the exit_group(2) failure exit for invalid runtime CLI flags. */
export function xaRtEmitVcfTailOnto(acc: unknown): unknown {
  return xaAsm(acc, jmp("rt_vcf_exit"), label("rt_vcf_exit"), movRi(0n, 231n), movRi(7n, 2n), syscall(), xaRtEmitVcfValOnto);
}

/** value flag: argv[i+1] must exist; skip it */
export function xaRtEmitVcfValOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_vcf_val"), movRm(0n, 5n, -8n), addRi(0n, 1n), movRrip(1n, "rt_cli_argc"), cmpRr(0n, 1n), jcc("ge", "rt_vcf_missing"), movMr(5n, -8n, 0n), jmp("rt_vcf_next"), label("rt_vcf_missing"), xaRtEmitVcfWriteOnto("rt_msg_vcf_err", null), xaRtEmitVcfWriteOnto("rt_msg_vcf_miss", null), xaRtEmitVcfWriteOnto(-24n, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_miss2", null), jmp("rt_vcf_exit"), xaRtEmitVcfNumOnto);
}

/** numeric flags: r10 = max, rsi/rdi preserved through the parse; --gc-size/--gc-thresh max 2^32 (4294967296), --bench max 2^32-1 */
export function xaRtEmitVcfNumOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_vcf_gc"), movRi(10n, 4294967296n), movRi(11n, 0n), jmp("rt_vcf_num"), label("rt_vcf_bench"), movRi(10n, 4294967295n), movRi(11n, 1n), label("rt_vcf_num"), movMr(5n, -32n, 11n), movRm(0n, 5n, -8n), addRi(0n, 1n), movRrip(1n, "rt_cli_argc"), cmpRr(0n, 1n), jcc("ge", "rt_vcf_missing"), movMr(5n, -8n, 0n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 0n), movMr(5n, -16n, 7n), xaRtEmitVcfNum2Onto);
}

/** Parse up to 18 decimal digits and verify the numeric CLI value is non-empty and <= upper bound r10. */
export function xaRtEmitVcfNum2Onto(acc: unknown): unknown {
  return xaAsm(acc, movRi(8n, 0n), movRi(9n, 0n), label("rt_vcf_dl"), movzxRx8(0n, 7n, 9n), cmpRi(0n, 0n), jcc("e", "rt_vcf_dend"), subRi(0n, 48n), cmpRi(0n, 9n), jcc("a", "rt_vcf_bad"), addRi(9n, 1n), cmpRi(9n, 18n), jcc("a", "rt_vcf_bad"), movRi(11n, 10n), imulRr(8n, 11n), addRr(8n, 0n), jmp("rt_vcf_dl"), label("rt_vcf_dend"), cmpRi(9n, 0n), jcc("e", "rt_vcf_bad"), cmpRr(8n, 10n), jcc("a", "rt_vcf_bad"), xaRtEmitVcfBadOnto);
}

/** Report out-of-range or non-numeric --gc-size/--gc-thresh/--bench flag values to stderr and exit 2. */
export function xaRtEmitVcfBadOnto(acc: unknown): unknown {
  return xaAsm(acc, jmp("rt_vcf_next"), label("rt_vcf_bad"), xaRtEmitVcfWriteOnto("rt_msg_vcf_err", null), xaRtEmitVcfWriteOnto("rt_msg_vcf_inv", null), xaRtEmitVcfWriteOnto(-16n, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_inv2", null), xaRtEmitVcfWriteOnto(-24n, true), movRm(0n, 5n, -32n), cmpRi(0n, 0n), jcc("ne", "rt_vcf_bbad"), xaRtEmitVcfWriteOnto("rt_msg_vcf_invgc", null), jmp("rt_vcf_exit"), label("rt_vcf_bbad"), xaRtEmitVcfWriteOnto("rt_msg_vcf_invb", null), jmp("rt_vcf_exit"), xaRtEmitVcfFinOnto, xaRtEmitVcfIntOnto);
}

/** --int-arg value: optional +/- sign then one or more decimal digits (any length: bigints are parsed later by rt_cstr_to_num) */
export function xaRtEmitVcfIntOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_vcf_int"), movRm(0n, 5n, -8n), addRi(0n, 1n), movRrip(1n, "rt_cli_argc"), cmpRr(0n, 1n), jcc("ge", "rt_vcf_missing"), movMr(5n, -8n, 0n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 0n), movMr(5n, -16n, 7n), movRi(9n, 0n), movzxRx8(0n, 7n, 9n), cmpRi(0n, 45n), jcc("e", "rt_vcf_isgn"), cmpRi(0n, 43n), jcc("ne", "rt_vcf_idg"), label("rt_vcf_isgn"), addRi(9n, 1n), label("rt_vcf_idg"), movRr(8n, 9n), label("rt_vcf_il"), movzxRx8(0n, 7n, 9n), cmpRi(0n, 0n), jcc("e", "rt_vcf_iend"), subRi(0n, 48n), cmpRi(0n, 9n), jcc("a", "rt_vcf_ibad"), addRi(9n, 1n), jmp("rt_vcf_il"), label("rt_vcf_iend"), cmpRr(9n, 8n), jcc("ne", "rt_vcf_next"), label("rt_vcf_ibad"), xaRtEmitVcfWriteOnto("rt_msg_vcf_err", null), xaRtEmitVcfWriteOnto("rt_msg_vcf_inv", null), xaRtEmitVcfWriteOnto(-16n, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_inv2", null), xaRtEmitVcfWriteOnto(-24n, true), xaRtEmitVcfWriteOnto("rt_msg_vcf_invint", null), jmp("rt_vcf_exit"));
}

/** Advance the CLI validation loop index and return cleanly when all runtime flags pass. */
export function xaRtEmitVcfFinOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_vcf_next"), movRm(0n, 5n, -8n), addRi(0n, 1n), movMr(5n, -8n, 0n), jmp("rt_vcf_loop"), label("rt_vcf_done"), movRr(4n, 5n), pop(5n), ret());
}

/** Emit Linux ELF _start entry: capture argc/argv/envp, init GC/stack/CPU/CLI, run xa_init_program, freeze consts, dispatch CLI/REPL/daemon, emit stats, exit. */
export function xaRtEmitStartCliOnto(acc: unknown): unknown {
  return xaAsm(acc, label("_start"), movRm(7n, 4n, 0n), leaRm(6n, 4n, 8n), movRipr("rt_cli_argc", 7n), movRipr("rt_cli_argv", 6n), movRr(2n, 7n), addRi(2n, 1n), shlRi(2n, 3n), addRr(2n, 6n), movRipr("rt_cli_envp", 2n), andRi(4n, -16n), movRi(5n, 0n), movRi(3n, 7n), movRi(14n, 7n), movRi(15n, 7n), call("rt_prescan_gc_flag"), xaRtEmitSbworkerPreOnto, call("rt_init"), call("rt_init_main_stk"), call("rt_init_env_telemetry"), call("rt_detect_cpu_features"), call("rt_parse_cli_dashdash"), call("xa_init_program"), call("rt_freeze_const_globals"), xaRtEmitSbworkerChkOnto, leaRip(7n, "xa_exports_table"), leaRip(6n, "rt_cstr_xa_cli_main"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_start_nocli"), movRr(7n, 0n), movRi(6n, 0n), movRr(2n, 4n), call("rt_call_clo"), movRr(14n, 0n), jmp("rt_start_stats"), label("rt_start_nocli"), call("rt_validate_cli_flags"), call("rt_parse_cli_flags"), xaRtEmitSbworkerDispOnto, movRrip(0n, "rt_opt_comp_daemon"), cmpRi(0n, 0n), jcc("e", "rt_start_chkrepl"), call("rt_run_comp_daemon"), jmp("rt_start_stats"), label("rt_start_chkrepl"), movRrip(0n, "rt_opt_repl_init"), cmpRi(0n, 0n), jcc("e", "rt_start_call"), call("rt_run_repl"), jmp("rt_start_stats"), label("rt_start_call"), call("rt_run_cli_call"), label("rt_start_stats"), movRrip(0n, "rt_opt_profile"), movRrip(1n, "rt_opt_profjson"), orRr(0n, 1n), cmpRi(0n, 0n), jcc("e", "rt_start_gcst"), call("rt_print_profile"), label("rt_start_gcst"), movRrip(0n, "rt_opt_gcstats"), cmpRi(0n, 0n), jcc("e", "rt_start_exit"), call("rt_print_gc_stats"), label("rt_start_exit"), movRi(7n, 0n), testRi(14n, 7n), jcc("ne", "rt_start_do_exit"), movRr(7n, 14n), sarRi(7n, 3n), label("rt_start_do_exit"), movRi(0n, 231n), syscall(), xaRtEmitEnvTelemetryOnto, xaRtEmitMainStkOnto, xaRtEmitCliHelpersPart1Onto);
}

/** Detect '--sandbox-worker' in argv[1] early before running user program CLI dispatch. */
export function xaRtEmitSbworkerPreOnto(acc: unknown): unknown {
  return xaAsm(acc, movRrip(8n, "rt_cli_argc"), cmpRi(8n, 2n), jcc("l", "rt_start_pre_nosbw"), movRrip(9n, "rt_cli_argv"), movRm(7n, 9n, 8n), cmpRi(7n, 0n), jcc("e", "rt_start_pre_nosbw"), leaRip(6n, "rt_fl_sbworker"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_start_pre_nosbw"), movRi(0n, 1n), movRipr("rt_opt_sbworker", 0n), label("rt_start_pre_nosbw"));
}

/** Jump directly into rt_sandbox_worker_main after program init when launched as an isolated sandbox worker. */
export function xaRtEmitSbworkerChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRrip(0n, "rt_opt_sbworker"), cmpRi(0n, 0n), jcc("e", "rt_start_chkcli"), jmp("rt_sandbox_worker_main"), label("rt_start_chkcli"));
}

/** Recognize '--sandbox-worker' inside rt_parse_cli_flags and set rt_opt_sbworker. */
export function xaRtEmitSbworkerFlagOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_cf_sbworker"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_sbworker"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_skipgc"), movRi(0n, 1n), movRipr("rt_opt_sbworker", 0n), jmp("rt_cf_next"));
}

/** Dispatch to rt_sandbox_worker_main if '--sandbox-worker' was parsed by rt_parse_cli_flags. */
export function xaRtEmitSbworkerDispOnto(acc: unknown): unknown {
  return xaAsm(acc, movRrip(0n, "rt_opt_sbworker"), cmpRi(0n, 0n), jcc("e", "rt_start_chkcd"), jmp("rt_sandbox_worker_main"), label("rt_start_chkcd"));
}

/** Unmap a 32 MiB JIT arena that landed above the 2 GiB RIP-relative window before aborting with JIT OOM. */
export function xaRtEmitJitUnmapOomOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_rc_jit_unmap_oom"), movRr(7n, 0n), movRi(6n, 33554432n), movRi(0n, 11n), syscall(), jmp("rt_rc_jit_oom"));
}

/** Strict decimal parser for --gc-size/--gc-thresh during pre-init prescan (<=4 GiB, ignoring invalid tokens for later validator). */
export function xaRtEmitPsParseOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 0n), movRi(1n, 0n), label("rt_ps_dl"), movzxRx8(2n, 7n, 1n), cmpRi(2n, 0n), jcc("e", "rt_ps_dend"), subRi(2n, 48n), cmpRi(2n, 9n), jcc("a", "rt_ps_next"), addRi(1n, 1n), cmpRi(1n, 18n), jcc("a", "rt_ps_next"), movRi(11n, 10n), imulRr(0n, 11n), addRr(0n, 2n), jmp("rt_ps_dl"), label("rt_ps_dend"), cmpRi(1n, 0n), jcc("e", "rt_ps_next"), movRi(11n, 4294967296n), cmpRr(0n, 11n), jcc("a", "rt_ps_next"));
}

/** Emit rt_cstr_u64, rt_prescan_gc_flag (pre-init heap sizing), and rt_parse_cli_dashdash (capture user args after '--'). */
export function xaRtEmitCliHelpersPart1Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_cstr_u64"), movRi(0n, 0n), movRi(1n, 0n), label("rt_cu_loop"), movzxRx8(2n, 7n, 1n), subRi(2n, 48n), cmpRi(2n, 9n), jcc("a", "rt_cu_done"), movRi(11n, 10n), imulRr(0n, 11n), addRr(0n, 2n), addRi(1n, 1n), jmp("rt_cu_loop"), label("rt_cu_done"), ret(), label("rt_prescan_gc_flag"), movRrip(8n, "rt_cli_argc"), movRrip(9n, "rt_cli_argv"), movRi(10n, 1n), label("rt_ps_loop"), cmpRr(10n, 8n), jcc("ge", "rt_ps_done"), movRx64(7n, 9n, 10n), leaRip(6n, "rt_fl_dashdash"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("ne", "rt_ps_done"), movRx64(7n, 9n, 10n), leaRip(6n, "rt_fl_gcsize"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("ne", "rt_ps_hit"), movRx64(7n, 9n, 10n), leaRip(6n, "rt_fl_gcthresh"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_ps_next"), label("rt_ps_hit"), addRi(10n, 1n), cmpRr(10n, 8n), jcc("ge", "rt_ps_done"), movRx64(7n, 9n, 10n), xaRtEmitPsParseOnto, cmpRi(0n, 65536n), jcc("ae", "rt_ps_set"), movRi(0n, 65536n), label("rt_ps_set"), addRi(0n, 4095n), andRi(0n, -4096n), movRipr("rt_semi_size", 0n), label("rt_ps_next"), addRi(10n, 1n), jmp("rt_ps_loop"), label("rt_ps_done"), ret(), label("rt_parse_cli_dashdash"), xaRtProWith(4n, 16n), movRrip(8n, "rt_cli_argc"), movRrip(9n, "rt_cli_argv"), movRi(10n, 1n), label("rt_dd_find"), cmpRr(10n, 8n), jcc("ge", "rt_dd_done"), movRx64(7n, 9n, 10n), leaRip(6n, "rt_fl_dashdash"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("ne", "rt_dd_build"), addRi(10n, 1n), jmp("rt_dd_find"), label("rt_dd_build"), addRi(10n, 1n), movMr(5n, -48n, 10n), movRr(1n, 8n), subRi(1n, 1n), movMr(5n, -56n, 1n), movRi(0n, 7n), movMr(5n, -40n, 0n), label("rt_dd_bloop"), movRm(1n, 5n, -56n), movRm(2n, 5n, -48n), cmpRr(1n, 2n), jcc("l", "rt_dd_store"), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), call("rt_str_from_cstr"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), movRm(1n, 5n, -56n), subRi(1n, 1n), movMr(5n, -56n, 1n), jmp("rt_dd_bloop"), label("rt_dd_store"), movRm(0n, 5n, -40n), movRipr("rt_user_cli_list", 0n), label("rt_dd_done"), xaRtEpiOnto, xaRtEmitCliFlagsOnto);
}

/** Emit rt_parse_cli_flags handling --call, --arg, and --int-arg. */
export function xaRtEmitCliFlagsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_parse_cli_flags"), xaRtProWith(5n, 16n), movRi(0n, 7n), movMr(5n, -40n, 0n), movRi(1n, 1n), movMr(5n, -56n, 1n), label("rt_cf_loop"), movRm(1n, 5n, -56n), movRrip(8n, "rt_cli_argc"), cmpRr(1n, 8n), jcc("ge", "rt_cf_done"), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_dashdash"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("ne", "rt_cf_done"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_call"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_arg"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_call_cstr", 0n), jmp("rt_cf_next"), label("rt_cf_arg"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_arg"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_intarg"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), call("rt_str_from_cstr"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), jmp("rt_cf_next"), label("rt_cf_intarg"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_intarg"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_args"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), push(7n), call("rt_cstr_len"), pop(7n), movRr(6n, 0n), call("rt_cstr_to_num"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), jmp("rt_cf_next"), xaRtEmitCliFlagsPart2Onto);
}

/** Continue rt_parse_cli_flags handling --args, --file-arg/--file-arg2, --aln-file-arg, and --aln-manifest. */
export function xaRtEmitCliFlagsPart2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_cf_args"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_args"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_filearg"), movRm(1n, 5n, -56n), addRi(1n, 1n), movRrip(8n, "rt_cli_argc"), cmpRr(1n, 8n), jcc("ge", "rt_cfa_bad"), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), call("rt_str_from_cstr"), movRr(7n, 0n), call("rt_parse_lisp_val"), cmpRi(0n, 7n), jcc("e", "rt_cf_next"), movRm(1n, 0n, 15n), cmpRi(1n, 7n), jcc("ne", "rt_cfa_bad"), movRm(0n, 0n, 7n), movMr(5n, -48n, 0n), label("rt_cfa_loop"), movRm(0n, 5n, -48n), cmpRi(0n, 7n), jcc("e", "rt_cf_next"), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_cfa_bad"), movRm(7n, 0n, 7n), movRm(2n, 0n, 15n), movMr(5n, -48n, 2n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), jmp("rt_cfa_loop"), label("rt_cfa_bad"), leaRip(7n, "rt_msg_cli_args"), jmp("rt_fatal"), label("rt_cf_filearg"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_filearg"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("ne", "rt_cf_fado"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_filearg2"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_lisparg"), label("rt_cf_fado"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), call("rt_read_cstr_file"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), jmp("rt_cf_next"), label("rt_cf_lisparg"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_lisparg"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_lispman"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), call("rt_read_cstr_file"), movRr(7n, 0n), call("rt_parse_lisp"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), jmp("rt_cf_next"), label("rt_cf_lispman"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_lispman"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_out"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), call("rt_load_lisp_manifest"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), jmp("rt_cf_next"), xaRtEmitCliFlagsPart3Onto);
}

/** Complete rt_parse_cli_flags handling --out*, --jit-aln, --repl-*, --script-file, --raw, --format-program, --bench, --gc-stats, --profile, and --compile-daemon. */
export function xaRtEmitCliFlagsPart3Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_cf_out"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_out"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_outelf"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_out_cstr", 0n), jmp("rt_cf_next"), label("rt_cf_outelf"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_outelf"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_outelfraw"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_outelf_cstr", 0n), jmp("rt_cf_next"), label("rt_cf_outelfraw"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_outelfraw"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_jitlisp"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_outelfraw_cstr", 0n), jmp("rt_cf_next"), label("rt_cf_jitlisp"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_jitlisp"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_rinit"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_jitlisp_cstr", 0n), jmp("rt_cf_next"), label("rt_cf_rinit"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_rinit"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_rstep"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_repl_init", 0n), jmp("rt_cf_next"), label("rt_cf_rstep"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_rstep"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_rreply"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_repl_step", 0n), jmp("rt_cf_next"), label("rt_cf_rreply"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_rreply"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_tsep"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_repl_reply", 0n), jmp("rt_cf_next"), label("rt_cf_tsep"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_tsep"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_sfile"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_turn_sep", 0n), jmp("rt_cf_next"), label("rt_cf_sfile"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_sfile"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_raw"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(0n, 9n, 1n), movRipr("rt_opt_script_file", 0n), jmp("rt_cf_next"), label("rt_cf_raw"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_raw"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_fmtp"), movRi(0n, 1n), movRipr("rt_opt_raw", 0n), jmp("rt_cf_next"), label("rt_cf_fmtp"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_fmtprog"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_bench"), movRi(0n, 1n), movRipr("rt_opt_fmtprog", 0n), jmp("rt_cf_next"), label("rt_cf_bench"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_bench"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_gcs"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), call("rt_cstr_u64"), movRipr("rt_opt_bench", 0n), jmp("rt_cf_next"), label("rt_cf_gcs"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_gcstats"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_prof"), movRi(0n, 1n), movRipr("rt_opt_gcstats", 0n), jmp("rt_cf_next"), label("rt_cf_prof"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_profile"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_profjson"), movRi(0n, 1n), movRipr("rt_opt_profile", 0n), jmp("rt_cf_next"), label("rt_cf_compd"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_compd"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_sbworker"), movRi(0n, 1n), movRipr("rt_opt_comp_daemon", 0n), jmp("rt_cf_next"), xaRtEmitSbworkerFlagOnto, label("rt_cf_skipgc"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_gcsize"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("ne", "rt_cf_skip1"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_gcthresh"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_next"), label("rt_cf_skip1"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), label("rt_cf_next"), movRm(1n, 5n, -56n), addRi(1n, 1n), movMr(5n, -56n, 1n), jmp("rt_cf_loop"), label("rt_cf_done"), movRm(7n, 5n, -40n), call("rt_b_reverse"), movRipr("rt_cli_call_args", 0n), xaRtEpiOnto, xaRtEmitCliDispatchOnto);
}

/** Emit --profile-json flag, rt_find_export, rt_build_jit_symalist, and rt_run_cli_call (direct or --jit-aln W^X JIT execution with --bench timing). */
export function xaRtEmitCliDispatchOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_cf_profjson"), movRm(1n, 5n, -56n), movRrip(9n, "rt_cli_argv"), movRx64(7n, 9n, 1n), leaRip(6n, "rt_fl_profjson"), call("rt_cstr_eq"), cmpRi(0n, 0n), jcc("e", "rt_cf_compd"), movRi(0n, 1n), movRipr("rt_opt_profile", 0n), movRipr("rt_opt_profjson", 0n), jmp("rt_cf_next"), label("rt_find_export"), movRr(8n, 7n), movRr(9n, 6n), label("rt_fe_loop"), movRm(7n, 8n, 0n), cmpRi(7n, 0n), jcc("e", "rt_fe_miss"), movRr(6n, 9n), push(8n), push(9n), call("rt_cstr_eq"), pop(9n), pop(8n), cmpRi(0n, 0n), jcc("ne", "rt_fe_hit"), addRi(8n, 24n), jmp("rt_fe_loop"), label("rt_fe_hit"), movRm(0n, 8n, 8n), addRi(0n, 4n), ret(), label("rt_fe_miss"), movRi(0n, 0n), ret(), label("rt_build_jit_symalist"), xaRtProWith(5n, 16n), movRi(0n, 7n), movMr(5n, -40n, 0n), movMr(5n, -48n, 0n), leaRip(1n, "rt_jit_symtab"), movMr(5n, -56n, 1n), label("rt_bjs_loop"), movRm(1n, 5n, -56n), movRm(7n, 1n, 0n), cmpRi(7n, 0n), jcc("e", "rt_bjs_done"), call("rt_str_from_cstr"), movMr(5n, -48n, 0n), movRm(1n, 5n, -56n), movRm(6n, 1n, 8n), shlRi(6n, 3n), addRi(1n, 16n), movMr(5n, -56n, 1n), movRm(7n, 5n, -48n), call("rt_b_cons"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), jmp("rt_bjs_loop"), label("rt_bjs_done"), movRm(0n, 5n, -40n), xaRtEpiOnto, label("rt_run_cli_call"), movRrip(0n, "rt_opt_call_cstr"), cmpRi(0n, 0n), jcc("ne", "rt_rc_go"), ret(), label("rt_rc_go"), xaRtProWith(9n, 64n), movRi(0n, 0n), movMr(5n, -104n, 0n), movRrip(0n, "rt_opt_jitlisp_cstr"), cmpRi(0n, 0n), jcc("ne", "rt_rc_jit_setup"), leaRip(7n, "xa_exports_table"), movRrip(6n, "rt_opt_call_cstr"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rc_notfound"), movMr(5n, -40n, 0n), jmp("rt_rc_run_clo"), label("rt_rc_notfound"), leaRip(7n, "rt_msg_bad_call"), jmp("rt_fatal"), xaRtEmitJitUnmapOomOnto, label("rt_rc_jit_oom"), leaRip(7n, "rt_msg_jit_oom"), jmp("rt_fatal"), label("rt_rc_jit_setup"), movRrip(7n, "rt_opt_jitlisp_cstr"), call("rt_read_cstr_file"), movRr(7n, 0n), call("rt_parse_lisp"), movMr(5n, -64n, 0n), label("rt_rc_jit_mmap"), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 33554432n), movRi(2n, 3n), movRi(10n, 98n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_rc_jit_oom"), movRi(1n, 2147483648n), cmpRr(0n, 1n), jcc("ae", "rt_rc_jit_unmap_oom"), movMr(5n, -104n, 0n), call("rt_build_jit_symalist"), movMr(5n, -72n, 0n), movRm(7n, 5n, -104n), shlRi(7n, 3n), movRi(6n, 7n), call("rt_b_cons"), movMr(5n, -80n, 0n), movRm(7n, 5n, -72n), movRm(6n, 5n, -80n), call("rt_b_cons"), movMr(5n, -80n, 0n), movRm(7n, 5n, -64n), movRm(6n, 5n, -80n), call("rt_b_cons"), movMr(5n, -80n, 0n), leaRip(7n, "xa_exports_table"), leaRip(6n, "rt_name_jit_comp"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rc_notfound"), movRr(7n, 0n), movRm(6n, 5n, -80n), call("rt_apply_list"), movMr(5n, -80n, 0n), movRr(11n, 0n), movRm(0n, 11n, 7n), sarRi(0n, 3n), cmpRi(0n, 33554408n), jcc("a", "rt_rc_jit_oom"), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), movMr(5n, -128n, 0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), movMr(5n, -120n, 0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), movMr(5n, -112n, 0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), push(0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), push(0n), movRm(11n, 11n, 15n), movRm(6n, 11n, 7n), movRm(7n, 5n, -104n), xaRtEmitUnpackJit32Onto, movRi(0n, 10n), movRm(7n, 5n, -104n), movRm(6n, 5n, -128n), movRi(2n, 5n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_rc_jit_oom"), pop(1n), pop(0n), movGsr(280n, 0n), movGsr(288n, 1n), movRm(0n, 5n, -112n), movGsr(296n, 0n), movRm(11n, 5n, -120n), movGsr(304n, 11n), callR(11n), movRm(7n, 5n, -112n), movRrip(6n, "rt_opt_call_cstr"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rc_notfound"), movMr(5n, -40n, 0n), label("rt_rc_run_clo"), movRrip(1n, "rt_opt_bench"), cmpRi(1n, 0n), jcc("g", "rt_rc_havei"), movRi(1n, 1n), label("rt_rc_havei"), movMr(5n, -88n, 1n), movMr(5n, -96n, 1n), movRrip(0n, "rt_opt_bench"), cmpRi(0n, 0n), jcc("le", "rt_rc_bloop"), movRi(0n, 228n), movRi(7n, 1n), leaRip(6n, "xa_bss_base"), addRi(6n, 35584n), syscall(), label("rt_rc_bloop"), movRm(7n, 5n, -40n), movRrip(6n, "rt_cli_call_args"), call("rt_apply_list"), movMr(5n, -48n, 0n), movRm(1n, 5n, -96n), subRi(1n, 1n), movMr(5n, -96n, 1n), cmpRi(1n, 0n), jcc("g", "rt_rc_bloop"), movRrip(0n, "rt_opt_bench"), cmpRi(0n, 0n), jcc("le", "rt_rc_output"), movRi(0n, 228n), movRi(7n, 1n), leaRip(6n, "xa_bss_base"), addRi(6n, 35600n), syscall(), leaRip(8n, "xa_bss_base"), addRi(8n, 35584n), movRm(0n, 8n, 16n), movRm(1n, 8n, 0n), subRr(0n, 1n), movRi(2n, 1000000000n), imulRr(0n, 2n), movRm(1n, 8n, 24n), addRr(0n, 1n), movRm(1n, 8n, 8n), subRr(0n, 1n), movRm(1n, 5n, -88n), movRi(2n, 1000n), imulRr(1n, 2n), movRi(2n, 0n), divR(1n), movRi(1n, 1000n), movRi(2n, 0n), divR(1n), push(2n), push(0n), movRi(7n, 2n), leaRip(6n, "rt_msg_bench_pfx"), call("rt_write_cstr"), pop(6n), movRi(7n, 2n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_dot"), call("rt_write_cstr"), pop(6n), movRi(7n, 2n), movRi(2n, 3n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), xaRtEmitCliOutputOnto);
}

/** Emit rt_run_cli_call output formatting (ELF raw/hex, program format, raw string, or S-exp to stdout/--out), JIT unmap, and rt_print_gc_stats. */
export function xaRtEmitCliOutputOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_rc_output"), movRrip(7n, "rt_opt_outelfraw_cstr"), cmpRi(7n, 0n), jcc("e", "rt_rc_chkhex"), movRm(6n, 5n, -48n), call("rt_write_elf_raw"), jmp("rt_rc_exit"), label("rt_rc_chkhex"), movRrip(7n, "rt_opt_outelf_cstr"), cmpRi(7n, 0n), jcc("e", "rt_rc_fmt"), movRm(6n, 5n, -48n), call("rt_write_elf_hex"), jmp("rt_rc_exit"), label("rt_rc_fmt"), movRrip(0n, "rt_opt_fmtprog"), cmpRi(0n, 0n), jcc("e", "rt_rc_chkraw"), movRm(7n, 5n, -48n), call("xfn___xa_format_program"), movMr(5n, -56n, 0n), jmp("rt_rc_emit_raw"), label("rt_rc_chkraw"), movRrip(0n, "rt_opt_raw"), cmpRi(0n, 0n), jcc("e", "rt_rc_sexp"), movRm(0n, 5n, -48n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 2n), jcc("ne", "rt_rc_sexp"), movMr(5n, -56n, 0n), jmp("rt_rc_emit_raw"), label("rt_rc_sexp"), movRm(7n, 5n, -48n), call("rt_b_format_sexp"), movMr(5n, -56n, 0n), movRrip(7n, "rt_opt_out_cstr"), cmpRi(7n, 0n), jcc("ne", "rt_rc_wfile"), movRm(8n, 5n, -56n), movRm(2n, 8n, 6n), leaRm(6n, 8n, 14n), movRi(7n, 1n), call("rt_write_all"), movRi(7n, 1n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), jmp("rt_rc_exit"), label("rt_rc_emit_raw"), movRrip(7n, "rt_opt_out_cstr"), cmpRi(7n, 0n), jcc("ne", "rt_rc_wfile"), movRm(8n, 5n, -56n), movRm(2n, 8n, 6n), leaRm(6n, 8n, 14n), movRi(7n, 1n), call("rt_write_all"), jmp("rt_rc_exit"), label("rt_rc_wfile"), movRm(8n, 5n, -56n), movRm(2n, 8n, 6n), leaRm(6n, 8n, 14n), movRi(1n, 420n), call("rt_write_cstr_file"), label("rt_rc_exit"), movRm(7n, 5n, -104n), cmpRi(7n, 0n), jcc("e", "rt_rc_done_epi"), movRi(0n, 0n), movGsr(280n, 0n), movGsr(288n, 0n), movGsr(296n, 0n), movGsr(304n, 0n), movRi(0n, 11n), movRi(6n, 33554432n), syscall(), label("rt_rc_done_epi"), xaRtEpiOnto, label("rt_print_gc_stats"), push(5n), movRr(5n, 4n), movRi(7n, 2n), leaRip(6n, "rt_msg_gc_pfx"), call("rt_write_cstr"), movRi(7n, 2n), movRgs(6n, 144n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_gc_peak"), call("rt_write_cstr"), movRi(7n, 2n), movRgs(6n, 192n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_gc_alloc"), call("rt_write_cstr"), movRi(7n, 2n), movRgs(6n, 176n), movRr(0n, 12n), movRgs(1n, 16n), subRr(0n, 1n), addRr(6n, 0n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_gc_minor"), call("rt_write_cstr"), movRi(7n, 2n), movRgs(6n, 152n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_gc_major"), call("rt_write_cstr"), movRi(7n, 2n), movRgs(6n, 160n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_gc_wswept"), call("rt_write_cstr"), movRi(7n, 2n), movRgs(6n, 168n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), pop(5n), ret());
}

/** Emit rt_load_lisp_manifest: read newline-delimited file paths (skipping blanks and '#' comments), parse each, and concatenate forms. */
export function xaRtEmitManifestReplPart1Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_load_lisp_manifest"), xaRtProWith(7n, 32n), call("rt_read_cstr_file"), movMr(5n, -40n, 0n), movRm(1n, 0n, 6n), movMr(5n, -80n, 1n), movRi(0n, 0n), movMr(5n, -72n, 0n), label("rt_lm_loop"), movRm(1n, 5n, -72n), movRm(2n, 5n, -80n), cmpRr(1n, 2n), jcc("ae", "rt_lm_done"), movMr(5n, -88n, 1n), movRm(8n, 5n, -40n), leaRm(8n, 8n, 14n), label("rt_lm_scan"), cmpRr(1n, 2n), jcc("ae", "rt_lm_eol"), movzxRx8(0n, 8n, 1n), cmpRi(0n, 10n), jcc("e", "rt_lm_eol"), addRi(1n, 1n), jmp("rt_lm_scan"), label("rt_lm_eol"), movMr(5n, -96n, 1n), cmpRr(1n, 2n), jcc("ae", "rt_lm_stpos"), addRi(1n, 1n), label("rt_lm_stpos"), movMr(5n, -72n, 1n), movRm(9n, 5n, -88n), movRm(10n, 5n, -96n), label("rt_lm_tl"), cmpRr(9n, 10n), jcc("ae", "rt_lm_loop"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 32n), jcc("e", "rt_lm_tli"), cmpRi(0n, 9n), jcc("e", "rt_lm_tli"), cmpRi(0n, 13n), jcc("ne", "rt_lm_tr"), label("rt_lm_tli"), addRi(9n, 1n), jmp("rt_lm_tl"), label("rt_lm_tr"), cmpRr(10n, 9n), jcc("be", "rt_lm_loop"), movRr(11n, 10n), subRi(11n, 1n), movzxRx8(0n, 8n, 11n), cmpRi(0n, 32n), jcc("e", "rt_lm_trd"), cmpRi(0n, 9n), jcc("e", "rt_lm_trd"), cmpRi(0n, 13n), jcc("ne", "rt_lm_chk"), label("rt_lm_trd"), subRi(10n, 1n), jmp("rt_lm_tr"), label("rt_lm_chk"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 35n), jcc("e", "rt_lm_loop"), movRm(7n, 5n, -40n), movRr(6n, 9n), shlRi(6n, 3n), movRr(2n, 10n), shlRi(2n, 3n), call("rt_b_substring"), movMr(5n, -64n, 0n), movRr(7n, 0n), call("rt_b_read_file"), movRr(7n, 0n), call("rt_parse_lisp"), movMr(5n, -56n, 0n), label("rt_lm_floop"), movRm(0n, 5n, -56n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_lm_loop"), movRm(7n, 0n, 7n), movRm(2n, 0n, 15n), movMr(5n, -56n, 2n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), jmp("rt_lm_floop"), label("rt_lm_done"), movRm(7n, 5n, -48n), call("rt_b_reverse"), xaRtEpiOnto, xaRtEmitManifestReplPart2Onto);
}

/** Emit rt_run_repl setup, init-closure invocation, 64 KiB/1 MiB buffer mmaps, and single-line or --turn-sep multi-line reading. */
export function xaRtEmitManifestReplPart2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_run_repl"), xaRtProWith(9n, 96n), leaRip(7n, "xa_exports_table"), movRrip(6n, "rt_opt_repl_init"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rp_badfn"), movMr(5n, -80n, 0n), leaRip(7n, "xa_exports_table"), movRrip(6n, "rt_opt_repl_step"), cmpRi(6n, 0n), jcc("e", "rt_rp_badfn"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rp_badfn"), movMr(5n, -48n, 0n), movRrip(6n, "rt_opt_repl_reply"), cmpRi(6n, 0n), jcc("e", "rt_rp_doinit"), leaRip(7n, "xa_exports_table"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rp_badfn"), movMr(5n, -56n, 0n), label("rt_rp_doinit"), movRm(7n, 5n, -80n), movRi(6n, 7n), call("rt_apply_list"), movMr(5n, -40n, 0n), movRi(0n, 0n), movMr(5n, -88n, 0n), movMr(5n, -96n, 0n), movMr(5n, -128n, 0n), movMr(5n, -144n, 0n), movMr(5n, -152n, 0n), movRrip(7n, "rt_opt_script_file"), cmpRi(7n, 0n), jcc("e", "rt_rp_mmaps"), movRi(0n, 2n), movRi(6n, 0n), movRi(2n, 0n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_io_err"), movMr(5n, -88n, 0n), label("rt_rp_mmaps"), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 65536n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), movMr(5n, -104n, 0n), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 1048576n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), movMr(5n, -112n, 0n), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 65536n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), movMr(5n, -136n, 0n), label("rt_rp_turn"), movRi(0n, 0n), movMr(5n, -120n, 0n), movRrip(0n, "rt_opt_turn_sep"), cmpRi(0n, 0n), jcc("e", "rt_rp_single"), label("rt_rp_seploop"), call("rt_repl_readline"), cmpRi(0n, 0n), jcc("ge", "rt_rp_chksep"), movRi(1n, 1n), movMr(5n, -128n, 1n), movRm(1n, 5n, -120n), cmpRi(1n, 0n), jcc("e", "rt_rp_cleanup"), jmp("rt_rp_proc"), label("rt_rp_chksep"), push(0n), movRm(7n, 5n, -104n), movRrip(6n, "rt_opt_turn_sep"), call("rt_cstr_eq"), pop(1n), cmpRi(0n, 0n), jcc("ne", "rt_rp_proc"), movRm(8n, 5n, -120n), movRm(7n, 5n, -112n), addRr(7n, 8n), cmpRi(8n, 0n), jcc("e", "rt_rp_cp"), cmpRi(8n, 1048570n), jcc("ae", "rt_rp_seploop"), movRi(2n, 10n), movMr8(7n, 0n, 2n), addRi(7n, 1n), addRi(8n, 1n), label("rt_rp_cp"), movRr(2n, 8n), addRr(2n, 1n), cmpRi(2n, 1048570n), jcc("ae", "rt_rp_seploop"), movRm(6n, 5n, -104n), repMovsb(), movMr(5n, -120n, 2n), jmp("rt_rp_seploop"), label("rt_rp_single"), call("rt_repl_readline"), cmpRi(0n, 0n), jcc("l", "rt_rp_cleanup"), movMr(5n, -120n, 0n), movRr(1n, 0n), movRm(7n, 5n, -112n), movRm(6n, 5n, -104n), repMovsb(), xaRtEmitManifestReplPart3Onto);
}

/** Emit REPL whitespace trimming, quit/exit commands, step/reply dispatch, framed or raw turn emission, cleanup, and buffered rt_repl_getc/readline. */
export function xaRtEmitManifestReplPart3Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_rp_proc"), movRm(8n, 5n, -112n), movRi(9n, 0n), movRm(10n, 5n, -120n), label("rt_rp_tl"), cmpRr(9n, 10n), jcc("ae", "rt_rp_empty"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 32n), jcc("e", "rt_rp_tli"), cmpRi(0n, 9n), jcc("e", "rt_rp_tli"), cmpRi(0n, 10n), jcc("e", "rt_rp_tli"), cmpRi(0n, 13n), jcc("ne", "rt_rp_tr"), label("rt_rp_tli"), addRi(9n, 1n), jmp("rt_rp_tl"), label("rt_rp_tr"), cmpRr(10n, 9n), jcc("be", "rt_rp_empty"), movRr(11n, 10n), subRi(11n, 1n), movzxRx8(0n, 8n, 11n), cmpRi(0n, 32n), jcc("e", "rt_rp_trd"), cmpRi(0n, 9n), jcc("e", "rt_rp_trd"), cmpRi(0n, 10n), jcc("e", "rt_rp_trd"), cmpRi(0n, 13n), jcc("ne", "rt_rp_nonempty"), label("rt_rp_trd"), subRi(10n, 1n), jmp("rt_rp_tr"), label("rt_rp_empty"), movRm(0n, 5n, -128n), cmpRi(0n, 0n), jcc("ne", "rt_rp_cleanup"), jmp("rt_rp_turn"), label("rt_rp_nonempty"), subRr(10n, 9n), movMr(5n, -160n, 9n), movMr(5n, -168n, 10n), movRrip(0n, "rt_opt_turn_sep"), cmpRi(0n, 0n), jcc("ne", "rt_rp_chkquit"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 35n), jcc("e", "rt_rp_turn"), label("rt_rp_chkquit"), cmpRi(10n, 4n), jcc("ne", "rt_rp_exec"), addRr(8n, 9n), movzxRm8(0n, 8n, 0n), orRi(0n, 32n), movzxRm8(1n, 8n, 1n), orRi(1n, 32n), movzxRm8(2n, 8n, 2n), orRi(2n, 32n), movzxRm8(11n, 8n, 3n), orRi(11n, 32n), cmpRi(2n, 105n), jcc("ne", "rt_rp_exec"), cmpRi(11n, 116n), jcc("ne", "rt_rp_exec"), cmpRi(0n, 113n), jcc("ne", "rt_rp_chkexit"), cmpRi(1n, 117n), jcc("e", "rt_rp_cleanup"), label("rt_rp_chkexit"), cmpRi(0n, 101n), jcc("ne", "rt_rp_exec"), cmpRi(1n, 120n), jcc("e", "rt_rp_cleanup"), label("rt_rp_exec"), movRm(7n, 5n, -112n), movRm(9n, 5n, -160n), addRr(7n, 9n), movRm(6n, 5n, -168n), call("rt_str_from_buf"), movMr(5n, -64n, 0n), movRm(7n, 5n, -40n), movRi(6n, 7n), call("rt_b_cons"), movMr(5n, -80n, 0n), movRm(7n, 5n, -64n), movRm(6n, 5n, -80n), call("rt_b_cons"), movMr(5n, -80n, 0n), movRm(7n, 5n, -48n), movRr(6n, 0n), call("rt_apply_list"), movMr(5n, -40n, 0n), movRm(7n, 5n, -56n), cmpRi(7n, 7n), jcc("e", "rt_rp_noreply"), movRm(7n, 5n, -40n), movRi(6n, 7n), call("rt_b_cons"), movMr(5n, -80n, 0n), movRm(7n, 5n, -56n), movRr(6n, 0n), call("rt_apply_list"), movMr(5n, -72n, 0n), jmp("rt_rp_fmt"), label("rt_rp_noreply"), movRm(0n, 5n, -40n), movMr(5n, -72n, 0n), label("rt_rp_fmt"), movRm(0n, 5n, -72n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 2n), jcc("e", "rt_rp_emit"), movRr(7n, 0n), call("rt_b_format_sexp"), movMr(5n, -72n, 0n), label("rt_rp_emit"), movRm(0n, 5n, -96n), addRi(0n, 1n), movMr(5n, -96n, 0n), movRrip(1n, "rt_opt_raw"), cmpRi(1n, 0n), jcc("ne", "rt_rp_emit_raw"), movRi(7n, 1n), leaRip(6n, "rt_msg_turn_h1"), call("rt_write_cstr"), movRi(7n, 1n), movRm(6n, 5n, -96n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 1n), leaRip(6n, "rt_msg_turn_h2"), call("rt_write_cstr"), movRm(8n, 5n, -72n), movRm(2n, 8n, 6n), leaRm(6n, 8n, 14n), movRi(7n, 1n), call("rt_write_all"), movRi(7n, 1n), leaRip(6n, "rt_msg_turn_e1"), call("rt_write_cstr"), movRi(7n, 1n), movRm(6n, 5n, -96n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 1n), leaRip(6n, "rt_msg_turn_h2"), call("rt_write_cstr"), jmp("rt_rp_after"), label("rt_rp_emit_raw"), movRm(8n, 5n, -72n), movRm(2n, 8n, 6n), leaRm(6n, 8n, 14n), movRi(7n, 1n), call("rt_write_all"), movRi(7n, 1n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), label("rt_rp_after"), movRm(0n, 5n, -128n), cmpRi(0n, 0n), jcc("e", "rt_rp_turn"), label("rt_rp_cleanup"), movRi(0n, 11n), movRm(7n, 5n, -104n), movRi(6n, 65536n), syscall(), movRi(0n, 11n), movRm(7n, 5n, -112n), movRi(6n, 1048576n), syscall(), movRi(0n, 11n), movRm(7n, 5n, -136n), movRi(6n, 65536n), syscall(), movRm(7n, 5n, -88n), cmpRi(7n, 0n), jcc("e", "rt_rp_exit"), movRi(0n, 3n), syscall(), label("rt_rp_exit"), xaRtEpiOnto, label("rt_rp_badfn"), leaRip(7n, "rt_msg_bad_call"), jmp("rt_fatal"), label("rt_repl_getc"), movRm(1n, 5n, -144n), movRm(2n, 5n, -152n), cmpRr(1n, 2n), jcc("b", "rt_rgc_have"), movRm(7n, 5n, -88n), movRm(6n, 5n, -136n), movRi(2n, 65536n), movRi(0n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_rgc_eof"), movMr(5n, -152n, 0n), movRi(1n, 0n), movMr(5n, -144n, 1n), label("rt_rgc_have"), movRm(6n, 5n, -136n), movzxRx8(0n, 6n, 1n), addRi(1n, 1n), movMr(5n, -144n, 1n), ret(), label("rt_rgc_eof"), movRi(0n, -1n), ret(), label("rt_repl_readline"), movRm(8n, 5n, -104n), movRi(9n, 0n), movRi(10n, 0n), label("rt_rrl_loop"), call("rt_repl_getc"), cmpRi(0n, 0n), jcc("l", "rt_rrl_eof"), movRi(10n, 1n), cmpRi(0n, 10n), jcc("e", "rt_rrl_end"), cmpRi(9n, 65534n), jcc("ae", "rt_rrl_loop"), movXr8(8n, 9n, 0n), addRi(9n, 1n), jmp("rt_rrl_loop"), label("rt_rrl_eof"), cmpRi(10n, 0n), jcc("ne", "rt_rrl_end"), movRi(0n, -1n), ret(), label("rt_rrl_end"), cmpRi(9n, 0n), jcc("le", "rt_rrl_nul"), movRr(1n, 9n), subRi(1n, 1n), movzxRx8(2n, 8n, 1n), cmpRi(2n, 13n), jcc("ne", "rt_rrl_nul"), movRr(9n, 1n), label("rt_rrl_nul"), movRi(2n, 0n), movXr8(8n, 9n, 2n), movRr(0n, 9n), ret());
}

/** Unpack compiled JIT chunks into a 32 MiB arena and fail via rt_rc_jit_oom on unpack error. */
export function xaRtEmitUnpackJit32Onto(acc: unknown): unknown {
  return xaAsm(acc, movRr(2n, 7n), addRi(2n, 33554432n), call("rt_unpack_chunks"), cmpRi(0n, 0n), jcc("ne", "rt_rc_jit_oom"));
}

/**
 * |name| symbol literal (token start only): same escapes as a string literal, ended by an unescaped bar;
 * the unescaped bytes are interned exactly like (sym "name").
 */
export function xaRtPlBarDisp(acc: unknown): unknown {
  const buf = xaOp2("cmp-ri", 0n, 124n, acc);
  return xaOp2("jcc", "e", "rt_pl_bar", buf);
}

/** Scan a |...| escaped symbol token in rt_parse_lisp until the closing unescaped '|', flagging any backslash escapes. */
export function xaRtEmitPlBarOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pl_bar"), addRi(9n, 1n), movMr(5n, -160n, 9n), movRi(11n, 0n), label("rt_pl_bsloop"), cmpRr(9n, 10n), jcc("ae", "rt_pl_err_ubar"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 124n), jcc("e", "rt_pl_bsend"), cmpRi(0n, 92n), jcc("ne", "rt_pl_bsinc"), movRi(11n, 1n), addRi(9n, 2n), jmp("rt_pl_bsloop"), label("rt_pl_bsinc"), addRi(9n, 1n), jmp("rt_pl_bsloop"), xaRtEmitPlBar2Onto);
}

/** Fast-path slice an unescaped |...| symbol token via substring before interning. */
export function xaRtEmitPlBar2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pl_bsend"), movRr(2n, 9n), addRi(9n, 1n), movMr(5n, -152n, 9n), cmpRi(11n, 0n), jcc("ne", "rt_pl_bsunesc"), movRm(7n, 5n, -40n), movRm(6n, 5n, -160n), shlRi(6n, 3n), shlRi(2n, 3n), call("rt_b_substring"), jmp("rt_pl_bsfin"), xaRtEmitPlBar3Onto);
}

/** Allocate a string buffer for unescaping a |...| symbol token containing backslash sequences. */
export function xaRtEmitPlBar3Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pl_bsunesc"), movRm(7n, 5n, -152n), subRi(7n, 1n), movRm(6n, 5n, -160n), subRr(7n, 6n), addRi(7n, 24n), andRi(7n, -8n), call("rt_alloc"), movRm(10n, 5n, -152n), subRi(10n, 1n), movRm(9n, 5n, -160n), movRr(2n, 10n), subRr(2n, 9n), addRi(2n, 24n), andRi(2n, -8n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(8n, 5n, -40n), leaRm(8n, 8n, 14n), leaRm(7n, 0n, 16n), movRi(1n, 0n), xaRtEmitPlBar4Onto);
}

/** Decode \n/\t/\r/escaped bytes inside |...| symbol tokens, NUL-terminate, intern via string->symbol, and attach. */
export function xaRtEmitPlBar4Onto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaOp1("label", "rt_pl_bsul", __th_1);
  const __th_3 = xaOp2("cmp-rr", 9n, 10n, __th_2);
  const __th_4 = xaOp2("jcc", "ae", "rt_pl_bsud", __th_3);
  const __th_5 = xaOp3("movzx-rx8", 2n, 8n, 9n, __th_4);
  const __th_6 = xaOp2("add-ri", 9n, 1n, __th_5);
  const __th_7 = xaOp2("cmp-ri", 2n, 92n, __th_6);
  const __th_8 = xaOp2("jcc", "ne", "rt_pl_bsust", __th_7);
  const __th_9 = xaOp3("movzx-rx8", 2n, 8n, 9n, __th_8);
  const __th_10 = xaOp2("add-ri", 9n, 1n, __th_9);
  const __th_11 = xaOp2("cmp-ri", 2n, 110n, __th_10);
  const __th_12 = xaOp2("jcc", "ne", "rt_pl_bsu1", __th_11);
  const __th_13 = xaOp2("mov-ri", 2n, 10n, __th_12);
  const __th_14 = xaOp1("jmp", "rt_pl_bsust", __th_13);
  const __th_15 = xaOp1("label", "rt_pl_bsu1", __th_14);
  const __th_16 = xaOp2("cmp-ri", 2n, 116n, __th_15);
  const __th_17 = xaOp2("jcc", "ne", "rt_pl_bsu2", __th_16);
  const __th_18 = xaOp2("mov-ri", 2n, 9n, __th_17);
  const __th_19 = xaOp1("jmp", "rt_pl_bsust", __th_18);
  const __th_20 = xaOp1("label", "rt_pl_bsu2", __th_19);
  const __th_21 = xaOp2("cmp-ri", 2n, 114n, __th_20);
  const __th_22 = xaOp2("jcc", "ne", "rt_pl_bsust", __th_21);
  const __th_23 = xaOp2("mov-ri", 2n, 13n, __th_22);
  const __th_24 = xaOp1("label", "rt_pl_bsust", __th_23);
  const __th_25 = xaOp3("mov-xr8", 7n, 1n, 2n, __th_24);
  const __th_26 = xaOp2("add-ri", 1n, 1n, __th_25);
  const __th_27 = xaOp1("jmp", "rt_pl_bsul", __th_26);
  const __th_28 = xaOp1("label", "rt_pl_bsud", __th_27);
  const __th_29 = xaOp3("mov-mr", 0n, 8n, 1n, __th_28);
  const __th_30 = xaOp2("mov-ri", 2n, 0n, __th_29);
  const __th_31 = xaOp3("mov-xr8", 7n, 1n, 2n, __th_30);
  const __th_32 = xaOp2("add-ri", 0n, 2n, __th_31);
  const __th_33 = xaOp3("mov-mr", 5n, -88n, 0n, __th_32);
  const __th_34 = xaOp1("label", "rt_pl_bsfin", __th_33);
  const __th_35 = xaOp2("mov-rr", 7n, 0n, __th_34);
  const __th_36 = xaOp1("call", "rt_b_string_to_symbol", __th_35);
  const __th_37 = xaOp3("mov-mr", 5n, -88n, 0n, __th_36);
  return xaOp1("jmp", "rt_pl_attach", __th_37);
}

/** Define rt_parse_lisp_core entry validating that input source is a tag-2 string. */
export function xaRtEmitPlArgchkOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_parse_lisp_core"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"));
}

/** Run generational write-barrier check (rt_vec_rem_chk) on a freshly constructed literal vector in rt_parse_lisp_val. */
export function xaRtEmitPlVremOnto(acc: unknown): unknown {
  const buf = xaAsm(acc, movRr(7n, 0n));
  return xaAsm(buf, call("rt_vec_rem_chk"));
}

/** Emit rt_parse_lisp / rt_parse_lisp_val: iterative stack-machine S-expression reader handling whitespace, comments, quotes, lists, and #( vectors. */
export function xaRtEmitFastParserPart1Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_parse_lisp"), movRi(6n, 0n), jmp("rt_parse_lisp_core"), label("rt_parse_lisp_val"), movRi(6n, 1n), xaRtEmitPlArgchkOnto, xaRtProWith(15n, 48n), movMr(5n, -40n, 7n), movMr(5n, -136n, 6n), movRm(0n, 7n, 6n), movMr(5n, -144n, 0n), movRi(0n, 0n), movMr(5n, -152n, 0n), movMr(5n, -168n, 0n), leaRip(7n, "rt_sym_quote_cstr"), movRi(6n, 5n), call("rt_intern_buf"), movMr(5n, -64n, 0n), leaRip(7n, "rt_sym_dot_cstr"), movRi(6n, 1n), call("rt_intern_buf"), movMr(5n, -72n, 0n), leaRip(7n, "rt_sym_veclit_cstr"), movRi(6n, 12n), call("rt_intern_buf"), movMr(5n, -80n, 0n), leaRip(7n, "rt_sym_qq_cstr"), movRi(6n, 10n), call("rt_intern_buf"), movMr(5n, -104n, 0n), leaRip(7n, "rt_sym_unq_cstr"), movRi(6n, 7n), call("rt_intern_buf"), movMr(5n, -112n, 0n), leaRip(7n, "rt_sym_unqs_cstr"), movRi(6n, 16n), call("rt_intern_buf"), movMr(5n, -120n, 0n), movRm(8n, 5n, -40n), leaRm(8n, 8n, 14n), movRm(10n, 5n, -144n), cmpRi(10n, 2n), jcc("b", "rt_pl_loop"), movzxRm8(0n, 8n, 0n), cmpRi(0n, 35n), jcc("ne", "rt_pl_loop"), movzxRm8(0n, 8n, 1n), cmpRi(0n, 33n), jcc("ne", "rt_pl_loop"), movRi(9n, 2n), label("rt_pl_shebang"), cmpRr(9n, 10n), jcc("ae", "rt_pl_shebang_done"), movzxRx8(0n, 8n, 9n), addRi(9n, 1n), cmpRi(0n, 10n), jcc("ne", "rt_pl_shebang"), label("rt_pl_shebang_done"), movMr(5n, -152n, 9n), label("rt_pl_loop"), call("rt_sandbox_tick"), movRm(8n, 5n, -40n), leaRm(8n, 8n, 14n), movRm(9n, 5n, -152n), movRm(10n, 5n, -144n), label("rt_pl_ws"), cmpRr(9n, 10n), jcc("ae", "rt_pl_eof"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 32n), jcc("e", "rt_pl_ws_inc"), cmpRi(0n, 9n), jcc("e", "rt_pl_ws_inc"), cmpRi(0n, 10n), jcc("e", "rt_pl_ws_inc"), cmpRi(0n, 13n), jcc("e", "rt_pl_ws_inc"), cmpRi(0n, 59n), jcc("e", "rt_pl_cmt"), cmpRi(0n, 39n), jcc("e", "rt_pl_quote"), cmpRi(0n, 96n), jcc("e", "rt_pl_qq"), cmpRi(0n, 44n), jcc("e", "rt_pl_unq"), cmpRi(0n, 40n), jcc("e", "rt_pl_lparen"), cmpRi(0n, 41n), jcc("e", "rt_pl_rparen"), cmpRi(0n, 34n), jcc("e", "rt_pl_dquote"), xaRtPlBarDisp, cmpRi(0n, 35n), jcc("ne", "rt_pl_atom_go"), movRr(11n, 9n), addRi(11n, 1n), cmpRr(11n, 10n), jcc("ae", "rt_pl_atom_go"), movzxRx8(2n, 8n, 11n), cmpRi(2n, 40n), jcc("ne", "rt_pl_atom_go"), addRi(9n, 2n), movMr(5n, -152n, 9n), movRi(11n, 2n), jmp("rt_pl_open"), label("rt_pl_ws_inc"), addRi(9n, 1n), jmp("rt_pl_ws"), label("rt_pl_cmt"), addRi(9n, 1n), cmpRr(9n, 10n), jcc("ae", "rt_pl_eof"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 10n), jcc("ne", "rt_pl_cmt"), addRi(9n, 1n), jmp("rt_pl_ws"), label("rt_pl_quote"), addRi(9n, 1n), movMr(5n, -152n, 9n), movRm(7n, 5n, -64n), jmp("rt_pl_push_pfx"), label("rt_pl_qq"), addRi(9n, 1n), movMr(5n, -152n, 9n), movRm(7n, 5n, -104n), jmp("rt_pl_push_pfx"), label("rt_pl_unq"), addRi(9n, 1n), cmpRr(9n, 10n), jcc("ae", "rt_pl_unq_plain"), movzxRx8(2n, 8n, 9n), cmpRi(2n, 64n), jcc("ne", "rt_pl_unq_plain"), addRi(9n, 1n), movMr(5n, -152n, 9n), movRm(7n, 5n, -120n), jmp("rt_pl_push_pfx"), label("rt_pl_unq_plain"), movMr(5n, -152n, 9n), movRm(7n, 5n, -112n), label("rt_pl_push_pfx"), movRm(6n, 5n, -128n), call("rt_b_cons"), movMr(5n, -128n, 0n), jmp("rt_pl_loop"), label("rt_pl_lparen"), addRi(9n, 1n), movMr(5n, -152n, 9n), movRi(11n, 1n), label("rt_pl_open"), movMr(5n, -160n, 11n), movRm(7n, 5n, -168n), shlRi(7n, 3n), movRm(6n, 5n, -128n), call("rt_b_cons"), movRr(6n, 0n), movRm(7n, 5n, -56n), call("rt_b_cons"), movRr(7n, 0n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), movRi(0n, 7n), movMr(5n, -56n, 0n), movMr(5n, -128n, 0n), movRm(11n, 5n, -160n), movMr(5n, -168n, 11n), jmp("rt_pl_loop"), xaRtEmitFastParserPart2Onto);
}

/** Emit closing ')' (dotted pairs, vector literals), string literals with unescaping, atoms (t, nil, fixnum/BigInt, symbols), and quote-prefix attachment. */
export function xaRtEmitFastParserPart2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pl_rparen"), addRi(9n, 1n), movMr(5n, -152n, 9n), movRm(0n, 5n, -48n), cmpRi(0n, 7n), jcc("e", "rt_pl_err_unexp"), movRm(0n, 5n, -128n), cmpRi(0n, 7n), jcc("ne", "rt_pl_err_dang"), movRm(0n, 5n, -168n), andRi(0n, 3n), cmpRi(0n, 2n), jcc("e", "rt_pl_clvec"), movRm(0n, 5n, -168n), testRi(0n, 8n), jcc("e", "rt_pl_clrev"), movRm(8n, 5n, -56n), movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_pl_clrev"), movRm(9n, 8n, 15n), movRr(1n, 9n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_pl_clrev"), movRm(10n, 9n, 15n), movRr(1n, 10n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_pl_clrev"), movRm(11n, 9n, 7n), movRm(2n, 5n, -72n), cmpRr(11n, 2n), jcc("ne", "rt_pl_clrev"), movRm(0n, 8n, 7n), movMr(5n, -88n, 0n), movMr(5n, -96n, 10n), label("rt_pl_dotl"), movRm(8n, 5n, -96n), movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_pl_popfr"), movRm(7n, 8n, 7n), movRm(2n, 8n, 15n), movMr(5n, -96n, 2n), movRm(6n, 5n, -88n), call("rt_b_cons"), movMr(5n, -88n, 0n), jmp("rt_pl_dotl"), label("rt_pl_clrev"), movRm(7n, 5n, -56n), call("rt_b_reverse"), movMr(5n, -88n, 0n), jmp("rt_pl_popfr"), label("rt_pl_clvec"), movRm(0n, 5n, -168n), testRi(0n, 8n), jcc("ne", "rt_pl_vdoterr"), movRm(0n, 5n, -136n), cmpRi(0n, 0n), jcc("ne", "rt_pl_mkvec"), movRm(7n, 5n, -56n), call("rt_b_reverse"), movRr(6n, 0n), movRm(7n, 5n, -80n), call("rt_b_cons"), movMr(5n, -88n, 0n), jmp("rt_pl_popfr"), label("rt_pl_mkvec"), movRm(8n, 5n, -56n), movRi(9n, 0n), label("rt_pl_vcnt"), movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_pl_valloc"), addRi(9n, 1n), movRm(8n, 8n, 15n), jmp("rt_pl_vcnt"), label("rt_pl_valloc"), movMr(5n, -160n, 9n), movRr(7n, 9n), shlRi(7n, 3n), addRi(7n, 16n), call("rt_alloc"), movRm(9n, 5n, -160n), movRr(2n, 9n), shlRi(2n, 3n), addRi(2n, 16n), shlRi(2n, 8n), orRi(2n, 104n), movMr(0n, 0n, 2n), movMr(0n, 8n, 9n), movRm(8n, 5n, -56n), leaRm(10n, 0n, 16n), label("rt_pl_vfill"), cmpRi(9n, 0n), jcc("le", "rt_pl_vdone"), subRi(9n, 1n), movRm(11n, 8n, 7n), movXr64(10n, 9n, 11n), movRm(8n, 8n, 15n), jmp("rt_pl_vfill"), label("rt_pl_vdone"), xaRtEmitPlVremOnto, movMr(5n, -88n, 0n), label("rt_pl_popfr"), movRm(8n, 5n, -48n), movRm(9n, 8n, 15n), movMr(5n, -48n, 9n), movRm(9n, 8n, 7n), movRm(10n, 9n, 7n), movMr(5n, -56n, 10n), movRm(10n, 9n, 15n), movRm(11n, 10n, 7n), sarRi(11n, 3n), movMr(5n, -168n, 11n), movRm(11n, 10n, 15n), movMr(5n, -128n, 11n), jmp("rt_pl_attach"), label("rt_pl_dquote"), addRi(9n, 1n), movMr(5n, -160n, 9n), movRi(11n, 0n), label("rt_pl_sloop"), cmpRr(9n, 10n), jcc("ae", "rt_pl_err_ustr"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 34n), jcc("e", "rt_pl_send"), cmpRi(0n, 92n), jcc("ne", "rt_pl_sinc"), movRi(11n, 1n), addRi(9n, 2n), jmp("rt_pl_sloop"), label("rt_pl_sinc"), addRi(9n, 1n), jmp("rt_pl_sloop"), label("rt_pl_send"), movRr(2n, 9n), addRi(9n, 1n), movMr(5n, -152n, 9n), cmpRi(11n, 0n), jcc("ne", "rt_pl_sunesc"), movRm(7n, 5n, -40n), movRm(6n, 5n, -160n), shlRi(6n, 3n), shlRi(2n, 3n), call("rt_b_substring"), movMr(5n, -88n, 0n), jmp("rt_pl_attach"), label("rt_pl_sunesc"), movRm(7n, 5n, -152n), subRi(7n, 1n), movRm(6n, 5n, -160n), subRr(7n, 6n), addRi(7n, 24n), andRi(7n, -8n), call("rt_alloc"), movRm(10n, 5n, -152n), subRi(10n, 1n), movRm(9n, 5n, -160n), movRr(2n, 10n), subRr(2n, 9n), addRi(2n, 24n), andRi(2n, -8n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(8n, 5n, -40n), leaRm(8n, 8n, 14n), leaRm(7n, 0n, 16n), movRi(1n, 0n), label("rt_pl_sul"), cmpRr(9n, 10n), jcc("ae", "rt_pl_sud"), movzxRx8(2n, 8n, 9n), addRi(9n, 1n), cmpRi(2n, 92n), jcc("ne", "rt_pl_sust"), movzxRx8(2n, 8n, 9n), addRi(9n, 1n), cmpRi(2n, 110n), jcc("ne", "rt_pl_su1"), movRi(2n, 10n), jmp("rt_pl_sust"), label("rt_pl_su1"), cmpRi(2n, 116n), jcc("ne", "rt_pl_su2"), movRi(2n, 9n), jmp("rt_pl_sust"), label("rt_pl_su2"), cmpRi(2n, 114n), jcc("ne", "rt_pl_sust"), movRi(2n, 13n), label("rt_pl_sust"), movXr8(7n, 1n, 2n), addRi(1n, 1n), jmp("rt_pl_sul"), label("rt_pl_sud"), movMr(0n, 8n, 1n), movRi(2n, 0n), movXr8(7n, 1n, 2n), addRi(0n, 2n), movMr(5n, -88n, 0n), jmp("rt_pl_attach"), label("rt_pl_atom_go"), movMr(5n, -160n, 9n), label("rt_pl_aloop"), cmpRr(9n, 10n), jcc("ae", "rt_pl_aend"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 32n), jcc("e", "rt_pl_aend"), cmpRi(0n, 9n), jcc("e", "rt_pl_aend"), cmpRi(0n, 10n), jcc("e", "rt_pl_aend"), cmpRi(0n, 13n), jcc("e", "rt_pl_aend"), cmpRi(0n, 40n), jcc("e", "rt_pl_aend"), cmpRi(0n, 41n), jcc("e", "rt_pl_aend"), cmpRi(0n, 59n), jcc("e", "rt_pl_aend"), cmpRi(0n, 34n), jcc("e", "rt_pl_aend"), cmpRi(0n, 39n), jcc("e", "rt_pl_aend"), cmpRi(0n, 44n), jcc("e", "rt_pl_aend"), cmpRi(0n, 96n), jcc("e", "rt_pl_aend"), addRi(9n, 1n), jmp("rt_pl_aloop"), label("rt_pl_aend"), movMr(5n, -152n, 9n), movRm(11n, 5n, -160n), movRr(6n, 9n), subRr(6n, 11n), movRr(7n, 8n), addRr(7n, 11n), cmpRi(6n, 1n), jcc("ne", "rt_pl_chknil"), movzxRm8(0n, 7n, 0n), orRi(0n, 32n), cmpRi(0n, 116n), jcc("ne", "rt_pl_chknum"), movRrip(0n, "rt_val_t"), movMr(5n, -88n, 0n), jmp("rt_pl_attach"), label("rt_pl_chknil"), cmpRi(6n, 3n), jcc("ne", "rt_pl_chknum"), movzxRm8(0n, 7n, 0n), orRi(0n, 32n), cmpRi(0n, 110n), jcc("ne", "rt_pl_chknum"), movzxRm8(0n, 7n, 1n), orRi(0n, 32n), cmpRi(0n, 105n), jcc("ne", "rt_pl_chknum"), movzxRm8(0n, 7n, 2n), orRi(0n, 32n), cmpRi(0n, 108n), jcc("ne", "rt_pl_chknum"), movRi(0n, 7n), movMr(5n, -88n, 0n), jmp("rt_pl_attach"), label("rt_pl_chknum"), movRi(1n, 0n), movRi(11n, 0n), movzxRm8(2n, 7n, 0n), cmpRi(2n, 45n), jcc("ne", "rt_pl_nloop0"), cmpRi(6n, 1n), jcc("le", "rt_pl_sym"), movRi(11n, 1n), movRi(1n, 1n), label("rt_pl_nloop0"), movRi(0n, 0n), movRi(10n, 10n), label("rt_pl_nloop"), cmpRr(1n, 6n), jcc("ae", "rt_pl_ndone"), movzxRx8(2n, 7n, 1n), subRi(2n, 48n), cmpRi(2n, 9n), jcc("a", "rt_pl_fchk"), imulRr(0n, 10n), addRr(0n, 2n), addRi(1n, 1n), jmp("rt_pl_nloop"), label("rt_pl_ndone"), cmpRi(6n, 18n), jcc("a", "rt_pl_nbig"), cmpRi(11n, 0n), jcc("e", "rt_pl_ntag"), negR(0n), label("rt_pl_ntag"), shlRi(0n, 3n), movMr(5n, -88n, 0n), jmp("rt_pl_attach"), label("rt_pl_nbig"), movRm(7n, 5n, -40n), movRm(6n, 5n, -160n), shlRi(6n, 3n), movRm(2n, 5n, -152n), shlRi(2n, 3n), call("rt_b_substring"), movRr(7n, 0n), call("rt_b_string_to_number"), movMr(5n, -88n, 0n), jmp("rt_pl_attach"), label("rt_pl_sym"), xaRtPlDotmark, call("rt_intern_buf"), movMr(5n, -88n, 0n), label("rt_pl_attach"), movRm(1n, 5n, -128n), cmpRi(1n, 7n), jcc("e", "rt_pl_atpush"), movRm(0n, 5n, -168n), andRi(0n, -33n), movMr(5n, -168n, 0n), movRm(7n, 1n, 7n), movRm(2n, 1n, 15n), movMr(5n, -128n, 2n), movMr(5n, -96n, 7n), movRm(7n, 5n, -88n), movRi(6n, 7n), call("rt_b_cons"), movRr(6n, 0n), movRm(7n, 5n, -96n), call("rt_b_cons"), movMr(5n, -88n, 0n), movRi(0n, 7n), movMr(5n, -96n, 0n), jmp("rt_pl_attach"), label("rt_pl_atpush"), xaRtPlFlagupd, movRm(7n, 5n, -88n), movRm(6n, 5n, -56n), call("rt_b_cons"), movMr(5n, -56n, 0n), jmp("rt_pl_loop"), xaRtEmitPlBarOnto, label("rt_pl_eof"), movRm(0n, 5n, -48n), cmpRi(0n, 7n), jcc("ne", "rt_pl_err_uncl"), movRm(0n, 5n, -128n), cmpRi(0n, 7n), jcc("ne", "rt_pl_err_uncl"), movRm(7n, 5n, -56n), call("rt_b_reverse"), xaRtEpiOnto, xaRtPlErrmsgs, label("rt_pl_vdoterr"), leaRip(7n, "rt_msg_parse_vdot"), jmp("rt_fatal"), label("rt_pl_err"), leaRip(7n, "rt_msg_parse_err"), jmp("rt_fatal"), xaRtEmitPlFchkOnto);
}

/**
 * f64 literal tokens: reached when the integer scan of an atom hits a non-digit. rdi = token ptr, rsi = token length.
 * Grammar [+-]? D+ ( "." D+ )? ( [eE] [+-]? D+ )? with a fraction or an exponent; a match becomes (f64 "<token>")
 * through rt_b_f64 (correctly rounded), anything else is interned as a symbol exactly as before.
 * Scan zero or more contiguous ASCII decimal digits in the native reader's f64 literal recognizer.
 */
export function xaRtEmitPlFdigOnto(acc: unknown, tag: unknown): unknown {
  const lp = ("rt_pl_fdl" + tag);
  const en = ("rt_pl_fde" + tag);
  return xaAsm(acc, label(lp), cmpRr(1n, 6n), jcc("ae", en), movzxRx8(2n, 7n, 1n), subRi(2n, 48n), cmpRi(2n, 9n), jcc("a", en), addRi(1n, 1n), jmp(lp), label(en));
}

/** Validate the [+-]? D+ ('.' D+)? prefix of an f64 literal token in rt_parse_lisp before checking optional exponent. */
export function xaRtEmitPlFchkOnto(acc: unknown): unknown {
  const buf = xaAsm(acc, label("rt_pl_fchk"), movRi(1n, 0n), movRi(0n, 0n), movzxRm8(2n, 7n, 0n), cmpRi(2n, 45n), jcc("e", "rt_pl_fsg"), cmpRi(2n, 43n), jcc("ne", "rt_pl_fi"), label("rt_pl_fsg"), addRi(1n, 1n), label("rt_pl_fi"), movRr(11n, 1n));
  const buf_2 = xaRtEmitPlFdigOnto(buf, "a");
  const buf_3 = xaAsm(buf_2, cmpRr(1n, 11n), jcc("e", "rt_pl_sym"), cmpRr(1n, 6n), jcc("ae", "rt_pl_fe"), movzxRx8(2n, 7n, 1n), cmpRi(2n, 46n), jcc("ne", "rt_pl_fe"), addRi(1n, 1n), movRr(11n, 1n));
  const buf_4 = xaRtEmitPlFdigOnto(buf_3, "b");
  return xaAsm(buf_4, cmpRr(1n, 11n), jcc("e", "rt_pl_sym"), movRi(0n, 1n), xaRtEmitPlFchkExpOnto);
}

/** Validate the optional [eE][+-]? D+ exponent suffix of an f64 literal token, falling back to symbol interning on mismatch. */
export function xaRtEmitPlFchkExpOnto(acc: unknown): unknown {
  const buf = xaAsm(acc, label("rt_pl_fe"), cmpRr(1n, 6n), jcc("ae", "rt_pl_fdone"), movzxRx8(2n, 7n, 1n), orRi(2n, 32n), cmpRi(2n, 101n), jcc("ne", "rt_pl_sym"), addRi(1n, 1n), cmpRr(1n, 6n), jcc("ae", "rt_pl_sym"), movzxRx8(2n, 7n, 1n), cmpRi(2n, 45n), jcc("e", "rt_pl_fesg"), cmpRi(2n, 43n), jcc("ne", "rt_pl_fed"), label("rt_pl_fesg"), addRi(1n, 1n), label("rt_pl_fed"), movRr(11n, 1n));
  const buf_2 = xaRtEmitPlFdigOnto(buf, "c");
  return xaAsm(buf_2, cmpRr(1n, 11n), jcc("e", "rt_pl_sym"), cmpRr(1n, 6n), jcc("ne", "rt_pl_sym"), movRi(0n, 1n), xaRtEmitPlFchkFinOnto);
}

/** Convert a matched f64 literal token substring to a boxed f64 via rt_b_f64 and attach it to the active parser frame. */
export function xaRtEmitPlFchkFinOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_pl_fdone"), cmpRi(0n, 0n), jcc("e", "rt_pl_sym"), movRm(7n, 5n, -40n), movRm(6n, 5n, -160n), shlRi(6n, 3n), movRm(2n, 5n, -152n), shlRi(2n, 3n), call("rt_b_substring"), movRr(7n, 0n), call("rt_b_f64"), movMr(5n, -88n, 0n), jmp("rt_pl_attach"));
}

/** Clear multi-value return count (TLS[216]) and extra-value GC root slots (TLS[232..256]) across sandbox/JIT boundaries. */
export function xaRtEmitSbClearMvOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(8n, 0n), movGsr(216n, 8n), movRi(8n, 7n), movGsr(232n, 8n), movGsr(240n, 8n), movGsr(248n, 8n), movGsr(256n, 8n));
}

/** Evacuate any actor selective-receive stash (TLS[65480]) pointing into an expiring 32 MiB JIT arena before unmapping it. */
export function xaRtEmitJitcEvacStashOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(7n, 65480n), cmpRi(7n, 7n), jcc("e", "rt_jc_st_ok"), movRm(6n, 5n, -88n), movRr(2n, 6n), addRi(2n, 33554432n), xaRtEmitJevCallResetOnto, movGsr(65480n, 0n), label("rt_jc_st_ok"));
}

/** Charge evacuation byte budget via rt_jev_charge_r11 before allocating a heap copy during JIT/sandbox result evacuation. */
export function xaRtEmitJevAllocRdiOnto(acc: unknown): unknown {
  return xaAsm(acc, movRr(11n, 7n), call("rt_jev_charge_r11"), call("rt_alloc"));
}

/** Charge 24 bytes against the evacuation memory budget before consing a copied pair. */
export function xaRtEmitJevConsChargeOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(11n, 24n), call("rt_jev_charge_r11"), call("rt_b_cons"));
}

/** Charge aligned string object bytes against the evacuation memory budget before copying a JIT-arena string. */
export function xaRtEmitJevStrChargeOnto(acc: unknown): unknown {
  return xaAsm(acc, movRr(11n, 6n), addRi(11n, 24n), andRi(11n, -8n), call("rt_jev_charge_r11"));
}

/** Emit rt_jev_charge_r11: enforce the sandbox evacuation byte cap in TLS[65528] so hostile return DAGs cannot amplify memory. */
export function xaRtEmitJevChargeFnOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_jev_charge_r11"), movRgs(0n, 65528n), cmpRi(0n, 0n), jcc("e", "rt_jev_chg_ok"), cmpRr(11n, 0n), jcc("ae", "rt_jev_err"), subRr(0n, 11n), movGsr(65528n, 0n), label("rt_jev_chg_ok"), ret(), label("rt_jev_err"), jmp("rt_sandbox_mem_err"));
}

/** Emit rt_jev_memo_end: reset evacuation depth, unmap the open-addressed memo hash table (TLS[69632]), and clear its GC-rooted vector. */
export function xaRtEmitJevMemoEndOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_jev_memo_end"), push(8n), movRi(8n, 0n), movGsr(448n, 8n), movRgs(8n, 69632n), cmpRi(8n, 0n), jcc("ne", "rt_jev_me_free"), pop(8n), ret(), label("rt_jev_me_free"), push(0n), push(1n), push(2n), push(6n), push(7n), push(9n), push(10n), push(11n), movRr(7n, 8n), movRgs(6n, 69640n), movRi(0n, 0n), movGsr(69632n, 0n), movGsr(69640n, 0n), movRi(1n, 7n), movGsr(69648n, 1n), cmpRi(6n, 0n), jcc("be", "rt_jev_me_pop"), movRi(0n, 11n), syscall(), label("rt_jev_me_pop"), pop(11n), pop(10n), pop(9n), pop(7n), pop(6n), pop(2n), pop(1n), pop(0n), pop(8n), ret());
}

/** Emit rt_jev_memo_sync: rebuild evacuation memo hash keys from the GC-rooted key/val vector whenever minor+major GC count advances. */
export function xaRtEmitJevMemoSyncOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_jev_memo_sync"), movRgs(0n, 152n), movRgs(1n, 160n), addRr(0n, 1n), movRm(2n, 7n, 32n), cmpRr(0n, 2n), jcc("e", "rt_jev_ms_ret"), movRr(11n, 0n), movRm(1n, 7n, 0n), shlRi(1n, 1n), leaRm(8n, 7n, 48n), movRi(9n, 0n), movRi(10n, 0n), label("rt_jev_ms_zloop"), cmpRr(9n, 1n), jcc("ae", "rt_jev_ms_zdone"), movXr64(8n, 9n, 10n), addRi(9n, 1n), jmp("rt_jev_ms_zloop"), label("rt_jev_ms_zdone"), movRm(0n, 7n, 16n), cmpRi(0n, 0n), jcc("be", "rt_jev_ms_setep"), movRgs(6n, 69648n), leaRm(6n, 6n, 11n), movRm(10n, 7n, 0n), subRi(10n, 1n), movRi(9n, 0n), label("rt_jev_ms_iloop"), movRm(0n, 7n, 16n), cmpRr(9n, 0n), jcc("ae", "rt_jev_ms_setep"), movRr(2n, 9n), shlRi(2n, 1n), movRx64(2n, 6n, 2n), movRr(0n, 2n), shrRi(0n, 3n), movRr(1n, 0n), shrRi(1n, 30n), xorRr(0n, 1n), movRi(1n, 11400714819323198485n), imulRr(0n, 1n), andRr(0n, 10n), label("rt_jev_ms_probe"), movRr(1n, 0n), shlRi(1n, 1n), movRx64(1n, 8n, 1n), cmpRi(1n, 0n), jcc("e", "rt_jev_ms_ins"), addRi(0n, 1n), andRr(0n, 10n), jmp("rt_jev_ms_probe"), label("rt_jev_ms_ins"), shlRi(0n, 1n), movXr64(8n, 0n, 2n), addRi(0n, 1n), movRr(1n, 9n), addRi(1n, 1n), movXr64(8n, 0n, 1n), addRi(9n, 1n), jmp("rt_jev_ms_iloop"), label("rt_jev_ms_setep"), movMr(7n, 32n, 11n), label("rt_jev_ms_ret"), ret());
}

/** Emit rt_jev_memo_get: look up a source pointer in the GC-epoch-synced evacuation memo table to preserve sharing and break cycles. */
export function xaRtEmitJevMemoGetOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_jev_memo_get"), movRgs(8n, 69632n), cmpRi(8n, 0n), jcc("ne", "rt_jev_mg_has"), movRi(0n, 7n), movRi(2n, 0n), ret(), label("rt_jev_mg_has"), movRgs(0n, 152n), movRgs(1n, 160n), addRr(0n, 1n), movRm(2n, 8n, 32n), cmpRr(0n, 2n), jcc("e", "rt_jev_mg_sync"), push(7n), movRr(7n, 8n), call("rt_jev_memo_sync"), pop(7n), movRgs(8n, 69632n), label("rt_jev_mg_sync"), movRm(10n, 8n, 0n), subRi(10n, 1n), leaRm(8n, 8n, 48n), movRr(0n, 7n), shrRi(0n, 3n), movRr(1n, 0n), shrRi(1n, 30n), xorRr(0n, 1n), movRi(1n, 11400714819323198485n), imulRr(0n, 1n), andRr(0n, 10n), label("rt_jev_mg_probe"), movRr(1n, 0n), shlRi(1n, 1n), movRx64(9n, 8n, 1n), cmpRi(9n, 0n), jcc("e", "rt_jev_mg_miss"), cmpRr(9n, 7n), jcc("e", "rt_jev_mg_hit"), addRi(0n, 1n), andRr(0n, 10n), jmp("rt_jev_mg_probe"), label("rt_jev_mg_hit"), addRi(1n, 1n), movRx64(0n, 8n, 1n), subRi(0n, 1n), shlRi(0n, 1n), addRi(0n, 1n), movRgs(9n, 69648n), leaRm(9n, 9n, 11n), movRx64(0n, 9n, 0n), movRi(2n, 1n), ret(), label("rt_jev_mg_miss"), movRi(0n, 7n), movRi(2n, 0n), ret());
}

/** Grow the evacuation memo's GC-rooted pair vector and double/rehash the mmap'd hash table when load reaches 50%. */
export function xaRtEmitJevMemoPutGrowOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(8n, 69632n), movRm(9n, 8n, 16n), movRm(10n, 8n, 24n), cmpRr(9n, 10n), jcc("b", "rt_jev_mp_vvok"), shlRi(10n, 1n), movMr(5n, -56n, 10n), movRr(7n, 10n), shlRi(7n, 4n), addRi(7n, 16n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(1n, 5n, -56n), shlRi(1n, 1n), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 104n), movMr(0n, 0n, 2n), movMr(0n, 8n, 1n), movRi(8n, 0n), movRi(9n, 7n), leaRm(10n, 0n, 16n), label("rt_jev_mp_zg"), cmpRr(8n, 1n), jcc("ae", "rt_jev_mp_zdg"), movXr64(10n, 8n, 9n), addRi(8n, 1n), jmp("rt_jev_mp_zg"), label("rt_jev_mp_zdg"), movMr(5n, -64n, 0n), movRgs(8n, 69632n), movRm(9n, 8n, 16n), shlRi(9n, 1n), movMr(5n, -80n, 9n), movRi(8n, 0n), movMr(5n, -72n, 8n), label("rt_jev_mp_cp"), movRm(8n, 5n, -72n), movRm(9n, 5n, -80n), cmpRr(8n, 9n), jcc("ae", "rt_jev_mp_cpd"), movRgs(10n, 69648n), leaRm(10n, 10n, 11n), movRx64(6n, 10n, 8n), movRm(11n, 5n, -64n), leaRm(11n, 11n, 16n), movRr(1n, 8n), shlRi(1n, 3n), addRr(11n, 1n), movRr(7n, 11n), call("rt_rem_slot"), movRm(8n, 5n, -72n), addRi(8n, 1n), movMr(5n, -72n, 8n), jmp("rt_jev_mp_cp"), label("rt_jev_mp_cpd"), movRm(0n, 5n, -64n), addRi(0n, 5n), movGsr(69648n, 0n), movRgs(8n, 69632n), movRm(9n, 5n, -56n), movMr(8n, 24n, 9n), label("rt_jev_mp_vvok"), movRgs(7n, 69632n), call("rt_jev_memo_sync"), movRgs(8n, 69632n), movRm(9n, 8n, 0n), movRm(10n, 8n, 8n), shlRi(10n, 1n), cmpRr(10n, 9n), jcc("b", "rt_jev_mp_htok"), shlRi(9n, 1n), movMr(5n, -56n, 9n), movRgs(6n, 69640n), movMr(5n, -64n, 6n), shlRi(6n, 1n), movMr(5n, -72n, 6n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, -4096n), jcc("a", "rt_gc_oom"), movRr(6n, 0n), movRgs(7n, 69632n), movRm(1n, 5n, -56n), movMr(6n, 0n, 1n), movRm(2n, 7n, 8n), movMr(6n, 8n, 2n), movRm(2n, 7n, 16n), movMr(6n, 16n, 2n), movRm(2n, 7n, 24n), movMr(6n, 24n, 2n), movRm(2n, 7n, 32n), movMr(6n, 32n, 2n), movRi(2n, 0n), movMr(6n, 40n, 2n), leaRm(8n, 7n, 48n), leaRm(9n, 6n, 48n), movRr(10n, 1n), subRi(10n, 1n), movRi(11n, 0n), label("rt_jev_mp_rh"), movRm(0n, 7n, 0n), cmpRr(11n, 0n), jcc("ae", "rt_jev_mp_rhd"), movRr(2n, 11n), shlRi(2n, 1n), movRx64(2n, 8n, 2n), cmpRi(2n, 0n), jcc("e", "rt_jev_mp_rhn"), movRr(0n, 2n), shrRi(0n, 3n), movRr(1n, 0n), shrRi(1n, 30n), xorRr(0n, 1n), movRi(1n, 11400714819323198485n), imulRr(0n, 1n), andRr(0n, 10n), label("rt_jev_mp_rhp"), movRr(1n, 0n), shlRi(1n, 1n), movRx64(1n, 9n, 1n), cmpRi(1n, 0n), jcc("e", "rt_jev_mp_rhi"), addRi(0n, 1n), andRr(0n, 10n), jmp("rt_jev_mp_rhp"), label("rt_jev_mp_rhi"), shlRi(0n, 1n), movXr64(9n, 0n, 2n), movRr(1n, 11n), shlRi(1n, 1n), addRi(1n, 1n), movRx64(1n, 8n, 1n), addRi(0n, 1n), movXr64(9n, 0n, 1n), label("rt_jev_mp_rhn"), addRi(11n, 1n), jmp("rt_jev_mp_rh"), label("rt_jev_mp_rhd"), push(6n), movRm(6n, 5n, -64n), movRi(0n, 11n), syscall(), pop(6n), movGsr(69632n, 6n), movRm(1n, 5n, -72n), movGsr(69640n, 1n));
}

/** Emit rt_jev_memo_put: lazily allocate and update the GC-safe evacuation memo table (4 KiB mmap + rooted value vector). */
export function xaRtEmitJevMemoPutOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_jev_memo_put"), xaRtProWith(5n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRgs(8n, 69632n), cmpRi(8n, 0n), jcc("ne", "rt_jev_mp_have_ht"), movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 4096n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, -4096n), jcc("a", "rt_gc_oom"), movRi(1n, 128n), movMr(0n, 0n, 1n), movRi(1n, 0n), movMr(0n, 8n, 1n), movMr(0n, 16n, 1n), movRi(1n, 64n), movMr(0n, 24n, 1n), movRgs(1n, 152n), movRgs(2n, 160n), addRr(1n, 2n), movMr(0n, 32n, 1n), movRi(1n, 0n), movMr(0n, 40n, 1n), movGsr(69632n, 0n), movRi(1n, 4096n), movGsr(69640n, 1n), movRi(7n, 1040n), call("rt_alloc"), movRi(2n, 266344n), movMr(0n, 0n, 2n), movRi(1n, 128n), movMr(0n, 8n, 1n), movRi(8n, 0n), movRi(9n, 7n), leaRm(10n, 0n, 16n), label("rt_jev_mp_z0"), cmpRr(8n, 1n), jcc("ae", "rt_jev_mp_zd0"), movXr64(10n, 8n, 9n), addRi(8n, 1n), jmp("rt_jev_mp_z0"), label("rt_jev_mp_zd0"), addRi(0n, 5n), movGsr(69648n, 0n), label("rt_jev_mp_have_ht"), xaRtEmitJevMemoPutGrowOnto, label("rt_jev_mp_htok"), movRm(7n, 5n, -40n), movRgs(8n, 69632n), movRm(10n, 8n, 0n), subRi(10n, 1n), leaRm(9n, 8n, 48n), movRr(0n, 7n), shrRi(0n, 3n), movRr(1n, 0n), shrRi(1n, 30n), xorRr(0n, 1n), movRi(1n, 11400714819323198485n), imulRr(0n, 1n), andRr(0n, 10n), label("rt_jev_mp_pr"), movRr(1n, 0n), shlRi(1n, 1n), movRx64(2n, 9n, 1n), cmpRi(2n, 0n), jcc("e", "rt_jev_mp_ins"), cmpRr(2n, 7n), jcc("e", "rt_jev_mp_upd"), addRi(0n, 1n), andRr(0n, 10n), jmp("rt_jev_mp_pr"), label("rt_jev_mp_upd"), addRi(1n, 1n), movRx64(0n, 9n, 1n), subRi(0n, 1n), shlRi(0n, 1n), addRi(0n, 1n), shlRi(0n, 3n), movRgs(8n, 69648n), leaRm(8n, 8n, 11n), addRr(8n, 0n), movRr(7n, 8n), movRm(6n, 5n, -48n), call("rt_rem_slot"), xaRtEpiOnto, label("rt_jev_mp_ins"), movMr(5n, -72n, 0n), movRm(9n, 8n, 16n), movMr(5n, -80n, 9n), movRgs(10n, 69648n), leaRm(10n, 10n, 11n), shlRi(9n, 4n), addRr(10n, 9n), movRr(7n, 10n), movRm(6n, 5n, -40n), call("rt_rem_slot"), movRgs(10n, 69648n), leaRm(10n, 10n, 19n), movRm(9n, 5n, -80n), shlRi(9n, 4n), addRr(10n, 9n), movRr(7n, 10n), movRm(6n, 5n, -48n), call("rt_rem_slot"), movRgs(8n, 69632n), leaRm(9n, 8n, 48n), movRm(0n, 5n, -72n), shlRi(0n, 1n), movRm(7n, 5n, -40n), movXr64(9n, 0n, 7n), addRi(0n, 1n), movRm(1n, 5n, -80n), addRi(1n, 1n), movXr64(9n, 0n, 1n), movMr(8n, 16n, 1n), movRm(2n, 8n, 8n), addRi(2n, 1n), movMr(8n, 8n, 2n), xaRtEpiOnto);
}

/** Assemble the GC-aware open-addressed memo table used by rt_jit_evacuate_val to evacuate DAGs and cycles safely. */
export function xaRtEmitJevMemoOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtEmitJevMemoEndOnto(__th_1);
  const __th_3 = xaRtEmitJevMemoSyncOnto(__th_2);
  const __th_4 = xaRtEmitJevMemoGetOnto(__th_3);
  return xaRtEmitJevMemoPutOnto(__th_4);
}

/** Emit evacuation recursion depth guards (cap 256), closure rejection (rt_jev_clo), and BigInt evacuation (rt_jev_big). */
export function xaRtEmitJevHelpersOnto(acc: unknown): unknown {
  return xaAsm(xaRtEmitJevMemoOnto(xaRtEmitJevChargeFnOnto(acc)), label("rt_jev_depth_inc"), movRgs(0n, 448n), addRi(0n, 1n), cmpRi(0n, 256n), jcc("be", "rt_jev_di_ok"), movRi(0n, 0n), movGsr(448n, 0n), call("rt_jev_memo_end"), jmp("rt_err_depth"), label("rt_jev_di_ok"), movGsr(448n, 0n), ret(), label("rt_jev_depth_dec"), movRgs(1n, 448n), cmpRi(1n, 0n), jcc("le", "rt_jev_dd_ret"), subRi(1n, 1n), movGsr(448n, 1n), label("rt_jev_dd_ret"), ret(), label("rt_jev_clo"), leaRip(7n, "rt_msg_clo_jit"), jmp("rt_fatal"), label("rt_jev_big"), movRr(8n, 7n), subRi(8n, 6n), cmpRr(8n, 6n), jcc("b", "rt_jev_same"), cmpRr(8n, 2n), jcc("ae", "rt_jev_same"), push(7n), push(6n), push(2n), call("rt_jev_memo_get"), cmpRi(2n, 0n), pop(2n), pop(6n), pop(7n), jcc("ne", "rt_jev_ret_rax"), xaRtProWith(5n, 16n), movMr(5n, -40n, 7n), movRm(7n, 7n, -6n), shrRi(7n, 8n), movMr(5n, -56n, 7n), xaRtEmitJevAllocRdiOnto, movRm(6n, 5n, -40n), subRi(6n, 6n), movRr(7n, 0n), movRm(1n, 5n, -56n), shrRi(1n, 3n), repMovsq(), addRi(0n, 6n), movMr(5n, -48n, 0n), movRm(7n, 5n, -40n), movRr(6n, 0n), call("rt_jev_memo_put"), movRm(0n, 5n, -48n), xaRtEpiOnto);
}

/** Emit JIT-arena evacuation for raw tag-5 boxes (f64, pid, typed vecs) and single-pointer tag-5 boxes (cells, slices, structs, futures). */
export function xaRtEmitJevBoxesOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_jev_rawbox"), movRr(8n, 7n), subRi(8n, 5n), cmpRr(8n, 6n), jcc("b", "rt_jev_same"), cmpRr(8n, 2n), jcc("ae", "rt_jev_same"), push(7n), push(6n), push(2n), call("rt_jev_memo_get"), cmpRi(2n, 0n), pop(2n), pop(6n), pop(7n), jcc("ne", "rt_jev_ret_rax"), xaRtProWith(5n, 16n), movMr(5n, -40n, 7n), movRm(7n, 7n, -5n), shrRi(7n, 8n), movMr(5n, -56n, 7n), xaRtEmitJevAllocRdiOnto, movRm(6n, 5n, -40n), subRi(6n, 5n), movRr(7n, 0n), movRm(1n, 5n, -56n), shrRi(1n, 3n), repMovsq(), addRi(0n, 5n), movMr(5n, -48n, 0n), movRm(7n, 5n, -40n), movRr(6n, 0n), call("rt_jev_memo_put"), movRm(0n, 5n, -48n), xaRtEpiOnto, label("rt_jev_tagbox"), xaRtEmitJevProIncOnto(6n, 40n), movMr(5n, -40n, 7n), movMr(5n, -64n, 6n), movMr(5n, -72n, 2n), movRr(8n, 7n), subRi(8n, 5n), cmpRr(8n, 6n), jcc("b", "rt_jev_tb_gc"), cmpRr(8n, 2n), jcc("ae", "rt_jev_tb_gc"), movRm(7n, 7n, -5n), shrRi(7n, 8n), movMr(5n, -80n, 7n), xaRtEmitJevAllocRdiOnto, movRm(6n, 5n, -40n), subRi(6n, 5n), movRr(7n, 0n), movRm(1n, 5n, -80n), shrRi(1n, 3n), repMovsq(), movRi(1n, 7n), movMr(0n, 8n, 1n), addRi(0n, 5n), movMr(5n, -48n, 0n), movRm(7n, 5n, -40n), movRr(6n, 0n), call("rt_jev_memo_put"), movRm(8n, 5n, -40n), movRm(7n, 8n, 3n), movRm(6n, 5n, -64n), movRm(2n, 5n, -72n), call("rt_jev_rec"), movRm(7n, 5n, -48n), addRi(7n, 3n), movRr(6n, 0n), call("rt_rem_slot"), movRm(0n, 5n, -48n), xaRtEmitJevEpiDecOnto, label("rt_jev_tb_gc"), movRm(7n, 7n, 3n), call("rt_jev_rec"), movMr(5n, -56n, 0n), movRm(8n, 5n, -40n), movRm(9n, 8n, 3n), cmpRr(0n, 9n), jcc("ne", "rt_jev_tb_copy"), movRr(7n, 8n), movRr(6n, 8n), call("rt_jev_memo_put"), movRm(0n, 5n, -40n), xaRtEmitJevEpiDecOnto, label("rt_jev_tb_copy"), movRm(7n, 8n, -5n), shrRi(7n, 8n), movMr(5n, -80n, 7n), xaRtEmitJevAllocRdiOnto, movRm(6n, 5n, -40n), subRi(6n, 5n), movRr(7n, 0n), movRm(1n, 5n, -80n), shrRi(1n, 3n), repMovsq(), movRi(1n, 7n), movMr(0n, 8n, 1n), addRi(0n, 5n), movMr(5n, -48n, 0n), leaRm(7n, 0n, 3n), movRm(6n, 5n, -56n), call("rt_rem_slot"), movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), call("rt_jev_memo_put"), movRm(0n, 5n, -48n), xaRtEmitJevEpiDecOnto);
}

/** Dispatch tag-5 boxes, tag-4 closures (forbidden), and tag-6 BigInts inside rt_jev_rec. */
export function xaRtEmitJevDispatchOnto(acc: unknown): unknown {
  return xaAsm(acc, jcc("e", "rt_jev_tag5"), cmpRi(0n, 4n), jcc("e", "rt_jev_clo"), cmpRi(0n, 6n), jcc("e", "rt_jev_big"));
}

/** Route tag-5 subtypes to raw-box copy or memoized compound evacuation (vec, hnode, map, cell, raw structs, future, slice). */
export function xaRtEmitJevTag5ExtOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(0n, 56n), jcc("e", "rt_jev_rawbox"), cmpRi(0n, 72n), jcc("e", "rt_jev_rawbox"), cmpRi(0n, 88n), jcc("e", "rt_jev_rawbox"), cmpRi(0n, 136n), jcc("e", "rt_jev_rawbox"), cmpRi(0n, 184n), jcc("e", "rt_jev_rawbox"), cmpRi(0n, 216n), jcc("e", "rt_jev_rawbox"), cmpRi(0n, 248n), jcc("e", "rt_jev_rawbox"), cmpRi(0n, 104n), jcc("e", "rt_jev_t5_memo"), cmpRi(0n, 232n), jcc("e", "rt_jev_t5_memo"), cmpRi(0n, 168n), jcc("e", "rt_jev_t5_memo"), cmpRi(0n, 40n), jcc("e", "rt_jev_t5_memo"), cmpRi(0n, 120n), jcc("e", "rt_jev_t5_memo"), cmpRi(0n, 152n), jcc("e", "rt_jev_t5_memo"), cmpRi(0n, 176n), jcc("e", "rt_jev_t5_memo"), cmpRi(0n, 200n));
}

/** Open a GC-scannable evacuation frame and increment the 256-deep evacuation recursion counter. */
export function xaRtEmitJevProIncOnto(nslots: unknown, raw: unknown, acc: unknown): unknown {
  const buf = xaRtProWith(nslots, raw, acc);
  return xaAsm(buf, call("rt_jev_depth_inc"));
}

/** Decrement the evacuation recursion counter and return from an evacuation helper frame. */
export function xaRtEmitJevEpiDecOnto(acc: unknown): unknown {
  const buf = xaAsm(acc, call("rt_jev_depth_dec"));
  return xaRtEpiOnto(buf);
}

/** Clear multi-value roots and evacuation caps/depth, then invoke rt_jit_evacuate_val for an unrestricted JIT call. */
export function xaRtEmitJevCallResetOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitSbClearMvOnto, movRi(0n, 0n), movGsr(448n, 0n), movGsr(472n, 0n), movGsr(65528n, 0n), call("rt_jit_evacuate_val"));
}

/** Set node-visit (64K..4M) and byte (<=16 MiB) evacuation budgets in TLS[472]/TLS[65528] for sandbox return evacuation. */
export function xaRtEmitJevCallCappedOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 0n), movGsr(448n, 0n), movRm(0n, 5n, -120n), shrRi(0n, 3n), movRi(11n, 65536n), cmpRr(0n, 11n), jcc("ae", "rt_jevc_bmin"), movRr(0n, 11n), label("rt_jevc_bmin"), movRi(11n, 4194304n), cmpRr(0n, 11n), jcc("be", "rt_jevc_bmax"), movRr(0n, 11n), label("rt_jevc_bmax"), movGsr(472n, 0n), movRm(0n, 5n, -120n), movRi(11n, 16777216n), cmpRr(0n, 11n), jcc("be", "rt_jevc_bok"), movRr(0n, 11n), label("rt_jevc_bok"), addRi(0n, 1n), movGsr(65528n, 0n), call("rt_jit_evacuate_val"), movRi(1n, 0n), movGsr(472n, 1n), movGsr(65528n, 1n));
}

/** Optimistically walk cons-list spines without copying until a JIT-arena cell or modified car is encountered, memoizing clean prefixes. */
export function xaRtEmitJevPairCleanOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitJevProIncOnto(10n, 40n), movMr(5n, -40n, 7n), movMr(5n, -48n, 7n), movMr(5n, -96n, 6n), movMr(5n, -104n, 2n), movRi(0n, 0n), movMr(5n, -112n, 0n), movMr(5n, -120n, 0n), label("rt_jevp_c_loop"), movRm(8n, 5n, -48n), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_jevp_c_tail"), movRr(9n, 8n), subRi(9n, 1n), movRm(6n, 5n, -96n), cmpRr(9n, 6n), jcc("b", "rt_jevp_c_chk_memo"), movRm(2n, 5n, -104n), cmpRr(9n, 2n), jcc("b", "rt_jevp_dirty"), label("rt_jevp_c_chk_memo"), movRm(0n, 5n, -112n), cmpRi(0n, 0n), jcc("e", "rt_jevp_c_car"), movRr(7n, 8n), call("rt_jev_memo_get"), cmpRi(2n, 0n), jcc("ne", "rt_jevp_c_mhit"), label("rt_jevp_c_car"), movRm(8n, 5n, -48n), movRm(7n, 8n, 7n), movRm(6n, 5n, -96n), movRm(2n, 5n, -104n), call("rt_jev_rec"), movRm(8n, 5n, -48n), movRm(9n, 8n, 7n), cmpRr(0n, 9n), jcc("ne", "rt_jevp_c_car_dirty"), movRm(1n, 5n, -112n), addRi(1n, 1n), movMr(5n, -112n, 1n), movRm(9n, 8n, 15n), movMr(5n, -48n, 9n), jmp("rt_jevp_c_loop"), label("rt_jevp_c_car_dirty"), movMr(5n, -56n, 0n), movRi(1n, 1n), movMr(5n, -120n, 1n), jmp("rt_jevp_dirty"), label("rt_jevp_c_mhit"), movMr(5n, -56n, 0n), movRm(8n, 5n, -48n), cmpRr(0n, 8n), jcc("e", "rt_jevp_c_same_walk"), jmp("rt_jevp_c_copy_link"), label("rt_jevp_c_tail"), movRm(7n, 5n, -48n), movRm(6n, 5n, -96n), movRm(2n, 5n, -104n), call("rt_jev_rec"), movMr(5n, -56n, 0n), movRm(8n, 5n, -48n), cmpRr(0n, 8n), jcc("ne", "rt_jevp_c_copy_link"), label("rt_jevp_c_same_walk"), movRm(8n, 5n, -40n), movMr(5n, -80n, 8n), movRi(0n, 0n), movMr(5n, -128n, 0n), label("rt_jevp_cs_lp"), movRm(0n, 5n, -128n), movRm(1n, 5n, -112n), cmpRr(0n, 1n), jcc("ae", "rt_jevp_cs_ret"), movRm(7n, 5n, -80n), movRr(6n, 7n), call("rt_jev_memo_put"), movRm(8n, 5n, -80n), movRm(9n, 8n, 15n), movMr(5n, -80n, 9n), movRm(0n, 5n, -128n), addRi(0n, 1n), movMr(5n, -128n, 0n), jmp("rt_jevp_cs_lp"), label("rt_jevp_cs_ret"), movRm(0n, 5n, -40n), xaRtEmitJevEpiDecOnto);
}

/** Clone clean prefix cells and iteratively evacuate remaining dirty cons-list spines with memoization and write barriers. */
export function xaRtEmitJevPairDirtyOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_jevp_c_copy_link"), movRi(0n, 2n), movMr(5n, -120n, 0n), label("rt_jevp_dirty"), movRm(8n, 5n, -40n), movMr(5n, -80n, 8n), movRi(0n, 0n), movMr(5n, -128n, 0n), label("rt_jevp_pf_lp"), movRm(0n, 5n, -128n), movRm(1n, 5n, -112n), cmpRr(0n, 1n), jcc("ae", "rt_jevp_pf_done"), movRi(11n, 24n), call("rt_jev_charge_r11"), movRm(8n, 5n, -80n), movRm(7n, 8n, 7n), movRi(6n, 7n), call("rt_b_cons"), movMr(5n, -88n, 0n), movRm(7n, 5n, -80n), movRr(6n, 0n), call("rt_jev_memo_put"), movRm(0n, 5n, -88n), movRm(8n, 5n, -72n), cmpRi(8n, 7n), jcc("ne", "rt_jevp_pf_link"), movMr(5n, -64n, 0n), jmp("rt_jevp_pf_adv"), label("rt_jevp_pf_link"), leaRm(7n, 8n, 15n), movRr(6n, 0n), call("rt_rem_slot"), label("rt_jevp_pf_adv"), movRm(0n, 5n, -88n), movMr(5n, -72n, 0n), movRm(8n, 5n, -80n), movRm(9n, 8n, 15n), movMr(5n, -80n, 9n), movRm(0n, 5n, -128n), addRi(0n, 1n), movMr(5n, -128n, 0n), jmp("rt_jevp_pf_lp"), label("rt_jevp_pf_done"), movRm(0n, 5n, -120n), cmpRi(0n, 2n), jcc("e", "rt_jevp_link_ret"), cmpRi(0n, 0n), jcc("e", "rt_jevp_d_loop"), movRi(11n, 24n), call("rt_jev_charge_r11"), movRm(7n, 5n, -56n), movRi(6n, 7n), call("rt_b_cons"), movMr(5n, -88n, 0n), movRm(7n, 5n, -48n), movRr(6n, 0n), call("rt_jev_memo_put"), movRm(0n, 5n, -88n), movRm(8n, 5n, -72n), cmpRi(8n, 7n), jcc("ne", "rt_jevp_de_link"), movMr(5n, -64n, 0n), jmp("rt_jevp_de_adv"), label("rt_jevp_de_link"), leaRm(7n, 8n, 15n), movRr(6n, 0n), call("rt_rem_slot"), label("rt_jevp_de_adv"), movRm(0n, 5n, -88n), movMr(5n, -72n, 0n), movRm(8n, 5n, -48n), movRm(9n, 8n, 15n), movMr(5n, -48n, 9n), label("rt_jevp_d_loop"), movRm(8n, 5n, -48n), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_jevp_d_tail"), movRr(7n, 8n), call("rt_jev_memo_get"), cmpRi(2n, 0n), jcc("e", "rt_jevp_d_miss"), movMr(5n, -56n, 0n), jmp("rt_jevp_link_ret"), label("rt_jevp_d_miss"), movRi(11n, 24n), call("rt_jev_charge_r11"), movRi(7n, 7n), movRi(6n, 7n), call("rt_b_cons"), movMr(5n, -88n, 0n), movRm(7n, 5n, -48n), movRr(6n, 0n), call("rt_jev_memo_put"), movRm(0n, 5n, -88n), movRm(8n, 5n, -72n), cmpRi(8n, 7n), jcc("ne", "rt_jevp_dm_link"), movMr(5n, -64n, 0n), jmp("rt_jevp_dm_car"), label("rt_jevp_dm_link"), leaRm(7n, 8n, 15n), movRr(6n, 0n), call("rt_rem_slot"), label("rt_jevp_dm_car"), movRm(0n, 5n, -88n), movMr(5n, -72n, 0n), movRm(8n, 5n, -48n), movRm(7n, 8n, 7n), movRm(6n, 5n, -96n), movRm(2n, 5n, -104n), call("rt_jev_rec"), movRm(7n, 5n, -88n), addRi(7n, 7n), movRr(6n, 0n), call("rt_rem_slot"), movRm(8n, 5n, -48n), movRm(9n, 8n, 15n), movMr(5n, -48n, 9n), jmp("rt_jevp_d_loop"), label("rt_jevp_d_tail"), movRm(7n, 5n, -48n), movRm(6n, 5n, -96n), movRm(2n, 5n, -104n), call("rt_jev_rec"), movMr(5n, -56n, 0n), label("rt_jevp_link_ret"), movRm(0n, 5n, -56n), movRm(8n, 5n, -72n), cmpRi(8n, 7n), jcc("ne", "rt_jevp_lr_rem"), movMr(5n, -64n, 0n), jmp("rt_jevp_lr_done"), label("rt_jevp_lr_rem"), leaRm(7n, 8n, 15n), movRr(6n, 0n), call("rt_rem_slot"), label("rt_jevp_lr_done"), movRm(0n, 5n, -64n), xaRtEmitJevEpiDecOnto);
}

/** Combine clean-spine fast path and dirty-spine cloning for iterative cons-list evacuation. */
export function xaRtEmitJevPairBodyOnto(acc: unknown): unknown {
  return xaRtEmitJevPairDirtyOnto(xaRtEmitJevPairCleanOnto(acc));
}

/** Mirror the outer JIT globals range into TLS[480..488] on nested xa-jit-call so GC still scans outer globals. */
export function xaRtEmitJitcSave480Onto(acc: unknown): unknown {
  return xaAsm(acc, movRi(9n, 0n), movMr(5n, -160n, 9n), movRgs(8n, 480n), cmpRi(8n, 0n), jcc("ne", "rt_jitc_keep480"), movRm(8n, 5n, -120n), movGsr(480n, 8n), movRm(8n, 5n, -128n), movGsr(488n, 8n), movRi(9n, 1n), movMr(5n, -160n, 9n), label("rt_jitc_keep480"));
}

/** Clear the secondary JIT globals root range TLS[480..488] if installed by the current xa-jit-call frame. */
export function xaRtEmitJitcRst480Onto(acc: unknown): unknown {
  return xaAsm(acc, movRm(9n, 5n, -160n), cmpRi(9n, 0n), jcc("e", "rt_jitc_skipclr480"), movRi(9n, 0n), movGsr(480n, 9n), movGsr(488n, 9n), label("rt_jitc_skipclr480"));
}

/** Push a newly mmap'd 32 MiB JIT arena onto the per-thread TLS[400] arena chain for GC root scanning and error cleanup. */
export function xaRtEmitJitSetGs400Onto(acc: unknown): unknown {
  return xaAsm(acc, movMr(5n, -88n, 0n), movRi(8n, 0n), movMr(0n, 33554408n, 8n), movMr(0n, 33554416n, 8n), movRgs(8n, 400n), movMr(5n, -152n, 8n), movMr(0n, 33554424n, 8n), movGsr(400n, 0n));
}

/** Record a JIT arena's user-globals [start, end) pointers in its trailer words (+33554408/+33554416) for GC scanning. */
export function xaRtEmitJitStoreArenaGOnto(off: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, off), movMr(8n, 33554408n, 0n), movMr(8n, 33554416n, 1n));
}

/** Unmap the active 32 MiB JIT arena and pop it from the per-thread TLS[400] chain. */
export function xaRtEmitJitRstGs400Onto(acc: unknown): unknown {
  return xaAsm(acc, syscall(), movRm(8n, 5n, -152n), movGsr(400n, 8n));
}

/** Decrement the evacuation node-visit budget in TLS[472] and unwind with sandbox memory error if exhausted. */
export function xaRtEmitJevBudChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 472n), cmpRi(0n, 0n), jcc("e", "rt_jev_bud_ok"), subRi(0n, 1n), cmpRi(0n, 0n), jcc("le", "rt_sandbox_mem_err"), movGsr(472n, 0n), label("rt_jev_bud_ok"));
}

/** Verify the target export name argument to xa-jit-call is a tag-2 string. */
export function xaRtEmitJitcFnchkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_sb_fn_notstr"));
}

/** Reject target function names containing embedded NUL bytes in xa-jit-call. */
export function xaRtEmitJitcFnNonulOnto(acc: unknown): unknown {
  const buf = xaAsm(acc, movRm(7n, 5n, -48n));
  return xaAsm(buf, call("rt_check_no_nul"));
}

/** Evacuate a HAMT map wrapper and its root trie node out of an expiring JIT arena (copying lazily only if needed). */
export function xaRtEmitJevMapOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitJevProIncOnto(6n, 24n), movMr(5n, -40n, 7n), movMr(5n, -64n, 6n), movMr(5n, -72n, 2n), movRr(8n, 7n), subRi(8n, 5n), cmpRr(8n, 6n), jcc("b", "rt_jev_m_gc"), cmpRr(8n, 2n), jcc("ae", "rt_jev_m_gc"), movRi(7n, 24n), xaRtEmitJevAllocRdiOnto, movRi(2n, 6312n), movMr(0n, 0n, 2n), movRm(8n, 5n, -40n), movRm(2n, 8n, 3n), movMr(0n, 8n, 2n), movRi(2n, 7n), movMr(0n, 16n, 2n), addRi(0n, 5n), movMr(5n, -56n, 0n), movRm(7n, 5n, -40n), movRr(6n, 0n), call("rt_jev_memo_put"), movRm(8n, 5n, -40n), movRm(7n, 8n, 11n), movRm(6n, 5n, -64n), movRm(2n, 5n, -72n), call("rt_jev_rec"), movRm(7n, 5n, -56n), addRi(7n, 11n), movRr(6n, 0n), call("rt_rem_slot"), movRm(0n, 5n, -56n), xaRtEmitJevEpiDecOnto, label("rt_jev_m_gc"), movRm(7n, 7n, 11n), call("rt_jev_rec"), movMr(5n, -48n, 0n), movRm(8n, 5n, -40n), movRm(9n, 8n, 11n), cmpRr(0n, 9n), jcc("ne", "rt_jev_mnew"), movRr(7n, 8n), movRr(6n, 8n), call("rt_jev_memo_put"), movRm(0n, 5n, -40n), xaRtEmitJevEpiDecOnto, label("rt_jev_mnew"), movRi(7n, 24n), xaRtEmitJevAllocRdiOnto, movRi(2n, 6312n), movMr(0n, 0n, 2n), movRm(8n, 5n, -40n), movRm(2n, 8n, 3n), movMr(0n, 8n, 2n), movRi(2n, 7n), movMr(0n, 16n, 2n), addRi(0n, 5n), movMr(5n, -56n, 0n), leaRm(7n, 0n, 11n), movRm(6n, 5n, -48n), call("rt_rem_slot"), movRm(7n, 5n, -40n), movRm(6n, 5n, -56n), call("rt_jev_memo_put"), movRm(0n, 5n, -56n), xaRtEmitJevEpiDecOnto);
}

/** Evacuate vectors and HAMT interior nodes out of a JIT arena using lazy copy-on-change and memoization. */
export function xaRtEmitJevVhOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_jev_hnode"), xaRtEmitJevProIncOnto(7n, 64n), movMr(5n, -40n, 7n), movMr(5n, -48n, 7n), movMr(5n, -72n, 6n), movMr(5n, -80n, 2n), movRm(1n, 7n, -5n), movMr(5n, -120n, 1n), movRm(8n, 7n, 3n), movMr(5n, -128n, 8n), shrRi(1n, 8n), subRi(1n, 16n), shrRi(1n, 3n), movMr(5n, -88n, 1n), shlRi(1n, 3n), addRi(1n, 16n), movMr(5n, -96n, 1n), jmp("rt_jev_vh_common"), label("rt_jev_vec"), xaRtEmitJevProIncOnto(7n, 64n), movMr(5n, -40n, 7n), movMr(5n, -48n, 7n), movMr(5n, -72n, 6n), movMr(5n, -80n, 2n), movRm(1n, 7n, 3n), movMr(5n, -88n, 1n), movMr(5n, -128n, 1n), shlRi(1n, 3n), addRi(1n, 16n), movMr(5n, -96n, 1n), shlRi(1n, 8n), orRi(1n, 104n), movMr(5n, -120n, 1n), label("rt_jev_vh_common"), movRi(0n, 0n), movMr(5n, -112n, 0n), movRm(8n, 5n, -40n), subRi(8n, 5n), movRm(6n, 5n, -72n), cmpRr(8n, 6n), jcc("b", "rt_jev_vh_loop_init"), movRm(2n, 5n, -80n), cmpRr(8n, 2n), jcc("ae", "rt_jev_vh_loop_init"), movRm(7n, 5n, -96n), xaRtEmitJevAllocRdiOnto, movRm(1n, 5n, -120n), movMr(0n, 0n, 1n), movRm(1n, 5n, -128n), movMr(0n, 8n, 1n), movRm(1n, 5n, -88n), movRi(8n, 0n), movRi(9n, 7n), leaRm(10n, 0n, 16n), label("rt_jev_vh_z0"), cmpRr(8n, 1n), jcc("ae", "rt_jev_vh_zd0"), movXr64(10n, 8n, 9n), addRi(8n, 1n), jmp("rt_jev_vh_z0"), label("rt_jev_vh_zd0"), addRi(0n, 5n), movMr(5n, -48n, 0n), movRi(1n, 1n), movMr(5n, -112n, 1n), movRm(7n, 5n, -40n), movRr(6n, 0n), call("rt_jev_memo_put"), label("rt_jev_vh_loop_init"), movRi(0n, 0n), movMr(5n, -104n, 0n), label("rt_jev_vh_loop"), movRm(8n, 5n, -104n), movRm(1n, 5n, -88n), cmpRr(8n, 1n), jcc("ae", "rt_jev_vh_ret"), movRm(9n, 5n, -40n), leaRm(9n, 9n, 11n), movRx64(7n, 9n, 8n), movRm(6n, 5n, -72n), movRm(2n, 5n, -80n), call("rt_jev_rec"), movMr(5n, -56n, 0n), movRm(8n, 5n, -112n), cmpRi(8n, 0n), jcc("ne", "rt_jev_vh_write"), movRm(9n, 5n, -40n), leaRm(9n, 9n, 11n), movRm(10n, 5n, -104n), movRx64(9n, 9n, 10n), cmpRr(0n, 9n), jcc("e", "rt_jev_vh_next"), movRm(7n, 5n, -96n), xaRtEmitJevAllocRdiOnto, movRm(1n, 5n, -120n), movMr(0n, 0n, 1n), movRm(1n, 5n, -128n), movMr(0n, 8n, 1n), movRm(1n, 5n, -88n), movRi(8n, 0n), movRi(9n, 7n), leaRm(10n, 0n, 16n), label("rt_jev_vh_zg"), cmpRr(8n, 1n), jcc("ae", "rt_jev_vh_zdg"), movXr64(10n, 8n, 9n), addRi(8n, 1n), jmp("rt_jev_vh_zg"), label("rt_jev_vh_zdg"), addRi(0n, 5n), movMr(5n, -48n, 0n), movRi(1n, 1n), movMr(5n, -112n, 1n), movRi(0n, 0n), movMr(5n, -120n, 0n), label("rt_jev_vh_cp"), movRm(8n, 5n, -120n), movRm(1n, 5n, -104n), cmpRr(8n, 1n), jcc("ae", "rt_jev_vh_write"), movRm(9n, 5n, -40n), leaRm(9n, 9n, 11n), movRx64(6n, 9n, 8n), movRm(10n, 5n, -48n), leaRm(10n, 10n, 11n), shlRi(8n, 3n), addRr(10n, 8n), movRr(7n, 10n), call("rt_rem_slot"), movRm(8n, 5n, -120n), addRi(8n, 1n), movMr(5n, -120n, 8n), jmp("rt_jev_vh_cp"), label("rt_jev_vh_write"), movRm(8n, 5n, -104n), movRm(9n, 5n, -48n), leaRm(9n, 9n, 11n), shlRi(8n, 3n), addRr(9n, 8n), movRr(7n, 9n), movRm(6n, 5n, -56n), call("rt_rem_slot"), label("rt_jev_vh_next"), movRm(8n, 5n, -104n), addRi(8n, 1n), movMr(5n, -104n, 8n), jmp("rt_jev_vh_loop"), label("rt_jev_vh_ret"), movRm(8n, 5n, -40n), subRi(8n, 5n), movRm(6n, 5n, -72n), cmpRr(8n, 6n), jcc("b", "rt_jev_vh_mput"), movRm(2n, 5n, -80n), cmpRr(8n, 2n), jcc("b", "rt_jev_vh_done"), label("rt_jev_vh_mput"), movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), call("rt_jev_memo_put"), label("rt_jev_vh_done"), movRm(0n, 5n, -48n), xaRtEmitJevEpiDecOnto);
}

/** Emit rt_jit_evacuate_val and rt_b_xa_jit_call: compile forms into a W^X 32 MiB arena (<2 GiB), run export, evacuate result, and unmap. */
export function xaRtEmitJitCallOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitJevHelpersOnto, xaRtEmitJevBoxesOnto, label("rt_jit_evacuate_val"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 0n), jcc("e", "rt_jev_same"), cmpRi(0n, 7n), jcc("e", "rt_jev_same"), cmpRi(0n, 3n), jcc("e", "rt_jev_same"), xaRtProWith(4n, 8n), call("rt_jev_rec"), movMr(5n, -40n, 0n), call("rt_jev_memo_end"), movRm(0n, 5n, -40n), xaRtEpiOnto, label("rt_jev_rec"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 0n), jcc("e", "rt_jev_same"), cmpRi(0n, 7n), jcc("e", "rt_jev_same"), cmpRi(0n, 3n), jcc("e", "rt_jev_same"), xaRtEmitJevBudChkOnto, movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("e", "rt_jev_str"), cmpRi(0n, 1n), jcc("e", "rt_jev_p_entry"), cmpRi(0n, 5n), xaRtEmitJevDispatchOnto, movRr(0n, 7n), ret(), label("rt_jev_str"), movRr(8n, 7n), subRi(8n, 2n), cmpRr(8n, 6n), jcc("b", "rt_jev_same"), cmpRr(8n, 2n), jcc("ae", "rt_jev_same"), push(7n), push(6n), push(2n), call("rt_jev_memo_get"), cmpRi(2n, 0n), pop(2n), pop(6n), pop(7n), jcc("ne", "rt_jev_ret_rax"), xaRtProWith(5n, 0n), movMr(5n, -40n, 7n), movRm(6n, 7n, 6n), leaRm(7n, 7n, 14n), xaRtEmitJevStrChargeOnto, call("rt_str_from_buf"), movMr(5n, -48n, 0n), movRm(7n, 5n, -40n), movRr(6n, 0n), call("rt_jev_memo_put"), movRm(0n, 5n, -48n), xaRtEpiOnto, label("rt_jev_same"), movRr(0n, 7n), label("rt_jev_ret_rax"), ret(), label("rt_jev_p_entry"), push(7n), push(6n), push(2n), call("rt_jev_memo_get"), cmpRi(2n, 0n), pop(2n), pop(6n), pop(7n), jcc("ne", "rt_jev_ret_rax"), label("rt_jev_pair"), xaRtEmitJevPairBodyOnto, label("rt_jev_tag5"), movRm(0n, 7n, -5n), andRi(0n, 248n), xaRtEmitJevTag5ExtOnto, jcc("ne", "rt_jev_same"), label("rt_jev_t5_memo"), push(7n), push(6n), push(2n), call("rt_jev_memo_get"), cmpRi(2n, 0n), pop(2n), pop(6n), pop(7n), jcc("ne", "rt_jev_ret_rax"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("e", "rt_jev_vec"), cmpRi(0n, 232n), jcc("e", "rt_jev_hnode"), cmpRi(0n, 168n), jcc("ne", "rt_jev_tagbox"), xaRtEmitJevMapOnto, xaRtEmitJevVhOnto, label("rt_b_xa_jit_call"), xaRtEmitJcSbChkOnto, xaRtEmitJitcFnchkOnto, xaRtProWith(9n, 80n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), movRi(0n, 0n), movRipr("rt_flag_pure_binary", 0n), xaRtEmitJitcFnNonulOnto, movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 33554432n), movRi(2n, 3n), movRi(10n, 98n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_rc_jit_oom"), movRi(1n, 2147483648n), cmpRr(0n, 1n), jcc("ae", "rt_rc_jit_unmap_oom"), xaRtEmitJitSetGs400Onto, call("rt_build_jit_symalist"), movMr(5n, -64n, 0n), movRm(7n, 5n, -88n), shlRi(7n, 3n), movRi(6n, 7n), call("rt_b_cons"), movMr(5n, -72n, 0n), movRm(7n, 5n, -64n), movRm(6n, 5n, -72n), call("rt_b_cons"), movMr(5n, -72n, 0n), movRm(7n, 5n, -40n), movRm(6n, 5n, -72n), call("rt_b_cons"), movMr(5n, -72n, 0n), leaRip(7n, "xa_exports_table"), leaRip(6n, "rt_name_jit_comp"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_err_nojit"), movRr(7n, 0n), movRm(6n, 5n, -72n), call("rt_apply_list"), movMr(5n, -72n, 0n), movRr(11n, 0n), movRm(0n, 11n, 7n), sarRi(0n, 3n), cmpRi(0n, 33554408n), jcc("a", "rt_rc_jit_oom"), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), movMr(5n, -112n, 0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), movMr(5n, -104n, 0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), movMr(5n, -96n, 0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), push(0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), push(0n), movRm(11n, 11n, 15n), movRm(6n, 11n, 7n), movRm(7n, 5n, -88n), xaRtEmitUnpackJit32Onto, movRi(0n, 10n), movRm(7n, 5n, -88n), movRm(6n, 5n, -112n), movRi(2n, 5n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_rc_jit_oom"), movRgs(8n, 280n), movMr(5n, -120n, 8n), movRgs(8n, 288n), movMr(5n, -128n, 8n), movRgs(8n, 296n), movMr(5n, -136n, 8n), movRgs(8n, 304n), movMr(5n, -144n, 8n), xaRtEmitJitcSave480Onto, pop(1n), pop(0n), movGsr(280n, 0n), movGsr(288n, 1n), xaRtEmitJitStoreArenaGOnto(-88n), movRm(0n, 5n, -96n), movGsr(296n, 0n), movRm(11n, 5n, -104n), movGsr(304n, 11n), callR(11n), movRm(7n, 5n, -96n), movRm(6n, 5n, -48n), leaRm(6n, 6n, 14n), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rc_notfound"), movRr(7n, 0n), movRm(6n, 5n, -56n), call("rt_apply_list"), movMr(5n, -80n, 0n), movRr(7n, 0n), movRm(6n, 5n, -88n), movRr(2n, 6n), addRi(2n, 33554432n), xaRtEmitJevCallResetOnto, movMr(5n, -80n, 0n), xaRtEmitJitcEvacStashOnto, movRm(8n, 5n, -120n), movGsr(280n, 8n), movRm(8n, 5n, -128n), movGsr(288n, 8n), movRm(8n, 5n, -136n), movGsr(296n, 8n), movRm(8n, 5n, -144n), xaRtEmitJitcRst480Onto, movGsr(304n, 8n), movRi(0n, 11n), movRm(7n, 5n, -88n), movRi(6n, 33554432n), xaRtEmitJitRstGs400Onto, movRm(0n, 5n, -80n), xaRtEpiOnto);
}

/** Emit rt_write_json_cstr, rt_print_profile (top-25 RDTSC table in text or JSON), and rt_run_comp_daemon (persistent prefix-cached compiler server). */
export function xaRtEmitProfileDaemonOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_write_json_cstr"), xaRtProWith(3n, 48n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRi(0n, 0n), movMr(5n, -56n, 0n), movMr(5n, -64n, 0n), label("rt_wjc_loop"), movRm(8n, 5n, -48n), movRm(9n, 5n, -64n), movzxRx8(0n, 8n, 9n), cmpRi(0n, 0n), jcc("e", "rt_wjc_end"), cmpRi(0n, 34n), jcc("e", "rt_wjc_esc"), cmpRi(0n, 92n), jcc("e", "rt_wjc_esc"), cmpRi(0n, 32n), jcc("b", "rt_wjc_ctrl"), cmpRi(0n, 127n), jcc("e", "rt_wjc_ctrl"), addRi(9n, 1n), movMr(5n, -64n, 9n), jmp("rt_wjc_loop"), label("rt_wjc_ctrl"), movRm(10n, 5n, -56n), movRr(2n, 9n), subRr(2n, 10n), cmpRi(2n, 0n), jcc("le", "rt_wjc_cq"), movRm(7n, 5n, -40n), movRr(6n, 8n), addRr(6n, 10n), call("rt_write_all"), label("rt_wjc_cq"), movRm(8n, 5n, -48n), movRm(9n, 5n, -64n), movzxRx8(0n, 8n, 9n), movRi(1n, 92n), movMr8(5n, -72n, 1n), movRi(1n, 117n), movMr8(5n, -71n, 1n), movRi(1n, 48n), movMr8(5n, -70n, 1n), movMr8(5n, -69n, 1n), movRr(1n, 0n), shrRi(1n, 4n), andRi(1n, 15n), cmpRi(1n, 10n), jcc("b", "rt_wjc_hi_d"), addRi(1n, 39n), label("rt_wjc_hi_d"), addRi(1n, 48n), movMr8(5n, -68n, 1n), movRr(1n, 0n), andRi(1n, 15n), cmpRi(1n, 10n), jcc("b", "rt_wjc_lo_d"), addRi(1n, 39n), label("rt_wjc_lo_d"), addRi(1n, 48n), movMr8(5n, -67n, 1n), movRm(7n, 5n, -40n), leaRm(6n, 5n, -72n), movRi(2n, 6n), call("rt_write_all"), jmp("rt_wjc_next"), label("rt_wjc_esc"), movRm(10n, 5n, -56n), movRr(2n, 9n), subRr(2n, 10n), cmpRi(2n, 0n), jcc("le", "rt_wjc_escout"), movRm(7n, 5n, -40n), movRr(6n, 8n), addRr(6n, 10n), call("rt_write_all"), label("rt_wjc_escout"), movRm(8n, 5n, -48n), movRm(9n, 5n, -64n), movzxRx8(0n, 8n, 9n), cmpRi(0n, 34n), jcc("ne", "rt_wjc_escbs"), leaRip(6n, "rt_msg_profj_esc_q"), jmp("rt_wjc_escdone"), label("rt_wjc_escbs"), leaRip(6n, "rt_msg_profj_esc_bs"), label("rt_wjc_escdone"), movRm(7n, 5n, -40n), call("rt_write_cstr"), label("rt_wjc_next"), movRm(9n, 5n, -64n), addRi(9n, 1n), movMr(5n, -64n, 9n), movMr(5n, -56n, 9n), jmp("rt_wjc_loop"), label("rt_wjc_end"), movRm(10n, 5n, -56n), movRr(2n, 9n), subRr(2n, 10n), cmpRi(2n, 0n), jcc("le", "rt_wjc_done"), movRm(7n, 5n, -40n), movRr(6n, 8n), addRr(6n, 10n), call("rt_write_all"), label("rt_wjc_done"), xaRtEpiOnto, label("rt_print_profile"), xaRtProWith(3n, 32n), movRi(0n, 0n), movMr(5n, -56n, 0n), movRrip(1n, "rt_opt_profjson"), cmpRi(1n, 0n), jcc("ne", "rt_prof_jhdr"), leaRip(8n, "xa_prof_table"), movRm(0n, 8n, 0n), cmpRi(0n, 0n), jcc("e", "rt_prof_done"), movRi(7n, 2n), leaRip(6n, "rt_msg_prof_hdr"), call("rt_write_cstr"), jmp("rt_prof_init"), label("rt_prof_jhdr"), movRi(7n, 2n), leaRip(6n, "rt_msg_profj_hdr"), call("rt_write_cstr"), leaRip(8n, "xa_prof_table"), movRm(0n, 8n, 0n), cmpRi(0n, 0n), jcc("e", "rt_prof_end_chk"), label("rt_prof_init"), movRi(0n, 0n), movMr(5n, -40n, 0n), label("rt_prof_top"), movRm(0n, 5n, -40n), cmpRi(0n, 25n), jcc("ae", "rt_prof_end_chk"), leaRip(8n, "xa_prof_table"), movRi(9n, 0n), movRi(10n, -1n), label("rt_prof_scan"), movRm(0n, 8n, 0n), cmpRi(0n, 0n), jcc("e", "rt_prof_emit"), movRm(1n, 8n, 8n), cmpRi(1n, 0n), jcc("le", "rt_prof_snxt"), movRm(2n, 8n, 16n), cmpRr(2n, 10n), jcc("le", "rt_prof_snxt"), movRr(10n, 2n), movRr(9n, 8n), label("rt_prof_snxt"), addRi(8n, 24n), jmp("rt_prof_scan"), label("rt_prof_emit"), cmpRi(9n, 0n), jcc("e", "rt_prof_end_chk"), movMr(5n, -48n, 9n), movRrip(0n, "rt_opt_profjson"), cmpRi(0n, 0n), jcc("ne", "rt_prof_emit_json"), movRi(7n, 2n), leaRip(6n, "rt_msg_bt_at"), call("rt_write_cstr"), movRm(9n, 5n, -48n), movRi(7n, 2n), movRm(6n, 9n, 0n), call("rt_write_cstr"), movRi(7n, 2n), leaRip(6n, "rt_msg_prof_calls"), call("rt_write_cstr"), movRm(9n, 5n, -48n), movRi(7n, 2n), movRm(6n, 9n, 8n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_prof_cyc"), call("rt_write_cstr"), movRm(9n, 5n, -48n), movRi(7n, 2n), movRm(6n, 9n, 16n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), jmp("rt_prof_clear"), label("rt_prof_emit_json"), movRm(0n, 5n, -56n), cmpRi(0n, 0n), jcc("e", "rt_pej_item"), movRi(7n, 2n), leaRip(6n, "rt_msg_profj_comma"), call("rt_write_cstr"), label("rt_pej_item"), movRm(0n, 5n, -56n), addRi(0n, 1n), movMr(5n, -56n, 0n), movRi(7n, 2n), leaRip(6n, "rt_msg_profj_fn"), call("rt_write_cstr"), movRm(9n, 5n, -48n), movRi(7n, 2n), movRm(6n, 9n, 0n), call("rt_write_json_cstr"), movRi(7n, 2n), leaRip(6n, "rt_msg_profj_calls"), call("rt_write_cstr"), movRm(9n, 5n, -48n), movRi(7n, 2n), movRm(6n, 9n, 8n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_profj_cyc"), call("rt_write_cstr"), movRm(9n, 5n, -48n), movRi(7n, 2n), movRm(6n, 9n, 16n), movRi(2n, 1n), call("rt_write_u64"), movRi(7n, 2n), leaRip(6n, "rt_msg_profj_rbrace"), call("rt_write_cstr"), label("rt_prof_clear"), movRm(9n, 5n, -48n), movRi(0n, 0n), movMr(9n, 8n, 0n), movRm(0n, 5n, -40n), addRi(0n, 1n), movMr(5n, -40n, 0n), jmp("rt_prof_top"), label("rt_prof_end_chk"), movRrip(0n, "rt_opt_profjson"), cmpRi(0n, 0n), jcc("e", "rt_prof_done"), movRi(7n, 2n), leaRip(6n, "rt_msg_profj_end"), call("rt_write_cstr"), label("rt_prof_done"), xaRtEpiOnto, label("rt_run_comp_daemon"), xaRtProWith(10n, 32n), leaRip(7n, "xa_exports_table"), leaRip(6n, "rt_name_pfx_build"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rp_badfn"), movRr(7n, 0n), movRi(6n, 7n), call("rt_apply_list"), movMr(5n, -40n, 0n), leaRip(7n, "xa_exports_table"), leaRip(6n, "rt_name_comp_pfx"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rp_badfn"), movMr(5n, -88n, 0n), label("rt_cd_loop"), call("rt_b_read_line"), cmpRi(0n, 7n), jcc("e", "rt_cd_done"), movMr(5n, -48n, 0n), movRm(10n, 0n, 6n), cmpRi(10n, 0n), jcc("e", "rt_cd_loop"), movMr(5n, -112n, 10n), leaRm(8n, 0n, 14n), movzxRm8(2n, 8n, 0n), cmpRi(2n, 113n), jcc("e", "rt_cd_done"), movRi(11n, 0n), cmpRi(2n, 109n), jcc("ne", "rt_cd_sm"), movRi(11n, 1n), label("rt_cd_sm"), movMr(5n, -120n, 11n), movRi(9n, 0n), label("rt_cd_s1"), cmpRr(9n, 10n), jcc("ae", "rt_cd_loop"), movzxRx8(2n, 8n, 9n), cmpRi(2n, 9n), jcc("e", "rt_cd_f1"), cmpRi(2n, 32n), jcc("e", "rt_cd_f1"), addRi(9n, 1n), jmp("rt_cd_s1"), label("rt_cd_f1"), movMr(5n, -96n, 9n), addRi(9n, 1n), label("rt_cd_s2"), cmpRr(9n, 10n), jcc("ae", "rt_cd_loop"), movzxRx8(2n, 8n, 9n), cmpRi(2n, 9n), jcc("e", "rt_cd_f2"), cmpRi(2n, 32n), jcc("e", "rt_cd_f2"), addRi(9n, 1n), jmp("rt_cd_s2"), label("rt_cd_f2"), movMr(5n, -104n, 9n), movRm(7n, 5n, -48n), movRm(6n, 5n, -96n), addRi(6n, 1n), shlRi(6n, 3n), movRr(2n, 9n), shlRi(2n, 3n), call("rt_b_substring"), movMr(5n, -56n, 0n), movRm(7n, 5n, -48n), movRm(6n, 5n, -104n), addRi(6n, 1n), shlRi(6n, 3n), movRm(2n, 5n, -112n), shlRi(2n, 3n), call("rt_b_substring"), movMr(5n, -64n, 0n), movRm(0n, 5n, -120n), cmpRi(0n, 0n), jcc("ne", "rt_cd_man"), movRm(7n, 5n, -56n), call("rt_b_read_file"), movRr(7n, 0n), call("rt_parse_lisp"), movMr(5n, -72n, 0n), jmp("rt_cd_comp"), label("rt_cd_man"), movRm(7n, 5n, -56n), leaRm(7n, 7n, 14n), call("rt_load_lisp_manifest"), movMr(5n, -72n, 0n), label("rt_cd_comp"), movRm(7n, 5n, -40n), movRi(6n, 7n), call("rt_b_cons"), movRr(6n, 0n), movRm(7n, 5n, -72n), call("rt_b_cons"), movRr(6n, 0n), movRm(7n, 5n, -88n), call("rt_apply_list"), movMr(5n, -80n, 0n), movRm(7n, 5n, -64n), leaRm(7n, 7n, 14n), movRr(6n, 0n), call("rt_write_elf_raw"), movRi(7n, 1n), leaRip(6n, "rt_msg_ok_pfx"), call("rt_write_cstr"), movRm(8n, 5n, -64n), movRm(2n, 8n, 6n), leaRm(6n, 8n, 14n), movRi(7n, 1n), call("rt_write_all"), movRi(7n, 1n), leaRip(6n, "rt_msg_nl"), call("rt_write_cstr"), jmp("rt_cd_loop"), label("rt_cd_done"), xaRtEpiOnto);
}

/** Emit rt_alloc_slow's normal path: retry nursery bump after rt_gc, allocate >half-nursery objects directly in old space, and re-cap sandbox r13. */
export function xaRtEmitAllocSlowNormOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_as_normal"), movRgs(0n, 32n), shrRi(0n, 1n), cmpRr(7n, 0n), jcc("a", "rt_alloc_large"), xaRtEmitArenaGrowOnto, label("rt_alloc_retry"), movRm(7n, 5n, -40n), call("rt_gc"), movRm(7n, 5n, -40n), movRr(0n, 12n), addRr(0n, 7n), cmpRr(0n, 13n), jcc("a", "rt_alloc_retry"), movRr(1n, 12n), movRr(12n, 0n), movRr(0n, 1n), jmp("rt_as_done"), label("rt_alloc_large"), movRm(7n, 5n, -40n), movRgs(1n, 56n), addRr(1n, 7n), movRgs(2n, 48n), cmpRr(1n, 2n), jcc("be", "rt_al_bump"), call("rt_gc"), movRm(7n, 5n, -40n), label("rt_al_bump"), movRgs(0n, 56n), movRr(1n, 0n), addRr(1n, 7n), movGsr(56n, 1n), movRgs(2n, 176n), addRr(2n, 7n), movGsr(176n, 2n), label("rt_as_done"), movRgs(1n, 320n), cmpRi(1n, 2n), jcc("ne", "rt_as_epi"), label("rt_as_sb_cap"), movGsr(368n, 13n), movGsr(408n, 12n), movRr(1n, 13n), subRr(1n, 12n), movRgs(2n, 336n), cmpRr(1n, 2n), jcc("be", "rt_as_epi"), movRr(13n, 12n), addRr(13n, 2n), label("rt_as_epi"), xaRtEpiOnto);
}

/**
 * with-arena region growth: when the main-thread nursery is exhausted while a with-arena frame is open (outside the
 * sandbox), raise the young-space end TLS[24] and r13 by one nursery size (capped at rt_nur_rsv_end) and retry the
 * bump instead of collecting, so the scope's temporaries are never copied and its O(1) exit reset stays valid. Once
 * the reservation is used up this falls through to the normal GC; the outermost scope's reset or the next GC shrinks
 * the nursery back (xa-rt-emit-arena-exit-shrink-onto, xa-rt-emit-gc-nursery-shrink-onto).
 */
export function xaRtEmitArenaGrowOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 65496n), cmpRi(0n, 0n), jcc("e", "rt_alloc_retry"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_alloc_retry"), movRgs(0n, 16n), movRrip(1n, "rt_nur_rsv_base"), cmpRr(0n, 1n), jcc("ne", "rt_alloc_retry"), movRrip(1n, "rt_nur_rsv_end"), movRgs(0n, 24n), cmpRr(0n, 1n), jcc("ae", "rt_alloc_retry"), movRgs(2n, 32n), addRr(0n, 2n), cmpRr(0n, 1n), cmovcc("a", 0n, 1n), movGsr(24n, 0n), movRr(13n, 0n), movRm(7n, 5n, -40n), movRr(0n, 12n), addRr(0n, 7n), cmpRr(0n, 13n), jcc("a", "rt_alloc_retry"), movRr(1n, 12n), movRr(12n, 0n), movRr(0n, 1n), jmp("rt_as_done"));
}

/**
 * After a collection of the main-thread nursery (r14 = its base), drop any with-arena growth: young space ends again
 * at base + TLS[32] (r15 and TLS[24]); everything that lived in the grown part has just been promoted. Skipped while a
 * sandbox is active (TLS[320] = 2): its exit restores r13 from TLS[368], saved against the unshrunk TLS[24].
 */
export function xaRtEmitGcNurseryShrinkOnto(lbl: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRrip(0n, "rt_nur_rsv_base"), cmpRr(0n, 14n), jcc("ne", lbl), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", lbl), movRgs(15n, 32n), addRr(15n, 14n), movGsr(24n, 15n), label(lbl));
}

/** Probe thread stack limit TLS[504] at the entry of rt_alloc_slow before opening a GC frame. */
export function xaRtEmitAllocSlowStkchkOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_alloc_slow"), movRgs(0n, 504n), cmpRi(0n, 0n), jcc("e", "rt_as_stkok"), cmpRr(4n, 0n), jcc("be", "rt_sb_stack_err"), label("rt_as_stkok"));
}

/** Emit rt_alloc_slow: enforce sandbox remaining memory budget (TLS[336]) before falling through to GC or large-object old-space allocation. */
export function xaRtEmitAllocSlowOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitAllocSlowStkchkOnto, xaRtProWith(3n, 16n), movMr(5n, -40n, 7n), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_as_normal"), cmpRi(7n, 0n), jcc("l", "rt_sandbox_mem_err"), movRr(1n, 12n), movRgs(8n, 408n), subRr(1n, 8n), movRgs(2n, 336n), cmpRr(1n, 2n), jcc("a", "rt_sandbox_mem_err"), subRr(2n, 1n), cmpRr(7n, 2n), jcc("a", "rt_sandbox_mem_err"), subRr(2n, 7n), movGsr(336n, 2n), movRgs(13n, 368n), movRr(8n, 13n), subRr(8n, 12n), cmpRr(7n, 8n), jcc("a", "rt_as_normal"), movRr(0n, 12n), addRr(12n, 7n), jmp("rt_as_sb_cap"), xaRtEmitAllocSlowNormOnto);
}

/**
 * AUTHORITATIVE per-thread TLS (gs) layout. One mmap of xa-rt-tls-size bytes per thread (main, actor, pool worker via
 * rt_init_thread_tls; TCP accept/reader threads in xa_rt_actors map the same size), gs:0 = block base.
 *   [0..511]        fixed slots (heap/GC/sandbox/actor/io state; all 64 words are in use, plus the mv-root slots)
 *   [512..8703]     extra call arguments (max 1030 args)
 *   [8704..63391]   catch-return record table, 32-byte records (prev, rbp, rsp, handler); records are linked by prev, and
 *                   after the last record of this segment (63360) the next one goes to the overflow segment at 66624
 *                   (see below). gs:208 = innermost record, 0 = none. User catch-return / xa-try / xa-jit-sandbox
 *                   records stop at the end of this segment (1709 records, the documented limit: error "Catch-return nesting
 *                   depth exceeded"); task barriers (rt_call_clo_task) alone may continue into the overflow segment
 *   [63392..63399]  actor error hook (rt_actor_catch or 0)
 *   [63400..63407]  sandbox sort-keys function pointer (map-keys in a sandbox, installed by xa_init_program)
 *   [63408..63423]  reserved
 *   [63424..65471]  arena stack, 64 x 32 bytes
 *   [65472..65535]  sandbox stack limit (65472), arena/fd/sandbox fields 65480..65528
 *   [65536..66559]  error-message scratch buffer, 1024 bytes (xa-rt-ef-buf)
 *   [66560..66623]  error-message scratch words (xa-rt-ef-st/ld n = 0..7)
 *   [66624..69631]  catch-return overflow segment, 94 records (see above)
 *   [69632..69639]  jev_ht_ptr (raw mmap pointer for rt_jit_evacuate_val memo table, 0 when inactive)
 *   [69640..69647]  jev_ht_bytes (raw mmap byte size for jev_ht_ptr, 0 when inactive)
 *   [69648..69655]  jev_vals_vec (GC-rooted val vector for jev memo entries, 7=nil when inactive)
 *   [69656..69663]  xfer_unwind_img (task-value image rt_fatal frees when it unwinds out of an unpack, 0 when none)
 *   [69664..73727]  reserved
 * The error scratch and the sort-keys pointer used to sit INSIDE the catch-return table (60416..61471, 61472), so a
 * catch-return nest deeper than ~1616 had its records overwritten by error-message bytes (segfault / jump to message
 * bytes). The sort-keys pointer now lives in the spare words of the actor-hook slot (inside the old 64 KiB core, which
 * keeps compiler-generated code that runs inside a stage-1 compiler built by the previous compiler valid), the error
 * scratch past the old block; the table keeps its documented maximum depth of 1709.
 * xa-rt-tls-size checks the ordering below whenever the runtime is emitted, so a future overlap fails the build.
 * Byte offset (65536) of the 1024-byte per-thread error-formatting scratch buffer in TLS.
 */
export function xaRtTlsErrbufOff(): unknown {
  return 65536n;
}

/** Byte offset (66560) of the 8 error-formatting scratch qwords in TLS. */
export function xaRtTlsEfwOff(): unknown {
  return 66560n;
}

/** Byte offset (63400) of the sandbox map-keys sorter function pointer in TLS. */
export function xaRtTlsSortkeysOff(): unknown {
  return 63400n;
}

/** Compile-time assertion proving all fixed, call-arg, catch-return, arena, scratch, overflow, and jev TLS regions are non-overlapping within 73728 bytes. */
export function xaRtTlsLayoutOk(): unknown {
  return (al_bool(((512n + 8192n) <= 8704n)) && (al_bool(((8704n + (32n * 1709n)) <= 63392n)) && (al_bool(((63392n + 8n) <= xaRtTlsSortkeysOff())) && (al_bool(((xaRtTlsSortkeysOff() + 8n) <= 63424n)) && (al_bool(((63424n + (64n * 32n)) <= 65472n)) && (al_bool((65536n <= xaRtTlsErrbufOff())) && (al_bool(((xaRtTlsErrbufOff() + 1024n) <= xaRtTlsEfwOff())) && (al_bool(((xaRtTlsEfwOff() + 64n) <= 66624n)) && (al_bool(((66624n + (32n * 94n)) <= 69632n)) && (al_bool(((69632n + 24n) <= 69656n)) && al_bool(((69656n + 8n) <= 73728n))))))))))));
}

/** Return the verified per-thread TLS mmap size (73728 bytes), failing compilation if TLS regions overlap. */
export function xaRtTlsSize(): unknown {
  if (al_truthy(xaRtTlsLayoutOk())) {
    return 73728n;
  } else {
    throw new Error("Compiler error: TLS layout areas overlap");
  }
}

/** Emit rt_fatal entry: clean up jev memo table and redirect to sandbox/try unwind (TLS[320]!=0) or actor crash hook (TLS[63392]!=0). */
export function xaRtEmitFatalEntryOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_fatal"), call("rt_jev_memo_end"), call("rt_xfer_unwind_end"), movRgs(0n, 320n), cmpRi(0n, 0n), jcc("ne", "rt_sb_unwind_cstr"), movRgs(0n, 63392n), cmpRi(0n, 0n), jcc("ne", "rt_actor_catch"));
}

/** Emit rt_b_error entry: route user (error ...) calls to sandbox/try unwind or actor crash handler before normal stderr exit. */
export function xaRtEmitErrorEntryOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_error"), movRgs(0n, 320n), cmpRi(0n, 0n), jcc("ne", "rt_b_error_sb"), movRgs(0n, 63392n), cmpRi(0n, 0n), jcc("e", "rt_b_error_normal"), call("rt_jev_memo_end"), jmp("rt_actor_catch"), label("rt_b_error_normal"));
}

/** Close any open file descriptor tracked in TLS[65520] during sandbox/try unwinding to prevent fd leaks. */
export function xaRtEmitSbCloseFdOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(8n, 65520n), cmpRi(8n, 0n), jcc("e", "rt_sbl_fd_ok"), push(7n), movRi(9n, 0n), movGsr(65520n, 9n), subRi(8n, 1n), movRr(7n, 8n), movRi(0n, 3n), syscall(), pop(7n), label("rt_sbl_fd_ok"));
}

/** Release a thread-pool level spinlock during unwind if its ownership bit is set in TLS[432]. */
export function xaRtEmitSblPoolBitOnto(bit: unknown, next_lbl: unknown, off: unknown, acc: unknown): unknown {
  return xaAsm(acc, testRi(8n, bit), jcc("e", next_lbl), leaRip(9n, "xa_bss_base"), addRi(9n, 46592n), movRi(10n, 0n), movMr(9n, off, 10n));
}

/** Release all tracked runtime spinlocks (perm/sym/pool), clear depth/guard TLS fields, unmap scratch buffers, and close tracked fds on unwind. */
export function xaRtEmitSbUnlockLocksOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(8n, 432n), cmpRi(8n, 0n), jcc("e", "rt_sbl_clr"), testRi(8n, 1n), jcc("e", "rt_sbl_chk2"), leaRip(9n, "rt_perm_lock"), movRi(10n, 0n), movMr(9n, 0n, 10n), label("rt_sbl_chk2"), testRi(8n, 2n), jcc("e", "rt_sbl_chk4"), leaRip(9n, "rt_sym_lock"), movRi(10n, 0n), movMr(9n, 0n, 10n), label("rt_sbl_chk4"), xaRtEmitSblPoolBitOnto(4n, "rt_sbl_chk8", 40n), label("rt_sbl_chk8"), xaRtEmitSblPoolBitOnto(8n, "rt_sbl_clr", 2176n), label("rt_sbl_clr"), movRi(9n, 0n), movGsr(432n, 9n), movGsr(440n, 9n), movGsr(448n, 9n), movGsr(456n, 9n), movGsr(464n, 9n), movGsr(472n, 9n), movGsr(496n, 9n), movGsr(504n, 9n), movGsr(65512n, 9n), movGsr(65528n, 9n), xaRtEmitSbClearMvOnto, movRgs(8n, 88n), cmpRi(8n, 0n), jcc("e", "rt_sbl_s2n_ok"), push(7n), push(6n), push(2n), movRr(7n, 8n), movRgs(6n, 312n), movRi(9n, 0n), movGsr(88n, 9n), movGsr(312n, 9n), movRi(0n, 11n), syscall(), pop(2n), pop(6n), pop(7n), label("rt_sbl_s2n_ok"), xaRtEmitSbCloseFdOnto);
}

/** Emit stack-overflow/cap/limit unwind stubs, rt_sandbox_tick (fuel decrement + stack probe), and rt_sb_chk_cap (capability bitmask check). */
export function xaRtEmitSbGuardsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sb_stack_err"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_sb_stack_err_sb"), leaRip(7n, "rt_msg_stack_overflow"), jmp("rt_fatal"), label("rt_sb_stack_err_sb"), leaRip(7n, "rt_msg_sb_stack"), jmp("rt_sb_unwind_cstr"), label("rt_sb_cap_err"), leaRip(7n, "rt_msg_sb_cap"), jmp("rt_sb_unwind_cstr"), label("rt_sb_bad_lim"), leaRip(7n, "rt_msg_sb_lim"), jmp("rt_sb_unwind_cstr"), label("rt_sandbox_tick"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_sbt_stk"), movRgs(0n, 328n), subRi(0n, 1n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label("rt_sbt_stk"), movRgs(0n, 504n), cmpRi(0n, 0n), jcc("e", "rt_sbt_ok"), cmpRr(4n, 0n), jcc("be", "rt_sb_stack_err"), label("rt_sbt_ok"), ret(), label("rt_sb_chk_cap"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_sbcc_ok"), testRr(1n, 1n), jcc("e", "rt_sb_cap_err"), movRgs(0n, 496n), andRr(0n, 1n), cmpRr(0n, 1n), jcc("ne", "rt_sb_cap_err"), label("rt_sbcc_ok"), ret(), xaRtEmitSbParseCapsOnto);
}

/** Parse short capability token names (io=1, fs=6, net=16, jit=0) into sandbox capability bitmasks. */
export function xaRtEmitSbCapTokOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sb_parse_cap_tok"), cmpRi(6n, 2n), jcc("ne", "rt_sbct_3"), movzxRm8(0n, 7n, 0n), movzxRm8(1n, 7n, 1n), cmpRi(0n, 105n), jcc("ne", "rt_sbct_fs"), cmpRi(1n, 111n), jcc("ne", "rt_sbct_0"), movRi(0n, 1n), ret(), label("rt_sbct_fs"), cmpRi(0n, 102n), jcc("ne", "rt_sbct_0"), cmpRi(1n, 115n), jcc("ne", "rt_sbct_0"), movRi(0n, 6n), ret(), label("rt_sbct_3"), cmpRi(6n, 3n), jcc("ne", "rt_sbct_4"), movzxRm8(0n, 7n, 0n), movzxRm8(1n, 7n, 1n), movzxRm8(2n, 7n, 2n), cmpRi(0n, 110n), jcc("ne", "rt_sbct_jit"), cmpRi(1n, 101n), jcc("ne", "rt_sbct_0"), cmpRi(2n, 116n), jcc("ne", "rt_sbct_0"), movRi(0n, 16n), ret(), label("rt_sbct_jit"), cmpRi(0n, 106n), jcc("ne", "rt_sbct_0"), cmpRi(1n, 105n), jcc("ne", "rt_sbct_0"), cmpRi(2n, 116n), jcc("ne", "rt_sbct_0"), movRi(0n, 0n), ret(), xaRtEmitSbCapTok2Onto);
}

/** Parse 4..6-char capability token names (exec=8, fs-ro=2, fs-rw=6, actors=32) into sandbox capability bitmasks. */
export function xaRtEmitSbCapTok2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sbct_4"), cmpRi(6n, 4n), jcc("ne", "rt_sbct_5"), movzxRm8(0n, 7n, 0n), cmpRi(0n, 101n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 1n), cmpRi(0n, 120n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 2n), cmpRi(0n, 101n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 3n), cmpRi(0n, 99n), jcc("ne", "rt_sbct_0"), movRi(0n, 8n), ret(), label("rt_sbct_5"), cmpRi(6n, 5n), jcc("ne", "rt_sbct_6"), movzxRm8(0n, 7n, 0n), cmpRi(0n, 102n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 1n), cmpRi(0n, 115n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 2n), cmpRi(0n, 45n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 3n), cmpRi(0n, 114n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 4n), cmpRi(0n, 111n), jcc("ne", "rt_sbct_fsrw"), movRi(0n, 2n), ret(), label("rt_sbct_fsrw"), cmpRi(0n, 119n), jcc("ne", "rt_sbct_0"), movRi(0n, 6n), ret(), label("rt_sbct_6"), cmpRi(6n, 6n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 0n), cmpRi(0n, 97n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 1n), cmpRi(0n, 99n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 2n), cmpRi(0n, 116n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 3n), cmpRi(0n, 111n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 4n), cmpRi(0n, 114n), jcc("ne", "rt_sbct_0"), movzxRm8(0n, 7n, 5n), cmpRi(0n, 115n), jcc("ne", "rt_sbct_0"), movRi(0n, 32n), ret(), label("rt_sbct_0"), movRi(0n, 0n), ret());
}

/** Recognize wildcard capability strings "*" and "all" as full mask 63. */
export function xaRtEmitSbIsAllOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sb_is_all_str"), movRm(8n, 7n, 6n), cmpRi(8n, 1n), jcc("ne", "rt_sbia_chk3"), movzxRm8(0n, 7n, 14n), cmpRi(0n, 42n), jcc("ne", "rt_sbia_no"), movRi(0n, 63n), ret(), label("rt_sbia_chk3"), cmpRi(8n, 3n), jcc("ne", "rt_sbia_no"), movzxRm8(0n, 7n, 14n), cmpRi(0n, 97n), jcc("ne", "rt_sbia_no"), movzxRm8(0n, 7n, 15n), cmpRi(0n, 108n), jcc("ne", "rt_sbia_no"), movzxRm8(0n, 7n, 16n), cmpRi(0n, 108n), jcc("ne", "rt_sbia_no"), movRi(0n, 63n), ret(), label("rt_sbia_no"), movRi(0n, 0n), ret());
}

/** Emit rt_sb_parse_cap_str (comma-separated string) and rt_sb_parse_caps (nil, string, symbol, or list -> bitmask). */
export function xaRtEmitSbParseCapsOnto(acc: unknown): unknown {
  return xaAsm(xaRtEmitSbCapTokOnto(acc), xaRtEmitSbIsAllOnto, label("rt_sb_parse_cap_str"), movRm(8n, 7n, 6n), leaRm(9n, 7n, 14n), movRi(10n, 0n), movRi(11n, 0n), label("rt_sbpcs_loop"), cmpRr(10n, 8n), jcc("ae", "rt_sbpcs_done"), movRr(7n, 9n), addRr(7n, 10n), movRr(6n, 10n), label("rt_sbpcs_scan"), cmpRr(10n, 8n), jcc("ae", "rt_sbpcs_tok"), movzxRx8(0n, 9n, 10n), cmpRi(0n, 44n), jcc("e", "rt_sbpcs_tok"), addRi(10n, 1n), jmp("rt_sbpcs_scan"), label("rt_sbpcs_tok"), movRr(1n, 10n), subRr(1n, 6n), movRr(6n, 1n), call("rt_sb_parse_cap_tok"), orRr(11n, 0n), cmpRr(10n, 8n), jcc("ae", "rt_sbpcs_done"), addRi(10n, 1n), jmp("rt_sbpcs_loop"), label("rt_sbpcs_done"), movRr(0n, 11n), ret(), label("rt_sb_parse_caps"), cmpRi(7n, 7n), jcc("e", "rt_sbpc_zero"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("e", "rt_sbpc_sole_str"), cmpRi(0n, 3n), jcc("ne", "rt_sbpc_lst"), movRm(7n, 7n, 5n), label("rt_sbpc_sole_str"), call("rt_sb_is_all_str"), cmpRi(0n, 0n), jcc("ne", "rt_sbpc_ret"), jmp("rt_sb_parse_cap_str"), label("rt_sbpc_ret"), ret(), label("rt_sbpc_lst"), cmpRi(0n, 1n), jcc("ne", "rt_sbpc_zero"), movRm(8n, 7n, 15n), cmpRi(8n, 7n), jcc("ne", "rt_sbpc_lst_multi"), movRm(7n, 7n, 7n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("e", "rt_sbpc_lst1_str"), cmpRi(0n, 3n), jcc("ne", "rt_sbpc_zero"), movRm(7n, 7n, 5n), label("rt_sbpc_lst1_str"), call("rt_sb_is_all_str"), cmpRi(0n, 0n), jcc("ne", "rt_sbpc_ret"), movRm(6n, 7n, 6n), leaRm(7n, 7n, 14n), jmp("rt_sb_parse_cap_tok"), label("rt_sbpc_lst_multi"), push(5n), movRr(5n, 4n), push(3n), push(14n), movRr(3n, 7n), movRi(14n, 0n), label("rt_sbpc_lloop"), movRr(0n, 3n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_sbpc_ldone"), movRm(7n, 3n, 7n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("e", "rt_sbpc_lstr"), cmpRi(0n, 3n), jcc("ne", "rt_sbpc_lnext"), movRm(7n, 7n, 5n), label("rt_sbpc_lstr"), movRm(6n, 7n, 6n), leaRm(7n, 7n, 14n), call("rt_sb_parse_cap_tok"), orRr(14n, 0n), label("rt_sbpc_lnext"), movRm(3n, 3n, 15n), jmp("rt_sbpc_lloop"), label("rt_sbpc_ldone"), movRr(0n, 14n), pop(14n), pop(3n), movRr(4n, 5n), pop(5n), ret(), label("rt_sbpc_zero"), movRi(0n, 0n), ret());
}

/** Emit rt_sandbox_fuel_err, rt_sandbox_mem_err, rt_b_error_sb, and rt_sb_unwind_common (restore frame/regs/locks/arenas, format error, longjmp). */
export function xaRtEmitSandboxUnwindOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitSbGuardsOnto, label("rt_sandbox_fuel_err"), leaRip(7n, "rt_msg_sb_fuel"), jmp("rt_sb_unwind_cstr"), label("rt_sandbox_mem_err"), movRi(0n, 1n), movGsr(424n, 0n), leaRip(7n, "rt_msg_sb_mem"), jmp("rt_sb_unwind_cstr"), label("rt_sb_unwind_cstr"), movRi(6n, 0n), jmp("rt_sb_unwind_common"), label("rt_b_error_sb"), cmpRi(7n, 0n), jcc("g", "rt_bersb_arg"), leaRip(7n, "rt_msg_sb_err"), jmp("rt_sb_unwind_cstr"), label("rt_bersb_arg"), movRm(7n, 6n, 0n), movRi(6n, 1n), label("rt_sb_unwind_common"), call("rt_jev_memo_end"), movGsr(416n, 12n), movRgs(0n, 320n), movRr(2n, 0n), movRi(1n, 0n), movGsr(320n, 1n), movGsr(200n, 1n), movGsr(xaRtTlsSortkeysOff(), 1n), cmpRi(0n, 2n), jcc("ne", "rt_sbu_r13ok"), movRgs(13n, 368n), label("rt_sbu_r13ok"), xaRtEmitSbUnlockLocksOnto, movRgs(5n, 344n), movRgs(4n, 352n), xaRtEmitSbUnwPickStkOnto, movRm(3n, 5n, -16n), movRm(14n, 5n, -24n), movRm(15n, 5n, -32n), xaRtEmitSbUnwindArenaOnto, cmpRi(6n, 0n), jcc("ne", "rt_bersb_fmt"), call("rt_str_from_cstr"), jmp("rt_sb_do_longjmp"), label("rt_bersb_fmt"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("e", "rt_bersb_isstr"), cmpRi(2n, 2n), jcc("ne", "rt_bersb_dofmt"), cmpRi(0n, 0n), jcc("e", "rt_bersb_dofmt"), cmpRi(0n, 3n), jcc("e", "rt_bersb_dofmt"), cmpRi(0n, 7n), jcc("e", "rt_bersb_dofmt"), leaRip(7n, "rt_msg_sb_err"), call("rt_str_from_cstr"), jmp("rt_sb_do_longjmp"), label("rt_bersb_dofmt"), call("rt_b_format_sexp"), jmp("rt_sb_do_longjmp"), label("rt_bersb_isstr"), movRr(0n, 7n), label("rt_sb_do_longjmp"), movRgs(4n, 352n), movRgs(11n, 360n), jmpR(11n));
}

/** Verify a sandbox limit argument is a fixnum (else rt_ux_notnum) and untag it. */
export function xaRtEmitSbChkfixSarOnto(acc: unknown): unknown {
  return xaAsm(acc, testRi(0n, 7n), jcc("ne", "rt_ux_notnum"), sarRi(0n, 3n));
}

/** Zero the sandbox execution-phase flag ([rbp-224]) and stats-captured flag ([rbp-280]) on sandbox entry. */
export function xaRtEmitSbInitModesOnto(acc: unknown): unknown {
  const buf = xaAsm(acc, movMr(5n, -224n, 0n));
  return xaAsm(buf, movMr(5n, -280n, 0n));
}

/** Snapshot sandbox telemetry stats once on normal completion and mark [rbp-280] captured. */
export function xaRtEmitSbSetCapturedOnto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_sb_capture_stats"), movRi(0n, 1n), movMr(5n, -280n, 0n));
}

/** Capture sandbox telemetry stats on unwind only if not already captured before post-run evacuation. */
export function xaRtEmitSbCatchStatsChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(0n, 5n, -280n), cmpRi(0n, 0n), jcc("ne", "rt_sb_catch_nostats"), call("rt_sb_capture_stats"));
}

/** Execute clock_gettime(CLOCK_MONOTONIC) for sandbox timing, returning 0 on kernel error. */
export function xaRtEmitSbNowChkOnto(acc: unknown): unknown {
  return xaAsm(acc, syscall(), cmpRi(0n, 0n), jcc("ge", "rt_sbnn_ok"), movRi(0n, 0n), ret(), label("rt_sbnn_ok"));
}

/** Save caller TLS[480..488] and mirror outer JIT globals there so GC preserves them while sandbox installs its own JIT globals. */
export function xaRtEmitSbMirror480Onto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(9n, 480n), movMr(5n, -288n, 9n), movRgs(8n, 488n), movMr(5n, -296n, 8n), cmpRi(9n, 0n), jcc("ne", "rt_sb_keep480"), movRm(8n, 5n, -168n), movGsr(480n, 8n), movRm(8n, 5n, -176n), movGsr(488n, 8n), label("rt_sb_keep480"));
}

/** Tighten active stack limit TLS[504] to max(rsp - 1 MiB, thread floor TLS[65504], existing TLS[504]) for bounded recursion. */
export function xaRtEmitClampFloorOnto(pfx: unknown, acc: unknown): unknown {
  const lnbor = (pfx + "_nbor");
  const lno65504 = (pfx + "_no65504");
  const lno504 = (pfx + "_no504");
  return xaAsm(acc, movRr(0n, 4n), subRi(0n, 1048576n), jcc("ae", lnbor), movRi(0n, 0n), label(lnbor), movRgs(1n, 65504n), cmpRi(1n, 0n), jcc("e", lno65504), cmpRr(0n, 1n), jcc("ae", lno65504), movRr(0n, 1n), label(lno65504), movRgs(1n, 504n), cmpRi(1n, 0n), jcc("e", lno504), cmpRr(0n, 1n), jcc("ae", lno504), movRr(0n, 1n), label(lno504), movGsr(504n, 0n));
}

/** Save caller JIT chain, stack limit, arena depth, and actor receive stash across a sandbox invocation. */
export function xaRtEmitSbSave400Onto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(8n, 400n), movMr(5n, -304n, 8n), movRgs(8n, 504n), movMr(5n, -312n, 8n), movRgs(8n, 65496n), movMr(5n, -320n, 8n), movRgs(8n, 65480n), movMr(5n, -96n, 8n), movRi(8n, 7n), movGsr(65480n, 8n));
}

/** Restore the caller's saved actor receive stash into TLS[65480] after leaving a sandbox. */
export function xaRtEmitSbRstStashOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, -96n), movGsr(65480n, 8n), movRi(8n, 7n), movMr(5n, -96n, 8n));
}

/** Link the sandbox's newly mapped 32 MiB JIT arena onto TLS[400] so GC scans and unwinds track it. */
export function xaRtEmitSbLink400Onto(acc: unknown): unknown {
  return xaAsm(acc, movMr(5n, -136n, 0n), movRi(8n, 0n), movMr(0n, 33554408n, 8n), movMr(0n, 33554416n, 8n), movRm(8n, 5n, -304n), movMr(0n, 33554424n, 8n), movGsr(400n, 0n));
}

/** Parse capability bitmask into TLS[496], activate the dedicated sandbox stack limit TLS[65472]->TLS[504], and arm mode 2. */
export function xaRtEmitSbEnterGuardsOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(7n, 5n, -64n), call("rt_sb_parse_caps"), movGsr(496n, 0n), movRgs(0n, 65472n), movGsr(504n, 0n), movRi(0n, 2n));
}

/** Clear sandbox capability mask TLS[496], restore host stack limit TLS[504], and downgrade TLS[320] to mode 1 during evacuation. */
export function xaRtEmitSbExitGuardsOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(1n, 0n), movGsr(496n, 1n), movRm(1n, 5n, -312n), movGsr(504n, 1n), movRi(1n, 1n));
}

/** Restore the caller's prior JIT arena chain head (TLS[400]) and stack floor (TLS[504]). */
export function xaRtEmitSbRst400Onto(acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, -304n), movGsr(400n, 8n), movRm(8n, 5n, -312n), movGsr(504n, 8n));
}

/** Restore the caller's saved secondary JIT globals root range in TLS[480..488]. */
export function xaRtEmitSbRst480Onto(acc: unknown): unknown {
  return xaAsm(acc, movRm(9n, 5n, -288n), movGsr(480n, 9n), movRm(9n, 5n, -296n), movGsr(488n, 9n));
}

/** Validate and clamp sandbox memory (<=64 MiB), fuel (<=1e9), and NUL-free target function name string. */
export function xaRtEmitSbValidateArgsOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(0n, 5n, -120n), xaRtEmitSbChkfixSarOnto, cmpRi(0n, 0n), jcc("le", "rt_sb_bad_lim"), movRi(1n, 67108864n), cmpRr(0n, 1n), jcc("le", "rt_sb_mb_ok"), movRr(0n, 1n), label("rt_sb_mb_ok"), movMr(5n, -120n, 0n), movRm(0n, 5n, -128n), xaRtEmitSbChkfixSarOnto, cmpRi(0n, 0n), jcc("le", "rt_sb_bad_lim"), movRi(1n, 1000000000n), cmpRr(0n, 1n), jcc("le", "rt_sb_ms_ok"), movRr(0n, 1n), label("rt_sb_ms_ok"), movMr(5n, -128n, 0n), movRm(7n, 5n, -48n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_sb_fn_notstr"), call("rt_check_no_nul"));
}

/** Emit rt_b_xa_jit_sandbox / rt_b_xa_jit_sandbox_stats entry: reject nesting, save host state, arm mode-1 catch frame, validate limits, map 32 MiB JIT arena. */
export function xaRtEmitSandboxPart1Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_xa_jit_sandbox"), movRi(10n, 0n), jmp("rt_sb_common"), label("rt_b_xa_jit_sandbox_stats"), movRi(10n, 1n), label("rt_sb_common"), cmpRi(7n, 6n), jcc("ne", "rt_sb_bad_arity"), movRgs(0n, 320n), cmpRi(0n, 0n), jcc("ne", "rt_sb_nested_sb_err"), xaRtProWith(13n, 208n), movMr(5n, -216n, 10n), movRi(0n, 0n), movRipr("rt_flag_pure_binary", 0n), xaRtEmitSbInitModesOnto, movGsr(424n, 0n), movGsr(65528n, 0n), movGsr(416n, 12n), movRm(0n, 6n, 0n), movMr(5n, -40n, 0n), movRm(0n, 6n, 8n), movMr(5n, -48n, 0n), movRm(0n, 6n, 16n), movMr(5n, -56n, 0n), movRm(0n, 6n, 24n), movMr(5n, -64n, 0n), movRm(0n, 6n, 32n), movMr(5n, -120n, 0n), movRm(0n, 6n, 40n), movMr(5n, -128n, 0n), movRm(0n, 5n, -216n), cmpRi(0n, 0n), jcc("e", "rt_sb_t0_compile_skip"), call("rt_sb_now_ns"), movMr(5n, -232n, 0n), label("rt_sb_t0_compile_skip"), movRgs(8n, 280n), movMr(5n, -168n, 8n), movRgs(8n, 288n), movMr(5n, -176n, 8n), xaRtEmitSbMirror480Onto, movRgs(8n, 296n), movMr(5n, -184n, 8n), movRgs(8n, 304n), movMr(5n, -192n, 8n), movRgs(8n, 208n), movMr(5n, -200n, 8n), movRgs(8n, 224n), movMr(5n, -208n, 8n), movRi(0n, 0n), movMr(5n, -136n, 0n), xaRtEmitSbSave400Onto, xaRtEmitSbClearMvOnto, movGsr(344n, 5n), movGsr(352n, 4n), leaRip(0n, "rt_sb_catch"), movGsr(360n, 0n), movGsr(376n, 3n), movGsr(384n, 14n), movGsr(392n, 15n), xaRtEmitClampFloorOnto("rt_sbcf"), movRi(0n, 1n), movGsr(320n, 0n), xaRtEmitSbValidateArgsOnto, movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 33554432n), movRi(2n, 3n), movRi(10n, 98n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_rc_jit_oom"), movRi(1n, 2147483648n), cmpRr(0n, 1n), jcc("ae", "rt_rc_jit_unmap_oom"), xaRtEmitSbLink400Onto, xaRtEmitSbStackSetupOnto);
}

/** Compile sandboxed forms via xa-jit-compile-sandbox, unpack W^X pages, push catch-return barrier, cap r13/fuel/caps, and enter mode 2. */
export function xaRtEmitSandboxPart2Onto(acc: unknown): unknown {
  return xaAsm(acc, call("rt_build_jit_symalist"), movMr(5n, -72n, 0n), movRm(7n, 5n, -64n), movRi(6n, 7n), call("rt_b_cons"), movMr(5n, -80n, 0n), movRm(7n, 5n, -136n), shlRi(7n, 3n), movRm(6n, 5n, -80n), call("rt_b_cons"), movMr(5n, -80n, 0n), movRm(7n, 5n, -72n), movRm(6n, 5n, -80n), call("rt_b_cons"), movMr(5n, -80n, 0n), movRm(7n, 5n, -40n), movRm(6n, 5n, -80n), call("rt_b_cons"), movMr(5n, -80n, 0n), movRi(0n, 7n), movMr(5n, -72n, 0n), leaRip(7n, "xa_exports_table"), leaRip(6n, "rt_name_jit_sb"), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_err_nojit"), movRr(7n, 0n), movRm(6n, 5n, -80n), call("rt_apply_list"), movMr(5n, -80n, 0n), movRr(11n, 0n), movRm(0n, 11n, 7n), sarRi(0n, 3n), cmpRi(0n, 33554408n), jcc("a", "rt_rc_jit_oom"), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), movMr(5n, -144n, 0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), movMr(5n, -152n, 0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), movMr(5n, -160n, 0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), push(0n), movRm(11n, 11n, 15n), movRm(0n, 11n, 7n), sarRi(0n, 3n), push(0n), movRm(11n, 11n, 15n), movRm(6n, 11n, 7n), movRm(7n, 5n, -136n), xaRtEmitUnpackJit32Onto, movRi(0n, 10n), movRm(7n, 5n, -136n), movRm(6n, 5n, -144n), movRi(2n, 5n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_rc_jit_oom"), pop(1n), pop(0n), movGsr(280n, 0n), movGsr(288n, 1n), xaRtEmitJitStoreArenaGOnto(-136n), movRm(0n, 5n, -160n), movGsr(296n, 0n), movRm(11n, 5n, -152n), movGsr(304n, 11n), movRi(0n, 7n), movMr(5n, -80n, 0n), call("rt_catch_barrier"), movRm(0n, 5n, -128n), movGsr(328n, 0n), movRm(0n, 5n, -120n), movGsr(336n, 0n), movGsr(368n, 13n), movGsr(408n, 12n), movRr(1n, 13n), subRr(1n, 12n), cmpRr(1n, 0n), jcc("be", "rt_sb_cap_ok"), movRr(13n, 12n), addRr(13n, 0n), label("rt_sb_cap_ok"), movRi(0n, 1n), movMr(5n, -224n, 0n), movRm(0n, 5n, -216n), cmpRi(0n, 0n), jcc("e", "rt_sb_t0_exec_skip"), call("rt_sb_now_ns"), movMr(5n, -232n, 0n), label("rt_sb_t0_exec_skip"), xaRtEmitSbClearMvOnto, xaRtEmitSbEnterGuardsOnto, movGsr(320n, 0n), xaRtEmitSandboxPart3Onto);
}

/** Invoke sandboxed export, release sandbox stack/arenas, capture stats, evacuate return value under caps, unmap JIT arena, and build #(ok val ...). */
export function xaRtEmitSandboxPart3Onto(acc: unknown): unknown {
  return xaAsm(acc, movRm(6n, 5n, -48n), leaRm(6n, 6n, 14n), movRm(7n, 5n, -160n), call("rt_find_export"), cmpRi(0n, 0n), jcc("e", "rt_rc_notfound"), movRm(11n, 5n, -152n), movMr(5n, -152n, 0n), callR(11n), movRm(7n, 5n, -152n), movRm(6n, 5n, -56n), call("rt_apply_list"), movGsr(416n, 12n), xaRtEmitSbExitGuardsOnto, movGsr(320n, 1n), movRgs(13n, 368n), movMr(5n, -80n, 0n), xaRtEmitSbClearMvOnto, xaRtEmitSbNormRelOnto, movRm(0n, 5n, -216n), cmpRi(0n, 0n), jcc("e", "rt_sb_norm_nostats"), xaRtEmitSbSetCapturedOnto, label("rt_sb_norm_nostats"), movRm(7n, 5n, -80n), movRm(6n, 5n, -136n), movRr(2n, 6n), addRi(2n, 33554432n), xaRtEmitJevCallCappedOnto, movMr(5n, -80n, 0n), movRm(8n, 5n, -168n), movGsr(280n, 8n), movRm(8n, 5n, -176n), movGsr(288n, 8n), movRm(8n, 5n, -184n), movGsr(296n, 8n), movRm(8n, 5n, -192n), movGsr(304n, 8n), movRm(8n, 5n, -200n), movGsr(208n, 8n), movRm(8n, 5n, -208n), xaRtEmitSbRst480Onto, movGsr(224n, 8n), movRi(8n, 0n), movGsr(320n, 8n), movGsr(200n, 8n), movRi(0n, 11n), movRm(7n, 5n, -136n), movRi(6n, 33554432n), syscall(), movRi(0n, 0n), xaRtEmitSbRst400Onto, movMr(5n, -136n, 0n), leaRip(7n, "rt_sym_ok_cstr"), movRi(6n, 2n), call("rt_intern_buf"), movMr(5n, -88n, 0n), jmp("rt_sb_mk_vec_ret"), xaRtEmitSandboxCatchOnto);
}

/** Loop header in rt_sb_catch walking every JIT arena pushed since sandbox entry for evacuation and munmap. */
export function xaRtEmitSbCatchJstartOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sb_catch_jloop"), movRgs(8n, 400n), cmpRi(8n, 0n), jcc("e", "rt_sb_catch_nojit"), movRm(9n, 5n, -304n), cmpRr(8n, 9n), jcc("e", "rt_sb_catch_nojit"));
}

/** Unmap a popped 32 MiB JIT arena during sandbox error cleanup and continue draining the arena chain. */
export function xaRtEmitSbCatchMunmapJmpOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 11n), movRi(6n, 33554432n), syscall(), jmp("rt_sb_catch_jloop"));
}

/** Emit rt_sb_catch (unwind arenas/stack/JIT maps, restore host TLS) and result vector builders (#(ok/err val) or 5-tuple stats vector). */
export function xaRtEmitSandboxCatchOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sb_catch"), movRm(3n, 5n, -16n), movRm(14n, 5n, -24n), movRm(15n, 5n, -32n), movMr(5n, -80n, 0n), xaRtEmitSbClearMvOnto, movRi(8n, 0n), movGsr(65528n, 8n), xaRtEmitSbRstStashOnto, movRi(0n, 7n), movMr(5n, -72n, 0n), call("rt_sb_stk_release"), xaRtEmitSbCatchArenaOnto, movRm(0n, 5n, -216n), cmpRi(0n, 0n), jcc("e", "rt_sb_catch_nostats"), xaRtEmitSbCatchStatsChkOnto, label("rt_sb_catch_nostats"), xaRtEmitSbCatchJstartOnto, cmpRi(8n, 0n), jcc("e", "rt_sb_catch_nojit"), movRm(7n, 5n, -80n), movRr(6n, 8n), movRr(2n, 8n), addRi(2n, 33554432n), xaRtEmitJevCallResetOnto, movMr(5n, -80n, 0n), movRgs(7n, 400n), movRm(9n, 7n, 33554424n), movGsr(400n, 9n), xaRtEmitSbCatchMunmapJmpOnto, label("rt_sb_catch_nojit"), movRi(0n, 0n), xaRtEmitSbRst400Onto, movMr(5n, -136n, 0n), movRm(8n, 5n, -168n), movGsr(280n, 8n), movRm(8n, 5n, -176n), movGsr(288n, 8n), movRm(8n, 5n, -184n), movGsr(296n, 8n), movRm(8n, 5n, -192n), movGsr(304n, 8n), movRm(8n, 5n, -200n), movGsr(208n, 8n), movRm(8n, 5n, -208n), xaRtEmitSbRst480Onto, movGsr(224n, 8n), movRi(8n, 0n), movGsr(200n, 8n), leaRip(7n, "rt_sym_err_cstr"), movRi(6n, 3n), call("rt_intern_buf"), movMr(5n, -88n, 0n), label("rt_sb_mk_vec_ret"), movRm(0n, 5n, -216n), cmpRi(0n, 0n), jcc("ne", "rt_sb_mk_vec_5"), movRi(7n, 32n), call("rt_alloc"), movRi(2n, 8296n), movMr(0n, 0n, 2n), movRi(1n, 2n), movMr(0n, 8n, 1n), movRm(8n, 5n, -88n), movMr(0n, 16n, 8n), movRm(9n, 5n, -80n), movMr(0n, 24n, 9n), movRr(7n, 0n), call("rt_vec_rem_chk"), xaRtEpiOnto, label("rt_sb_mk_vec_5"), movRm(7n, 5n, -240n), call("rt_i64_to_val"), movMr(5n, -96n, 0n), movRm(7n, 5n, -248n), call("rt_i64_to_val"), movMr(5n, -104n, 0n), movRm(7n, 5n, -256n), call("rt_i64_to_val"), movMr(5n, -112n, 0n), movRi(7n, 56n), call("rt_alloc"), movRi(2n, 14440n), movMr(0n, 0n, 2n), movRi(1n, 5n), movMr(0n, 8n, 1n), movRm(8n, 5n, -88n), movMr(0n, 16n, 8n), movRm(8n, 5n, -80n), movMr(0n, 24n, 8n), movRm(8n, 5n, -96n), movMr(0n, 32n, 8n), movRm(8n, 5n, -104n), movMr(0n, 40n, 8n), movRm(8n, 5n, -112n), movMr(0n, 48n, 8n), movRr(7n, 0n), call("rt_vec_rem_chk"), xaRtEpiOnto, label("rt_sb_bad_arity"), leaRip(7n, "rt_msg_sb_arity"), jmp("rt_fatal"), label("rt_sb_nested_err"), leaRip(7n, "rt_msg_sb_err"), jmp("rt_fatal"), label("rt_sb_fn_notstr"), leaRip(7n, "rt_msg_not_str"), jmp("rt_fatal"), xaRtEmitSandboxStatsHelpersOnto);
}

/** Emit rt_sb_now_ns (CLOCK_MONOTONIC ns) and rt_sb_capture_stats (elapsed ns, fuel consumed, memory bytes used). */
export function xaRtEmitSandboxStatsHelpersOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sb_now_ns"), movRi(7n, 1n), leaRm(6n, 5n, -272n), movRi(0n, 228n), xaRtEmitSbNowChkOnto, movRm(0n, 5n, -272n), movRi(1n, 1000000000n), imulRr(0n, 1n), movRm(2n, 5n, -264n), addRr(0n, 2n), ret(), label("rt_sb_capture_stats"), call("rt_sb_now_ns"), movRm(1n, 5n, -232n), subRr(0n, 1n), cmpRi(0n, 0n), jcc("ge", "rt_sbcs_ns_ok"), movRi(0n, 0n), label("rt_sbcs_ns_ok"), movMr(5n, -256n, 0n), movRm(0n, 5n, -224n), cmpRi(0n, 0n), jcc("ne", "rt_sbcs_exec"), movMr(5n, -240n, 0n), movMr(5n, -248n, 0n), ret(), label("rt_sbcs_exec"), movRm(0n, 5n, -128n), movRgs(1n, 328n), subRr(0n, 1n), cmpRi(0n, 0n), jcc("ge", "rt_sbcs_st_ok"), movRi(0n, 0n), label("rt_sbcs_st_ok"), movMr(5n, -240n, 0n), movRm(2n, 5n, -120n), movRgs(1n, 424n), cmpRi(1n, 0n), jcc("e", "rt_sbcs_mem_calc"), movRr(0n, 2n), jmp("rt_sbcs_mem_st"), label("rt_sbcs_mem_calc"), movRgs(0n, 416n), movRgs(1n, 408n), subRr(0n, 1n), movRgs(1n, 336n), subRr(1n, 0n), movRr(0n, 2n), subRr(0n, 1n), cmpRi(0n, 0n), jcc("ge", "rt_sbcs_mem_hi"), movRi(0n, 0n), label("rt_sbcs_mem_hi"), cmpRr(0n, 2n), jcc("le", "rt_sbcs_mem_st"), movRr(0n, 2n), label("rt_sbcs_mem_st"), movMr(5n, -248n, 0n), ret());
}

/** Save caller JIT globals/exports/chain before entering xa-try (live actor receive stash TLS[65480] is preserved/evacuated on unwind). */
export function xaRtEmitTrySaveJitOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(8n, 280n), movMr(5n, -64n, 8n), movRgs(8n, 288n), movMr(5n, -72n, 8n), movRgs(8n, 296n), movMr(5n, -80n, 8n), movRgs(8n, 304n), movMr(5n, -88n, 8n), movRgs(8n, 480n), movMr(5n, -120n, 8n), movRgs(8n, 488n), movMr(5n, -128n, 8n), movRgs(8n, 400n), movMr(5n, -112n, 8n));
}

/** Restore caller JIT pointers and evacuate/unmap any 32 MiB JIT arenas abandoned by an error inside xa-try. */
export function xaRtEmitTryCatchJitOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(8n, 5n, -64n), movGsr(280n, 8n), movRm(8n, 5n, -72n), movGsr(288n, 8n), movRm(8n, 5n, -80n), movGsr(296n, 8n), movRm(8n, 5n, -88n), movGsr(304n, 8n), movRm(8n, 5n, -120n), movGsr(480n, 8n), movRm(8n, 5n, -128n), movGsr(488n, 8n), label("rt_try_jit_loop"), movRgs(8n, 400n), cmpRi(8n, 0n), jcc("e", "rt_try_nojit"), movRm(9n, 5n, -112n), cmpRr(8n, 9n), jcc("e", "rt_try_nojit"), movRgs(7n, 65480n), cmpRi(7n, 7n), jcc("e", "rt_try_jit_st_ok"), movRr(6n, 8n), movRr(2n, 8n), addRi(2n, 33554432n), xaRtEmitJevCallResetOnto, movGsr(65480n, 0n), label("rt_try_jit_st_ok"), movRgs(8n, 400n), movRm(7n, 5n, -40n), movRr(6n, 8n), movRr(2n, 8n), addRi(2n, 33554432n), xaRtEmitJevCallResetOnto, movMr(5n, -40n, 0n), movRgs(7n, 400n), movRm(9n, 7n, 33554424n), movGsr(400n, 9n), movRi(0n, 11n), movRi(6n, 33554432n), syscall(), jmp("rt_try_jit_loop"), label("rt_try_nojit"), movRm(8n, 5n, -112n), movGsr(400n, 8n));
}

/** Emit rt_catch_barrier / rt_catch_barrier_task (isolate return-val frames) and rt_b_xa_try (mode-3 error trap returning #(ok v) or #(err msg)). */
export function xaRtEmitXaTryOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_catch_barrier"), push(3n), movRi(3n, 63392n), jmp("rt_cbar_body"), label("rt_catch_barrier_task"), push(3n), movRi(3n, 69632n), label("rt_cbar_body"), push(0n), push(1n), push(2n), movRgs(1n, 208n), cmpRi(1n, 0n), jcc("e", "rt_cbar_zero"), leaRm(2n, 1n, 32n), movRgs(0n, 0n), addRi(0n, 63392n), cmpRr(2n, 0n), jcc("ne", "rt_cbar_nj"), cmpRi(3n, 63392n), jcc("e", "rt_err_catch_depth"), movRgs(2n, 0n), addRi(2n, 66624n), jmp("rt_cbar_push"), label("rt_cbar_nj"), movRgs(0n, 0n), addRr(0n, 3n), cmpRr(2n, 0n), jcc("ae", "rt_err_catch_depth"), jmp("rt_cbar_push"), label("rt_cbar_zero"), movRgs(2n, 0n), addRi(2n, 8704n), label("rt_cbar_push"), movMr(2n, 0n, 1n), movMr(2n, 8n, 5n), movMr(2n, 16n, 4n), leaRip(0n, "rt_bad_ret"), movMr(2n, 24n, 0n), movGsr(208n, 2n), pop(2n), pop(1n), pop(0n), pop(3n), ret(), label("rt_b_xa_try"), movRgs(0n, 320n), cmpRi(0n, 0n), jcc("e", "rt_try_mode_ok"), cmpRi(0n, 3n), jcc("ne", "rt_sb_nested_try_err"), label("rt_try_mode_ok"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_try_notfn"), movRgs(0n, 504n), cmpRr(4n, 0n), jcc("be", "rt_sb_stack_err"), xaRtProWith(6n, 168n), movMr(5n, -40n, 7n), xaRtEmitTrySaveJitOnto, movRgs(8n, 208n), movMr(5n, -96n, 8n), movRgs(8n, 224n), movMr(5n, -104n, 8n), movRgs(8n, 504n), movMr(5n, -136n, 8n), movRgs(8n, 320n), movMr(5n, -144n, 8n), movRgs(8n, 344n), movMr(5n, -152n, 8n), movRgs(8n, 352n), movMr(5n, -160n, 8n), movRgs(8n, 360n), movMr(5n, -168n, 8n), movRgs(8n, 376n), movMr(5n, -176n, 8n), movRgs(8n, 384n), movMr(5n, -184n, 8n), movRgs(8n, 392n), movMr(5n, -192n, 8n), movRgs(8n, 496n), movMr(5n, -200n, 8n), movRgs(8n, xaRtTlsSortkeysOff()), movMr(5n, -208n, 8n), movRgs(8n, 65528n), movMr(5n, -216n, 8n), call("rt_catch_barrier"), movGsr(344n, 5n), movGsr(352n, 4n), leaRip(0n, "rt_try_catch"), movGsr(360n, 0n), movGsr(376n, 3n), movGsr(384n, 14n), movGsr(392n, 15n), xaRtEmitClampFloorOnto("rt_tryf"), movRi(0n, 3n), movGsr(320n, 0n), movRm(7n, 5n, -40n), movRi(6n, 0n), movRr(2n, 4n), call("rt_call_clo"), movRm(8n, 5n, -144n), movGsr(320n, 8n), movRm(8n, 5n, -152n), movGsr(344n, 8n), movRm(8n, 5n, -160n), movGsr(352n, 8n), movRm(8n, 5n, -168n), movGsr(360n, 8n), movRm(8n, 5n, -176n), movGsr(376n, 8n), movRm(8n, 5n, -184n), movGsr(384n, 8n), movRm(8n, 5n, -192n), movGsr(392n, 8n), movRm(8n, 5n, -200n), movGsr(496n, 8n), movRm(8n, 5n, -208n), movGsr(xaRtTlsSortkeysOff(), 8n), movRm(8n, 5n, -216n), movGsr(65528n, 8n), movRi(8n, 0n), movGsr(200n, 8n), movRm(8n, 5n, -136n), movGsr(504n, 8n), movRm(8n, 5n, -96n), movGsr(208n, 8n), movRm(8n, 5n, -104n), movGsr(224n, 8n), movMr(5n, -40n, 0n), leaRip(7n, "rt_sym_ok_cstr"), movRi(6n, 2n), call("rt_intern_buf"), movMr(5n, -48n, 0n), jmp("rt_try_mkvec"), label("rt_try_catch"), movMr(5n, -40n, 0n), movRm(8n, 5n, -144n), movGsr(320n, 8n), movRm(8n, 5n, -152n), movGsr(344n, 8n), movRm(8n, 5n, -160n), movGsr(352n, 8n), movRm(8n, 5n, -168n), movGsr(360n, 8n), movRm(8n, 5n, -176n), movGsr(376n, 8n), movRm(8n, 5n, -184n), movGsr(384n, 8n), movRm(8n, 5n, -192n), movGsr(392n, 8n), movRm(8n, 5n, -200n), movGsr(496n, 8n), movRm(8n, 5n, -208n), movGsr(xaRtTlsSortkeysOff(), 8n), movRm(8n, 5n, -216n), movGsr(65528n, 8n), movRi(8n, 0n), movGsr(200n, 8n), movRm(8n, 5n, -96n), movGsr(208n, 8n), movRm(8n, 5n, -104n), movGsr(224n, 8n), movRm(8n, 5n, -136n), movGsr(504n, 8n), xaRtEmitTryCatchJitOnto, leaRip(7n, "rt_sym_err_cstr"), movRi(6n, 3n), call("rt_intern_buf"), movMr(5n, -48n, 0n), label("rt_try_mkvec"), movRi(7n, 32n), call("rt_alloc"), movRi(2n, 8296n), movMr(0n, 0n, 2n), movRi(1n, 2n), movMr(0n, 8n, 1n), movRm(8n, 5n, -48n), movMr(0n, 16n, 8n), movRm(9n, 5n, -40n), movMr(0n, 24n, 9n), movRr(7n, 0n), call("rt_vec_rem_chk"), xaRtEpiOnto, label("rt_try_notfn"), leaRip(7n, "rt_msg_bad_try"), jmp("rt_fatal"));
}

/** Assemble the complete W^X JIT sandbox, stack-guard, unwind, and xa-try runtime subsystem. */
export function xaRtEmitSandboxAllOnto(acc: unknown): unknown {
  const __th_1 = xaRtEmitSbStackOnto(acc);
  const __th_2 = xaRtEmitSandboxUnwindOnto(__th_1);
  const __th_3 = xaRtEmitSandboxPart1Onto(__th_2);
  return xaRtEmitXaTryOnto(__th_3);
}

/**
 * ---- Sandbox stack budget (security): dedicated 16 MiB mmap'd sandbox stack with a 64 KiB PROT_NONE
 * guard + 64 KiB reserve; gs:[65472] = lowest permitted rsp (0 outside a sandbox).
 * Emit .data error message strings for forbidden sandbox nesting and disallowed xa-jit-call/xa-try inside sandboxes.
 */
export function xaRtEmitSbStackDataOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtDataCstr("rt_msg_sb_jitcall", "xa-jit-call is not allowed inside a sandbox", __th_1);
  const __th_3 = xaRtDataCstr("rt_msg_sb_nested", "xa-jit-sandbox cannot be nested inside a sandbox or xa-try", __th_2);
  return xaRtDataCstr("rt_msg_sb_try", "xa-try is not available inside a sandbox", __th_3);
}

/** Emit sandbox stack/nesting error unwind trampolines and include rt_sb_stkchk / rt_sb_stk_release. */
export function xaRtEmitSbStackOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sandbox_stack_err"), leaRip(7n, "rt_msg_sb_stack"), jmp("rt_sb_unwind_cstr"), label("rt_jc_sb_forbid"), leaRip(7n, "rt_msg_sb_jitcall"), jmp("rt_sb_unwind_cstr"), label("rt_sb_nested_sb_err"), leaRip(7n, "rt_msg_sb_nested"), jmp("rt_fatal"), label("rt_sb_nested_try_err"), leaRip(7n, "rt_msg_sb_try"), jmp("rt_fatal"), xaRtEmitSbStackHelpersOnto);
}

/**
 * rt_sb_stkchk: register-preserving stack-limit probe (flags clobbered): sandbox limit gs:[65472] (message "Sandbox stack limit exceeded") and the thread limit gs:[504] (rt_sb_stack_err); no-op while both are 0.
 * rt_sb_stk_release: unmap the sandbox stack (if any) and clear gs:[65472]; clobbers rax/rcx/rsi/rdi/r11.
 */
export function xaRtEmitSbStackHelpersOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_sb_stkchk"), push(0n), movRgs(0n, 65472n), cmpRr(4n, 0n), pop(0n), jcc("b", "rt_sandbox_stack_err"), push(0n), movRgs(0n, 504n), cmpRr(4n, 0n), pop(0n), jcc("be", "rt_sb_stack_err"), ret(), label("rt_sb_stk_release"), movRgs(0n, 65472n), cmpRi(0n, 0n), jcc("e", "rt_sbsr_ret"), movRi(1n, 0n), movGsr(65472n, 1n), movGsr(xaRtTlsSortkeysOff(), 1n), movRr(7n, 0n), subRi(7n, 131072n), movRi(6n, 16777216n), movRi(0n, 11n), syscall(), label("rt_sbsr_ret"), ret());
}

/**
 * Sandbox entry: mmap the sandbox stack, publish its limit (gs:[65472] & gs:[504]), protect the guard,
 * switch rsp onto it, then run the (compile + execute) phases of rt_b_xa_jit_sandbox there.
 */
export function xaRtEmitSbStackSetupOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 9n), movRi(7n, 0n), movRi(6n, 16777216n), movRi(2n, 3n), movRi(10n, 16418n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_rc_jit_oom"), movRr(7n, 0n), movRr(1n, 0n), addRi(1n, 131072n), movGsr(65472n, 1n), movGsr(504n, 1n), movGsr(xaRtTlsSortkeysOff(), 9n), movRi(6n, 65536n), movRi(2n, 0n), movRi(0n, 10n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_rc_jit_oom"), movRgs(0n, 65472n), addRi(0n, 16646128n), movRr(4n, 0n), xaRtEmitSandboxPart2Onto);
}

/** Normal sandbox exit: back to the host stack (rbp - 320 matching xa-rt-pro-with 13 208), unmap the sandbox stack. */
export function xaRtEmitSbNormRelOnto(acc: unknown): unknown {
  return xaAsm(acc, movRr(4n, 5n), subRi(4n, 320n), call("rt_sb_stk_release"), xaRtEmitSbNormArenaOnto, xaRtEmitSbRstStashOnto);
}

/**
 * Unwind: while the sandbox stack is live, format the error message on its (abandoned, empty) top so that
 * the recursion checks stay meaningful; the host rsp is reinstated right before the longjmp.
 */
export function xaRtEmitSbUnwPickStkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(8n, 65472n), cmpRi(8n, 0n), jcc("e", "rt_sbu_hoststk"), addRi(8n, 16646128n), movRr(4n, 8n), label("rt_sbu_hoststk"));
}

/** xa-jit-call is refused while sandboxed code runs (gs:[320] == 2): a derived compile would escape caps/pure/fuel. */
export function xaRtEmitJcSbChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_jc_sb_forbid"));
}

/**
 * The low 12 bits identify the descriptor. The remaining bits carry its generation.
 * Pinning holds the registry lock while obtaining a close-on-exec duplicate.
 */
export function xaRtEmitUxFdHelpersOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_ux_sb_chk"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_io_err"), ret(), label("rt_ux_fd_publish"), cmpRi(7n, 4096n), jcc("ae", "rt_ux_publish_close"), movRr(10n, 7n), leaRip(7n, "rt_ux_fd_lock"), call("rt_act_spin_lock"), movRrip(0n, "rt_ux_fd_generation"), movRi(1n, 281474976710655n), cmpRr(0n, 1n), jcc("ae", "rt_ux_publish_full"), addRi(0n, 1n), movRipr("rt_ux_fd_generation", 0n), shlRi(0n, 12n), orRr(0n, 10n), leaRip(8n, "rt_unix_fd_tab"), movXr64(8n, 10n, 0n), shlRi(0n, 3n), jmp("rt_ux_unlock_return"), label("rt_ux_publish_full"), call("rt_act_spin_unlock"), movRr(7n, 10n), label("rt_ux_publish_close"), movRi(0n, 3n), syscall(), jmp("rt_ret_nil"), label("rt_ux_fd_pin"), movRi(2n, 0n), jmp("rt_ux_fd_get"), label("rt_ux_fd_remove"), movRi(2n, 1n), label("rt_ux_fd_get"), cmpRi(7n, 4096n), jcc("l", "rt_ux_fd_missing"), movRr(10n, 7n), andRi(10n, 4095n), movRr(1n, 7n), leaRip(7n, "rt_ux_fd_lock"), call("rt_act_spin_lock"), leaRip(8n, "rt_unix_fd_tab"), movRx64(0n, 8n, 10n), cmpRr(0n, 1n), jcc("ne", "rt_ux_fd_unlock_missing"), cmpRi(2n, 0n), jcc("e", "rt_ux_dup"), movRi(0n, 0n), movXr64(8n, 10n, 0n), movRr(0n, 10n), jmp("rt_ux_unlock_return"), label("rt_ux_dup"), push(6n), movRr(7n, 10n), movRi(6n, 1030n), movRi(0n, 72n), syscall(), pop(6n), jmp("rt_ux_unlock_return"), label("rt_ux_fd_unlock_missing"), movRi(0n, -1n), label("rt_ux_unlock_return"), leaRip(7n, "rt_ux_fd_lock"), jmp("rt_act_spin_unlock"), label("rt_ux_fd_missing"), movRi(0n, -1n), ret());
}

/** Verify socket(2) succeeded and its fd fits in the 4096-entry rt_unix_fd_tab registry. */
export function xaRtEmitUxSockStoreChkOnto(acc: unknown): unknown {
  return xaAsm(acc, jcc("l", "rt_ux_ret_nil"), movMr(5n, -48n, 0n), cmpRi(0n, 4096n), jcc("ae", "rt_ux_close_nil"));
}

/** Retry connect(2) on EINTR (-4) for Unix-domain client connections. */
export function xaRtEmitUxcSyscallOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_uxc_conn"), syscall(), cmpRi(0n, -4n), jcc("ne", "rt_uxc_conn_done"), movRm(7n, 5n, -48n), leaRm(6n, 5n, -176n), movRi(2n, 110n), movRi(0n, 42n), jmp("rt_uxc_conn"), label("rt_uxc_conn_done"));
}

/** Retry accept4(SOCK_CLOEXEC) on EINTR (-4) for Unix-domain server accept. */
export function xaRtEmitUxaSyscallOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_uxa_loop"), syscall(), cmpRi(0n, -4n), jcc("ne", "rt_uxa_done"), movRi(6n, 0n), movRi(2n, 0n), movRi(10n, 524288n), movRi(0n, 288n), jmp("rt_uxa_loop"), label("rt_uxa_done"));
}

/**
 * Bind failures never own the pathname. Later failures clean up only the
 * socket inode observed after bind. The caller controls the socket directory;
 * lstat and unlink are separate syscalls.
 */
export function xaRtEmitUxListenOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_unix_listen"), call("rt_ux_sb_chk"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), movRm(1n, 7n, 6n), cmpRi(1n, 1n), jcc("l", "rt_ret_nil"), cmpRi(1n, 107n), jcc("g", "rt_ret_nil"), call("rt_check_no_nul"), xaRtProWith(4n, 296n), movMr(5n, -40n, 7n), movRi(7n, 1n), movRi(6n, 524289n), movRi(2n, 0n), movRi(0n, 41n), syscall(), cmpRi(0n, 0n), xaRtEmitUxSockStoreChkOnto, movRm(7n, 5n, -40n), leaRm(8n, 5n, -176n), call("rt_unix_fill_sockaddr"), movRm(7n, 5n, -48n), leaRm(6n, 5n, -176n), movRi(2n, 110n), movRi(0n, 49n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_ux_close_nil"), call("rt_uxl_stat"), cmpRi(0n, 0n), jcc("l", "rt_ux_close_nil"), movRm(0n, 5n, -320n), movMr(5n, -56n, 0n), movRm(0n, 5n, -312n), movMr(5n, -64n, 0n), movRm(7n, 5n, -40n), leaRm(7n, 7n, 14n), movRi(6n, 384n), movRi(0n, 90n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_uxl_unlink_close"), movRm(7n, 5n, -48n), movRi(6n, 16n), movRi(0n, 50n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_uxl_unlink_close"), movRm(7n, 5n, -48n), call("rt_ux_fd_publish"), cmpRi(0n, 7n), jcc("e", "rt_uxl_publish_failed"), xaRtEpiOnto, label("rt_uxl_publish_failed"), call("rt_uxl_unlink_owned"), jmp("rt_ux_ret_nil"), label("rt_uxl_unlink_close"), call("rt_uxl_unlink_owned"), jmp("rt_ux_close_nil"), label("rt_uxl_unlink_owned"), call("rt_uxl_stat"), cmpRi(0n, 0n), jcc("l", "rt_uxl_unlink_done"), movRm(0n, 5n, -320n), movRm(1n, 5n, -56n), cmpRr(0n, 1n), jcc("ne", "rt_uxl_unlink_done"), movRm(0n, 5n, -312n), movRm(1n, 5n, -64n), cmpRr(0n, 1n), jcc("ne", "rt_uxl_unlink_done"), movRm(7n, 5n, -40n), leaRm(7n, 7n, 14n), movRi(0n, 87n), syscall(), label("rt_uxl_unlink_done"), ret(), label("rt_uxl_stat"), movRm(7n, 5n, -40n), leaRm(7n, 7n, 14n), leaRm(6n, 5n, -320n), movRi(0n, 6n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_uxl_stat_done"), movRm(0n, 5n, -296n), andRi(0n, 61440n), cmpRi(0n, 49152n), jcc("e", "rt_uxl_stat_done"), movRi(0n, -1n), label("rt_uxl_stat_done"), ret());
}

/** Emit rt_ux_notnum, rt_unix_fill_sockaddr (AF_UNIX path copy), rt_b_unix_listen, and rt_b_unix_connect. */
export function xaRtEmitUnixSocketsOnto(acc: unknown): unknown {
  return xaAsm(xaRtEmitUxFdHelpersOnto(acc), label("rt_ux_notnum"), leaRip(7n, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_unix_fill_sockaddr"), movRi(1n, 0n), movRi(9n, 0n), label("rt_ufs_zloop"), cmpRi(1n, 14n), jcc("ae", "rt_ufs_copy"), movXr64(8n, 1n, 9n), addRi(1n, 1n), jmp("rt_ufs_zloop"), label("rt_ufs_copy"), movRi(9n, 1n), movMr(8n, 0n, 9n), movRm(1n, 7n, 6n), leaRm(6n, 7n, 14n), leaRm(7n, 8n, 2n), repMovsb(), movRi(2n, 0n), movMr8(7n, 0n, 2n), ret(), xaRtEmitUxListenOnto, label("rt_b_unix_connect"), call("rt_ux_sb_chk"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), movRm(1n, 7n, 6n), cmpRi(1n, 1n), jcc("l", "rt_ret_nil"), cmpRi(1n, 107n), jcc("g", "rt_ret_nil"), call("rt_check_no_nul"), xaRtProWith(4n, 152n), movMr(5n, -40n, 7n), movRi(7n, 1n), movRi(6n, 524289n), movRi(2n, 0n), movRi(0n, 41n), syscall(), cmpRi(0n, 0n), xaRtEmitUxSockStoreChkOnto, movRm(7n, 5n, -40n), leaRm(8n, 5n, -176n), call("rt_unix_fill_sockaddr"), movRm(7n, 5n, -48n), leaRm(6n, 5n, -176n), movRi(2n, 110n), movRi(0n, 42n), xaRtEmitUxcSyscallOnto, cmpRi(0n, 0n), jcc("l", "rt_ux_close_nil"), movRm(7n, 5n, -48n), call("rt_ux_fd_publish"), xaRtEpiOnto, label("rt_ux_close_nil"), movRm(7n, 5n, -48n), movRi(0n, 3n), syscall(), label("rt_ux_ret_nil"), movRi(0n, 7n), xaRtEpiOnto, xaRtEmitUnixSocketsRwOnto);
}

/** Emit rt_b_unix_accept: pin listening fd, accept4(SOCK_CLOEXEC), close dup, and publish accepted fd with generation token. */
export function xaRtEmitUxAcceptOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_unix_accept"), call("rt_ux_sb_chk"), testRi(7n, 7n), jcc("ne", "rt_ux_notnum"), sarRi(7n, 3n), call("rt_ux_fd_pin"), cmpRi(0n, 0n), jcc("l", "rt_ret_nil"), movRr(7n, 0n), push(7n), movRi(6n, 0n), movRi(2n, 0n), movRi(10n, 524288n), movRi(0n, 288n), xaRtEmitUxaSyscallOnto, pop(7n), push(0n), movRi(0n, 3n), syscall(), pop(0n), cmpRi(0n, 0n), jcc("l", "rt_ret_nil"), movRr(7n, 0n), jmp("rt_ux_fd_publish"));
}

/**
 * The bounded reader counts raw bytes before LF, including a possible CR.
 * It uses nonblocking recv and a monotonic deadline without changing socket flags.
 */
export function xaRtEmitUxReadLineOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_unix_read_line"), movRi(6n, 16777216n), movRi(2n, -1n), jmp("rt_url_prepare"), label("rt_b_unix_read_line_bounded"), movRr(0n, 6n), orRr(0n, 2n), testRi(0n, 7n), jcc("ne", "rt_ux_notnum"), sarRi(6n, 3n), sarRi(2n, 3n), cmpRi(6n, 1n), jcc("l", "rt_prim_oob"), cmpRi(6n, 16777216n), jcc("g", "rt_prim_oob"), cmpRi(2n, 1n), jcc("l", "rt_prim_oob"), cmpRi(2n, 60000n), jcc("g", "rt_prim_oob"), addRi(6n, 1n), imulRri(2n, 2n, 1000000n), label("rt_url_prepare"), call("rt_ux_sb_chk"), testRi(7n, 7n), jcc("ne", "rt_ux_notnum"), sarRi(7n, 3n), xaRtProWith(3n, 72n), movMr(5n, -64n, 6n), movMr(5n, -80n, 2n), call("rt_ux_fd_pin"), cmpRi(0n, 0n), jcc("l", "rt_url_nil"), movMr(5n, -40n, 0n), movRm(2n, 5n, -80n), cmpRi(2n, 0n), jcc("l", "rt_url_map"), movRi(8n, 4294967296n), orRr(8n, 0n), movMr(5n, -88n, 8n), call("rt_ux_now_ns"), cmpRi(0n, 0n), jcc("l", "rt_url_map_failed"), movRm(2n, 5n, -80n), addRr(0n, 2n), jcc("o", "rt_url_map_failed"), movMr(5n, -80n, 0n), label("rt_url_map"), movRi(7n, 0n), movRm(6n, 5n, -64n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), movRi(0n, 9n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_url_map_failed"), movMr(5n, -48n, 0n), movRi(0n, 0n), movMr(5n, -56n, 0n), movMr(5n, -72n, 0n), xaRtEmitUxReadBytesOnto);
}

/** Emit blocking/nonblocking byte-read loop with poll timeout and LF detection for Unix-domain line readers. */
export function xaRtEmitUxReadBytesOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_url_read"), movRm(0n, 5n, -80n), cmpRi(0n, 0n), jcc("l", "rt_url_args"), call("rt_url_time_left"), label("rt_url_args"), movRm(1n, 5n, -56n), movRm(2n, 5n, -64n), cmpRr(1n, 2n), jcc("ae", "rt_url_err_nil"), movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), addRr(6n, 1n), movRi(2n, 1n), movRm(0n, 5n, -80n), cmpRi(0n, 0n), jcc("l", "rt_url_blocking"), movRi(10n, 64n), movRi(8n, 0n), movRi(9n, 0n), movRi(0n, 45n), syscall(), cmpRi(0n, -11n), jcc("e", "rt_url_poll"), cmpRi(0n, 0n), jcc("e", "rt_url_err_nil"), jmp("rt_url_read_result"), label("rt_url_blocking"), movRi(0n, 0n), syscall(), label("rt_url_read_result"), cmpRi(0n, -4n), jcc("e", "rt_url_read"), cmpRi(0n, 0n), jcc("l", "rt_url_err_nil"), jcc("e", "rt_url_done"), movRi(8n, 1n), movMr(5n, -72n, 8n), movRm(1n, 5n, -56n), movRm(6n, 5n, -48n), movzxRx8(2n, 6n, 1n), cmpRi(2n, 10n), jcc("ne", "rt_url_next"), movRm(0n, 5n, -80n), cmpRi(0n, 0n), jcc("l", "rt_url_done"), call("rt_url_time_left"), jmp("rt_url_done"), label("rt_url_next"), addRi(1n, 1n), movMr(5n, -56n, 1n), jmp("rt_url_read"), label("rt_url_poll"), call("rt_url_time_left"), call("rt_ux_poll_with_timeout"), cmpRi(0n, -4n), jcc("e", "rt_url_read"), cmpRi(0n, 0n), jcc("g", "rt_url_read"), jmp("rt_url_err_nil"), xaRtEmitUxFinishReadOnto);
}

/** Strip optional trailing CR, materialize string from mmap line buffer, unmap buffer, close pinned dup fd, and emit time-left guard. */
export function xaRtEmitUxFinishReadOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_url_done"), movRm(8n, 5n, -72n), cmpRi(8n, 0n), jcc("ne", "rt_url_strip"), label("rt_url_err_nil"), call("rt_ux_release_line"), movRi(0n, 11n), movRm(7n, 5n, -48n), movRm(6n, 5n, -64n), syscall(), movRi(0n, 7n), xaRtEpiOnto, label("rt_url_strip"), call("rt_ux_release_line"), movRm(1n, 5n, -56n), movRm(7n, 5n, -48n), cmpRi(1n, 0n), jcc("le", "rt_url_mk"), movRr(2n, 1n), subRi(2n, 1n), movzxRx8(9n, 7n, 2n), cmpRi(9n, 13n), jcc("ne", "rt_url_mk"), movRr(1n, 2n), label("rt_url_mk"), movRr(6n, 1n), call("rt_str_from_buf"), push(0n), movRi(0n, 11n), movRm(7n, 5n, -48n), movRm(6n, 5n, -64n), syscall(), pop(0n), xaRtEpiOnto, label("rt_url_map_failed"), call("rt_ux_release_line"), label("rt_url_nil"), movRi(0n, 7n), xaRtEpiOnto, label("rt_ux_release_line"), movRm(7n, 5n, -40n), movRi(0n, 3n), syscall(), ret(), label("rt_url_time_left"), call("rt_ux_time_left"), cmpRi(0n, 0n), jcc("le", "rt_url_err_nil"), ret());
}

/** Emit rt_ux_time_left, rt_ux_now_ns (CLOCK_MONOTONIC), and rt_ux_poll_with_timeout (round-up ns->ms poll) for bounded Unix socket I/O. */
export function xaRtEmitUxDeadlineOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_ux_time_left"), call("rt_ux_now_ns"), cmpRi(0n, 0n), jcc("l", "rt_ux_time_left_return"), movRm(8n, 5n, -80n), subRr(8n, 0n), movRr(0n, 8n), label("rt_ux_time_left_return"), ret(), label("rt_ux_now_ns"), movRi(7n, 1n), leaRm(6n, 5n, -104n), movRi(0n, 228n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_ux_clock_return"), movRm(0n, 5n, -104n), imulRri(0n, 0n, 1000000000n), movRm(1n, 5n, -96n), addRr(0n, 1n), label("rt_ux_clock_return"), ret(), label("rt_ux_poll_with_timeout"), addRi(0n, 999999n), cqo(), movRi(8n, 1000000n), idivR(8n), movRr(2n, 0n), leaRm(7n, 5n, -88n), movRi(6n, 1n), movRi(0n, 7n), syscall(), ret());
}

/** Assemble Unix-domain socket accept, bounded/unbounded line read, deadline helpers, and Alien-S bounded write/close routines. */
export function xaRtEmitUnixSocketsRwOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtEmitUxAcceptOnto(__th_1);
  const __th_3 = xaRtEmitUxReadLineOnto(__th_2);
  const __th_4 = xaSysEmitGroup("ux-write-bounded", __th_3);
  const __th_5 = xaRtEmitUxDeadlineOnto(__th_4);
  return xaSysEmitGroup("ux-write-close", __th_5);
}

/** Emits x86-64 native assembly routines for sys-lstat, sys-readlink, and sys-getcwd. */
export function xaRtEmitSysP2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_sys_lstat"), movRi(1n, 2n), call("rt_sb_chk_cap"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), xaRtProWith(4n, 168n), call("rt_check_no_nul"), leaRm(7n, 7n, 14n), leaRm(6n, 5n, -208n), movRi(0n, 6n), syscall(), cmpRi(0n, 0n), jcc("ge", "rt_b_sys_lstat_ok"), cmpRi(0n, -2n), jcc("e", "rt_b_sys_lstat_nil"), cmpRi(0n, -20n), jcc("e", "rt_b_sys_lstat_nil"), cmpRi(0n, -36n), jcc("e", "rt_b_sys_lstat_nil"), jmp("rt_io_err"), label("rt_b_sys_lstat_ok"), leaRm(8n, 5n, -184n), movRi(9n, 0n), movRx32(1n, 8n, 9n), movRr(2n, 1n), andRi(2n, 61440n), movRi(7n, 7n), cmpRi(2n, 16384n), jcc("ne", "rt_b_sys_lstat_notdir"), movRrip(7n, "rt_val_t"), label("rt_b_sys_lstat_notdir"), movRi(6n, 7n), call("rt_b_cons"), movMr(5n, -40n, 0n), leaRm(8n, 5n, -184n), movRi(9n, 0n), movRx32(7n, 8n, 9n), shlRi(7n, 3n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), movRm(7n, 5n, -120n), call("rt_i64_to_val"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), movRm(7n, 5n, -160n), call("rt_i64_to_val"), movRr(7n, 0n), movRm(6n, 5n, -40n), call("rt_b_cons"), xaRtEpiOnto, label("rt_b_sys_lstat_nil"), movRi(0n, 7n), xaRtEpiOnto, label("rt_b_sys_readlink"), movRi(1n, 2n), call("rt_sb_chk_cap"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), xaRtProWith(3n, 4096n), call("rt_check_no_nul"), leaRm(7n, 7n, 14n), leaRm(6n, 5n, -4128n), movRi(2n, 4096n), movRi(0n, 89n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_b_sys_readlink_nil"), cmpRi(0n, 4096n), jcc("ge", "rt_b_sys_readlink_nil"), movRr(6n, 0n), leaRm(7n, 5n, -4128n), call("rt_str_from_buf"), xaRtEpiOnto, label("rt_b_sys_readlink_nil"), movRi(0n, 7n), xaRtEpiOnto, label("rt_b_sys_getcwd"), movRi(1n, 2n), call("rt_sb_chk_cap"), xaRtProWith(3n, 4096n), leaRm(7n, 5n, -4128n), movRi(6n, 4096n), movRi(0n, 79n), syscall(), cmpRi(0n, 2n), jcc("l", "rt_b_sys_getcwd_err"), leaRm(7n, 5n, -4128n), movzxRm8(1n, 7n, 0n), cmpRi(1n, 47n), jcc("ne", "rt_b_sys_getcwd_err"), subRi(0n, 1n), movRr(6n, 0n), call("rt_str_from_buf"), xaRtEpiOnto, label("rt_b_sys_getcwd_err"), jmp("rt_io_err"), label("rt_b_write_stdout"), movRi(1n, 1n), call("rt_sb_chk_cap"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), movRm(2n, 7n, 6n), leaRm(6n, 7n, 14n), movRi(7n, 1n), call("rt_write_all"), cmpRi(0n, 0n), jcc("l", "rt_io_err"), movRrip(0n, "rt_val_t"), ret());
}

/** Emit x86-64 native subprocess pipe helpers: child fd/signal/exec setup for rt_b_proc_spawn. */
export function xaRtEmitProcSpawnChildOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(0n, 0n), movMr(5n, -112n, 0n), movMr(5n, -104n, 0n), movMr(5n, -96n, 0n), movMr(5n, -88n, 0n), movRi(7n, 13n), leaRm(6n, 5n, -112n), movRi(2n, 0n), movRi(10n, 8n), movRi(0n, 13n), syscall(), movRi(7n, 25n), leaRm(6n, 5n, -112n), movRi(2n, 0n), movRi(10n, 8n), movRi(0n, 13n), syscall(), leaRm(8n, 5n, -56n), movRi(9n, 0n), movRx32(7n, 8n, 9n), cmpRi(7n, 0n), jcc("ne", "rt_proc_sp_dup_in"), movRi(6n, 2n), movRi(2n, 0n), movRi(0n, 72n), syscall(), jmp("rt_proc_sp_in_ok"), label("rt_proc_sp_dup_in"), movRi(6n, 0n), movRi(0n, 33n), syscall(), label("rt_proc_sp_in_ok"), leaRm(8n, 5n, -64n), movRi(9n, 1n), movRx32(7n, 8n, 9n), cmpRi(7n, 1n), jcc("ne", "rt_proc_sp_dup_out"), movRi(6n, 2n), movRi(2n, 0n), movRi(0n, 72n), syscall(), jmp("rt_proc_sp_out_ok"), label("rt_proc_sp_dup_out"), movRi(6n, 1n), movRi(0n, 33n), syscall(), label("rt_proc_sp_out_ok"), leaRm(8n, 5n, -56n), movRi(9n, 0n), movRx32(7n, 8n, 9n), call("rt_os_close_gt2"), leaRm(8n, 5n, -56n), movRi(9n, 1n), movRx32(7n, 8n, 9n), call("rt_os_close_gt2"), leaRm(8n, 5n, -64n), movRi(9n, 0n), movRx32(7n, 8n, 9n), call("rt_os_close_gt2"), leaRm(8n, 5n, -64n), movRi(9n, 1n), movRx32(7n, 8n, 9n), call("rt_os_close_gt2"), movRm(8n, 5n, -2688n), movRi(9n, 0n), label("rt_proc_sp_slash"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 0n), jcc("e", "rt_proc_sp_path"), cmpRi(0n, 47n), jcc("e", "rt_proc_sp_verbatim"), addRi(9n, 1n), cmpRi(9n, 480n), jcc("g", "rt_proc_sp_cdie"), jmp("rt_proc_sp_slash"), label("rt_proc_sp_verbatim"), movRm(7n, 5n, -2688n), leaRm(6n, 5n, -2688n), movRrip(2n, "rt_cli_envp"), movRi(0n, 59n), syscall(), jmp("rt_proc_sp_cdie"), label("rt_proc_sp_path"), cmpRi(9n, 0n), jcc("e", "rt_proc_sp_cdie"), leaRip(7n, "rt_cstr_pfx_usrbin"), movRm(6n, 5n, -2688n), leaRm(2n, 5n, -624n), leaRm(1n, 5n, -2688n), call("rt_sexec_try_pfx"), leaRip(7n, "rt_cstr_pfx_bin"), movRm(6n, 5n, -2688n), leaRm(2n, 5n, -624n), leaRm(1n, 5n, -2688n), call("rt_sexec_try_pfx"), leaRip(7n, "rt_cstr_pfx_usrlocbin"), movRm(6n, 5n, -2688n), leaRm(2n, 5n, -624n), leaRm(1n, 5n, -2688n), call("rt_sexec_try_pfx"), label("rt_proc_sp_cdie"), movRm(8n, 5n, -2688n), movRi(9n, 0n), movRi(10n, 0n), label("rt_proc_sp_nl"), movzxRx8(0n, 8n, 9n), cmpRi(0n, 0n), jcc("e", "rt_proc_sp_nl_done"), cmpRi(0n, 47n), jcc("ne", "rt_proc_sp_nlc"), movRi(10n, 1n), label("rt_proc_sp_nlc"), addRi(9n, 1n), jmp("rt_proc_sp_nl"), label("rt_proc_sp_nl_done"), movRi(7n, 2n), leaRip(6n, "rt_msg_pspawn_pre"), movRi(2n, 28n), movRi(0n, 1n), syscall(), movRi(7n, 2n), movRr(6n, 8n), movRr(2n, 9n), movRi(0n, 1n), syscall(), cmpRi(10n, 0n), jcc("e", "rt_proc_sp_hint"), leaRip(6n, "rt_msg_sexec_post2"), movRi(2n, 2n), jmp("rt_proc_sp_dgw"), label("rt_proc_sp_hint"), leaRip(6n, "rt_msg_sexec_post"), movRi(2n, 89n), label("rt_proc_sp_dgw"), movRi(7n, 2n), movRi(0n, 1n), syscall(), movRi(7n, 127n), movRi(0n, 231n), syscall());
}

/** Emit x86-64 native rt_b_proc_spawn with 64-slot generation-pinned table reservation and zero-leak cleanup. */
export function xaRtEmitProcSpawnOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_proc_err_handle"), leaRip(7n, "rt_msg_proc_handle"), jmp("rt_fatal"), label("rt_proc_err_full"), leaRip(7n, "rt_msg_proc_full"), jmp("rt_fatal"), label("rt_b_proc_spawn"), movRi(1n, 8n), call("rt_sb_chk_cap"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_err_pair"), xaRtProWith(3n, 2720n), leaRm(8n, 5n, -2688n), movRi(9n, 0n), label("rt_proc_sp_avloop"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_proc_sp_avend"), cmpRi(9n, 256n), jcc("ge", "rt_prim_oob"), movRm(10n, 7n, 7n), movRr(0n, 10n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), push(7n), push(8n), push(9n), subRi(4n, 8n), movRr(7n, 10n), call("rt_check_no_nul"), addRi(4n, 8n), pop(9n), pop(8n), pop(7n), movRm(10n, 7n, 7n), leaRm(10n, 10n, 14n), movXr64(8n, 9n, 10n), addRi(9n, 1n), movRm(7n, 7n, 15n), jmp("rt_proc_sp_avloop"), label("rt_proc_sp_avend"), cmpRi(7n, 7n), jcc("ne", "rt_err_pair"), movRi(10n, 0n), movXr64(8n, 9n, 10n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_lock"), leaRip(8n, "rt_proc_tab"), movRi(9n, 0n), label("rt_proc_sp_scan"), movRr(10n, 9n), shlRi(10n, 5n), movRr(0n, 8n), addRr(0n, 10n), movRm(1n, 0n, 0n), cmpRi(1n, 0n), jcc("e", "rt_proc_sp_slot_ok"), addRi(9n, 1n), cmpRi(9n, 64n), jcc("b", "rt_proc_sp_scan"), label("rt_proc_sp_full_unlock"), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_proc_err_full"), label("rt_proc_sp_slot_ok"), movRrip(2n, "rt_proc_generation"), movRi(1n, 281474976710655n), cmpRr(2n, 1n), jcc("ae", "rt_proc_sp_full_unlock"), addRi(2n, 1n), movRipr("rt_proc_generation", 2n), shlRi(2n, 6n), orRr(2n, 9n), movMr(5n, -40n, 9n), movMr(5n, -48n, 2n), movRi(1n, -1n), movMr(0n, 0n, 1n), movRi(2n, 0n), movMr(0n, 8n, 2n), movMr(0n, 16n, 1n), movMr(0n, 24n, 1n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), leaRm(7n, 5n, -56n), movRi(6n, 524288n), movRi(0n, 293n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_proc_sp_err_slot"), leaRm(7n, 5n, -64n), movRi(6n, 524288n), movRi(0n, 293n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_proc_sp_err_p1"), movRi(0n, 57n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_proc_sp_err_p2"), cmpRi(0n, 0n), jcc("ne", "rt_proc_sp_parent"), xaRtEmitProcSpawnChildOnto, label("rt_proc_sp_err_p2"), leaRm(8n, 5n, -64n), movRi(9n, 0n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRm(8n, 5n, -64n), movRi(9n, 1n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), label("rt_proc_sp_err_p1"), leaRm(8n, 5n, -56n), movRi(9n, 0n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRm(8n, 5n, -56n), movRi(9n, 1n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), label("rt_proc_sp_err_slot"), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(9n, 5n, -40n), shlRi(9n, 5n), leaRip(8n, "rt_proc_tab"), addRr(8n, 9n), movRi(0n, 0n), movMr(8n, 0n, 0n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_io_err"), label("rt_proc_sp_parent"), movMr(5n, -72n, 0n), leaRm(8n, 5n, -56n), movRi(9n, 0n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRm(8n, 5n, -64n), movRi(9n, 1n), movRx32(7n, 8n, 9n), movRi(0n, 3n), syscall(), leaRm(8n, 5n, -56n), movRi(9n, 1n), movRx32(0n, 8n, 9n), movMr(5n, -80n, 0n), leaRm(8n, 5n, -64n), movRi(9n, 0n), movRx32(0n, 8n, 9n), movMr(5n, -88n, 0n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(9n, 5n, -40n), shlRi(9n, 5n), leaRip(8n, "rt_proc_tab"), addRr(8n, 9n), movRm(0n, 5n, -72n), movMr(8n, 8n, 0n), movRm(0n, 5n, -80n), movMr(8n, 16n, 0n), movRm(0n, 5n, -88n), movMr(8n, 24n, 0n), movRm(0n, 5n, -48n), movMr(8n, 0n, 0n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(0n, 5n, -48n), shlRi(0n, 3n), xaRtEpiOnto);
}

/**
 * Emit x86-64 native rt_b_proc_write, rt_b_proc_read_line, and rt_b_proc_wait over the generation-pinned process table.
 * proc-read-line raises the 16 MiB overflow error again on a handle whose out_r carries the bit-32 poison flag.
 */
export function xaRtEmitProcIoWaitOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_proc_write"), movRi(1n, 8n), call("rt_sb_chk_cap"), movRr(0n, 7n), testRi(0n, 7n), jcc("ne", "rt_proc_err_handle"), sarRi(7n, 3n), cmpRi(7n, 64n), jcc("l", "rt_proc_err_handle"), cmpRi(6n, 7n), jcc("e", "rt_proc_wr_eof"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_os_notstr"), xaRtProWith(3n, 32n), movMr(5n, -64n, 7n), leaRm(8n, 6n, 14n), movMr(5n, -48n, 8n), movRm(9n, 6n, 6n), movMr(5n, -56n, 9n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8n, 5n, -64n), movRr(9n, 8n), andRi(9n, 63n), shlRi(9n, 5n), leaRip(10n, "rt_proc_tab"), addRr(10n, 9n), movRm(0n, 10n, 0n), cmpRr(0n, 8n), jcc("ne", "rt_proc_wr_bad_unlock"), movRm(7n, 10n, 16n), cmpRi(7n, 0n), jcc("l", "rt_proc_wr_closed_unlock"), movRi(6n, 1030n), movRi(2n, 0n), movRi(0n, 72n), syscall(), movMr(5n, -40n, 0n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(0n, 5n, -40n), cmpRi(0n, 0n), jcc("l", "rt_io_err"), label("rt_proc_wr_loop"), movRm(2n, 5n, -56n), cmpRi(2n, 0n), jcc("le", "rt_proc_wr_ok"), movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), movRi(0n, 1n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_proc_wr_loop"), cmpRi(0n, 0n), jcc("le", "rt_proc_wr_err"), movRm(8n, 5n, -48n), addRr(8n, 0n), movMr(5n, -48n, 8n), movRm(8n, 5n, -56n), subRr(8n, 0n), movMr(5n, -56n, 8n), jmp("rt_proc_wr_loop"), label("rt_proc_wr_ok"), movRm(7n, 5n, -40n), movRi(0n, 3n), syscall(), movRrip(0n, "rt_val_t"), xaRtEpiOnto, label("rt_proc_wr_err"), movRm(7n, 5n, -40n), movRi(0n, 3n), syscall(), jmp("rt_io_err"), label("rt_proc_wr_bad_unlock"), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_proc_err_handle"), label("rt_proc_wr_closed_unlock"), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), jmp("rt_io_err"), label("rt_proc_wr_eof"), xaRtProWith(3n, 16n), movMr(5n, -40n, 7n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8n, 5n, -40n), movRr(9n, 8n), andRi(9n, 63n), shlRi(9n, 5n), leaRip(10n, "rt_proc_tab"), addRr(10n, 9n), movRm(0n, 10n, 0n), cmpRr(0n, 8n), jcc("ne", "rt_proc_wr_bad_unlock"), movRm(2n, 10n, 16n), movRi(1n, -1n), movMr(10n, 16n, 1n), movMr(5n, -48n, 2n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(7n, 5n, -48n), cmpRi(7n, 0n), jcc("l", "rt_proc_wr_eof_done"), movRi(0n, 3n), syscall(), label("rt_proc_wr_eof_done"), movRrip(0n, "rt_val_t"), xaRtEpiOnto, label("rt_b_proc_read_line"), movRi(1n, 8n), call("rt_sb_chk_cap"), movRr(0n, 7n), testRi(0n, 7n), jcc("ne", "rt_proc_err_handle"), sarRi(7n, 3n), cmpRi(7n, 64n), jcc("l", "rt_proc_err_handle"), xaRtProWith(3n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 7n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8n, 5n, -40n), movRr(9n, 8n), andRi(9n, 63n), shlRi(9n, 5n), leaRip(10n, "rt_proc_tab"), addRr(10n, 9n), movRm(0n, 10n, 0n), cmpRr(0n, 8n), jcc("ne", "rt_proc_wr_bad_unlock"), movRm(7n, 10n, 24n), cmpRi(7n, 0n), jcc("l", "rt_proc_wr_closed_unlock"), movRr(0n, 7n), shrRi(0n, 32n), cmpRi(0n, 0n), jcc("ne", "rt_proc_rd_poison_unlock"), movRi(6n, 1030n), movRi(2n, 0n), movRi(0n, 72n), syscall(), movMr(5n, -40n, 0n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(7n, 5n, -40n), cmpRi(7n, 0n), jcc("l", "rt_io_err"), movRr(8n, 7n), addRi(8n, 1n), movGsr(65520n, 8n), movRm(6n, 5n, -48n), call("rt_fd_read_line"), movRr(14n, 0n), movRi(8n, 0n), movGsr(65520n, 8n), movRm(7n, 5n, -40n), movRi(0n, 3n), syscall(), movRr(0n, 14n), xaRtEpiOnto, label("rt_proc_rd_poison_unlock"), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), leaRip(7n, "rt_msg_rl_toolarge"), jmp("rt_fatal"), xaRtEmitProcWaitOnto);
}

/**
 * Emit rt_b_proc_wait: reserve the slot (handle -1), close the child's stdin, drain its stdout to EOF through a reused
 * 2 KiB stack buffer (no SIGPIPE for a still-writing child), reap with wait4, then close stdout and free the slot.
 */
export function xaRtEmitProcWaitOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_proc_wait"), movRi(1n, 8n), call("rt_sb_chk_cap"), movRr(0n, 7n), testRi(0n, 7n), jcc("ne", "rt_proc_err_handle"), sarRi(7n, 3n), cmpRi(7n, 64n), jcc("l", "rt_proc_err_handle"), xaRtProWith(3n, 2096n), movMr(5n, -40n, 7n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(8n, 5n, -40n), movRr(9n, 8n), andRi(9n, 63n), shlRi(9n, 5n), leaRip(10n, "rt_proc_tab"), addRr(10n, 9n), movRm(0n, 10n, 0n), cmpRr(0n, 8n), jcc("ne", "rt_proc_wr_bad_unlock"), movMr(5n, -72n, 10n), movRm(1n, 10n, 8n), movMr(5n, -40n, 1n), movRm(1n, 10n, 16n), movMr(5n, -48n, 1n), movRm(1n, 10n, 24n), cmpRi(1n, 0n), jcc("l", "rt_proc_wt_or_ok"), andRi(1n, 2147483647n), label("rt_proc_wt_or_ok"), movMr(5n, -56n, 1n), movRi(1n, -1n), movMr(10n, 0n, 1n), movMr(10n, 16n, 1n), movMr(10n, 24n, 1n), movRi(1n, 0n), movMr(10n, 8n, 1n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(7n, 5n, -48n), cmpRi(7n, 0n), jcc("l", "rt_proc_wt_drain"), movRi(0n, 3n), syscall(), label("rt_proc_wt_drain"), movRm(7n, 5n, -56n), cmpRi(7n, 0n), jcc("l", "rt_proc_wt_wait"), leaRm(6n, 5n, -2128n), movRi(2n, 2048n), movRi(0n, 0n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_proc_wt_drain"), cmpRi(0n, 0n), jcc("g", "rt_proc_wt_drain"), label("rt_proc_wt_wait"), movRi(0n, 0n), movMr(5n, -64n, 0n), label("rt_proc_wt_w4"), movRm(7n, 5n, -40n), leaRm(6n, 5n, -64n), movRi(2n, 0n), movRi(10n, 0n), movRi(0n, 61n), syscall(), cmpRi(0n, -4n), jcc("e", "rt_proc_wt_w4"), movMr(5n, -80n, 0n), movRm(7n, 5n, -56n), cmpRi(7n, 0n), jcc("l", "rt_proc_wt_rel"), movRi(0n, 3n), syscall(), label("rt_proc_wt_rel"), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_lock"), movRm(10n, 5n, -72n), movRi(1n, 0n), movMr(10n, 0n, 1n), leaRip(7n, "rt_proc_lock"), call("rt_act_spin_unlock"), movRm(0n, 5n, -80n), cmpRi(0n, 0n), jcc("l", "rt_io_err"), movRm(0n, 5n, -64n), andRi(0n, 65535n), movRr(1n, 0n), andRi(1n, 127n), cmpRi(1n, 0n), jcc("ne", "rt_proc_wt_sig"), shrRi(0n, 8n), andRi(0n, 255n), jmp("rt_proc_wt_ret"), label("rt_proc_wt_sig"), movRr(0n, 1n), addRi(0n, 128n), label("rt_proc_wt_ret"), shlRi(0n, 3n), xaRtEpiOnto);
}

/** Assemble OS builtins (Alien-S os-cold group: env/clock/exec/fs), Unix sockets, and streaming proc-* pipe builtins. */
export function xaRtEmitOsBuiltinsOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSysEmitGroup("os-cold", __th_1);
  const __th_3 = xaRtEmitUnixSocketsOnto(__th_2);
  const __th_4 = xaRtEmitSysP2Onto(__th_3);
  const __th_5 = xaRtEmitProcSpawnOnto(__th_4);
  return xaRtEmitProcIoWaitOnto(__th_5);
}

/** Unwind any active with-arena frames above the target rbp when unwinding outside a dedicated sandbox stack. */
export function xaRtEmitSbUnwindArenaOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 65472n), cmpRi(0n, 0n), jcc("ne", "rt_sbu_noarena"), movRgs(0n, 65496n), cmpRi(0n, 0n), jcc("e", "rt_sbu_noarena"), push(7n), push(6n), push(2n), subRi(4n, 8n), movRr(7n, 5n), movRi(6n, 0n), call("rt_arena_unwind_to"), addRi(4n, 8n), pop(2n), pop(6n), pop(7n), label("rt_sbu_noarena"));
}

/** Unwind any with-arena frames leaked inside a failed sandbox invocation and mark the enclosing arena dirty. */
export function xaRtEmitSbCatchArenaOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 65496n), movRm(7n, 5n, -320n), cmpRr(0n, 7n), jcc("be", "rt_sbc_noarena"), movRi(6n, 1n), call("rt_arena_unwind_to_depth"), label("rt_sbc_noarena"));
}

/** Unwind any with-arena frames left open at normal sandbox exit without dirtying outer arenas. */
export function xaRtEmitSbNormArenaOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 65496n), movRm(7n, 5n, -320n), cmpRr(0n, 7n), jcc("be", "rt_sbnr_noarena"), movRi(6n, 0n), call("rt_arena_unwind_to_depth"), label("rt_sbnr_noarena"));
}

/** Emit rt_gc_sync_arenas: rebase every active arena frame's nursery mark to the fresh nursery base after GC. */
export function xaRtEmitGcSyncArenasOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_gc_sync_arenas"), movRgs(0n, 65496n), cmpRi(0n, 0n), jcc("e", "rt_gcsa_done"), movGsr(65488n, 14n), movRgs(1n, 0n), addRi(1n, 63424n), movRi(2n, 0n), label("rt_gcsa_loop"), cmpRr(2n, 0n), jcc("ae", "rt_gcsa_done"), movMr(1n, 0n, 14n), addRi(1n, 32n), addRi(2n, 1n), jmp("rt_gcsa_loop"), label("rt_gcsa_done"), ret());
}

/** Emit rt_old_alloc: bump-allocate directly in old space (triggering major GC if full) for arena-escaping value evacuation. */
export function xaRtEmitOldAllocOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_old_alloc"), cmpRi(7n, 536870912n), jcc("a", "rt_prim_oob"), movRgs(0n, 56n), movRr(1n, 0n), addRr(1n, 7n), movRgs(2n, 48n), cmpRr(1n, 2n), jcc("a", "rt_oa_slow"), movGsr(56n, 1n), movRgs(8n, 176n), addRr(8n, 7n), movGsr(176n, 8n), ret(), label("rt_oa_slow"), xaRtProWith(3n, 16n), movMr(5n, -40n, 7n), movRi(7n, -1n), call("rt_gc"), movRm(7n, 5n, -40n), movRgs(0n, 56n), movRr(1n, 0n), addRr(1n, 7n), movRgs(2n, 48n), cmpRr(1n, 2n), jcc("a", "rt_io_err"), movGsr(56n, 1n), movRgs(8n, 176n), addRr(8n, 7n), movGsr(176n, 8n), xaRtEpiOnto);
}

/** Emit rt_arena_enter: push a 32-byte arena frame (nursery mark, GC count, catch-return ptr, rbp) onto TLS+63424 (max depth 64). */
export function xaRtEmitArenaEnterOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_arena_enter"), movRgs(0n, 65496n), cmpRi(0n, 64n), jcc("ae", "rt_err_arena_depth"), movRr(1n, 0n), shlRi(1n, 5n), movRgs(2n, 0n), addRr(1n, 2n), leaRm(1n, 1n, 63424n), movMr(1n, 0n, 12n), movRgs(2n, 144n), movMr(1n, 8n, 2n), movRgs(2n, 208n), shlRi(2n, 1n), movMr(1n, 16n, 2n), movMr(1n, 24n, 5n), movGsr(65488n, 12n), addRi(0n, 1n), movGsr(65496n, 0n), movRi(0n, 7n), ret());
}

/** Emit rt_arena_unwind_to_depth: truncate the arena stack to a saved depth and optionally mark the outer arena dirty. */
export function xaRtEmitArenaUnwindDepthOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_arena_unwind_to_depth"), movRgs(0n, 65496n), cmpRr(0n, 7n), jcc("be", "rt_aud_ret"), movGsr(65496n, 7n), cmpRi(7n, 0n), jcc("ne", "rt_aud_outer"), movRi(10n, 0n), movGsr(65488n, 10n), ret(), label("rt_aud_outer"), movRr(1n, 7n), subRi(1n, 1n), shlRi(1n, 5n), movRgs(8n, 0n), addRr(1n, 8n), leaRm(1n, 1n, 63424n), movRm(10n, 1n, 0n), movGsr(65488n, 10n), cmpRi(6n, 0n), jcc("e", "rt_aud_ret"), movRm(10n, 1n, 16n), orRi(10n, 1n), movMr(1n, 16n, 10n), label("rt_aud_ret"), ret());
}

/** Emit rt_arena_unwind_to: pop arena frames belonging to unwound stack/catch-return frames and dirty the surviving outer arena. */
export function xaRtEmitArenaUnwindOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_arena_unwind_to"), movRgs(0n, 65496n), movRgs(8n, 0n), addRi(8n, 63424n), label("rt_auw_loop"), cmpRi(0n, 0n), jcc("be", "rt_auw_done"), movRr(1n, 0n), subRi(1n, 1n), shlRi(1n, 5n), addRr(1n, 8n), movRm(10n, 1n, 24n), cmpRr(10n, 7n), jcc("b", "rt_auw_pop"), jcc("a", "rt_auw_mark_outer"), cmpRi(6n, 0n), jcc("e", "rt_auw_mark_outer"), movRm(11n, 1n, 16n), shrRi(11n, 1n), cmpRr(11n, 6n), jcc("b", "rt_auw_mark_outer"), label("rt_auw_pop"), subRi(0n, 1n), jmp("rt_auw_loop"), label("rt_auw_mark_outer"), movRm(11n, 1n, 16n), orRi(11n, 1n), movMr(1n, 16n, 11n), movRm(10n, 1n, 0n), jmp("rt_auw_store"), label("rt_auw_done"), movRi(10n, 0n), label("rt_auw_store"), movGsr(65496n, 0n), movGsr(65488n, 10n), ret(), xaRtEmitArenaUnwindDepthOnto);
}

/**
 * When the outermost with-arena has exited (depth now 0) outside the sandbox and r12 is at or below the main nursery's
 * base + TLS[32], drop any region growth (TLS[24] = r13 = that soft end, only when TLS[24] is above it), so code after
 * the scope does not inherit the grown nursery. Scratch registers ra/rb only; lbl must be unique. Error unwinds
 * (rt_arena_unwind_to*) leave the shrink to the next GC, which keeps r13 consistent with the sandbox's saved TLS[368].
 */
export function xaRtEmitArenaExitShrinkOnto(lbl: unknown, ra: unknown, rb: unknown, acc: unknown): unknown {
  return xaAsm(acc, movRgs(ra, 65496n), cmpRi(ra, 0n), jcc("ne", lbl), movRgs(ra, 320n), cmpRi(ra, 2n), jcc("e", lbl), movRgs(ra, 16n), movRrip(rb, "rt_nur_rsv_base"), cmpRr(ra, rb), jcc("ne", lbl), movRgs(rb, 32n), addRr(ra, rb), cmpRr(12n, ra), jcc("a", lbl), movRgs(rb, 24n), cmpRr(rb, ra), jcc("be", lbl), movGsr(24n, ra), movRr(13n, ra), label(lbl));
}

/** Emit rt_arena_do_reset: rewind bump pointer r12 back to the arena mark, charging sandbox used bytes before reclaiming nursery space. */
export function xaRtEmitArenaResetOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_arena_do_reset"), movRgs(1n, 320n), cmpRi(1n, 2n), jcc("e", "rt_drst_sb"), movRr(12n, 7n), xaRtEmitArenaExitShrinkOnto("rt_drst_nshr", 1n, 2n), ret(), label("rt_drst_sb"), movRgs(2n, 408n), cmpRr(12n, 2n), jcc("be", "rt_drst_set408"), movRr(8n, 12n), subRr(8n, 2n), movRgs(9n, 336n), cmpRr(8n, 9n), jcc("a", "rt_drst_mem_err"), subRr(9n, 8n), movGsr(336n, 9n), label("rt_drst_set408"), movGsr(408n, 7n), movRr(12n, 7n), movRgs(13n, 368n), movRgs(8n, 336n), movRr(9n, 13n), subRr(9n, 12n), cmpRr(8n, 9n), jcc("ae", "rt_drst_done"), movRr(13n, 12n), addRr(13n, 8n), label("rt_drst_done"), ret(), label("rt_drst_mem_err"), movRi(9n, 0n), movGsr(336n, 9n), jmp("rt_sandbox_mem_err"));
}

/** Emit rt_arena_evac_copy: Cheney-copy an arena-allocated object into old space via rt_old_alloc with forwarding pointers. */
export function xaRtEmitArenaEvacOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_arena_evac_copy"), movRr(0n, 7n), testRi(7n, 7n), jcc("e", "rt_aev_ret"), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 7n), jcc("e", "rt_aev_ret"), movRr(6n, 7n), andRi(6n, -8n), cmpRr(6n, 14n), jcc("b", "rt_aev_ret"), cmpRr(6n, 15n), jcc("ae", "rt_aev_ret"), movRm(2n, 6n, 0n), testRi(2n, 7n), jcc("e", "rt_aev_move"), movRr(0n, 2n), ret(), label("rt_aev_move"), movRr(8n, 2n), shrRi(8n, 8n), push(6n), push(8n), push(1n), movRr(7n, 8n), call("rt_old_alloc"), pop(10n), pop(8n), pop(6n), movRr(9n, 6n), movRr(2n, 0n), movRr(7n, 0n), movRr(1n, 8n), shrRi(1n, 3n), repMovsq(), movRr(0n, 2n), orRr(0n, 10n), movMr(9n, 0n, 0n), label("rt_aev_ret"), ret(), xaRtEmitArenaScanOnto);
}

/** Emit rt_arena_scan_range: evacuate every pointer slot in an evacuated old-space object and record write barriers via rt_rem_slot. */
export function xaRtEmitArenaScanOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_arena_scan_range"), label("rt_asr_loop"), cmpRr(11n, 10n), jcc("ae", "rt_asr_done"), push(10n), push(11n), subRi(4n, 8n), movRm(7n, 11n, 0n), call("rt_arena_evac_copy"), movRm(7n, 4n, 8n), movRr(6n, 0n), call("rt_rem_slot"), addRi(4n, 8n), pop(11n), pop(10n), addRi(11n, 8n), jmp("rt_asr_loop"), label("rt_asr_done"), ret());
}

/** Emit rt_arena_exit entry: bypass arena rewind (marking outer arena dirty) when returning multiple values. */
export function xaRtEmitArenaExitMvOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_arena_exit"), leaRm(10n, 4n, 8n), movRgs(9n, 224n), cmpRr(9n, 10n), jcc("ne", "rt_ae_single"), movRgs(9n, 216n), cmpRi(9n, 1n), jcc("le", "rt_ae_single"), label("rt_arena_exit_mv"), movRgs(0n, 65496n), cmpRi(0n, 0n), jcc("e", "rt_ae_mv_ret"), subRi(0n, 1n), movGsr(65496n, 0n), cmpRi(0n, 0n), jcc("e", "rt_ae_mv_zmark"), movRr(10n, 0n), shlRi(10n, 5n), movRgs(11n, 0n), addRr(11n, 10n), leaRm(11n, 11n, 63424n), movRm(9n, 11n, -32n), movGsr(65488n, 9n), movRm(9n, 11n, -16n), orRi(9n, 1n), movMr(11n, -16n, 9n), jmp("rt_ae_mv_ret"), label("rt_ae_mv_zmark"), movRi(9n, 0n), movGsr(65488n, 9n), xaRtEmitArenaExitShrinkOnto("rt_ae_mv_nshr", 9n, 10n), label("rt_ae_mv_ret"), movRr(0n, 7n), ret(), label("rt_ae_single"));
}

/** Emit rt_arena_exit: pop arena frame, fast-reset r12 if clean and return value is outside arena, or evacuate return graph if inside. */
export function xaRtEmitArenaExitOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitArenaExitMvOnto, movRgs(0n, 65496n), cmpRi(0n, 0n), jcc("ne", "rt_ae_pop"), movRr(0n, 7n), ret(), label("rt_ae_pop"), subRi(0n, 1n), movGsr(65496n, 0n), movRr(1n, 0n), shlRi(1n, 5n), movRgs(8n, 0n), addRr(8n, 1n), leaRm(8n, 8n, 63424n), movRm(9n, 8n, 0n), movRm(10n, 8n, 8n), movRm(11n, 8n, 16n), cmpRi(0n, 0n), jcc("e", "rt_ae_zero_mark"), movRm(1n, 8n, -32n), jmp("rt_ae_set_mark"), label("rt_ae_zero_mark"), movRi(1n, 0n), label("rt_ae_set_mark"), movGsr(65488n, 1n), testRi(11n, 1n), jcc("e", "rt_ae_chk_gc"), cmpRi(0n, 0n), jcc("e", "rt_ae_ret_unchanged"), movRm(1n, 8n, -16n), orRi(1n, 1n), movMr(8n, -16n, 1n), jmp("rt_ae_ret_unchanged"), label("rt_ae_chk_gc"), movRgs(1n, 144n), cmpRr(10n, 1n), jcc("ne", "rt_ae_ret_unchanged"), cmpRr(12n, 9n), jcc("be", "rt_ae_ret_unchanged"), testRi(7n, 7n), jcc("e", "rt_ae_fast_reset"), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 7n), jcc("e", "rt_ae_fast_reset"), movRr(2n, 7n), andRi(2n, -8n), cmpRr(2n, 9n), jcc("b", "rt_ae_fast_reset"), cmpRr(2n, 12n), jcc("ae", "rt_ae_fast_reset"), jmp("rt_ae_evac"), label("rt_ae_fast_reset"), movRr(0n, 7n), movRr(7n, 9n), jmp("rt_arena_do_reset"), label("rt_ae_ret_unchanged"), xaRtEmitArenaExitShrinkOnto("rt_ae_nshr", 10n, 11n), movRr(0n, 7n), ret(), xaRtEmitArenaEvacMainOnto);
}

/** Emit rt_ae_evac: trigger major GC if old space lacks room for worst-case arena evacuation, else enter Cheney evacuation. */
export function xaRtEmitArenaEvacMainOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_ae_evac"), xaRtProWith(4n, 40n), movMr(5n, -40n, 7n), movMr(5n, -48n, 9n), movMr(5n, -56n, 12n), movRr(14n, 9n), movRr(15n, 12n), movRgs(0n, 56n), movRr(1n, 15n), subRr(1n, 14n), addRr(0n, 1n), movRgs(2n, 48n), cmpRr(0n, 2n), jcc("be", "rt_ae_do_evac"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_ae_pf_nogas"), movRgs(0n, 408n), cmpRr(12n, 0n), jcc("be", "rt_ae_pf_nogas"), movRr(1n, 12n), subRr(1n, 0n), movRgs(8n, 336n), cmpRr(1n, 8n), jcc("a", "rt_sandbox_mem_err"), subRr(8n, 1n), movGsr(336n, 8n), movGsr(408n, 12n), label("rt_ae_pf_nogas"), movRi(7n, -1n), call("rt_gc"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_ae_pf_done"), movGsr(368n, 13n), movGsr(408n, 12n), movRr(7n, 12n), call("rt_arena_do_reset"), label("rt_ae_pf_done"), movRm(0n, 5n, -40n), xaRtEpiOnto, xaRtEmitArenaCheneyOnto);
}

/** Emit rt_ae_do_evac: BFS Cheney-scan evacuated return graph in old space, charge sandbox memory, dirty outer arena, and rewind r12. */
export function xaRtEmitArenaCheneyOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_ae_do_evac"), movRgs(3n, 56n), movMr(5n, -64n, 3n), movRm(7n, 5n, -40n), call("rt_arena_evac_copy"), movMr(5n, -40n, 0n), label("rt_ae_cheney"), movRgs(1n, 56n), cmpRr(3n, 1n), jcc("ae", "rt_ae_evac_done"), movRm(0n, 3n, 0n), movRr(1n, 0n), shrRi(1n, 8n), addRr(1n, 3n), movMr(5n, -72n, 1n), andRi(0n, 248n), cmpRi(0n, 8n), jcc("e", "rt_ae_ch_pair"), xaRtEmitSlot8BranchesOnto("rt_ae_ch_cell"), cmpRi(0n, 32n), jcc("e", "rt_ae_ch_clo"), cmpRi(0n, 104n), jcc("e", "rt_ae_ch_vec"), cmpRi(0n, 168n), jcc("e", "rt_ae_ch_s16"), cmpRi(0n, 232n), jcc("e", "rt_ae_ch_hnode"), movRm(3n, 5n, -72n), jmp("rt_ae_cheney"), label("rt_ae_ch_hnode"), movRm(10n, 5n, -72n), leaRm(11n, 3n, 16n), jmp("rt_ae_ch_scan"), label("rt_ae_ch_vec"), movRm(10n, 3n, 8n), shlRi(10n, 3n), leaRm(11n, 3n, 16n), addRr(10n, 11n), jmp("rt_ae_ch_scan"), label("rt_ae_ch_s16"), leaRm(11n, 3n, 16n), leaRm(10n, 3n, 24n), jmp("rt_ae_ch_scan"), label("rt_ae_ch_pair"), leaRm(11n, 3n, 8n), leaRm(10n, 3n, 24n), jmp("rt_ae_ch_scan"), label("rt_ae_ch_cell"), leaRm(11n, 3n, 8n), leaRm(10n, 3n, 16n), jmp("rt_ae_ch_scan"), label("rt_ae_ch_clo"), movRm(10n, 3n, 24n), addRi(10n, 1n), shlRi(10n, 3n), leaRm(11n, 3n, 32n), addRr(10n, 11n), label("rt_ae_ch_scan"), call("rt_arena_scan_range"), movRm(3n, 5n, -72n), jmp("rt_ae_cheney"), label("rt_ae_evac_done"), movRgs(8n, 56n), movRm(9n, 5n, -64n), subRr(8n, 9n), movRgs(1n, 320n), cmpRi(1n, 2n), jcc("ne", "rt_ae_nosb"), movRgs(9n, 336n), cmpRr(8n, 9n), jcc("a", "rt_sandbox_mem_err"), subRr(9n, 8n), movGsr(336n, 9n), label("rt_ae_nosb"), movRgs(8n, 65496n), cmpRi(8n, 0n), jcc("e", "rt_ae_noouter"), subRi(8n, 1n), shlRi(8n, 5n), movRgs(9n, 0n), addRr(8n, 9n), leaRm(8n, 8n, 63424n), movRm(9n, 8n, 16n), orRi(9n, 1n), movMr(8n, 16n, 9n), label("rt_ae_noouter"), movRm(0n, 5n, -40n), movRm(7n, 5n, -48n), call("rt_arena_do_reset"), xaRtEpiOnto);
}

/** Assemble the scoped with-arena nursery-rewind and return-value evacuation runtime subsystem. */
export function xaRtEmitArenaOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtEmitGcSyncArenasOnto(__th_1);
  const __th_3 = xaRtEmitOldAllocOnto(__th_2);
  const __th_4 = xaRtEmitArenaEnterOnto(__th_3);
  const __th_5 = xaRtEmitArenaUnwindOnto(__th_4);
  const __th_6 = xaRtEmitArenaResetOnto(__th_5);
  const __th_7 = xaRtEmitArenaEvacOnto(__th_6);
  return xaRtEmitArenaExitOnto(__th_7);
}

/** Top-level emitter assembling _start/CLI, syscalls, CPUID, perm/2-gen GC, arenas, symbols, strings, file/console I/O, parser, JIT, sandbox, profiler, and OS/Unix sockets. */
export function xaRtEmitGcioAllOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtEmitStartCliOnto(__th_1);
  const __th_3 = xaRtEmitSysHelpersOnto(__th_2);
  const __th_4 = xaRtEmitCpuDetectOnto(__th_3);
  const __th_5 = xaRtEmitPermAllocOnto(__th_4);
  const __th_6 = xaRtEmitGcAllocOnto(__th_5);
  const __th_7 = xaRtEmitArenaOnto(__th_6);
  const __th_8 = xaRtEmitInitOnto(__th_7);
  const __th_9 = xaRtEmitSymbolsOnto(__th_8);
  const __th_10 = xaRtEmitStringsOnto(__th_9);
  const __th_11 = xaRtEmitStringExtOnto(__th_10);
  const __th_12 = xaRtEmitFileIoOnto(__th_11);
  const __th_13 = xaRtEmitConsoleIoOnto(__th_12);
  const __th_14 = xaRtEmitManifestReplPart1Onto(__th_13);
  const __th_15 = xaRtEmitFastParserPart1Onto(__th_14);
  const __th_16 = xaRtEmitJitCallOnto(__th_15);
  const __th_17 = xaRtEmitSandboxAllOnto(__th_16);
  const __th_18 = xaRtEmitProfileDaemonOnto(__th_17);
  return xaRtEmitOsBuiltinsOnto(__th_18);
}

/**
 * Non-blocking opens: read-file / write-file open with O_NONBLOCK so that opening a FIFO or device with no peer can never
 * hang the host. Sandboxed code keeps the regular-file-only contract (non-regular targets are rejected after fstat);
 * unrestricted code gets the blocking mode back via fcntl(F_SETFL, 0) before any I/O on a non-regular file.
 */
export function xaRtSbNbFlag(flags: unknown, buf: unknown): unknown {
  return xaAsm(buf, movRi(6n, flags), movRgs(1n, 320n), cmpRi(1n, 2n), jcc("ne", ("rt_nbf_" + String(flags))), orRi(6n, 2048n), label(("rt_nbf_" + String(flags))));
}

/** Clamp each streaming read-file chunk request to at most 64 KiB. */
export function xaRtRfClamp(buf: unknown): unknown {
  return xaAsm(buf, cmpRi(2n, 65536n), jcc("be", "rt_rf_sclamp"), movRi(2n, 65536n), label("rt_rf_sclamp"));
}

/**
 * write frame: fd at [rbp-56]; fstat buffer at [rbp-216] (st_mode at [rbp-192]). Only sandboxed opens are O_NONBLOCK
 * (see xa-rt-sb-nb-flag) and must be regular files; unrestricted code keeps the blocking open of FIFOs/devices.
 */
export function xaRtWcfNbchk(buf: unknown): unknown {
  return xaAsm(buf, movRgs(1n, 320n), cmpRi(1n, 2n), jcc("ne", "rt_wcf_nb_ok"), movRr(7n, 0n), leaRm(6n, 5n, -216n), movRi(0n, 5n), syscall(), cmpRi(0n, 0n), jcc("l", "rt_wcf_nb_bad"), movRm(1n, 5n, -192n), andRi(1n, 61440n), cmpRi(1n, 32768n), jcc("e", "rt_wcf_nb_ok"), label("rt_wcf_nb_bad"), movRm(7n, 5n, -56n), movRi(0n, 3n), syscall(), jmp("rt_wcfc_err"), label("rt_wcf_nb_ok"), movRm(0n, 5n, -56n));
}

/**
 * Heap / nursery / TLS mappings made at thread start are checked (MAP_FAILED = -4095..-1): a failed mapping prints a clear
 * message and exits 1 instead of faulting on a wild pointer. rt_init_oom must not touch gs (the TLS block may be the failed map).
 */
export function xaRtIttChk(buf: unknown): unknown {
  return xaAsm(buf, cmpRi(0n, -4096n), jcc("a", "rt_init_oom"));
}

/** Emit rt_init_oom: GS-free stderr OOM exit for failed thread/TLS startup mmaps, followed by rt_apply_tp. */
export function xaRtEmitInitOomOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_init_oom"), movRi(7n, 2n), leaRip(6n, "rt_msg_init_oom"), movRi(2n, 64n), movRi(0n, 1n), syscall(), movRi(7n, 1n), movRi(0n, 231n), syscall(), xaRtEmitApplyTpOnto);
}

/**
 * Bare "." (an unescaped one-byte token, never |.|) is the dotted-pair marker. Per-frame flags ride in the frame kind
 * ([rbp-168]: 1 list / 2 vec): 32 = the token being attached is a bare dot (cleared when it gets quoted), 4 = the item
 * attached last was a bare dot, 8 = the one before it was; 64 = an item was already attached, so a bare dot attached while 64 is clear is a LEADING dot and never sets 4 (parse-lisp needs a third item below a penultimate dot, so `#(. 1)` is the symbol `.` then 1, not a dotted vector). A list closes as dotted only when flag 8 is set, i.e. the
 * penultimate item is a bare dot; the symbol |.| (and a quoted '.) stays an ordinary element.
 */
export function xaRtPlDotmark(acc: unknown): unknown {
  return xaRtEmitInstsOnto([["cmp-ri", 6n, 1n], ["jcc", "ne", "rt_pl_dm1"], ["movzx-rm8", 0n, 7n, 0n], ["cmp-ri", 0n, 46n], ["jcc", "ne", "rt_pl_dm1"], ["mov-rm", 0n, 5n, -168n], ["or-ri", 0n, 32n], ["mov-mr", 5n, -168n, 0n], ["label", "rt_pl_dm1"]], acc);
}

/** Shift the native reader's per-frame bare-dot history bits (bit 32->4->8 and bit 64 non-empty) as each item attaches. */
export function xaRtPlFlagupd(acc: unknown): unknown {
  return xaRtEmitInstsOnto([["mov-rm", 0n, 5n, -168n], ["mov-rr", 2n, 0n], ["and-ri", 2n, 67n], ["test-ri", 0n, 4n], ["jcc", "e", "rt_pl_fu1"], ["or-ri", 2n, 8n], ["label", "rt_pl_fu1"], ["test-ri", 0n, 32n], ["jcc", "e", "rt_pl_fu2"], ["test-ri", 0n, 64n], ["jcc", "e", "rt_pl_fu2"], ["or-ri", 2n, 4n], ["label", "rt_pl_fu2"], ["or-ri", 2n, 64n], ["mov-mr", 5n, -168n, 2n]], acc);
}

/**
 * Reader error messages, worded exactly like parse-lisp's (xa-std-parse-*). A streaming reader cannot know about a
 * later tokenizer error, so for an input with several faults the first fault in source order is the one reported
 * (parse-lisp reports tokenizer faults, i.e. unterminated string / |symbol|, before parse faults).
 */
export function xaRtPlErrdata(buf: unknown): unknown {
  return xaRtDataCstr("rt_msg_pl_ubar", "Unterminated |symbol|\n", xaRtDataCstr("rt_msg_pl_ustr", "Unterminated string literal\n", xaRtDataCstr("rt_msg_pl_unexp", "Unexpected ')'\n", xaRtDataCstr("rt_msg_pl_dang", "Dangling quote before ')'\n", xaRtDataCstr("rt_msg_pl_uncl", "Unclosed '(' or '#(' or dangling quote\n", buf)))));
}

/** Emit the five native reader fatal error trampolines matching xa-std-parse-* diagnostics. */
export function xaRtPlErrmsgs(acc: unknown): unknown {
  return xaRtEmitInstsOnto([["label", "rt_pl_err_ubar"], ["lea-rip", 7n, "rt_msg_pl_ubar"], ["jmp", "rt_fatal"], ["label", "rt_pl_err_ustr"], ["lea-rip", 7n, "rt_msg_pl_ustr"], ["jmp", "rt_fatal"], ["label", "rt_pl_err_unexp"], ["lea-rip", 7n, "rt_msg_pl_unexp"], ["jmp", "rt_fatal"], ["label", "rt_pl_err_dang"], ["lea-rip", 7n, "rt_msg_pl_dang"], ["jmp", "rt_fatal"], ["label", "rt_pl_err_uncl"], ["lea-rip", 7n, "rt_msg_pl_uncl"], ["jmp", "rt_fatal"]], acc);
}

