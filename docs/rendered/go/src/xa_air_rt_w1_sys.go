// [Alien pure view (go) | 32 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }

// Classifies an ASCII byte as S-expression whitespace (2), delimiter (1), or atom byte (0).
func xaAirRtW1sDelimCode(b any) any {
	if ((b == 32) || (b == 9) || (b == 10) || (b == 13)) {
		return 2
	} else if ((b == 40) || (b == 41) || (b == 59) || (b == 34) || (b == 39) || (b == 44) || (b == 96)) {
		return 1
	} else {
		return 0
	}
}

// Builds the 256-byte parse-lisp delimiter classification LUT (rt_d_w1s_pl_delim) from 255 down to 0.
func xaAirRtW1sDelimBytesRev(b any, acc any) any {
	if (b < 0) {
		return acc
	} else {
		return xaAirRtW1sDelimBytesRev((b - 1), alCons(xaAirRtW1sDelimCode(b), acc))
	}
}

// Public export returning Wave 1 System static (data ...) forms: reader delimiter table,
// parser/formatter keyword strings, and arena/apply/OS/exec error messages.
func xaAirRtW1sData() any {
	return alCons([]any{alSym("data"), "rt_d_w1s_pl_delim", "raw", xaAirRtW1sDelimBytesRev(255, nil)}, xaAirRtUnpackSdata(
		"w1s_arena_depth@with-arena nesting depth exceeded~w1s_ap_pre@Arity mismatch: apply of ~w1s_ap_post@ with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n~w1s_io@File I/O error\n~w1s_sb_mmap@mmap-file not allowed in sandbox~w1s_mmf_notreg@mmap-file: not a regular file\n~w1s_rf_toolarge@read-file: input exceeds 67108864-byte limit~w1s_sb_mem@Sandbox memory limit exceeded~w1s_sexec_pre@sys-exec: cannot execute '~w1s_pspawn_pre@proc-spawn: cannot execute '~w1s_rl_toolarge@read-line exceeded 16 MiB limit\n~w1s_proc_handle@proc: invalid or closed handle\n~w1s_proc_full@proc-spawn: process table full\n~w1s_argv_big@sys-exec/proc-spawn: argv exceeds 1048576 entries\n~w1s_argv_bytes@sys-exec/proc-spawn: argv exceeds 16777216 bytes\n~w1s_sexec_post@' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)~w1s_sexec_post2@'~w1s_usrbin@/usr/bin/~w1s_bin@/bin/~w1s_usrlocbin@/usr/local/bin/~w1s_quote@quote~w1s_qq@quasiquote~w1s_unq@unquote~w1s_unqs@unquote-splicing~w1s_dot@.~w1s_veclit@__xa_vec_lit~w1s_pl_ubar@Unterminated |symbol|~w1s_pl_ustr@Unterminated string literal~w1s_pl_unexp@Unexpected ')'~w1s_pl_dang@Dangling quote before ')'~w1s_pl_uncl@Unclosed '(' or '#(' or dangling quote~w1s_pl_vdot@Dotted pair syntax not allowed inside vector literal~w1s_cli_args@invalid --args: expected exactly one proper list~w1s_fp_sp8@        ~w1s_fp_nl@\n~w1s_fp_nl2@\n\n~w1s_fp_defun_p@defun ~w1s_fp_let_p@let (~w1s_fp_if_p@if ~w1s_fp_while_p@while ~w1s_fp_empty_p@()~w1s_defun_k@defun~w1s_let_k@let~w1s_if_k@if~w1s_list_k@list~w1s_catch_k@catch-return~w1s_while_k@while~w1s_progn_k@progn~w1s_and_k@and~w1s_or_k@or~w1s_turn_h1@===TURN ~w1s_turn_h2@===\n~w1s_turn_e1@\n===END_TURN ~w1s_ok_pfx@OK ~w1s_bad_call@Unknown exported function~w1s_dmn_pfx@xa-daemon-prefix~w1s_dmn_comp@xa-daemon-compile~w1s_vcf_err@error: ~w1s_vcf_unk@unknown option '~w1s_vcf_unk2@'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n~w1s_vcf_miss@missing value for '~w1s_vcf_miss2@'\n~w1s_vcf_inv@invalid value '~w1s_vcf_inv2@' for '~w1s_vcf_invgc@': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n~w1s_vcf_invb@': expected a decimal integer from 0 to 4294967295\n~w1s_vcf_invs@': expected a decimal integer from 0 to 1099511627776 (sizes below 65536 use the 65536-byte minimum)\n~w1s_vcf_invint@': expected an optional sign followed by decimal digits (e.g. -42)\n~w1s_fl_dd@--~w1s_fl_gcsz@--gc-size~w1s_fl_gcth@--gc-thresh~w1s_fl_s@-s~w1s_fl_bench@--bench~w1s_fl_intarg@--int-arg~w1s_fl_outelf@--out-elf~w1s_fl_outhex@--out-elf-hex~w1s_fl_call@--call~w1s_val_flags@--call --arg --args --file-arg --file-arg2 --aln-file-arg --aln-manifest --out --out-elf --out-elf-hex --jit-aln --repl-init --repl-step --repl-reply --turn-sep --script-file~w1s_bool_flags@--raw --format-program --gc-stats --profile --profile-json --sandbox-worker --compile-daemon --no-typecheck --strict-types~w1s_env_syncexit@ALIEN_SYNC_EXIT=~w1s_env_noprefault@ALIEN_NO_PREFAULT=",
		nil,
	))
}

// Part 1 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 6 routines.
// local
func xaAirRtW1sHofRoutinesPart01() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_alloc_clo",
			[]any{
				[]any{alSym("$x7"), alSym("fn_ptr"), alSym("arity"), alSym("nenv")},
				[]any{alSym("self_val"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x16"),
				[]any{alSym("u>"), alSym("nenv"), 67108859},
				"rt_w1s_alloc_clo_slow",
				alSym("fn_ptr"),
				alSym("arity"),
				alSym("nenv"),
				alSym("self_val"),
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("totb"),
					[]any{alSym("+"), 40, []any{alSym("shl"), alSym("nenv"), 3}},
					alSym("p"),
					[]any{alSym("hp-get")},
					alSym("nxt"),
					[]any{alSym("+"), alSym("p"), alSym("totb")},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("nxt"), alSym("p")},
						[]any{alSym("u>"), alSym("nxt"), []any{alSym("hl-get")}},
					},
					"rt_w1s_alloc_clo_slow",
					alSym("fn_ptr"),
					alSym("arity"),
					alSym("nenv"),
					alSym("self_val"),
				},
				[]any{alSym("hp-set"), alSym("nxt")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
					[]any{
						alSym("$x3"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 32},
						8,
						alSym("fn_ptr"),
						16,
						alSym("arity"),
						24,
						alSym("nenv"),
					},
					[]any{alSym("store"), alSym("val"), alSym("pp"), 32, alSym("self_val")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("nenv")},
							[]any{alSym("storex"), alSym("val"), alSym("pp"), alSym("i"), 8, 40, []any{nil}},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 4}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_alloc_clo_slow",
			[]any{
				[]any{alSym("$x7"), alSym("fn_ptr"), alSym("arity"), alSym("nenv")},
				[]any{alSym("self_val"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("nenv"), 0},
					[]any{alSym(">"), alSym("nenv"), 67108864},
				},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("totb"),
						[]any{alSym("+"), 40, []any{alSym("*"), alSym("nenv"), 8}},
						alSym("p"),
						[]any{alSym("call"), "rt_alloc", alSym("totb")},
					},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("$x3"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 32},
					8,
					alSym("fn_ptr"),
					16,
					alSym("arity"),
					24,
					alSym("nenv"),
				},
				[]any{alSym("store"), alSym("val"), alSym("pp"), 32, alSym("self_val")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("nenv")},
						[]any{alSym("storex"), alSym("val"), alSym("pp"), alSym("i"), 8, 40, []any{nil}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 4}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_err_arity_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_err_arity"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_b_funcall",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("val"),
			[]any{alSym("$x16"), []any{alSym("<"), alSym("argc"), 1}, "rt_w1s_err_arity_val"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("clo"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("argv"), 0}}},
				[]any{
					alSym("tailcall"),
					"rt_call_clo",
					alSym("clo"),
					[]any{alSym("-"), alSym("argc"), 1},
					[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("argv")}, 8},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_apply",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("val"),
			[]any{alSym("$x16"), []any{alSym("<"), alSym("argc"), 2}, "rt_w1s_err_arity_val"},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
					[]any{
						alSym("clo"),
						alSym("val"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 0},
					},
					[]any{
						alSym("tail"),
						alSym("val"),
						[]any{
							alSym("loadx"),
							alSym("val"),
							[]any{alSym("i64->ptr"), alSym("av")},
							[]any{alSym("-"), alSym("argc"), 1},
							8,
							0,
						},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1s_apply",
					alSym("clo"),
					alSym("tail"),
					[]any{alSym("-"), alSym("argc"), 2},
					[]any{alSym("+"), alSym("av"), 8},
					1,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_large_apply_kind",
			[]any{[]any{alSym("clo"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cw"), alSym("i64"), []any{alSym("val->i64"), alSym("clo")}}},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("cw"), 7}, 4},
					[]any{alSym("call-void"), "rt_err_notfn"},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("entry"), []any{alSym("$x6"), []any{alSym("-"), alSym("cw"), 4}, 8}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("entry"), []any{alSym("sym-addr"), "rt_b_add"}},
						[]any{alSym("ret"), 1},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("entry"), []any{alSym("sym-addr"), "rt_b_mul"}},
						[]any{alSym("ret"), 2},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("entry"), []any{alSym("sym-addr"), "rt_b_list"}},
						[]any{alSym("ret"), 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("entry"), []any{alSym("sym-addr"), "rt_b_vec"}},
						[]any{alSym("ret"), 4},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("entry"), []any{alSym("sym-addr"), "rt_b_append"}},
						[]any{alSym("ret"), 5},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("entry"), []any{alSym("sym-addr"), "rt_b_string_append"}},
						[]any{alSym("ret"), 6},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_clo_name", alSym("clo")}},
							[]any{
								alSym("m1"),
								alSym("val"),
								[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_w1s_ap_pre"}, alSym("nm")},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_fatal_str",
							[]any{alSym("call"), "rt_str_append2", alSym("m1"), []any{alSym("data"), "rt_d_w1s_ap_post"}},
						},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_apply",
			[]any{
				[]any{alSym("clo"), alSym("val")},
				[]any{alSym("tail"), alSym("val")},
				[]any{alSym("$x7"), alSym("npfx"), alSym("prefix"), alSym("tick_p")},
			},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cw"), alSym("i64"), []any{alSym("val->i64"), alSym("clo")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("=="), []any{alSym("and"), alSym("cw"), 7}, 4},
						[]any{alSym("u<="), alSym("npfx"), 16},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("arity"), []any{alSym("$x6"), []any{alSym("-"), alSym("cw"), 4}, 16}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("arity"), 0},
								[]any{alSym("<="), alSym("arity"), 16},
								[]any{alSym("<="), alSym("npfx"), alSym("arity")},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("buf_i"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69800},
									},
									[]any{alSym("buf"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf_i")}},
									[]any{alSym("$x2"), alSym("i"), 0, alSym("cur"), []any{alSym("val->i64"), alSym("tail")}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("npfx")},
									[]any{
										alSym("storex"),
										alSym("val"),
										alSym("buf"),
										alSym("i"),
										8,
										0,
										[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("prefix")}, alSym("i"), 8, 0},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
										[]any{alSym("<"), alSym("i"), alSym("arity")},
									},
									[]any{
										alSym("storex"),
										alSym("i64"),
										alSym("buf"),
										alSym("i"),
										8,
										0,
										[]any{alSym("$x6"), alSym("cur"), 7},
									},
									[]any{
										alSym("set!"),
										alSym("cur"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 15},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("$x16"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("cur"), 7},
										[]any{alSym("=="), alSym("i"), alSym("arity")},
									},
									"rt_call_clo",
									alSym("clo"),
									alSym("arity"),
									alSym("buf_i"),
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("tailcall"),
				"rt_w1s_apply_slow",
				alSym("clo"),
				alSym("tail"),
				alSym("npfx"),
				alSym("prefix"),
				alSym("tick_p"),
			},
		},
	}
}

// Part 2 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 5 routines.
// local
func xaAirRtW1sHofRoutinesPart02() any {
	return []any{[]any{alSym("routine"), "rt_w1s_apply_slow", []any{
		[]any{alSym("clo"), alSym("val")},
		[]any{alSym("tail"), alSym("val")},
		[]any{alSym("$x7"), alSym("npfx"), alSym("prefix"), alSym("tick_p")},
	}, alSym("->"), []any{alSym("val")}, []any{
		alSym("let"),
		[]any{
			[]any{alSym("cnt"), alSym("i64"), alSym("npfx")},
			[]any{alSym("cur"), alSym("val"), alSym("tail")},
			[]any{alSym("kind"), alSym("i64"), 0},
			[]any{
				alSym("do_tick"),
				alSym("b1"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("tick_p"), 0},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
			},
		},
		[]any{
			alSym("$x15"),
			[]any{alSym("u>"), alSym("cnt"), 1030},
			alSym("kind"),
			[]any{alSym("call"), "rt_w1s_large_apply_kind", alSym("clo")},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{alSym("not"), alSym("do_tick")},
				[]any{alSym("u<="), alSym("cnt"), 1030},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("c"), []any{alSym("val->i64"), alSym("cur")}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), alSym("c"), 7}, 1},
						[]any{alSym("<"), alSym("cnt"), 1030},
					},
					[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
					[]any{
						alSym("set!"),
						alSym("c"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 15},
					},
				},
				[]any{alSym("set!"), alSym("cur"), []any{alSym("i64->val"), alSym("c")}},
			},
		},
		[]any{
			alSym("while"),
			[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
			[]any{alSym("if"), alSym("do_tick"), []any{alSym("call-void"), "rt_w1s_sb_tick"}},
			[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
			[]any{
				alSym("$x15"),
				[]any{alSym("=="), alSym("cnt"), 1031},
				alSym("kind"),
				[]any{alSym("call"), "rt_w1s_large_apply_kind", alSym("clo")},
			},
			[]any{
				alSym("set!"),
				alSym("cur"),
				[]any{
					alSym("load"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
					16,
				},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
			[]any{
				alSym("call-void"),
				"rt_err_expects",
				[]any{alSym("data"), "rt_d_ef_aplist"},
				[]any{alSym("val->i64"), alSym("cur")},
			},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("if"),
			[]any{alSym("u>"), alSym("cnt"), 33554432},
			[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("cw"), alSym("i64"), []any{alSym("val->i64"), alSym("clo")}}},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("and"), alSym("cw"), 7}, 4},
					[]any{alSym("<="), alSym("cnt"), 16},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("arity"), []any{alSym("$x6"), []any{alSym("-"), alSym("cw"), 4}, 16}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">="), alSym("arity"), 0},
							[]any{alSym("=="), alSym("arity"), alSym("cnt")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("buf_i"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69800},
								},
								[]any{alSym("buf"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf_i")}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("npfx")},
								[]any{
									alSym("storex"),
									alSym("val"),
									alSym("buf"),
									alSym("i"),
									8,
									0,
									[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("prefix")}, alSym("i"), 8, 0},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("tail")},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("cnt")},
								[]any{
									alSym("storex"),
									alSym("val"),
									alSym("buf"),
									alSym("i"),
									8,
									0,
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
										8,
									},
								},
								[]any{
									alSym("set!"),
									alSym("cur"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
										16,
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("tailcall"), "rt_call_clo", alSym("clo"), alSym("cnt"), alSym("buf_i")},
						},
					},
				},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x2"),
					alSym("totb"),
					[]any{alSym("+"), 16, []any{alSym("*"), alSym("cnt"), 8}},
					alSym("p"),
					[]any{alSym("call"), "rt_alloc", alSym("totb")},
				},
				[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				[]any{alSym("vec"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				[]any{
					alSym("$x2"),
					alSym("ns"),
					[]any{alSym("tc-load"), alSym("nursery-start")},
					alSym("ne"),
					[]any{alSym("tc-load"), alSym("nursery-end")},
					alSym("i"),
					0,
				},
			},
			[]any{
				alSym("$x3"),
				alSym("pp"),
				0,
				[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
				8,
				alSym("cnt"),
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
					[]any{
						alSym("u<"),
						[]any{alSym("-"), alSym("p"), alSym("ns")},
						[]any{alSym("-"), alSym("ne"), alSym("ns")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("dst"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
						[]any{alSym("c"), alSym("i64"), []any{alSym("val->i64"), alSym("tail")}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("npfx")},
						[]any{
							alSym("storex"),
							alSym("val"),
							alSym("dst"),
							alSym("i"),
							8,
							0,
							[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("prefix")}, alSym("i"), 8, 0},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt")},
						[]any{
							alSym("storex"),
							alSym("i64"),
							alSym("dst"),
							alSym("i"),
							8,
							0,
							[]any{alSym("$x6"), alSym("c"), 7},
						},
						[]any{
							alSym("set!"),
							alSym("c"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 15},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("npfx")},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), []any{alSym("+"), alSym("p"), 16}, []any{alSym("*"), alSym("i"), 8}},
							[]any{
								alSym("val->i64"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("prefix")}, alSym("i"), 8, 0},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("set!"), alSym("cur"), alSym("tail")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt")},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), []any{alSym("+"), alSym("p"), 16}, []any{alSym("*"), alSym("i"), 8}},
							[]any{
								alSym("val->i64"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									8,
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
								16,
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), alSym("kind"), 1},
				"rt_variadic_add",
				alSym("vec"),
				alSym("cnt"),
				0,
			},
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), alSym("kind"), 2},
				"rt_variadic_mul",
				alSym("vec"),
				alSym("cnt"),
				0,
			},
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), alSym("kind"), 3},
				"rt_variadic_list",
				alSym("vec"),
				alSym("cnt"),
				0,
			},
			[]any{alSym("$x14"), []any{alSym("=="), alSym("kind"), 4}, alSym("vec")},
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), alSym("kind"), 5},
				"rt_variadic_append",
				alSym("vec"),
				alSym("cnt"),
				0,
			},
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), alSym("kind"), 6},
				"rt_variadic_string_append",
				alSym("vec"),
				alSym("cnt"),
				0,
			},
			[]any{alSym("tailcall"), "rt_call_clo_vec", alSym("clo"), alSym("vec")},
		},
	}}, []any{
		alSym("routine"),
		"rt_apply_tp",
		[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
		alSym("val"),
		[]any{alSym("tailcall"), "rt_b_apply", alSym("argc"), alSym("argv")},
	}, []any{
		alSym("routine"),
		"rt_b_caar",
		[]any{[]any{alSym("p"), alSym("val")}},
		alSym("val"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
			[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
				"rt_b_car",
				alSym("p"),
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("inner"),
						alSym("val"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}},
							8,
						},
					},
					[]any{alSym("w2"), alSym("i64"), []any{alSym("val->i64"), alSym("inner")}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("w2"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 1},
					"rt_b_car",
					alSym("inner"),
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w2"), 1}},
						8,
					},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_cadr",
		[]any{[]any{alSym("p"), alSym("val")}},
		alSym("val"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
			[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
				"rt_b_cdr",
				alSym("p"),
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("inner"),
						alSym("val"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}},
							16,
						},
					},
					[]any{alSym("w2"), alSym("i64"), []any{alSym("val->i64"), alSym("inner")}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("w2"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 1},
					"rt_b_car",
					alSym("inner"),
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w2"), 1}},
						8,
					},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_b_cdar",
		[]any{[]any{alSym("p"), alSym("val")}},
		alSym("val"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
			[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
				"rt_b_car",
				alSym("p"),
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("inner"),
						alSym("val"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}},
							8,
						},
					},
					[]any{alSym("w2"), alSym("i64"), []any{alSym("val->i64"), alSym("inner")}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("w2"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 1},
					"rt_b_cdr",
					alSym("inner"),
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w2"), 1}},
						16,
					},
				},
			},
		},
	}}
}

// Part 3 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 7 routines.
// local
func xaAirRtW1sHofRoutinesPart03() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_cddr",
			[]any{[]any{alSym("p"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
					"rt_b_cdr",
					alSym("p"),
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("inner"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}},
								16,
							},
						},
						[]any{alSym("w2"), alSym("i64"), []any{alSym("val->i64"), alSym("inner")}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("w2"), 7}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("$x16"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 1},
						"rt_b_cdr",
						alSym("inner"),
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w2"), 1}},
							16,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_member_slow",
			[]any{[]any{alSym("x"), alSym("val")}, []any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("val"), alSym("lst")},
					[]any{
						alSym("is_sb"),
						alSym("b1"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{alSym("if"), alSym("is_sb"), []any{alSym("call-void"), "rt_w1s_sb_tick"}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									8,
								},
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_w1d_key_eq", alSym("x"), alSym("hd")},
							[]any{alSym("ret"), alSym("cur")},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
							16,
						},
					},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_member",
			[]any{[]any{alSym("x"), alSym("val")}, []any{alSym("lst"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("xw"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("tg"),
					[]any{alSym("and"), alSym("xw"), 7},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("tg"), 3},
							[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 0}, []any{alSym("!="), alSym("tg"), 7}},
						},
					},
					"rt_w1s_member_slow",
					alSym("x"),
					alSym("lst"),
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("-"), alSym("cur"), 1}, 7}, 0},
						[]any{
							alSym("$x14"),
							[]any{
								alSym("=="),
								[]any{
									alSym("val->i64"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cur")}, 7},
								},
								alSym("xw"),
							},
							[]any{alSym("i64->val"), alSym("cur")},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cur")}, 15},
							},
						},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_assoc_slow",
			[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("alist"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("val"), alSym("alist")},
					[]any{
						alSym("is_sb"),
						alSym("b1"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{alSym("if"), alSym("is_sb"), []any{alSym("call-void"), "rt_w1s_sb_tick"}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("entry"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									8,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("entry")}, 7}, 1},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ek"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("entry")}, 1}},
											8,
										},
									},
								},
								[]any{
									alSym("$x12"),
									[]any{alSym("call"), "rt_w1d_key_eq", alSym("key"), alSym("ek")},
									[]any{alSym("ret"), alSym("entry")},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
							16,
						},
					},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_assoc",
			[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("alist"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("kw"),
					[]any{alSym("val->i64"), alSym("key")},
					alSym("tg"),
					[]any{alSym("and"), alSym("kw"), 7},
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("tg"), 3},
							[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 0}, []any{alSym("!="), alSym("tg"), 7}},
						},
					},
					"rt_w1s_assoc_slow",
					alSym("key"),
					alSym("alist"),
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("cur"), []any{alSym("val->i64"), alSym("alist")}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("-"), alSym("cur"), 1}, 7}, 0},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("ew"),
								[]any{
									alSym("val->i64"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cur")}, 7},
								},
							},
							[]any{
								alSym("$x13"),
								[]any{alSym("and"), []any{alSym("-"), alSym("ew"), 1}, 7},
								[]any{
									alSym("$x14"),
									[]any{
										alSym("=="),
										[]any{
											alSym("val->i64"),
											[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("ew")}, 7},
										},
										alSym("kw"),
									},
									[]any{alSym("i64->val"), alSym("ew")},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cur")}, 15},
							},
						},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_rev_copy_slow",
			[]any{[]any{alSym("lst"), alSym("val")}, []any{alSym("acc_in"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("val"), alSym("lst")},
					[]any{alSym("acc"), alSym("val"), alSym("acc_in")},
					[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_sandbox_tick"},
						[]any{
							alSym("while"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
							[]any{alSym("call-void"), "rt_sandbox_tick"},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hd"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
											8,
										},
									},
									[]any{
										alSym("tl"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
											16,
										},
									},
								},
								[]any{
									alSym("$x10"),
									alSym("acc"),
									[]any{alSym("call"), "rt_b_cons", alSym("hd"), alSym("acc")},
									alSym("cur"),
									alSym("tl"),
								},
							},
						},
						[]any{alSym("ret"), alSym("acc")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									8,
								},
							},
							[]any{
								alSym("tl"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									16,
								},
							},
						},
						[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("hd"), alSym("acc")}},
						[]any{alSym("tailcall"), "rt_w1s_rev_copy", alSym("tl"), alSym("acc")},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_rev_copy",
			[]any{[]any{alSym("lst"), alSym("val")}, []any{alSym("acc_in"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				"rt_w1s_rev_copy_slow",
				alSym("lst"),
				alSym("acc_in"),
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("cur"),
					[]any{alSym("val->i64"), alSym("lst")},
					alSym("acc"),
					[]any{alSym("val->i64"), alSym("acc_in")},
					alSym("wp"),
					[]any{alSym("hp-get")},
					alSym("lim"),
					[]any{alSym("hl-get")},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("u<"), alSym("lim"), 24},
					"rt_w1s_rev_copy_slow",
					alSym("lst"),
					alSym("acc_in"),
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("slim"), []any{alSym("-"), alSym("lim"), 24}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
						[]any{
							alSym("$x11"),
							[]any{alSym("u>"), alSym("wp"), alSym("slim")},
							[]any{alSym("hp-set"), alSym("wp")},
							[]any{
								alSym("tailcall"),
								"rt_w1s_rev_copy_slow",
								[]any{alSym("i64->val"), alSym("cur")},
								[]any{alSym("i64->val"), alSym("acc")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("$x2"),
									alSym("hd"),
									[]any{alSym("$x6"), alSym("cur"), 7},
									alSym("tl"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 15},
								},
								[]any{alSym("wpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("wp")}},
							},
							[]any{alSym("$x3"), alSym("wpp"), 0, 6152, 8, alSym("hd"), 16, alSym("acc")},
							[]any{alSym("set!"), alSym("acc"), []any{alSym("or"), alSym("wp"), 1}},
							[]any{alSym("$x23"), alSym("wp"), 24},
							[]any{alSym("set!"), alSym("cur"), alSym("tl")},
						},
					},
					[]any{alSym("hp-set"), alSym("wp")},
					[]any{alSym("ret"), []any{alSym("i64->val"), alSym("acc")}},
				},
			},
		},
	}
}

// Part 4 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 3 routines.
// local
func xaAirRtW1sHofRoutinesPart04() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_fbip_reverse",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("c0"), []any{alSym("val->i64"), alSym("lst")}},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), []any{alSym("-"), alSym("c0"), 1}, 7},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					"rt_b_reverse",
					alSym("lst"),
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("c1"),
						[]any{
							alSym("val->i64"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c0")}, 15},
						},
					},
					[]any{alSym("$x14"), []any{alSym("=="), alSym("c1"), 7}, alSym("lst")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ns"),
							[]any{alSym("tc-load"), alSym("nursery-start")},
							alSym("ne"),
							[]any{alSym("tc-load"), alSym("nursery-end")},
							alSym("ab"),
							[]any{alSym("tc-load"), alSym("arena-base")},
							alSym("lo"),
							[]any{alSym("select"), []any{alSym("u<="), alSym("ab"), alSym("ns")}, alSym("ns"), alSym("ab")},
						},
						[]any{
							alSym("$x16"),
							[]any{alSym("u>="), alSym("lo"), alSym("ne")},
							"rt_w1s_rev_copy",
							alSym("lst"),
							[]any{nil},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("lo1"),
								[]any{alSym("+"), alSym("lo"), 1},
								alSym("span"),
								[]any{alSym("-"), alSym("ne"), alSym("lo")},
							},
							[]any{
								alSym("$x16"),
								[]any{alSym("u>="), []any{alSym("-"), alSym("c0"), alSym("lo1")}, alSym("span")},
								"rt_w1s_rev_copy",
								alSym("lst"),
								[]any{nil},
							},
							[]any{
								alSym("store"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), alSym("c0")},
								15,
								[]any{alSym("i64->ptr"), 7},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("d1"), []any{alSym("-"), alSym("c1"), alSym("lo1")}},
								[]any{alSym("$x12"), []any{alSym("and"), alSym("d1"), 7}, []any{alSym("ret"), alSym("lst")}},
								[]any{
									alSym("$x16"),
									[]any{alSym("u>="), alSym("d1"), alSym("span")},
									"rt_w1s_rev_copy",
									[]any{alSym("i64->val"), alSym("c1")},
									alSym("lst"),
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("c2"),
										[]any{
											alSym("val->i64"),
											[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c1")}, 15},
										},
									},
									[]any{
										alSym("store"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), alSym("c1")},
										15,
										[]any{alSym("i64->ptr"), alSym("c0")},
									},
									[]any{alSym("$x14"), []any{alSym("=="), alSym("c2"), 7}, []any{alSym("i64->val"), alSym("c1")}},
									[]any{
										alSym("$x9"),
										[]any{alSym("d2"), []any{alSym("-"), alSym("c2"), alSym("lo1")}},
										[]any{
											alSym("$x12"),
											[]any{alSym("and"), alSym("d2"), 7},
											[]any{alSym("ret"), []any{alSym("i64->val"), alSym("c1")}},
										},
										[]any{
											alSym("$x16"),
											[]any{alSym("u>="), alSym("d2"), alSym("span")},
											"rt_w1s_rev_copy",
											[]any{alSym("i64->val"), alSym("c2")},
											[]any{alSym("i64->val"), alSym("c1")},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("c3"),
													alSym("ptr"),
													[]any{alSym("load"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("c2")}, 15},
												},
											},
											[]any{
												alSym("store"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), alSym("c2")},
												15,
												[]any{alSym("i64->ptr"), alSym("c1")},
											},
											[]any{
												alSym("$x14"),
												[]any{alSym("=="), []any{alSym("ptr->i64"), alSym("c3")}, 7},
												[]any{alSym("i64->val"), alSym("c2")},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{alSym("cur"), alSym("ptr"), alSym("c3")},
													[]any{alSym("acc"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("c2")}},
												},
												[]any{
													alSym("while"),
													[]any{alSym("=="), 1, 1},
													[]any{
														alSym("$x9"),
														[]any{alSym("da"), []any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, alSym("lo1")}},
														[]any{
															alSym("$x12"),
															[]any{alSym("and"), alSym("da"), 7},
															[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("acc")}}},
														},
														[]any{
															alSym("$x16"),
															[]any{alSym("u>="), alSym("da"), alSym("span")},
															"rt_w1s_rev_copy",
															[]any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("cur")}},
															[]any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("acc")}},
														},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ca"), alSym("ptr"), []any{alSym("load"), alSym("ptr"), alSym("cur"), 15}}},
															[]any{alSym("store"), alSym("ptr"), alSym("cur"), 15, alSym("acc")},
															[]any{
																alSym("$x9"),
																[]any{alSym("db"), []any{alSym("-"), []any{alSym("ptr->i64"), alSym("ca")}, alSym("lo1")}},
																[]any{
																	alSym("$x12"),
																	[]any{alSym("and"), alSym("db"), 7},
																	[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("cur")}}},
																},
																[]any{
																	alSym("$x16"),
																	[]any{alSym("u>="), alSym("db"), alSym("span")},
																	"rt_w1s_rev_copy",
																	[]any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("ca")}},
																	[]any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("cur")}},
																},
																[]any{
																	alSym("let"),
																	[]any{[]any{alSym("cb"), alSym("ptr"), []any{alSym("load"), alSym("ptr"), alSym("ca"), 15}}},
																	[]any{alSym("store"), alSym("ptr"), alSym("ca"), 15, alSym("cur")},
																	[]any{alSym("$x10"), alSym("acc"), alSym("ca"), alSym("cur"), alSym("cb")},
																},
															},
														},
													},
												},
											},
										},
									},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				"rt_b_vec_set",
				alSym("v"),
				alSym("idx"),
				alSym("val_v"),
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wv"),
					[]any{alSym("val->i64"), alSym("v")},
					alSym("wi"),
					[]any{alSym("val->i64"), alSym("idx")},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
					"rt_b_vec_set",
					alSym("v"),
					alSym("idx"),
					alSym("val_v"),
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("obj"), []any{alSym("-"), alSym("wv"), 5}},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
								248,
							},
							104,
						},
						"rt_b_vec_set",
						alSym("v"),
						alSym("idx"),
						alSym("val_v"),
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ns"),
							[]any{alSym("tc-load"), alSym("nursery-start")},
							alSym("ne"),
							[]any{alSym("tc-load"), alSym("nursery-end")},
							alSym("ab"),
							[]any{alSym("tc-load"), alSym("arena-base")},
							alSym("lo"),
							[]any{alSym("if"), []any{alSym("u>"), alSym("ab"), alSym("ns")}, alSym("ab"), alSym("ns")},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("or"),
								[]any{alSym("u>="), alSym("lo"), alSym("ne")},
								[]any{
									alSym("u>="),
									[]any{alSym("-"), alSym("obj"), alSym("lo")},
									[]any{alSym("-"), alSym("ne"), alSym("lo")},
								},
							},
							[]any{
								alSym("$x16"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("ab"), 0},
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{
										alSym("or"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
									},
									[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
								"rt_w1s_fbip_vec_set_old",
								alSym("v"),
								alSym("idx"),
								alSym("val_v"),
							},
							[]any{alSym("tailcall"), "rt_b_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("n"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
								alSym("i"),
								[]any{alSym("sar"), alSym("wi"), 3},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("i"), 0},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
								[]any{alSym("tailcall"), "rt_prim_oob_val"},
							},
							[]any{
								alSym("storex"),
								alSym("val"),
								[]any{alSym("i64->ptr"), alSym("obj")},
								alSym("i"),
								8,
								16,
								alSym("val_v"),
							},
							[]any{alSym("ret"), alSym("v")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fbip_vec_set_old",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("obj"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
						alSym("n"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
						alSym("i"),
						[]any{alSym("sar"), alSym("wi"), 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("slot"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), alSym("obj"), 16}, []any{alSym("shl"), alSym("i"), 3}},
							},
							[]any{
								alSym("ow"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
							},
							[]any{alSym("otg"), alSym("i64"), []any{alSym("and"), alSym("ow"), 7}},
							[]any{alSym("nv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), []any{alSym("-"), alSym("otg"), 1}, 6},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_rem_slot", alSym("slot"), alSym("nv")},
								[]any{alSym("ret"), alSym("v")},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("u<"),
									[]any{alSym("-"), []any{alSym("-"), alSym("ow"), alSym("otg")}, alSym("ns")},
									[]any{alSym("-"), []any{alSym("tc-load"), alSym("nursery-end")}, alSym("ns")},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("slot")}, 0, alSym("val_v")},
									[]any{
										alSym("impl"),
										[]any{alSym("static"), []any{alSym("progn")}},
										[]any{alSym("windows"), []any{alSym("progn")}},
										[]any{alSym("wasm32"), []any{alSym("progn")}},
										[]any{
											alSym("portable"),
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("ow"), alSym("nv")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("ir"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 73800}},
																0,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), []any{alSym("shl"), alSym("ir"), 16}, 0},
															[]any{
																alSym("or"),
																[]any{alSym(">="), alSym("ir"), 0},
																[]any{
																	alSym("and"),
																	[]any{alSym("=="), alSym("otg"), 5},
																	[]any{alSym("!="), []any{alSym("and"), alSym("ir"), -281474976710656}, -9223372036854775808},
																},
															},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("cvo"),
																	alSym("i64"),
																	[]any{alSym("if"), []any{alSym("=="), []any{alSym("and"), alSym("nv"), 7}, 1}, []any{alSym("-"), alSym("nv"), 1}, 0},
																},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("not"),
																	[]any{alSym("and"), []any{alSym("!="), alSym("cvo"), 0}, []any{alSym("or"), []any{alSym("=="), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cvo")}, 8}, alSym("ow")}, []any{alSym("=="), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cvo")}, 16}, alSym("ow")}}},
																},
																[]any{
																	alSym("let*"),
																	[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ow"), alSym("otg")}}}, []any{alSym("psub"), alSym("i64"), []any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}, 248}}},
																	[]any{alSym("if"), []any{alSym("if"), []any{alSym(">="), alSym("ir"), 0}, []any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), 577282354, []any{alSym("shr"), alSym("psub"), 3}}, 1}, 0}, []any{alSym("or"), []any{alSym("=="), alSym("psub"), 64}, []any{alSym("and"), []any{alSym("=="), alSym("psub"), 168}, []any{alSym("u>="), []any{alSym("load"), alSym("i64"), alSym("op"), 8}, 2048}}, []any{alSym("and"), []any{alSym("=="), alSym("psub"), 104}, []any{alSym("u>="), []any{alSym("load"), alSym("i64"), alSym("op"), 8}, 8192}}}}, []any{alSym("call-void"), "rt_lib_drop_idle_if_ten", []any{alSym("tc-load"), alSym("base")}, alSym("ow"), alSym("nv")}},
																},
															},
														},
													},
												},
											},
										},
									},
									[]any{alSym("ret"), alSym("v")},
								},
							},
							[]any{alSym("call-void"), "rt_rem_slot", alSym("slot"), alSym("nv")},
							[]any{
								alSym("impl"),
								[]any{alSym("static"), []any{alSym("progn")}},
								[]any{alSym("windows"), []any{alSym("progn")}},
								[]any{alSym("wasm32"), []any{alSym("progn")}},
								[]any{
									alSym("portable"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("ow"), alSym("nv")},
											[]any{
												alSym("!="),
												[]any{
													alSym("shl"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 73800}},
														0,
													},
													16,
												},
												0,
											},
										},
										[]any{
											alSym("call-void"),
											"rt_lib_drop_idle_if_ten",
											[]any{alSym("tc-load"), alSym("base")},
											alSym("ow"),
											alSym("nv"),
										},
									},
								},
							},
							[]any{alSym("ret"), alSym("v")},
						},
					},
				},
			},
		},
	}
}

// Part 5 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: compact `rt_apply_list_plain`.
// local
func xaAirRtW1sHofRoutinesPart05() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_apply_list_plain",
			[]any{[]any{alSym("clo"), alSym("val")}, []any{alSym("args"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cw"), alSym("i64"), []any{alSym("val->i64"), alSym("clo")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("cw"), 7}, 4},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_notfn"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("cnt"), alSym("i64"), 0}, []any{alSym("cur"), alSym("val"), alSym("args")}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
						[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("cnt"), 1031},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_clo_name", alSym("clo")}},
									[]any{
										alSym("m1"),
										alSym("val"),
										[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_w1s_ap_pre"}, alSym("nm")},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_fatal_str",
									[]any{alSym("call"), "rt_str_append2", alSym("m1"), []any{alSym("data"), "rt_d_w1s_ap_post"}},
								},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
								16,
							},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
						[]any{
							alSym("call-void"),
							"rt_err_expects",
							[]any{alSym("data"), "rt_d_ef_aplist"},
							[]any{alSym("val->i64"), alSym("cur")},
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("cnt"), 16},
						[]any{
							alSym("$x9"),
							[]any{alSym("arity"), []any{alSym("$x6"), []any{alSym("-"), alSym("cw"), 4}, 16}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("arity"), 0},
									[]any{alSym("=="), alSym("arity"), alSym("cnt")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("buf_i"),
											alSym("i64"),
											[]any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69800},
										},
										[]any{alSym("buf"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf_i")}},
										[]any{alSym("i"), alSym("i64"), 0},
									},
									[]any{alSym("set!"), alSym("cur"), alSym("args")},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("cnt")},
										[]any{
											alSym("storex"),
											alSym("val"),
											alSym("buf"),
											alSym("i"),
											8,
											0,
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
												8,
											},
										},
										[]any{
											alSym("set!"),
											alSym("cur"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
												16,
											},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{alSym("tailcall"), "rt_call_clo", alSym("clo"), alSym("cnt"), alSym("buf_i")},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("totb"),
								[]any{alSym("+"), 16, []any{alSym("*"), alSym("cnt"), 8}},
								alSym("p"),
								[]any{alSym("call"), "rt_alloc", alSym("totb")},
							},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("vec"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
							[]any{
								alSym("$x2"),
								alSym("ns"),
								[]any{alSym("tc-load"), alSym("nursery-start")},
								alSym("ne"),
								[]any{alSym("tc-load"), alSym("nursery-end")},
								alSym("i"),
								0,
							},
						},
						[]any{
							alSym("$x3"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
							8,
							alSym("cnt"),
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{
									alSym("u<"),
									[]any{alSym("-"), alSym("p"), alSym("ns")},
									[]any{alSym("-"), alSym("ne"), alSym("ns")},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("dst"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
									[]any{alSym("c"), alSym("i64"), []any{alSym("val->i64"), alSym("args")}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("cnt")},
									[]any{
										alSym("storex"),
										alSym("i64"),
										alSym("dst"),
										alSym("i"),
										8,
										0,
										[]any{alSym("$x6"), alSym("c"), 7},
									},
									[]any{
										alSym("set!"),
										alSym("c"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 15},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("cur"), alSym("args")},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("cnt")},
									[]any{
										alSym("call-void"),
										"rt_rem_slot",
										[]any{alSym("+"), []any{alSym("+"), alSym("p"), 16}, []any{alSym("*"), alSym("i"), 8}},
										[]any{
											alSym("val->i64"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
												8,
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("cur"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
											16,
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_call_clo_vec", alSym("clo"), alSym("vec")},
					},
				},
			},
		},
	}
}

// Assembles the hof-routines Alien-S v2 routine bundle by appending its 5 decomposed parts.
// local
func xaAirRtW1sHofRaw() any {
	return append(
		xaAirRtW1sHofRoutinesPart01(),
		xaAirRtW1sHofRoutinesPart02(),
		xaAirRtW1sHofRoutinesPart03(),
		xaAirRtW1sHofRoutinesPart04(),
		xaAirRtW1sHofRoutinesPart05(),
	)
}

// Eagerly expanded HOF routines.
func xaAirRtW1sHofRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW1sHofRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Part 1 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 2 routines.
// local
func xaAirRtW1sProcRoutinesPart01() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1s_proc_lock",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("lp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_proc_lock"}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
						[]any{alSym("cas"), alSym("i64"), alSym("lp"), 0, 0, 1},
						[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
					},
					[]any{alSym("spin-hint")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_proc_unlock",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("store-rel"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_proc_lock"}},
				0,
				0,
			},
		},
	}
}

// Part 2 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 1 routines.
// local
func xaAirRtW1sProcRoutinesPart02() any {
	return []any{[]any{alSym("routine"), "rt_b_proc_spawn", []any{[]any{alSym("argv"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{alSym("call-void"), "rt_w1s_chk_cap", 16}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("argv")}, 7}, 1},
		[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
	}, []any{alSym("$x8"), []any{
		alSym("av_stk"),
		[]any{alSym("ptr->i64"), []any{alSym("alloca"), 2064}},
		alSym("av_buf"),
		[]any{alSym("call"), "rt_w1s_argv_build", alSym("argv"), alSym("av_stk")},
	}, []any{
		alSym("$x9"),
		[]any{
			alSym("slot_idx"),
			-1,
			alSym("handle_i"),
			0,
			alSym("tab"),
			[]any{alSym("sym-addr"), "rt_proc_tab"},
		},
		[]any{alSym("call-void"), "rt_w1s_proc_lock"},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("i"), alSym("i64"), 0}},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), 64},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("i"), 5}}},
							0,
						},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("slot_idx"), alSym("i")},
						[]any{alSym("break")},
					},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("<"), alSym("slot_idx"), 0},
			[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_full"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("gp"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_proc_generation"}},
				},
				[]any{alSym("gen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("gp"), 0}},
			},
			[]any{
				alSym("$x11"),
				[]any{alSym("u>="), alSym("gen"), 281474976710655},
				[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
				[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_full"}},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{alSym("set!"), alSym("gen"), []any{alSym("+"), alSym("gen"), 1}},
			[]any{alSym("store"), alSym("i64"), alSym("gp"), 0, alSym("gen")},
			[]any{
				alSym("set!"),
				alSym("handle_i"),
				[]any{alSym("or"), []any{alSym("shl"), alSym("gen"), 6}, alSym("slot_idx")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("slot_idx"), 5}},
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, -1},
				[]any{alSym("store"), alSym("i64"), alSym("sp"), 8, 0},
				[]any{alSym("store"), alSym("i64"), alSym("sp"), 16, -1},
				[]any{alSym("store"), alSym("i64"), alSym("sp"), 24, -1},
			},
		},
		[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("p_in"),
				[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
				alSym("p_out"),
				[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
				alSym("r1"),
				[]any{alSym("sys"), alSym("pipe2"), alSym("p_in"), 524288},
			},
			[]any{
				alSym("$x11"),
				[]any{alSym("<"), alSym("r1"), 0},
				[]any{alSym("call-void"), "rt_w1s_proc_lock"},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{
						alSym("i64->ptr"),
						[]any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("slot_idx"), 5}},
					},
					0,
					0,
				},
				[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
				[]any{alSym("call-void"), "rt_w1s_io_err"},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("r2"), alSym("i64"), []any{alSym("sys"), alSym("pipe2"), alSym("p_out"), 524288}}},
				[]any{
					alSym("$x11"),
					[]any{alSym("<"), alSym("r2"), 0},
					[]any{
						alSym("sys-void"),
						alSym("close"),
						[]any{
							alSym("sext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_in")}, 0},
						},
					},
					[]any{
						alSym("sys-void"),
						alSym("close"),
						[]any{
							alSym("sext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_in")}, 4},
						},
					},
					[]any{alSym("call-void"), "rt_w1s_proc_lock"},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("slot_idx"), 5}},
						},
						0,
						0,
					},
					[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
					[]any{alSym("call-void"), "rt_w1s_io_err"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("in_rd"),
					[]any{
						alSym("sext"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_in")}, 0},
					},
					alSym("in_wr"),
					[]any{
						alSym("sext"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_in")}, 4},
					},
					alSym("out_rd"),
					[]any{
						alSym("sext"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_out")}, 0},
					},
					alSym("out_wr"),
					[]any{
						alSym("sext"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_out")}, 4},
					},
					alSym("pid"),
					[]any{alSym("sys"), alSym("clone"), 17, 0, 0, 0, 0},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("darwin"),
						[]any{
							alSym("set!"),
							alSym("pid"),
							[]any{
								alSym("call"),
								"rt_pal_spawn_exec_search",
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("av_buf")}, 0},
								alSym("av_buf"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
									0,
								},
								alSym("in_rd"),
								alSym("out_wr"),
								-1,
							},
						},
					},
					[]any{alSym("portable")},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("<"), alSym("pid"), 0},
					[]any{alSym("sys-void"), alSym("close"), alSym("in_rd")},
					[]any{alSym("sys-void"), alSym("close"), alSym("in_wr")},
					[]any{alSym("sys-void"), alSym("close"), alSym("out_rd")},
					[]any{alSym("sys-void"), alSym("close"), alSym("out_wr")},
					[]any{alSym("call-void"), "rt_w1s_proc_lock"},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("slot_idx"), 5}},
						},
						0,
						0,
					},
					[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
					[]any{alSym("call-void"), "rt_w1s_io_err"},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("pid"), 0},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("cmd0"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("av_buf")}, 0},
							alSym("envp"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
								0,
							},
							alSym("pbuf"),
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 512}},
						},
						[]any{alSym("call-void"), "rt_w1s_sig_dfl_child"},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("in_rd"), 0},
							[]any{alSym("sys-void"), alSym("fcntl"), 0, 2, 0},
							[]any{alSym("sys-void"), alSym("dup3"), alSym("in_rd"), 0, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("out_wr"), 1},
							[]any{alSym("sys-void"), alSym("fcntl"), 1, 2, 0},
							[]any{alSym("sys-void"), alSym("dup3"), alSym("out_wr"), 1, 0},
						},
						[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("in_rd")},
						[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("in_wr")},
						[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("out_rd")},
						[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("out_wr")},
						[]any{
							alSym("$x9"),
							[]any{alSym("has_slash"), 0, alSym("clen"), 0},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), alSym("clen"), 480},
									[]any{
										alSym("!="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("cmd0")}, alSym("clen")},
										},
										0,
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("cmd0")}, alSym("clen")},
										},
										47,
									},
									[]any{alSym("set!"), alSym("has_slash"), 1},
								},
								[]any{alSym("set!"), alSym("clen"), []any{alSym("+"), alSym("clen"), 1}},
							},
							[]any{
								alSym("$x12"),
								alSym("has_slash"),
								[]any{alSym("sys-void"), alSym("execve"), alSym("cmd0"), alSym("av_buf"), alSym("envp")},
								[]any{
									alSym("$x11"),
									[]any{alSym(">"), alSym("clen"), 0},
									[]any{
										alSym("call-void"),
										"rt_w1s_exec_try_pfx",
										[]any{alSym("data"), "rt_d_w1s_usrbin"},
										alSym("cmd0"),
										alSym("pbuf"),
										alSym("av_buf"),
										alSym("envp"),
									},
									[]any{
										alSym("call-void"),
										"rt_w1s_exec_try_pfx",
										[]any{alSym("data"), "rt_d_w1s_bin"},
										alSym("cmd0"),
										alSym("pbuf"),
										alSym("av_buf"),
										alSym("envp"),
									},
									[]any{
										alSym("call-void"),
										"rt_w1s_exec_try_pfx",
										[]any{alSym("data"), "rt_d_w1s_usrlocbin"},
										alSym("cmd0"),
										alSym("pbuf"),
										alSym("av_buf"),
										alSym("envp"),
									},
								},
							},
							[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_pspawn_pre"}},
							[]any{alSym("call-void"), "rt_write_all", 2, alSym("cmd0"), alSym("clen")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_slash"), 0},
								[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_sexec_post2"}},
								[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_sexec_post"}},
							},
							[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
							[]any{alSym("sys-void"), alSym("exit_group"), 127},
						},
					},
				},
				[]any{alSym("sys-void"), alSym("close"), alSym("in_rd")},
				[]any{alSym("sys-void"), alSym("close"), alSym("out_wr")},
				[]any{alSym("call-void"), "rt_w1s_proc_lock"},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sp"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("slot_idx"), 5}},
							},
						},
					},
					[]any{
						alSym("$x3"),
						alSym("sp"),
						8,
						alSym("pid"),
						16,
						alSym("in_wr"),
						24,
						alSym("out_rd"),
						0,
						alSym("handle_i"),
					},
				},
				[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("handle_i"), 3}}},
			},
		},
	}}}}
}

// Part 3 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 2 routines.
// local
func xaAirRtW1sProcRoutinesPart03() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_proc_write",
			[]any{[]any{alSym("h"), alSym("val")}, []any{alSym("data"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("hw"),
					[]any{alSym("val->i64"), alSym("h")},
					alSym("dw"),
					[]any{alSym("val->i64"), alSym("data")},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{
						alSym("$x11"),
						[]any{alSym("<"), alSym("hi"), 64},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_proc_tab"},
										[]any{alSym("shl"), []any{alSym("and"), alSym("hi"), 63}, 5},
									},
								},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("=="), alSym("dw"), 7},
							[]any{alSym("call-void"), "rt_w1s_proc_lock"},
							[]any{
								alSym("$x11"),
								[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("old_fd"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 16, -1},
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("old_fd"), 0},
									[]any{alSym("sys-void"), alSym("close"), alSym("old_fd")},
								},
								[]any{alSym("ret"), []any{alSym("true")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 2},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("call-void"), "rt_w1s_proc_lock"},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
							[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("fd"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
							[]any{
								alSym("$x11"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("dupfd"), alSym("i64"), []any{alSym("sys"), alSym("fcntl"), alSym("fd"), 1030, 0}}},
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("dupfd"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1s_io_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("so"),
										[]any{alSym("-"), alSym("dw"), 2},
										alSym("slen"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
										alSym("rc"),
										[]any{
											alSym("call"),
											"rt_w1s_write_all_chk",
											alSym("dupfd"),
											[]any{alSym("+"), alSym("so"), 16},
											alSym("slen"),
										},
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("dupfd")},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("rc"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w1s_io_err"},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_proc_read_line",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{
						alSym("$x11"),
						[]any{alSym("<"), alSym("hi"), 64},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_proc_tab"},
										[]any{alSym("shl"), []any{alSym("and"), alSym("hi"), 63}, 5},
									},
								},
							},
						},
						[]any{alSym("call-void"), "rt_w1s_proc_lock"},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
							[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("fd"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							[]any{
								alSym("$x11"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("!="), []any{alSym("shr"), alSym("fd"), 32}, 0},
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_rl_toolarge"}},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("dupfd"), alSym("i64"), []any{alSym("sys"), alSym("fcntl"), alSym("fd"), 1030, 0}}},
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("dupfd"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1s_io_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
										0,
										[]any{alSym("+"), alSym("dupfd"), 1},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("line"),
												alSym("val"),
												[]any{alSym("call"), "rt_w1s_fd_read_line", alSym("dupfd"), alSym("hi")},
											},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
											0,
											0,
										},
										[]any{alSym("sys-void"), alSym("close"), alSym("dupfd")},
										[]any{alSym("ret"), alSym("line")},
									},
								},
							},
						},
					},
				},
			},
		},
	}
}

// Part 4 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 1 routines.
// local
func xaAirRtW1sProcRoutinesPart04() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_proc_wait",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{
						alSym("$x11"),
						[]any{alSym("<"), alSym("hi"), 64},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_proc_tab"},
										[]any{alSym("shl"), []any{alSym("and"), alSym("hi"), 63}, 5},
									},
								},
							},
						},
						[]any{alSym("call-void"), "rt_w1s_proc_lock"},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
							[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("pid"),
								[]any{alSym("load"), alSym("i64"), alSym("sp"), 8},
								alSym("in_w"),
								[]any{alSym("load"), alSym("i64"), alSym("sp"), 16},
								alSym("out_raw"),
								[]any{alSym("load"), alSym("i64"), alSym("sp"), 24},
								alSym("out_r"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("out_raw"), 0},
									-1,
									[]any{alSym("and"), alSym("out_raw"), 2147483647},
								},
							},
							[]any{alSym("$x3"), alSym("sp"), 0, -1, 8, 0, 16, -1, 24, -1},
							[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("in_w"), 0},
								[]any{alSym("sys-void"), alSym("close"), alSym("in_w")},
							},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("wst"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
									alSym("wrc"),
									0,
									alSym("reaped"),
									0,
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wst")}, 0, 0},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("out_r"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("dbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2048}}},
											[]any{alSym("pfd"), alSym("ptr"), []any{alSym("alloca"), 8}},
											[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
											[]any{alSym("poll_ms"), alSym("i64"), 5},
										},
										[]any{
											alSym("while"),
											[]any{alSym("=="), 1, 1},
											[]any{
												alSym("set!"),
												alSym("wrc"),
												[]any{alSym("sys"), alSym("wait4"), alSym("pid"), alSym("wst"), 1, 0},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("wrc"), -4}, []any{alSym("continue")}},
											[]any{
												alSym("$x12"),
												alSym("wrc"),
												[]any{alSym("progn"), []any{alSym("set!"), alSym("reaped"), 1}, []any{alSym("break")}},
											},
											[]any{
												alSym("store"),
												alSym("i32"),
												alSym("pfd"),
												0,
												[]any{alSym("trunc"), alSym("i32"), alSym("out_r")},
											},
											[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 1}},
											[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
											[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, []any{alSym("*"), alSym("poll_ms"), 1000000}},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("prc"),
														alSym("i64"),
														[]any{
															alSym("sys"),
															alSym("ppoll"),
															[]any{alSym("ptr->i64"), alSym("pfd")},
															1,
															[]any{alSym("ptr->i64"), alSym("ts")},
															0,
															8,
														},
													},
												},
												[]any{alSym("if"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym("continue")}},
												[]any{alSym("if"), []any{alSym("<"), alSym("prc"), 0}, []any{alSym("break")}},
												[]any{
													alSym("$x13"),
													alSym("prc"),
													[]any{
														alSym("progn"),
														[]any{
															alSym("$x11"),
															[]any{alSym("<"), alSym("poll_ms"), 50},
															[]any{alSym("$x23"), alSym("poll_ms"), alSym("poll_ms")},
															[]any{alSym("$x15"), []any{alSym(">"), alSym("poll_ms"), 50}, alSym("poll_ms"), 50},
														},
														[]any{alSym("continue")},
													},
												},
												[]any{
													alSym("$x9"),
													[]any{
														alSym("rev"),
														[]any{
															alSym("and"),
															[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("pfd"), 6}},
															65535,
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("and"), alSym("rev"), 1}, 0},
														[]any{alSym("break")},
													},
													[]any{alSym("set!"), alSym("poll_ms"), 5},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("rc"),
																alSym("i64"),
																[]any{alSym("sys"), alSym("read"), alSym("out_r"), alSym("dbuf"), 2048},
															},
														},
														[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
														[]any{alSym("if"), []any{alSym("<="), alSym("rc"), 0}, []any{alSym("break")}},
													},
												},
											},
										},
										[]any{alSym("sys-void"), alSym("close"), alSym("out_r")},
									},
								},
								[]any{
									alSym("$x13"),
									alSym("reaped"),
									[]any{
										alSym("while"),
										[]any{alSym("=="), 1, 1},
										[]any{
											alSym("set!"),
											alSym("wrc"),
											[]any{alSym("sys"), alSym("wait4"), alSym("pid"), alSym("wst"), 0, 0},
										},
										[]any{alSym("if"), []any{alSym("!="), alSym("wrc"), -4}, []any{alSym("break")}},
									},
								},
								[]any{alSym("call-void"), "rt_w1s_proc_lock"},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, 0},
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("wrc"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1s_io_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("status"),
										[]any{
											alSym("and"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("wst")}, 0},
											},
											65535,
										},
										alSym("sig"),
										[]any{alSym("and"), alSym("status"), 127},
										alSym("code"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sig"), 0},
											[]any{alSym("and"), []any{alSym("shr"), alSym("status"), 8}, 255},
											[]any{alSym("+"), 128, alSym("sig")},
										},
									},
									[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("code"), 3}}},
								},
							},
						},
					},
				},
			},
		},
	}
}

// Raw compacted proc-routines bundle.
// local
func xaAirRtW1sProcRaw() any {
	return append(
		xaAirRtW1sProcRoutinesPart01(),
		xaAirRtW1sProcRoutinesPart02(),
		xaAirRtW1sProcRoutinesPart03(),
		xaAirRtW1sProcRoutinesPart04(),
	)
}

// Assembles the proc-routines Alien-S v2 routine bundle (eagerly expanded).
func xaAirRtW1sProcRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW1sProcRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Part 1 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 10 routines.
// local
func xaAirRtW1sCliRoutinesPart01() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_cli_file_arg",
			[]any{[]any{alSym("path_cstr"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("p"),
						alSym("val"),
						[]any{alSym("call"), "rt_w1s_str_from_cstr", alSym("path_cstr")},
					},
				},
				[]any{alSym("tailcall"), "rt_b_read_file", alSym("p")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_aln_file_arg",
			[]any{[]any{alSym("path_cstr"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("p"),
						alSym("val"),
						[]any{alSym("call"), "rt_w1s_str_from_cstr", alSym("path_cstr")},
					},
					[]any{alSym("src"), alSym("val"), []any{alSym("call"), "rt_b_read_file", alSym("p")}},
				},
				[]any{alSym("tailcall"), "rt_parse_lisp", alSym("src")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_aln_manifest_val",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("content"), alSym("val"), []any{alSym("call"), "rt_b_read_file", alSym("path")}},
					[]any{
						alSym("$x2"),
						alSym("slen"),
						[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("content")}, 2}, 8},
						alSym("pos"),
						0,
					},
					[]any{alSym("acc"), alSym("val"), []any{nil}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("slen")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("base"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("content")}, 2}, 16},
							},
							[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("base")}},
							[]any{alSym("eol"), alSym("i64"), alSym("pos")},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("eol"), alSym("slen")},
								[]any{alSym("!="), []any{alSym("$x5"), alSym("bp"), alSym("eol")}, 10},
							},
							[]any{alSym("$x23"), alSym("eol"), 1},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("ls"), alSym("pos"), alSym("le"), alSym("eol")},
							[]any{
								alSym("set!"),
								alSym("pos"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("eol"), alSym("slen")},
									[]any{alSym("+"), alSym("eol"), 1},
									alSym("eol"),
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("ls"), alSym("le")},
								[]any{
									alSym("$x9"),
									[]any{alSym("c"), []any{alSym("$x5"), alSym("bp"), alSym("ls")}},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("c"), 32},
											[]any{alSym("=="), alSym("c"), 9},
											[]any{alSym("=="), alSym("c"), 13},
										},
										[]any{alSym("$x23"), alSym("ls"), 1},
										[]any{alSym("break")},
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("le"), alSym("ls")},
								[]any{
									alSym("$x9"),
									[]any{alSym("c"), []any{alSym("$x5"), alSym("bp"), []any{alSym("-"), alSym("le"), 1}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("c"), 32},
											[]any{alSym("=="), alSym("c"), 9},
											[]any{alSym("=="), alSym("c"), 13},
										},
										[]any{alSym("$x24"), alSym("le"), 1},
										[]any{alSym("break")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), alSym("ls"), alSym("le")},
									[]any{alSym("!="), []any{alSym("$x5"), alSym("bp"), alSym("ls")}, 35},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("fname"),
											alSym("val"),
											[]any{alSym("call"), "rt_w1s_str_slice_copy", alSym("content"), alSym("ls"), alSym("le")},
										},
										[]any{alSym("fsrc"), alSym("val"), []any{alSym("call"), "rt_b_read_file", alSym("fname")}},
										[]any{alSym("forms"), alSym("val"), []any{alSym("call"), "rt_parse_lisp", alSym("fsrc")}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("forms")}, 7}, 1},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("pobj"),
													alSym("i64"),
													[]any{alSym("-"), []any{alSym("val->i64"), alSym("forms")}, 1},
												},
												[]any{
													alSym("hd"),
													alSym("val"),
													[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pobj")}, 8},
												},
												[]any{
													alSym("tl"),
													alSym("val"),
													[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pobj")}, 16},
												},
											},
											[]any{
												alSym("$x10"),
												alSym("forms"),
												alSym("tl"),
												alSym("acc"),
												[]any{alSym("call"), "rt_b_cons", alSym("hd"), alSym("acc")},
											},
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_b_reverse", alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_aln_manifest",
			[]any{[]any{alSym("path_cstr"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("p"),
						alSym("val"),
						[]any{alSym("call"), "rt_w1s_str_from_cstr", alSym("path_cstr")},
					},
				},
				[]any{alSym("tailcall"), "rt_cli_aln_manifest_val", alSym("p")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_cstr_eq_str",
			[]any{[]any{alSym("cstr"), alSym("i64")}, []any{alSym("s"), alSym("val")}},
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("=="), alSym("cstr"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("sobj"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
						alSym("slen"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sobj")}, 8},
					},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("sobj"), 16}}},
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cstr")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("slen")},
					[]any{
						alSym("$x9"),
						[]any{alSym("cc"), []any{alSym("$x5"), alSym("cp"), alSym("i")}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								alSym("cc"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("i")}},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("$x13"),
					[]any{alSym("$x5"), alSym("cp"), alSym("slen")},
					[]any{alSym("ret"), 1},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_validate_u64",
			[]any{[]any{alSym("$x7"), alSym("val_cstr"), alSym("max_v")}},
			alSym("i64"),
			[]any{alSym("$x13"), alSym("val_cstr"), []any{alSym("ret"), 0}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("val_cstr")}},
					[]any{alSym("$x2"), alSym("acc"), 0, alSym("n"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("c"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("n")}},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("break")}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("c"), 48}, []any{alSym(">"), alSym("c"), 57}},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
						[]any{alSym("if"), []any{alSym(">"), alSym("n"), 18}, []any{alSym("ret"), 0}},
						[]any{
							alSym("set!"),
							alSym("acc"),
							[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 10}, []any{alSym("-"), alSym("c"), 48}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("n"), 0},
						[]any{alSym("u>"), alSym("acc"), alSym("max_v")},
					},
					[]any{alSym("ret"), 0},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_validate_int",
			[]any{[]any{alSym("val_cstr"), alSym("i64")}},
			alSym("i64"),
			[]any{alSym("$x13"), alSym("val_cstr"), []any{alSym("ret"), 0}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("val_cstr")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("c0"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("c0"), 45}, []any{alSym("=="), alSym("c0"), 43}},
						[]any{alSym("set!"), alSym("i"), 1},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("start"), alSym("i64"), alSym("i")}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("c"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("break")}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("c"), 48}, []any{alSym(">"), alSym("c"), 57}},
								[]any{alSym("ret"), 0},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("i"), alSym("start")},
						[]any{alSym("ret"), 1},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_vcf_die_missing",
			[]any{[]any{alSym("flag_cstr"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_vcf_err"}},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_vcf_miss"}},
			[]any{alSym("call-void"), "rt_prof_write_cstr_raw", 2, alSym("flag_cstr")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_vcf_miss2"}},
			[]any{alSym("sys-void"), alSym("exit_group"), 2},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_cli_vcf_die_invalid",
			[]any{
				[]any{alSym("$x7"), alSym("flag_cstr"), alSym("val_cstr")},
				[]any{alSym("detail"), alSym("val")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_vcf_err"}},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_vcf_inv"}},
			[]any{alSym("call-void"), "rt_prof_write_cstr_raw", 2, alSym("val_cstr")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_vcf_inv2"}},
			[]any{alSym("call-void"), "rt_prof_write_cstr_raw", 2, alSym("flag_cstr")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("detail")},
			[]any{alSym("sys-void"), alSym("exit_group"), 2},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_cli_vcf_die_unknown",
			[]any{[]any{alSym("flag_cstr"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_vcf_err"}},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_vcf_unk"}},
			[]any{alSym("call-void"), "rt_prof_write_cstr_raw", 2, alSym("flag_cstr")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_vcf_unk2"}},
			[]any{alSym("sys-void"), alSym("exit_group"), 2},
			[]any{alSym("ret")},
		},
	}
}

// Part 2 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 5 routines.
// local
func xaAirRtW1sCliRoutinesPart02() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_cli_cstr_in_words",
			[]any{[]any{alSym("cstr"), alSym("i64")}, []any{alSym("s"), alSym("val")}},
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("=="), alSym("cstr"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("sobj"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
						alSym("slen"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sobj")}, 8},
					},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("sobj"), 16}}},
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cstr")}},
					[]any{alSym("pos"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("slen")},
					[]any{
						alSym("$x9"),
						[]any{alSym("start"), alSym("pos")},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("pos"), alSym("slen")},
								[]any{
									alSym("!="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									32,
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("tlen"),
								[]any{alSym("-"), alSym("pos"), alSym("start")},
								alSym("j"),
								0,
								alSym("ok"),
								1,
							},
							[]any{
								alSym("$x11"),
								[]any{alSym(">"), alSym("tlen"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), alSym("tlen")},
									[]any{
										alSym("$x11"),
										[]any{
											alSym("!="),
											[]any{alSym("$x5"), alSym("cp"), alSym("j")},
											[]any{alSym("$x5"), alSym("sp"), []any{alSym("+"), alSym("start"), alSym("j")}},
										},
										[]any{alSym("set!"), alSym("ok"), 0},
										[]any{alSym("break")},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
								[]any{
									alSym("$x14"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ok"), 0},
										[]any{alSym("=="), []any{alSym("$x5"), alSym("cp"), alSym("tlen")}, 0},
									},
									1,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_is_val_flag",
			[]any{[]any{alSym("arg"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("tailcall"),
				"rt_cli_cstr_in_words",
				alSym("arg"),
				[]any{alSym("data"), "rt_d_w1s_val_flags"},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_is_bool_flag",
			[]any{[]any{alSym("arg"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("tailcall"),
				"rt_cli_cstr_in_words",
				alSym("arg"),
				[]any{alSym("data"), "rt_d_w1s_bool_flags"},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_validate_flags",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("argc"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argc"}},
						0,
					},
					alSym("argv"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argv"}},
						0,
					},
					alSym("i"),
					1,
				},
				[]any{alSym("$x13"), alSym("argv"), []any{alSym("ret")}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("arg"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
						},
						[]any{alSym("$x13"), alSym("arg"), []any{alSym("break")}},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_cli_cstr_eq_str", alSym("arg"), []any{alSym("data"), "rt_d_w1s_fl_dd"}},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("or"),
								[]any{
									alSym("!="),
									[]any{
										alSym("call"),
										"rt_cli_cstr_eq_str",
										alSym("arg"),
										[]any{alSym("data"), "rt_d_w1s_fl_gcsz"},
									},
									0,
								},
								[]any{
									alSym("!="),
									[]any{
										alSym("call"),
										"rt_cli_cstr_eq_str",
										alSym("arg"),
										[]any{alSym("data"), "rt_d_w1s_fl_gcth"},
									},
									0,
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("i"), alSym("argc")},
								[]any{alSym("call-void"), "rt_cli_vcf_die_missing", alSym("arg")},
							},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("v"),
									[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
								},
								[]any{
									alSym("$x13"),
									[]any{alSym("call"), "rt_cli_validate_u64", alSym("v"), 4294967296},
									[]any{
										alSym("call-void"),
										"rt_cli_vcf_die_invalid",
										alSym("arg"),
										alSym("v"),
										[]any{alSym("data"), "rt_d_w1s_vcf_invgc"},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							[]any{alSym("continue")},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_cli_cstr_eq_str", alSym("arg"), []any{alSym("data"), "rt_d_w1s_fl_s"}},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("i"), alSym("argc")},
									[]any{alSym("call-void"), "rt_cli_vcf_die_missing", alSym("arg")},
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("v"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
									},
									[]any{
										alSym("$x13"),
										[]any{alSym("call"), "rt_cli_validate_u64", alSym("v"), 1099511627776},
										[]any{
											alSym("call-void"),
											"rt_cli_vcf_die_invalid",
											alSym("arg"),
											alSym("v"),
											[]any{alSym("data"), "rt_d_w1s_vcf_invs"},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("$x12"),
							[]any{
								alSym("call"),
								"rt_cli_cstr_eq_str",
								alSym("arg"),
								[]any{alSym("data"), "rt_d_w1s_fl_bench"},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("i"), alSym("argc")},
									[]any{alSym("call-void"), "rt_cli_vcf_die_missing", alSym("arg")},
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("v"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
									},
									[]any{
										alSym("$x13"),
										[]any{alSym("call"), "rt_cli_validate_u64", alSym("v"), 4294967295},
										[]any{
											alSym("call-void"),
											"rt_cli_vcf_die_invalid",
											alSym("arg"),
											alSym("v"),
											[]any{alSym("data"), "rt_d_w1s_vcf_invb"},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("$x12"),
							[]any{
								alSym("call"),
								"rt_cli_cstr_eq_str",
								alSym("arg"),
								[]any{alSym("data"), "rt_d_w1s_fl_intarg"},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("i"), alSym("argc")},
									[]any{alSym("call-void"), "rt_cli_vcf_die_missing", alSym("arg")},
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("v"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
									},
									[]any{
										alSym("$x13"),
										[]any{alSym("call"), "rt_cli_validate_int", alSym("v")},
										[]any{
											alSym("call-void"),
											"rt_cli_vcf_die_invalid",
											alSym("arg"),
											alSym("v"),
											[]any{alSym("data"), "rt_d_w1s_vcf_invint"},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_cli_is_val_flag", alSym("arg")},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("i"), alSym("argc")},
									[]any{alSym("call-void"), "rt_cli_vcf_die_missing", alSym("arg")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_cli_is_bool_flag", alSym("arg")},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{alSym("continue")},
							},
						},
						[]any{alSym("call-void"), "rt_cli_vcf_die_unknown", alSym("arg")},
						[]any{alSym("break")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_repl_cstr_eq",
			[]any{[]any{alSym("$x7"), alSym("a"), alSym("b")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("a")}},
					[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("b")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("ca"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pa"), alSym("i")}},
							alSym("cb"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pb"), alSym("i")}},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("ca"), alSym("cb")}, []any{alSym("ret"), 0}},
						[]any{alSym("if"), []any{alSym("=="), alSym("ca"), 0}, []any{alSym("ret"), 1}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
	}
}

// Part 3 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 1 routines.
// local
func xaAirRtW1sCliRoutinesPart03() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_cli_repl_readline",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("line_buf"), alSym("in_buf"), alSym("st_ptr")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("line_buf")}},
					[]any{alSym("ip"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("in_buf")}},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st_ptr")}},
					[]any{alSym("$x2"), alSym("n"), 0, alSym("got"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("pos"),
							[]any{alSym("load"), alSym("i64"), alSym("sp"), 0},
							alSym("end_i"),
							[]any{alSym("load"), alSym("i64"), alSym("sp"), 8},
							alSym("ch"),
							-1,
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("pos"), alSym("end_i")},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("ch"), []any{alSym("$x5"), alSym("ip"), alSym("pos")}},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, []any{alSym("+"), alSym("pos"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("$x9"),
									[]any{alSym("rc"), []any{alSym("sys"), alSym("read"), alSym("fd"), alSym("in_buf"), 65536}},
									[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
									[]any{alSym("if"), []any{alSym("<="), alSym("rc"), 0}, []any{alSym("break")}},
									[]any{alSym("store"), alSym("i64"), alSym("sp"), 8, alSym("rc")},
									[]any{alSym("set!"), alSym("ch"), []any{alSym("$x5"), alSym("ip"), 0}},
									[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, 1},
									[]any{alSym("break")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("ch"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("got"), 0},
								[]any{alSym("ret"), -1},
								[]any{alSym("break")},
							},
						},
						[]any{alSym("set!"), alSym("got"), 1},
						[]any{alSym("if"), []any{alSym("=="), alSym("ch"), 10}, []any{alSym("break")}},
						[]any{
							alSym("$x11"),
							[]any{alSym("<"), alSym("n"), 65534},
							[]any{alSym("$x4"), alSym("lp"), alSym("n"), alSym("ch")},
							[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
						},
					},
				},
				[]any{
					alSym("$x15"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{alSym("=="), []any{alSym("$x5"), alSym("lp"), []any{alSym("-"), alSym("n"), 1}}, 13},
					},
					alSym("n"),
					[]any{alSym("-"), alSym("n"), 1},
				},
				[]any{alSym("$x4"), alSym("lp"), alSym("n"), 0},
				[]any{alSym("ret"), alSym("n")},
			},
		},
	}
}

// Part 4 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 1 routines.
// local
func xaAirRtW1sCliRoutinesPart04() any {
	return []any{[]any{alSym("routine"), "rt_cli_run_repl", []any{
		[]any{
			alSym("$x7"),
			alSym("init_cstr"),
			alSym("step_cstr"),
			alSym("reply_cstr"),
			alSym("tsep_cstr"),
			alSym("sfile_cstr"),
			alSym("raw_flag"),
		},
	}, alSym("->"), nil, []any{alSym("$x9"), []any{alSym("etab"), []any{alSym("sym-addr"), "xa_exports_table"}}, []any{
		alSym("$x11"),
		[]any{
			alSym("or"),
			[]any{alSym("=="), alSym("init_cstr"), 0},
			[]any{alSym("=="), alSym("step_cstr"), 0},
		},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_bad_call"}},
		[]any{alSym("ret")},
	}, []any{alSym("let"), []any{
		[]any{
			alSym("init_clo"),
			alSym("val"),
			[]any{alSym("call"), "rt_find_export", alSym("etab"), alSym("init_cstr")},
		},
		[]any{
			alSym("step_clo"),
			alSym("val"),
			[]any{alSym("call"), "rt_find_export", alSym("etab"), alSym("step_cstr")},
		},
		[]any{
			alSym("reply_clo"),
			alSym("val"),
			[]any{
				alSym("$x12"),
				alSym("reply_cstr"),
				[]any{alSym("call"), "rt_find_export", alSym("etab"), alSym("reply_cstr")},
				[]any{nil},
			},
		},
	}, []any{
		alSym("$x11"),
		[]any{
			alSym("or"),
			[]any{alSym("=="), []any{alSym("val->i64"), alSym("init_clo")}, 0},
			[]any{alSym("=="), []any{alSym("val->i64"), alSym("step_clo")}, 0},
			[]any{
				alSym("and"),
				[]any{alSym("!="), alSym("reply_cstr"), 0},
				[]any{alSym("=="), []any{alSym("val->i64"), alSym("reply_clo")}, 0},
			},
		},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_bad_call"}},
		[]any{alSym("ret")},
	}, []any{alSym("let*"), []any{
		[]any{
			alSym("state"),
			alSym("val"),
			[]any{alSym("call"), "rt_apply_list", alSym("init_clo"), []any{nil}},
		},
		[]any{alSym("fd"), alSym("i64"), 0},
	}, []any{
		alSym("$x12"),
		alSym("sfile_cstr"),
		[]any{
			alSym("progn"),
			[]any{
				alSym("set!"),
				alSym("fd"),
				[]any{alSym("sys"), alSym("openat"), -100, alSym("sfile_cstr"), 524288, 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("fd"), 0},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1s_io_err"}, []any{alSym("ret")}},
			},
		},
	}, []any{
		alSym("$x8"),
		[]any{
			alSym("line_buf"),
			[]any{alSym("call"), "rt_w1s_mmap_anon", 65536, 0},
			alSym("turn_buf"),
			[]any{alSym("call"), "rt_w1s_mmap_anon", 1048576, 0},
			alSym("in_buf"),
			[]any{alSym("call"), "rt_w1s_mmap_anon", 65536, 0},
			alSym("rb_st_addr"),
			[]any{alSym("ptr->i64"), []any{alSym("alloca"), 16}},
			alSym("turn_num"),
			0,
			alSym("eof_flag"),
			0,
		},
		[]any{
			alSym("$x11"),
			[]any{
				alSym("or"),
				[]any{alSym("<="), alSym("line_buf"), 0},
				[]any{alSym("<="), alSym("turn_buf"), 0},
				[]any{alSym("<="), alSym("in_buf"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("line_buf"), 0},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("line_buf"), 65536},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("turn_buf"), 0},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("turn_buf"), 1048576},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("in_buf"), 0},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("in_buf"), 65536},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("sfile_cstr"), 0},
					[]any{alSym(">="), alSym("fd"), 0},
				},
				[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
			},
			[]any{alSym("call-void"), "rt_w1s_io_err"},
			[]any{alSym("ret")},
		},
		[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("rb_st_addr")}, 0, 0, 8, 0},
		[]any{
			alSym("while"),
			[]any{alSym("=="), alSym("eof_flag"), 0},
			[]any{
				alSym("$x9"),
				[]any{alSym("tlen"), 0},
				[]any{
					alSym("$x12"),
					alSym("tsep_cstr"),
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("rlen"),
								[]any{
									alSym("call"),
									"rt_cli_repl_readline",
									alSym("fd"),
									alSym("line_buf"),
									alSym("in_buf"),
									alSym("rb_st_addr"),
								},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("<"), alSym("rlen"), 0},
								[]any{alSym("set!"), alSym("eof_flag"), 1},
								[]any{alSym("break")},
							},
							[]any{
								alSym("$x12"),
								[]any{alSym("call"), "rt_cli_repl_cstr_eq", alSym("line_buf"), alSym("tsep_cstr")},
								[]any{alSym("break")},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("tlen"), 0},
								[]any{
									alSym("$x11"),
									[]any{alSym("<"), alSym("tlen"), 1048570},
									[]any{alSym("$x4"), []any{alSym("i64->ptr"), alSym("turn_buf")}, alSym("tlen"), 10},
									[]any{alSym("$x23"), alSym("tlen"), 1},
								},
							},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("rlen"), 0},
									[]any{alSym("<"), []any{alSym("+"), alSym("tlen"), alSym("rlen")}, 1048570},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("turn_buf"), alSym("tlen")}},
									[]any{alSym("i64->ptr"), alSym("line_buf")},
									alSym("rlen"),
								},
								[]any{alSym("$x23"), alSym("tlen"), alSym("rlen")},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("rlen"),
							[]any{
								alSym("call"),
								"rt_cli_repl_readline",
								alSym("fd"),
								alSym("line_buf"),
								alSym("in_buf"),
								alSym("rb_st_addr"),
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("rlen"), 0}, []any{alSym("break")}},
						[]any{
							alSym("$x11"),
							[]any{alSym(">"), alSym("rlen"), 0},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), alSym("turn_buf")},
								[]any{alSym("i64->ptr"), alSym("line_buf")},
								alSym("rlen"),
							},
							[]any{alSym("set!"), alSym("tlen"), alSym("rlen")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("eof_flag"), 0},
						[]any{alSym("=="), alSym("tlen"), 0},
					},
					[]any{alSym("break")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("turn_buf")}},
						[]any{alSym("$x2"), alSym("s"), 0, alSym("e"), alSym("tlen")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("s"), alSym("e")},
						[]any{
							alSym("$x9"),
							[]any{alSym("c"), []any{alSym("$x5"), alSym("tp"), alSym("s")}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("c"), 32},
									[]any{alSym("=="), alSym("c"), 9},
									[]any{alSym("=="), alSym("c"), 10},
									[]any{alSym("=="), alSym("c"), 13},
								},
								[]any{alSym("set!"), alSym("s"), []any{alSym("+"), alSym("s"), 1}},
								[]any{alSym("break")},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("e"), alSym("s")},
						[]any{
							alSym("$x9"),
							[]any{alSym("c"), []any{alSym("$x5"), alSym("tp"), []any{alSym("-"), alSym("e"), 1}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("c"), 32},
									[]any{alSym("=="), alSym("c"), 9},
									[]any{alSym("=="), alSym("c"), 10},
									[]any{alSym("=="), alSym("c"), 13},
								},
								[]any{alSym("$x24"), alSym("e"), 1},
								[]any{alSym("break")},
							},
						},
					},
					[]any{alSym("if"), []any{alSym(">="), alSym("s"), alSym("e")}, []any{alSym("continue")}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("tsep_cstr"), 0},
							[]any{alSym("=="), []any{alSym("$x5"), alSym("tp"), alSym("s")}, 35},
						},
						[]any{alSym("continue")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("-"), alSym("e"), alSym("s")}, 4},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("c0"),
								[]any{alSym("or"), []any{alSym("$x5"), alSym("tp"), alSym("s")}, 32},
								alSym("c1"),
								[]any{alSym("or"), []any{alSym("$x5"), alSym("tp"), []any{alSym("+"), alSym("s"), 1}}, 32},
								alSym("c2"),
								[]any{alSym("or"), []any{alSym("$x5"), alSym("tp"), []any{alSym("+"), alSym("s"), 2}}, 32},
								alSym("c3"),
								[]any{alSym("or"), []any{alSym("$x5"), alSym("tp"), []any{alSym("+"), alSym("s"), 3}}, 32},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("c2"), 105},
									[]any{alSym("=="), alSym("c3"), 116},
									[]any{
										alSym("or"),
										[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 113}, []any{alSym("=="), alSym("c1"), 117}},
										[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 101}, []any{alSym("=="), alSym("c1"), 120}},
									},
								},
								[]any{alSym("break")},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("tstr"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_w1s_str_from_buf",
									[]any{alSym("+"), alSym("turn_buf"), alSym("s")},
									[]any{alSym("-"), alSym("e"), alSym("s")},
								},
							},
							[]any{alSym("a1"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("state"), []any{nil}}},
							[]any{alSym("a2"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("tstr"), alSym("a1")}},
						},
						[]any{
							alSym("set!"),
							alSym("state"),
							[]any{alSym("call"), "rt_apply_list", alSym("step_clo"), alSym("a2")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("outv"),
									alSym("val"),
									[]any{
										alSym("$x12"),
										alSym("reply_cstr"),
										[]any{
											alSym("call"),
											"rt_apply_list",
											alSym("reply_clo"),
											[]any{alSym("call"), "rt_b_cons", alSym("state"), []any{nil}},
										},
										alSym("state"),
									},
								},
								[]any{
									alSym("outs"),
									alSym("val"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("outv")}, 7}, 2},
										alSym("outv"),
										[]any{alSym("call"), "rt_b_format_sexp", alSym("outv")},
									},
								},
							},
							[]any{alSym("$x23"), alSym("turn_num"), 1},
							[]any{
								alSym("$x12"),
								alSym("raw_flag"),
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_write_cstr", 1, alSym("outs")},
									[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_nl"}},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_w1s_turn_h1"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 1, alSym("turn_num")},
									[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_w1s_turn_h2"}},
									[]any{alSym("call-void"), "rt_write_cstr", 1, alSym("outs")},
									[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_w1s_turn_e1"}},
									[]any{alSym("call-void"), "rt_prof_write_u64", 1, alSym("turn_num")},
									[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_w1s_turn_h2"}},
								},
							},
						},
					},
				},
			},
		},
		[]any{alSym("sys-void"), alSym("munmap"), alSym("line_buf"), 65536},
		[]any{alSym("sys-void"), alSym("munmap"), alSym("turn_buf"), 1048576},
		[]any{alSym("sys-void"), alSym("munmap"), alSym("in_buf"), 65536},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{alSym("!="), alSym("sfile_cstr"), 0},
				[]any{alSym(">="), alSym("fd"), 0},
			},
			[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
		},
	}}}}}}
}

// Part 5 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 4 routines.
// local
func xaAirRtW1sCliRoutinesPart05() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_cli_no_comp_daemon",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_bad_call"}},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_cli_run_comp_daemon",
			nil,
			alSym("->"),
			nil,
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("etab"), alSym("i64"), []any{alSym("sym-addr"), "xa_exports_table"}},
					[]any{
						alSym("pfx_clo"),
						alSym("val"),
						[]any{
							alSym("call"),
							"rt_find_export",
							alSym("etab"),
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1s_dmn_pfx"}}, 2},
								16,
							},
						},
					},
					[]any{
						alSym("comp_clo"),
						alSym("val"),
						[]any{
							alSym("call"),
							"rt_find_export",
							alSym("etab"),
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1s_dmn_comp"}}, 2},
								16,
							},
						},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("pfx_clo")}, 0},
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("comp_clo")}, 0},
					},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_bad_call"}},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("pfx"),
							alSym("val"),
							[]any{alSym("call"), "rt_apply_list", alSym("pfx_clo"), []any{nil}},
						},
					},
					[]any{alSym("call-void"), "rt_w1s_helper_reap", 100},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("line"), alSym("val"), []any{alSym("call"), "rt_b_read_line"}}},
							[]any{alSym("call-void"), "rt_w1s_helper_reap", 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("val->i64"), alSym("line")}, 7},
								[]any{alSym("break")},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("lobj"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("line")}, 2},
									alSym("slen"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lobj")}, 8},
								},
								[]any{alSym("if"), []any{alSym("<="), alSym("slen"), 0}, []any{alSym("continue")}},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("lobj"), 16}}},
										[]any{alSym("b0"), alSym("i64"), []any{alSym("$x5"), alSym("lp"), 0}},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("b0"), 113}, []any{alSym("break")}},
									[]any{
										alSym("$x9"),
										[]any{
											alSym("is_man"),
											[]any{alSym("if"), []any{alSym("=="), alSym("b0"), 109}, 1, 0},
											alSym("p1"),
											0,
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("p1"), alSym("slen")},
											[]any{
												alSym("$x9"),
												[]any{alSym("c"), []any{alSym("$x5"), alSym("lp"), alSym("p1")}},
												[]any{
													alSym("if"),
													[]any{alSym("or"), []any{alSym("=="), alSym("c"), 9}, []any{alSym("=="), alSym("c"), 32}},
													[]any{alSym("break")},
												},
												[]any{alSym("$x23"), alSym("p1"), 1},
											},
										},
										[]any{alSym("if"), []any{alSym(">="), alSym("p1"), alSym("slen")}, []any{alSym("continue")}},
										[]any{
											alSym("$x9"),
											[]any{alSym("p2"), []any{alSym("+"), alSym("p1"), 1}},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("p2"), alSym("slen")},
												[]any{
													alSym("$x9"),
													[]any{alSym("c"), []any{alSym("$x5"), alSym("lp"), alSym("p2")}},
													[]any{
														alSym("if"),
														[]any{alSym("or"), []any{alSym("=="), alSym("c"), 9}, []any{alSym("=="), alSym("c"), 32}},
														[]any{alSym("break")},
													},
													[]any{alSym("$x23"), alSym("p2"), 1},
												},
											},
											[]any{alSym("if"), []any{alSym(">="), alSym("p2"), alSym("slen")}, []any{alSym("continue")}},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("src_path"),
														alSym("val"),
														[]any{
															alSym("call"),
															"rt_b_substring",
															alSym("line"),
															[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("p1"), 1}, 3}},
															[]any{alSym("fix-word"), []any{alSym("shl"), alSym("p2"), 3}},
														},
													},
													[]any{
														alSym("out_path"),
														alSym("val"),
														[]any{
															alSym("call"),
															"rt_b_substring",
															alSym("line"),
															[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("p2"), 1}, 3}},
															[]any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}},
														},
													},
													[]any{
														alSym("forms"),
														alSym("val"),
														[]any{
															alSym("$x12"),
															alSym("is_man"),
															[]any{alSym("call"), "rt_cli_aln_manifest_val", alSym("src_path")},
															[]any{alSym("call"), "rt_parse_lisp", []any{alSym("call"), "rt_b_read_file", alSym("src_path")}},
														},
													},
													[]any{alSym("a1"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("pfx"), []any{nil}}},
													[]any{alSym("a2"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("forms"), alSym("a1")}},
													[]any{
														alSym("packed"),
														alSym("val"),
														[]any{alSym("call"), "rt_apply_list", alSym("comp_clo"), alSym("a2")},
													},
													[]any{
														alSym("_w"),
														alSym("val"),
														[]any{alSym("call"), "rt_b_write_elf_raw", alSym("out_path"), alSym("packed")},
													},
												},
												[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_w1s_ok_pfx"}},
												[]any{alSym("call-void"), "rt_write_cstr", 1, alSym("out_path")},
												[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_nl"}},
											},
										},
									},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_hex_decode_chunk",
			[]any{
				[]any{alSym("hp"), alSym("ptr")},
				[]any{alSym("nbytes"), alSym("i64")},
				[]any{alSym("dp"), alSym("ptr")},
			},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("nbytes")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("j"),
							[]any{alSym("shl"), alSym("i"), 1},
							alSym("c0"),
							[]any{alSym("$x5"), alSym("hp"), alSym("j")},
							alSym("c1"),
							[]any{alSym("$x5"), alSym("hp"), []any{alSym("+"), alSym("j"), 1}},
							alSym("l0"),
							[]any{alSym("or"), alSym("c0"), 32},
							alSym("l1"),
							[]any{alSym("or"), alSym("c1"), 32},
							alSym("h0"),
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 48}, []any{alSym("<="), alSym("c0"), 57}},
								[]any{alSym("-"), alSym("c0"), 48},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("l0"), 97}, []any{alSym("<="), alSym("l0"), 102}},
									[]any{alSym("-"), alSym("l0"), 87},
									-1,
								},
							},
							alSym("h1"),
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym(">="), alSym("c1"), 48}, []any{alSym("<="), alSym("c1"), 57}},
								[]any{alSym("-"), alSym("c1"), 48},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("l1"), 97}, []any{alSym("<="), alSym("l1"), 102}},
									[]any{alSym("-"), alSym("l1"), 87},
									-1,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("h0"), 0}, []any{alSym("<"), alSym("h1"), 0}},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("$x4"), alSym("dp"), alSym("i"), []any{alSym("$x28"), alSym("h0"), 4, alSym("h1")}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_write_elf_hex",
			[]any{[]any{alSym("path"), alSym("val")}, []any{alSym("hex_str"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{
				alSym("$x9"),
				[]any{alSym("tag"), []any{alSym("and"), []any{alSym("val->i64"), alSym("hex_str")}, 7}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tag"), 2},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ho0"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("hex_str")}, 2},
							alSym("slen"),
							[]any{alSym("$x6"), alSym("ho0"), 8},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("slen"), 1},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret")}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("nbytes"), alSym("i64"), []any{alSym("shr"), alSym("slen"), 1}},
								[]any{
									alSym("raw"),
									alSym("val"),
									[]any{alSym("call"), "rt_w1s_str_alloc_large", alSym("nbytes"), 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("nbytes"), 0},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("ok"),
										[]any{
											alSym("call"),
											"rt_w1s_hex_decode_chunk",
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hex_str")}, 2}, 16},
											},
											alSym("nbytes"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("raw")}, 2}, 16},
											},
										},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("=="), alSym("ok"), 0},
										[]any{alSym("call-void"), "rt_err_type"},
										[]any{alSym("ret")},
									},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_cli_write_cstr_file",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
								alSym("raw"),
								493,
							},
							[]any{alSym("ret")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("tag"), 1},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_str"}, []any{alSym("ret")}},
						[]any{
							alSym("$x9"),
							[]any{alSym("cur"), []any{alSym("val->i64"), alSym("hex_str")}, alSym("tot"), 0},
							[]any{
								alSym("while"),
								[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
								[]any{
									alSym("$x9"),
									[]any{alSym("el"), []any{alSym("$x6"), alSym("cur"), 7}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("el"), 7}, 2},
										[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_str"}, []any{alSym("ret")}},
									},
									[]any{
										alSym("$x9"),
										[]any{alSym("slen"), []any{alSym("$x6"), []any{alSym("-"), alSym("el"), 2}, 8}},
										[]any{
											alSym("$x12"),
											[]any{alSym("and"), alSym("slen"), 1},
											[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret")}},
										},
										[]any{
											alSym("$x9"),
											[]any{alSym("nb"), []any{alSym("shr"), alSym("slen"), 1}},
											[]any{
												alSym("$x11"),
												[]any{alSym("u>"), alSym("nb"), []any{alSym("-"), 67108864, alSym("tot")}},
												[]any{alSym("call-void"), "rt_err_type"},
												[]any{alSym("ret")},
											},
											[]any{alSym("$x23"), alSym("tot"), alSym("nb")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("cur"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 15},
									},
								},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("!="), alSym("cur"), 7},
								[]any{alSym("call-void"), "rt_err_type"},
								[]any{alSym("ret")},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("raw"),
										alSym("val"),
										[]any{alSym("call"), "rt_w1s_str_alloc_large", alSym("tot"), 0},
									},
									[]any{
										alSym("$x2"),
										alSym("dp0"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("raw")}, 2}, 16},
										alSym("off"),
										0,
										alSym("p"),
										[]any{alSym("val->i64"), alSym("hex_str")},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("=="), []any{alSym("and"), alSym("p"), 7}, 1},
									[]any{
										alSym("$x8"),
										[]any{
											alSym("el"),
											[]any{alSym("$x6"), alSym("p"), 7},
											alSym("sobj"),
											[]any{alSym("-"), alSym("el"), 2},
											alSym("nb"),
											[]any{
												alSym("shr"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sobj")}, 8},
												1,
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("nb"), 0},
											[]any{
												alSym("$x9"),
												[]any{
													alSym("ok"),
													[]any{
														alSym("call"),
														"rt_w1s_hex_decode_chunk",
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sobj"), 16}},
														alSym("nb"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dp0"), alSym("off")}},
													},
												},
												[]any{
													alSym("$x11"),
													[]any{alSym("=="), alSym("ok"), 0},
													[]any{alSym("call-void"), "rt_err_type"},
													[]any{alSym("ret")},
												},
												[]any{alSym("$x23"), alSym("off"), alSym("nb")},
											},
										},
										[]any{alSym("set!"), alSym("p"), []any{alSym("$x6"), alSym("p"), 15}},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_cli_write_cstr_file",
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
									alSym("raw"),
									493,
								},
								[]any{alSym("ret")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_env_flag1",
			[]any{[]any{alSym("pfx"), alSym("val")}, []any{alSym("plen"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("envp"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
						0,
					},
					alSym("idx"),
					0,
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("envp"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ent"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("envp")}, alSym("idx"), 8, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("ent"), 0}, []any{alSym("break")}},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_cli_env_prefix_eq1", alSym("ent"), alSym("pfx"), alSym("plen")},
							[]any{alSym("ret"), 1},
						},
						[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
	}
}

// Part 6 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 5 routines.
// local
func xaAirRtW1sCliRoutinesPart06() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1s_helper_spawn",
			[]any{[]any{alSym("$x7"), alSym("kind"), alSym("start"), alSym("end")}},
			alSym("i64"),
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("kind"), 1},
							[]any{alSym("u>="), alSym("start"), alSym("end")},
						},
						[]any{alSym("ret"), -1},
					},
					[]any{alSym("call-void"), "rt_w1s_helper_reap", 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("m"), []any{alSym("sys"), alSym("mmap"), 0, 131072, 3, 34, -1, 0}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("stk"),
								[]any{alSym("and"), []any{alSym("+"), alSym("m"), 65535}, -65536},
								alSym("tail"),
								[]any{alSym("-"), []any{alSym("+"), alSym("m"), 131072}, []any{alSym("+"), alSym("stk"), 65536}},
								alSym("sp"),
								[]any{alSym("+"), alSym("stk"), 65464},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("stk"), alSym("m")},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									alSym("m"),
									[]any{alSym("-"), alSym("stk"), alSym("m")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("tail"), 0},
								[]any{alSym("sys-void"), alSym("munmap"), []any{alSym("+"), alSym("stk"), 65536}, alSym("tail")},
							},
							[]any{
								alSym("impl"),
								[]any{
									alSym("aarch64"),
									[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("stk"), 65472}},
								},
							},
							[]any{
								alSym("$x3"),
								[]any{alSym("i64->ptr"), alSym("sp")},
								0,
								[]any{alSym("sys"), alSym("getpid")},
								8,
								alSym("kind"),
								16,
								alSym("start"),
								24,
								alSym("end"),
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("pid"), []any{alSym("call"), "rt_w1s_helper_fork", alSym("sp")}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("pid"), 0},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 65536},
								},
								[]any{alSym("ret"), alSym("pid")},
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_helper_fork",
			[]any{[]any{alSym("sp"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("$x9"),
						[]any{alSym("pid"), []any{alSym("sys"), alSym("clone"), 256, alSym("sp"), 0, 0, 0}},
						[]any{alSym("$x16"), []any{alSym("=="), alSym("pid"), 0}, "rt_w1s_helper_main"},
						[]any{alSym("ret"), alSym("pid")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_helper_reap",
			[]any{[]any{alSym("wait_ms"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
							[]any{alSym("$x2"), alSym("n"), 0, alSym("waited"), 0},
						},
						[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, 1000000},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("n"), 64},
							[]any{
								alSym("$x9"),
								[]any{alSym("rc"), []any{alSym("sys"), alSym("wait4"), -1, 0, 2147483649, 0}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("rc"), 0},
									[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("!="), alSym("rc"), 0},
												[]any{alSym(">="), alSym("waited"), alSym("wait_ms")},
											},
											[]any{alSym("break")},
										},
										[]any{alSym("sys-void"), alSym("nanosleep"), []any{alSym("ptr->i64"), alSym("ts")}, 0},
										[]any{alSym("set!"), alSym("waited"), []any{alSym("+"), alSym("waited"), 1}},
									},
								},
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_helper_exit",
			[]any{[]any{alSym("stk"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 65536},
					[]any{alSym("sys-void"), alSym("exit"), 0},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_helper_fault",
			[]any{[]any{alSym("$x7"), alSym("sig"), alSym("info"), alSym("uc")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pad"), alSym("ptr"), []any{alSym("alloca"), 16}}},
						[]any{alSym("store"), alSym("i64"), alSym("pad"), 0, alSym("sig")},
						[]any{
							alSym("tailcall"),
							"rt_w1s_helper_exit",
							[]any{alSym("and"), []any{alSym("fp-get")}, -65536},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
	}
}

// Part 7 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 4 routines.
// local
func xaAirRtW1sCliRoutinesPart07() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1s_helper_main",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
							[]any{alSym("sa"), alSym("ptr"), []any{alSym("alloca"), 32}},
							[]any{alSym("$x2"), alSym("mb"), []any{alSym("+"), []any{alSym("fp-get")}, 8}, alSym("sig"), 1},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("aarch64"),
								[]any{alSym("set!"), alSym("mb"), []any{alSym("+"), []any{alSym("fp-get")}, 16}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("sys"), alSym("close_range"), 0, 4294967295, 0}, 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("fd"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), alSym("fd"), 1024},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("$x23"), alSym("fd"), 1},
								},
							},
						},
						[]any{alSym("$x3"), alSym("sa"), 0, 1, 8, 0, 16, 0, 24, 0},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("sig"), 31},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("sig"), 7},
									[]any{alSym("!="), alSym("sig"), 9},
									[]any{alSym("!="), alSym("sig"), 11},
									[]any{alSym("!="), alSym("sig"), 19},
								},
								[]any{
									alSym("sys-void"),
									alSym("rt_sigaction"),
									alSym("sig"),
									[]any{alSym("ptr->i64"), alSym("sa")},
									0,
									8,
								},
							},
							[]any{alSym("set!"), alSym("sig"), []any{alSym("+"), alSym("sig"), 1}},
						},
						[]any{
							alSym("$x3"),
							alSym("sa"),
							0,
							[]any{alSym("sym-addr"), "rt_w1s_helper_fault"},
							8,
							67108864,
							16,
							[]any{alSym("sym-addr"), "rt_w1s_helper_fault"},
						},
						[]any{alSym("sys-void"), alSym("rt_sigaction"), 11, []any{alSym("ptr->i64"), alSym("sa")}, 0, 8},
						[]any{alSym("sys-void"), alSym("rt_sigaction"), 7, []any{alSym("ptr->i64"), alSym("sa")}, 0, 8},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("ppid"),
								[]any{alSym("$x6"), alSym("mb"), 0},
								alSym("kind"),
								[]any{alSym("$x6"), alSym("mb"), 8},
								alSym("p"),
								[]any{alSym("$x6"), alSym("mb"), 16},
								alSym("end"),
								[]any{alSym("$x6"), alSym("mb"), 24},
								alSym("n"),
								0,
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("=="), alSym("kind"), 1},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old0"), alSym("i64")}, []any{alSym("ok0"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, 0, 0},
									[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
								},
								[]any{
									alSym("set!"),
									alSym("p"),
									[]any{alSym("+"), []any{alSym("and"), alSym("p"), -4096}, 4096},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("p"), alSym("end")},
									[]any{
										alSym("$x13"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
											0,
										},
										[]any{alSym("break")},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), []any{alSym("and"), alSym("p"), 1048575}, 0},
											[]any{alSym("!="), []any{alSym("sys"), alSym("getppid")}, alSym("ppid")},
										},
										[]any{alSym("break")},
									},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, 0, 0},
										[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
									},
									[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 4096}},
								},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("=="), alSym("kind"), 2},
								[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, 100000},
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("n"), 20000},
										[]any{alSym("=="), []any{alSym("sys"), alSym("getppid")}, alSym("ppid")},
									},
									[]any{alSym("sys-void"), alSym("nanosleep"), []any{alSym("ptr->i64"), alSym("ts")}, 0},
									[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 2000000},
								[]any{alSym("sys-void"), alSym("nanosleep"), []any{alSym("ptr->i64"), alSym("ts")}, 0},
							},
							[]any{alSym("tailcall"), "rt_w1s_helper_exit", []any{alSym("and"), alSym("mb"), -65536}},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_init_code_span",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("span"),
					[]any{
						alSym("-"),
						[]any{alSym("sym-addr"), "rt_static_roots_start"},
						[]any{alSym("sym-addr"), "xa_init_program"},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("span"), 2097152},
							[]any{alSym("u<"), alSym("span"), 268435456},
						},
						alSym("span"),
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_prefault_init",
			[]any{[]any{alSym("$x7"), alSym("base"), alSym("sz")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("span"),
					[]any{alSym("call"), "rt_w1s_init_code_span"},
					alSym("re"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_end"}},
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("span"), 0},
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
								0,
							},
							alSym("base"),
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_opt_sbworker"}},
								0,
							},
							0,
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_w1s_env_flag1", []any{alSym("data"), "rt_d_w1s_env_noprefault"}, 18},
						0,
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 176}},
					0,
					1,
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("start"),
						[]any{alSym("+"), alSym("base"), 524288},
						alSym("end0"),
						[]any{
							alSym("+"),
							alSym("base"),
							[]any{
								alSym("$x40"),
								alSym("span"),
								[]any{alSym("shr"), alSym("span"), 1},
								[]any{alSym("call"), "rt_w1s_nursery_soft0", alSym("sz")},
							},
						},
						alSym("end1"),
						[]any{alSym("if"), []any{alSym("u<"), alSym("end0"), alSym("re")}, alSym("end0"), alSym("re")},
						alSym("end"),
						[]any{
							alSym("if"),
							[]any{alSym("u<"), []any{alSym("+"), alSym("start"), 67108864}, alSym("end1")},
							[]any{alSym("+"), alSym("start"), 67108864},
							alSym("end1"),
						},
					},
					[]any{alSym("if"), []any{alSym("u>="), alSym("start"), alSym("end")}, []any{alSym("ret")}},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("_pid"),
							[]any{alSym("call"), "rt_w1s_helper_spawn", 1, alSym("start"), alSym("end")},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_prefault_nursery",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("u<"), []any{alSym("tc-load"), alSym("gc-bytes-alloc")}, 4194304},
					[]any{alSym("!="), []any{alSym("call"), "rt_w1s_init_code_span"}, 0},
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_opt_sbworker"}},
							0,
						},
						0,
					},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 0},
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("call"), "rt_w1s_env_flag1", []any{alSym("data"), "rt_d_w1s_env_noprefault"}, 18},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 176}},
				0,
				1,
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("start"),
					[]any{alSym("+"), []any{alSym("tc-load"), alSym("nursery-start")}, 262144},
					alSym("ne"),
					[]any{alSym("tc-load"), alSym("nursery-end")},
					alSym("end"),
					[]any{
						alSym("if"),
						[]any{alSym("u<"), []any{alSym("+"), alSym("start"), 67108864}, alSym("ne")},
						[]any{alSym("+"), alSym("start"), 67108864},
						alSym("ne"),
					},
					alSym("_pid"),
					[]any{alSym("call"), "rt_w1s_helper_spawn", 1, alSym("start"), alSym("end")},
				},
				[]any{alSym("ret")},
			},
		},
	}
}

// Part 8 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 3 routines.
// local
func xaAirRtW1sCliRoutinesPart08() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1s_compile_run_p",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("argc"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argc"}},
						0,
					},
					alSym("argv"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argv"}},
						0,
					},
					alSym("i"),
					1,
				},
				[]any{alSym("$x13"), alSym("argv"), []any{alSym("ret"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("a"),
							[]any{alSym("$x6"), []any{alSym("+"), alSym("argv"), []any{alSym("shl"), alSym("i"), 3}}, 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("!="),
									[]any{
										alSym("call"),
										"rt_cli_cstr_eq_str",
										alSym("a"),
										[]any{alSym("data"), "rt_d_w1s_fl_outelf"},
									},
									0,
								},
								[]any{
									alSym("!="),
									[]any{
										alSym("call"),
										"rt_cli_cstr_eq_str",
										alSym("a"),
										[]any{alSym("data"), "rt_d_w1s_fl_outhex"},
									},
									0,
								},
							},
							[]any{alSym("ret"), 1},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_exit_detach",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_opt_sbworker"}},
							0,
						},
						0,
					},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 0},
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ns"),
					[]any{alSym("tc-load"), alSym("nursery-start")},
					alSym("cur"),
					[]any{alSym("hp-get")},
					alSym("used"),
					[]any{
						alSym("+"),
						[]any{alSym("tc-load"), alSym("gc-bytes-alloc")},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ns"), 0},
								[]any{alSym("u>"), alSym("cur"), alSym("ns")},
							},
							[]any{alSym("-"), alSym("cur"), alSym("ns")},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u<"), alSym("used"), 4194304},
						[]any{
							alSym("=="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
								0,
							},
							0,
						},
					},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("call"), "rt_w1s_env_flag1", []any{alSym("data"), "rt_d_w1s_env_syncexit"}, 16},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("_pid"), []any{alSym("call"), "rt_w1s_helper_spawn", 2, 0, 0}},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_write_all_chk",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("buf"), alSym("n"), alSym("chk")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x13"),
				alSym("chk"),
				[]any{alSym("tailcall"), "rt_write_all", alSym("fd"), alSym("buf"), alSym("n")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("off"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sys"),
									alSym("write"),
									alSym("fd"),
									[]any{alSym("+"), alSym("buf"), alSym("off")},
									[]any{alSym("-"), alSym("n"), alSym("off")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rc"), -4},
							[]any{alSym("continue")},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("rc"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_io"}},
								},
								[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_write_cstr_chk",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("chk"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("obj"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
					alSym("slen"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
				},
				[]any{
					alSym("tailcall"),
					"rt_cli_write_all_chk",
					alSym("fd"),
					[]any{alSym("+"), alSym("obj"), 16},
					alSym("slen"),
					alSym("chk"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_write_cstr_file",
			[]any{
				[]any{alSym("path_cstr"), alSym("i64")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("mode"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("fd"),
					[]any{alSym("sys"), alSym("openat"), -100, alSym("path_cstr"), 524865, alSym("mode")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("fd"), 0},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_io"}},
				},
				[]any{alSym("call-void"), "rt_cli_write_cstr_chk", alSym("fd"), alSym("s"), 1},
				[]any{alSym("sys-void"), alSym("fchmod"), alSym("fd"), alSym("mode")},
				[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_emit_result",
			[]any{
				[]any{alSym("res"), alSym("val")},
				[]any{
					alSym("$x7"),
					alSym("raw_flag"),
					alSym("out_cstr"),
					alSym("outelf_cstr"),
					alSym("outelfhex_cstr"),
				},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("$x12"),
				alSym("outelf_cstr"),
				[]any{
					alSym("$x9"),
					[]any{alSym("tg"), []any{alSym("and"), []any{alSym("val->i64"), alSym("res")}, 7}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("path"),
									alSym("val"),
									[]any{alSym("call"), "rt_w1s_str_from_cstr", alSym("outelf_cstr")},
								},
								[]any{
									alSym("_w"),
									alSym("val"),
									[]any{alSym("call"), "rt_b_write_elf_raw", alSym("path"), alSym("res")},
								},
							},
							[]any{alSym("call-void"), "rt_w1s_exit_detach"},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tg"), 2},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_cli_write_cstr_file", alSym("outelf_cstr"), alSym("res"), 493},
								[]any{alSym("call-void"), "rt_w1s_exit_detach"},
								[]any{alSym("ret")},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret")}},
						},
					},
				},
			},
			[]any{
				alSym("$x12"),
				alSym("outelfhex_cstr"),
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("path"),
							alSym("val"),
							[]any{alSym("call"), "rt_w1s_str_from_cstr", alSym("outelfhex_cstr")},
						},
					},
					[]any{alSym("call-void"), "rt_cli_write_elf_hex", alSym("path"), alSym("res")},
					[]any{alSym("call-void"), "rt_w1s_exit_detach"},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("$x12"),
				alSym("out_cstr"),
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("s"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("raw_flag"), 2},
								[]any{alSym("call"), "rt_b_format_program", alSym("res")},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("raw_flag"), 0},
										[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("res")}, 7}, 2},
									},
									alSym("res"),
									[]any{alSym("call"), "rt_b_format_sexp", alSym("res")},
								},
							},
						},
					},
					[]any{alSym("call-void"), "rt_cli_write_cstr_file", alSym("out_cstr"), alSym("s"), 420},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("raw_flag"), 2},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_program", alSym("res")}}},
					[]any{alSym("call-void"), "rt_write_cstr", 1, alSym("s")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("raw_flag"), 0},
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("res")}, 7}, 2},
					},
					[]any{alSym("call-void"), "rt_write_cstr", 1, alSym("res")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("res")}}},
						[]any{alSym("call-void"), "rt_write_cstr", 1, alSym("s")},
						[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_nl"}},
					},
				},
			},
		},
	}
}

// Part 11 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: compact no-pair CLI result emitter.
// local
func xaAirRtW1sCliRoutinesPart11() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_cli_emit_result_nopair",
			[]any{
				[]any{alSym("res"), alSym("val")},
				[]any{
					alSym("$x7"),
					alSym("raw_flag"),
					alSym("out_cstr"),
					alSym("outelf_cstr"),
					alSym("outelfhex_cstr"),
				},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("res")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("$x12"),
					alSym("outelf_cstr"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("tg"), 2},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret")}},
						},
						[]any{alSym("call-void"), "rt_cli_write_cstr_file", alSym("outelf_cstr"), alSym("res"), 493},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("$x12"),
					alSym("outelfhex_cstr"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("tg"), 2},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_str"}, []any{alSym("ret")}},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("p"),
								[]any{alSym("+"), []any{alSym("-"), alSym("w"), 2}, 16},
								alSym("n"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
									8,
								},
								alSym("vi"),
								0,
								alSym("bad"),
								[]any{alSym("and"), alSym("n"), 1},
							},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("bad"), 0},
									[]any{alSym("<"), alSym("vi"), alSym("n")},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("c"),
										[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, alSym("vi")},
										alSym("lc"),
										[]any{alSym("or"), alSym("c"), 32},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("u>"), []any{alSym("-"), alSym("c"), 48}, 9},
											[]any{alSym("u>"), []any{alSym("-"), alSym("lc"), 97}, 5},
										},
										[]any{alSym("set!"), alSym("bad"), 1},
									},
								},
								[]any{alSym("set!"), alSym("vi"), []any{alSym("+"), alSym("vi"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("bad"), 0},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret")}},
							},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("fd"),
									[]any{alSym("sys"), alSym("openat"), -100, alSym("outelfhex_cstr"), 524865, 493},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("fd"), 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_io"}},
								},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("b_i"),
										[]any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}},
										alSym("i"),
										0,
										alSym("hi"),
										0,
										alSym("blen"),
										0,
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("n")},
										[]any{
											alSym("$x8"),
											[]any{
												alSym("c"),
												[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i")},
												alSym("v"),
												[]any{
													alSym("if"),
													[]any{alSym("<="), alSym("c"), 57},
													[]any{alSym("-"), alSym("c"), 48},
													[]any{alSym("-"), []any{alSym("or"), alSym("c"), 32}, 87},
												},
											},
											[]any{
												alSym("$x13"),
												[]any{alSym("and"), alSym("i"), 1},
												[]any{alSym("set!"), alSym("hi"), []any{alSym("shl"), alSym("v"), 4}},
												[]any{
													alSym("progn"),
													[]any{
														alSym("$x4"),
														[]any{alSym("i64->ptr"), alSym("b_i")},
														alSym("blen"),
														[]any{alSym("or"), alSym("hi"), alSym("v")},
													},
													[]any{alSym("$x23"), alSym("blen"), 1},
													[]any{
														alSym("$x11"),
														[]any{alSym("=="), alSym("blen"), 4096},
														[]any{alSym("call-void"), "rt_cli_write_all_chk", alSym("fd"), alSym("b_i"), 4096, 1},
														[]any{alSym("set!"), alSym("blen"), 0},
													},
												},
											},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("blen"), 0},
										[]any{alSym("call-void"), "rt_cli_write_all_chk", alSym("fd"), alSym("b_i"), alSym("blen"), 1},
									},
								},
								[]any{alSym("sys-void"), alSym("fchmod"), alSym("fd"), 493},
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("ret")},
							},
						},
					},
				},
				[]any{
					alSym("$x12"),
					alSym("out_cstr"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x11"),
							[]any{alSym("and"), []any{alSym("=="), alSym("raw_flag"), 2}, []any{alSym("!="), alSym("w"), 7}},
							[]any{alSym("call-void"), "rt_err_pair"},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("s"),
									alSym("val"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("raw_flag"), 2},
										[]any{alSym("data"), "rt_d_empty"},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("raw_flag"), 0},
												[]any{alSym("=="), alSym("tg"), 2},
											},
											alSym("res"),
											[]any{alSym("call"), "rt_b_format_sexp", alSym("res")},
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_cli_write_cstr_file", alSym("out_cstr"), alSym("s"), 420},
							[]any{alSym("ret")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("raw_flag"), 2},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), alSym("w"), 7},
						[]any{alSym("call-void"), "rt_err_pair"},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("raw_flag"), 0},
							[]any{alSym("=="), alSym("tg"), 2},
						},
						[]any{alSym("call-void"), "rt_write_cstr", 1, alSym("res")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("res")}}},
							[]any{alSym("call-void"), "rt_write_cstr", 1, alSym("s")},
							[]any{alSym("call-void"), "rt_write_cstr", 1, []any{alSym("data"), "rt_d_nl"}},
						},
					},
				},
			},
		},
	}
}

// Part 9 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: zero-arity CLI `--args` parsers.
// local
func xaAirRtW1sCliRoutinesPart09() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_cli_parse_zero_buf",
			[]any{[]any{alSym("$x7"), alSym("p"), alSym("n")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("i"), 0, alSym("st"), 0, alSym("depth"), 0, alSym("ne"), 0},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{alSym("!="), alSym("st"), 3},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("c"), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i")}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("c"), 59},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("i"), alSym("n")},
										[]any{alSym("!="), []any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i")}, 10},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("i"), alSym("n")},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("c"), 32},
									[]any{alSym("=="), alSym("c"), 9},
									[]any{alSym("=="), alSym("c"), 10},
									[]any{alSym("=="), alSym("c"), 13},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("st"), 2},
									[]any{alSym("set!"), alSym("st"), 3},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("st"), 1},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("c"), 41},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("depth"), []any{alSym("-"), alSym("depth"), 1}},
													[]any{alSym("$x15"), []any{alSym("=="), alSym("depth"), 0}, alSym("st"), 2},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("ne"), 1},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("c"), 40},
														[]any{alSym("set!"), alSym("depth"), []any{alSym("+"), alSym("depth"), 1}},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("c"), 40},
											[]any{
												alSym("progn"),
												[]any{alSym("$x10"), alSym("st"), 1, alSym("depth"), 1},
												[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("<="), []any{alSym("+"), alSym("i"), 3}, alSym("n")},
													[]any{alSym("=="), []any{alSym("or"), alSym("c"), 32}, 110},
													[]any{
														alSym("=="),
														[]any{
															alSym("or"),
															[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, []any{alSym("+"), alSym("i"), 1}},
															32,
														},
														105,
													},
													[]any{
														alSym("=="),
														[]any{
															alSym("or"),
															[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, []any{alSym("+"), alSym("i"), 2}},
															32,
														},
														108,
													},
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("st"), 2}, []any{alSym("$x23"), alSym("i"), 3}},
												[]any{alSym("set!"), alSym("st"), 3},
											},
										},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("!="), alSym("st"), 0}, []any{alSym("!="), alSym("st"), 2}},
					[]any{alSym("call-void"), "rt_err_arity"},
					[]any{
						alSym("$x12"),
						alSym("ne"),
						[]any{
							alSym("$x8"),
							[]any{
								alSym("argc"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argc"}},
									0,
								},
								alSym("argv"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argv"}},
									0,
								},
								alSym("k"),
								1,
							},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("argv"), 0},
									[]any{alSym("<"), alSym("k"), alSym("argc")},
								},
								[]any{
									alSym("$x12"),
									[]any{
										alSym("call"),
										"rt_cli_cstr_eq_str",
										[]any{alSym("$x6"), []any{alSym("+"), alSym("argv"), []any{alSym("shl"), alSym("k"), 3}}, 0},
										[]any{alSym("data"), "rt_d_w1s_fl_call"},
									},
									[]any{alSym("call-void"), "rt_err_arity"},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_parse_zero_args",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("x")},
					alSym("p"),
					[]any{alSym("+"), []any{alSym("-"), alSym("w"), 2}, 16},
					alSym("n"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
						8,
					},
				},
				[]any{alSym("tailcall"), "rt_cli_parse_zero_buf", alSym("p"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_parse_zero_args_cstr",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("val"),
			[]any{
				alSym("$x9"),
				[]any{alSym("p"), []any{alSym("val->i64"), alSym("x")}, alSym("n"), 0},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, alSym("n")},
						},
						0,
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
				},
				[]any{alSym("tailcall"), "rt_cli_parse_zero_buf", alSym("p"), alSym("n")},
			},
		},
	}
}

// Part 10 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: compact scalar CLI result emitters.
// local
func xaAirRtW1sCliRoutinesPart10() any {
	return []any{[]any{
		alSym("routine"),
		"rt_cli_emit_qstr",
		[]any{
			[]any{alSym("fd"), alSym("i64")},
			[]any{alSym("s"), alSym("val")},
			[]any{alSym("chk"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("w"),
				[]any{alSym("val->i64"), alSym("s")},
				alSym("p"),
				[]any{alSym("+"), []any{alSym("-"), alSym("w"), 2}, 16},
				alSym("n"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
					8,
				},
				alSym("i"),
				0,
				alSym("b_i"),
				[]any{alSym("ptr->i64"), []any{alSym("alloca"), 2}},
			},
			[]any{
				alSym("call-void"),
				"rt_cli_write_cstr_chk",
				alSym("fd"),
				[]any{alSym("data"), "rt_d_quote"},
				alSym("chk"),
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("n")},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("c"),
						[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i")},
						alSym("k"),
						1,
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("c"), 34},
							[]any{alSym("=="), alSym("c"), 92},
							[]any{alSym("=="), alSym("c"), 10},
							[]any{alSym("=="), alSym("c"), 9},
							[]any{alSym("=="), alSym("c"), 13},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("b_i")},
							0,
							[]any{alSym("trunc"), alSym("i8"), 92},
						},
						[]any{
							alSym("$x10"),
							alSym("c"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("c"), 10},
								110,
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("c"), 9},
									116,
									[]any{alSym("if"), []any{alSym("=="), alSym("c"), 13}, 114, alSym("c")},
								},
							},
							alSym("k"),
							2,
						},
					},
					[]any{
						alSym("$x4"),
						[]any{alSym("i64->ptr"), alSym("b_i")},
						[]any{alSym("-"), alSym("k"), 1},
						alSym("c"),
					},
					[]any{
						alSym("call-void"),
						"rt_cli_write_all_chk",
						alSym("fd"),
						alSym("b_i"),
						alSym("k"),
						alSym("chk"),
					},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
			[]any{
				alSym("call-void"),
				"rt_cli_write_cstr_chk",
				alSym("fd"),
				[]any{alSym("data"), "rt_d_quote"},
				alSym("chk"),
			},
		},
	}, []any{alSym("routine"), "rt_cli_emit_result_scalar", []any{
		[]any{alSym("res"), alSym("val")},
		[]any{
			alSym("$x7"),
			alSym("raw_flag"),
			alSym("out_cstr"),
			alSym("outelf_cstr"),
			alSym("outelfhex_cstr"),
		},
	}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("$x2"),
				alSym("w"),
				[]any{alSym("val->i64"), alSym("res")},
				alSym("tg"),
				[]any{alSym("and"), alSym("w"), 7},
			},
			[]any{
				alSym("is_elf"),
				alSym("b1"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), alSym("outelf_cstr"), 0},
					[]any{alSym("!="), alSym("outelfhex_cstr"), 0},
				},
			},
			[]any{
				alSym("$x2"),
				alSym("path"),
				[]any{
					alSym("$x12"),
					alSym("outelf_cstr"),
					alSym("outelf_cstr"),
					[]any{alSym("$x12"), alSym("outelfhex_cstr"), alSym("outelfhex_cstr"), alSym("out_cstr")},
				},
				alSym("chk"),
				[]any{alSym("$x12"), alSym("path"), 1, 0},
			},
		},
		[]any{
			alSym("if"),
			alSym("is_elf"),
			[]any{
				alSym("progn"),
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("tg"), 2},
					[]any{
						alSym("$x12"),
						alSym("outelf_cstr"),
						[]any{alSym("call-void"), "rt_err_type"},
						[]any{alSym("call-void"), "rt_err_not_str"},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("outelf_cstr"), 0},
						[]any{alSym("!="), alSym("outelfhex_cstr"), 0},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("p"),
							[]any{alSym("+"), []any{alSym("-"), alSym("w"), 2}, 16},
							alSym("n"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
								8,
							},
							alSym("vi"),
							0,
							alSym("bad"),
							[]any{alSym("and"), alSym("n"), 1},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("bad"), 0},
								[]any{alSym("<"), alSym("vi"), alSym("n")},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("c"),
									[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, alSym("vi")},
									alSym("lc"),
									[]any{alSym("or"), alSym("c"), 32},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("u>"), []any{alSym("-"), alSym("c"), 48}, 9},
										[]any{alSym("u>"), []any{alSym("-"), alSym("lc"), 97}, 5},
									},
									[]any{alSym("set!"), alSym("bad"), 1},
								},
							},
							[]any{alSym("set!"), alSym("vi"), []any{alSym("+"), alSym("vi"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("bad"), 0},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret")}},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("raw_flag"), 2},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("w"), 7},
					[]any{alSym("call-void"), "rt_err_pair"},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("tg"), 0},
						[]any{alSym("!="), alSym("w"), 7},
						[]any{alSym("!="), alSym("tg"), 3},
						[]any{alSym("!="), alSym("tg"), 2},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret")}},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("fd"),
				[]any{
					alSym("$x12"),
					alSym("path"),
					[]any{
						alSym("sys"),
						alSym("openat"),
						-100,
						alSym("path"),
						524865,
						[]any{alSym("if"), alSym("is_elf"), 493, 420},
					},
					1,
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("fd"), 0},
				[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_io"}},
			},
			[]any{
				alSym("$x12"),
				alSym("outelf_cstr"),
				[]any{alSym("call-void"), "rt_cli_write_cstr_chk", alSym("fd"), alSym("res"), alSym("chk")},
				[]any{
					alSym("$x12"),
					alSym("outelfhex_cstr"),
					[]any{
						alSym("$x8"),
						[]any{
							alSym("p"),
							[]any{alSym("+"), []any{alSym("-"), alSym("w"), 2}, 16},
							alSym("n"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
								8,
							},
							alSym("b_i"),
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}},
							alSym("i"),
							0,
							alSym("hi"),
							0,
							alSym("blen"),
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("c"),
									[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i")},
									alSym("v"),
									[]any{
										alSym("if"),
										[]any{alSym("<="), alSym("c"), 57},
										[]any{alSym("-"), alSym("c"), 48},
										[]any{alSym("-"), []any{alSym("or"), alSym("c"), 32}, 87},
									},
								},
								[]any{
									alSym("$x13"),
									[]any{alSym("and"), alSym("i"), 1},
									[]any{alSym("set!"), alSym("hi"), []any{alSym("shl"), alSym("v"), 4}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("$x4"),
											[]any{alSym("i64->ptr"), alSym("b_i")},
											alSym("blen"),
											[]any{alSym("or"), alSym("hi"), alSym("v")},
										},
										[]any{alSym("$x23"), alSym("blen"), 1},
										[]any{
											alSym("$x11"),
											[]any{alSym("=="), alSym("blen"), 4096},
											[]any{alSym("call-void"), "rt_cli_write_all_chk", alSym("fd"), alSym("b_i"), 4096, alSym("chk")},
											[]any{alSym("set!"), alSym("blen"), 0},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("blen"), 0},
							[]any{
								alSym("call-void"),
								"rt_cli_write_all_chk",
								alSym("fd"),
								alSym("b_i"),
								alSym("blen"),
								alSym("chk"),
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("nl"), alSym("b1"), []any{alSym("=="), alSym("out_cstr"), 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("raw_flag"), 2},
							[]any{alSym("set!"), alSym("nl"), []any{alSym("=="), 0, 1}},
							[]any{
								alSym("$x13"),
								alSym("tg"),
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("v0"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}},
										[]any{alSym("neg"), alSym("b1"), []any{alSym("<"), alSym("v0"), 0}},
										[]any{
											alSym("$x2"),
											alSym("v"),
											[]any{alSym("if"), alSym("neg"), []any{alSym("-"), 0, alSym("v0")}, alSym("v0")},
											alSym("db"),
											[]any{alSym("ptr->i64"), []any{alSym("alloca"), 24}},
											alSym("pos"),
											24,
										},
									},
									[]any{
										alSym("$x13"),
										alSym("v"),
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("pos"), 23},
											[]any{
												alSym("store"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("db")},
												23,
												[]any{alSym("trunc"), alSym("i8"), 48},
											},
										},
										[]any{
											alSym("while"),
											[]any{alSym("!="), alSym("v"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("q"), alSym("i64"), []any{alSym("udiv"), alSym("v"), 10}}},
												[]any{alSym("set!"), alSym("pos"), []any{alSym("-"), alSym("pos"), 1}},
												[]any{
													alSym("$x4"),
													[]any{alSym("i64->ptr"), alSym("db")},
													alSym("pos"),
													[]any{alSym("+"), []any{alSym("-"), alSym("v"), []any{alSym("*"), alSym("q"), 10}}, 48},
												},
												[]any{alSym("set!"), alSym("v"), alSym("q")},
											},
										},
									},
									[]any{
										alSym("$x11"),
										alSym("neg"),
										[]any{alSym("set!"), alSym("pos"), []any{alSym("-"), alSym("pos"), 1}},
										[]any{alSym("$x4"), []any{alSym("i64->ptr"), alSym("db")}, alSym("pos"), 45},
									},
									[]any{
										alSym("call-void"),
										"rt_cli_write_all_chk",
										alSym("fd"),
										[]any{alSym("+"), alSym("db"), alSym("pos")},
										[]any{alSym("-"), 24, alSym("pos")},
										alSym("chk"),
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("w"), 7},
									[]any{
										alSym("call-void"),
										"rt_cli_write_cstr_chk",
										alSym("fd"),
										[]any{alSym("data"), "rt_d_nil"},
										alSym("chk"),
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tg"), 3},
										[]any{
											alSym("call-void"),
											"rt_cli_write_cstr_chk",
											alSym("fd"),
											[]any{alSym("data"), "rt_d_t"},
											alSym("chk"),
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("raw_flag"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_cli_write_cstr_chk", alSym("fd"), alSym("res"), alSym("chk")},
												[]any{alSym("set!"), alSym("nl"), []any{alSym("=="), 0, 1}},
											},
											[]any{alSym("call-void"), "rt_cli_emit_qstr", alSym("fd"), alSym("res"), alSym("chk")},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							alSym("nl"),
							[]any{
								alSym("call-void"),
								"rt_cli_write_cstr_chk",
								alSym("fd"),
								[]any{alSym("data"), "rt_d_nl"},
								alSym("chk"),
							},
						},
					},
				},
			},
			[]any{
				alSym("$x12"),
				alSym("path"),
				[]any{
					alSym("progn"),
					[]any{
						alSym("sys-void"),
						alSym("fchmod"),
						alSym("fd"),
						[]any{alSym("if"), alSym("is_elf"), 493, 420},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
				},
			},
		},
	}}}
}

// Raw compacted cli-routines bundle.
// local
func xaAirRtW1sCliRaw() any {
	return append(
		xaAirRtW1sCliRoutinesPart01(),
		xaAirRtW1sCliRoutinesPart02(),
		xaAirRtW1sCliRoutinesPart03(),
		xaAirRtW1sCliRoutinesPart04(),
		xaAirRtW1sCliRoutinesPart05(),
		xaAirRtW1sCliRoutinesPart06(),
		xaAirRtW1sCliRoutinesPart07(),
		xaAirRtW1sCliRoutinesPart08(),
		xaAirRtW1sCliRoutinesPart09(),
		xaAirRtW1sCliRoutinesPart10(),
		xaAirRtW1sCliRoutinesPart11(),
	)
}

// Assembles the cli-routines Alien-S v2 routine bundle (eagerly expanded).
func xaAirRtW1sCliRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW1sCliRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Expose the OS CSPRNG to scripts without relying on a device path or a subprocess.
func xaAirRtW1sEntropyRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_sys_random_bytes",
			[]any{[]any{alSym("nv"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_val_to_raw_i64", alSym("nv")}}},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("n"), 256},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 256}}},
						[]any{alSym("off"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("off"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("got"),
									alSym("i64"),
									[]any{
										alSym("sys"),
										alSym("getrandom"),
										[]any{alSym("+"), alSym("buf"), alSym("off")},
										[]any{alSym("-"), alSym("n"), alSym("off")},
										0,
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("got"), -4}, []any{alSym("continue")}},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("got"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1s_io_err"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("got")}},
						},
					},
					[]any{alSym("ret"), []any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf"), alSym("n")}},
				},
			},
		},
	}
}

// Public export concatenating all Wave 1 System Alien-S v2 routine groups for AIR runtime assembly.
func xaAirRtW1sRoutines() any {
	return append(
		xaAirRtW1sHofRoutines(),
		xaAirRtW1sGcArenaRoutines(),
		xaAirRtW1sOsIoRoutines(),
		xaAirRtW1sEntropyRoutines(),
		xaAirRtW1sUnixRoutines(),
		xaAirRtW1sProcRoutines(),
		xaAirRtW1sLispIoRoutines(),
		xaAirRtW1sCliRoutines(),
		xaAirRtW1sNurseryRoutines(),
	)
}

// Lazy Wave 1 System routines keeping compacted HOF, GC arena, OS I/O, Unix, proc, and CLI bodies unexpanded until reachable.
func xaAirRtW1sRoutinesLazy() any {
	return append(
		xaAirRtW1nLazyList(xaAirRtW1sHofRaw(), alSym("w2p"), nil, nil),
		xaAirRtW1sGcArenaRoutinesLazy(),
		xaAirRtW1sOsIoRoutinesLazy(),
		xaAirRtW1sEntropyRoutines(),
		xaAirRtW1sUnixRoutinesLazy(),
		xaAirRtW1nLazyList(xaAirRtW1sProcRaw(), alSym("w2p"), nil, nil),
		xaAirRtW1sLispIoRoutines(),
		xaAirRtW1nLazyList(xaAirRtW1sCliRaw(), alSym("w2p"), nil, nil),
		xaAirRtW1sNurseryRoutines(),
	)
}

