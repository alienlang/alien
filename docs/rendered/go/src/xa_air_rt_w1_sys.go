// [Alien pure view (go) | 12 fns, 0 structs | 0 effectful]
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
	return alCons([]any{alSym("data"), "rt_d_w1s_pl_delim", "raw", xaAirRtW1sDelimBytesRev(255, nil)}, []any{
		[]any{alSym("data"), "rt_d_w1s_arena_depth", "string", "with-arena nesting depth exceeded"},
		[]any{alSym("data"), "rt_d_w1s_ap_pre", "string", "Arity mismatch: apply of "},
		[]any{
			alSym("data"),
			"rt_d_w1s_ap_post",
			"string",
			" with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
		},
		[]any{alSym("data"), "rt_d_w1s_io", "string", "File I/O error\n"},
		[]any{alSym("data"), "rt_d_w1s_sb_mmap", "string", "mmap-file not allowed in sandbox"},
		[]any{alSym("data"), "rt_d_w1s_mmf_notreg", "string", "mmap-file: not a regular file\n"},
		[]any{
			alSym("data"),
			"rt_d_w1s_rf_toolarge",
			"string",
			"read-file: input exceeds 67108864-byte limit",
		},
		[]any{alSym("data"), "rt_d_w1s_sb_mem", "string", "Sandbox memory limit exceeded"},
		[]any{alSym("data"), "rt_d_w1s_sexec_pre", "string", "sys-exec: cannot execute '"},
		[]any{alSym("data"), "rt_d_w1s_pspawn_pre", "string", "proc-spawn: cannot execute '"},
		[]any{alSym("data"), "rt_d_w1s_rl_toolarge", "string", "read-line exceeded 16 MiB limit\n"},
		[]any{alSym("data"), "rt_d_w1s_proc_handle", "string", "proc: invalid or closed handle\n"},
		[]any{alSym("data"), "rt_d_w1s_proc_full", "string", "proc-spawn: process table full\n"},
		[]any{
			alSym("data"),
			"rt_d_w1s_sexec_post",
			"string",
			"' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)",
		},
		[]any{alSym("data"), "rt_d_w1s_sexec_post2", "string", "'"},
		[]any{alSym("data"), "rt_d_w1s_usrbin", "string", "/usr/bin/"},
		[]any{alSym("data"), "rt_d_w1s_bin", "string", "/bin/"},
		[]any{alSym("data"), "rt_d_w1s_usrlocbin", "string", "/usr/local/bin/"},
		[]any{alSym("data"), "rt_d_w1s_quote", "string", "quote"},
		[]any{alSym("data"), "rt_d_w1s_qq", "string", "quasiquote"},
		[]any{alSym("data"), "rt_d_w1s_unq", "string", "unquote"},
		[]any{alSym("data"), "rt_d_w1s_unqs", "string", "unquote-splicing"},
		[]any{alSym("data"), "rt_d_w1s_dot", "string", "."},
		[]any{alSym("data"), "rt_d_w1s_veclit", "string", "__xa_vec_lit"},
		[]any{alSym("data"), "rt_d_w1s_pl_ubar", "string", "Unterminated |symbol|"},
		[]any{alSym("data"), "rt_d_w1s_pl_ustr", "string", "Unterminated string literal"},
		[]any{alSym("data"), "rt_d_w1s_pl_unexp", "string", "Unexpected ')'"},
		[]any{alSym("data"), "rt_d_w1s_pl_dang", "string", "Dangling quote before ')'"},
		[]any{alSym("data"), "rt_d_w1s_pl_uncl", "string", "Unclosed '(' or '#(' or dangling quote"},
		[]any{
			alSym("data"),
			"rt_d_w1s_pl_vdot",
			"string",
			"Dotted pair syntax not allowed inside vector literal",
		},
		[]any{
			alSym("data"),
			"rt_d_w1s_cli_args",
			"string",
			"invalid --args: expected exactly one proper list",
		},
		[]any{alSym("data"), "rt_d_w1s_fp_sp8", "string", "        "},
		[]any{alSym("data"), "rt_d_w1s_fp_nl", "string", "\n"},
		[]any{alSym("data"), "rt_d_w1s_fp_nl2", "string", "\n\n"},
		[]any{alSym("data"), "rt_d_w1s_fp_defun_p", "string", "defun "},
		[]any{alSym("data"), "rt_d_w1s_fp_let_p", "string", "let ("},
		[]any{alSym("data"), "rt_d_w1s_fp_if_p", "string", "if "},
		[]any{alSym("data"), "rt_d_w1s_fp_while_p", "string", "while "},
		[]any{alSym("data"), "rt_d_w1s_fp_empty_p", "string", "()"},
		[]any{alSym("data"), "rt_d_w1s_defun_k", "string", "defun"},
		[]any{alSym("data"), "rt_d_w1s_let_k", "string", "let"},
		[]any{alSym("data"), "rt_d_w1s_if_k", "string", "if"},
		[]any{alSym("data"), "rt_d_w1s_list_k", "string", "list"},
		[]any{alSym("data"), "rt_d_w1s_catch_k", "string", "catch-return"},
		[]any{alSym("data"), "rt_d_w1s_while_k", "string", "while"},
		[]any{alSym("data"), "rt_d_w1s_progn_k", "string", "progn"},
		[]any{alSym("data"), "rt_d_w1s_and_k", "string", "and"},
		[]any{alSym("data"), "rt_d_w1s_or_k", "string", "or"},
		[]any{alSym("data"), "rt_d_w1s_turn_h1", "string", "===TURN "},
		[]any{alSym("data"), "rt_d_w1s_turn_h2", "string", "===\n"},
		[]any{alSym("data"), "rt_d_w1s_turn_e1", "string", "\n===END_TURN "},
		[]any{alSym("data"), "rt_d_w1s_ok_pfx", "string", "OK "},
		[]any{alSym("data"), "rt_d_w1s_bad_call", "string", "Unknown exported function"},
		[]any{alSym("data"), "rt_d_w1s_dmn_pfx", "string", "xa-daemon-prefix"},
		[]any{alSym("data"), "rt_d_w1s_dmn_comp", "string", "xa-daemon-compile"},
		[]any{alSym("data"), "rt_d_w1s_vcf_err", "string", "error: "},
		[]any{alSym("data"), "rt_d_w1s_vcf_unk", "string", "unknown option '"},
		[]any{
			alSym("data"),
			"rt_d_w1s_vcf_unk2",
			"string",
			"'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n",
		},
		[]any{alSym("data"), "rt_d_w1s_vcf_miss", "string", "missing value for '"},
		[]any{alSym("data"), "rt_d_w1s_vcf_miss2", "string", "'\n"},
		[]any{alSym("data"), "rt_d_w1s_vcf_inv", "string", "invalid value '"},
		[]any{alSym("data"), "rt_d_w1s_vcf_inv2", "string", "' for '"},
		[]any{
			alSym("data"),
			"rt_d_w1s_vcf_invgc",
			"string",
			"': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w1s_vcf_invb",
			"string",
			"': expected a decimal integer from 0 to 4294967295\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w1s_vcf_invs",
			"string",
			"': expected a decimal integer from 0 to 1099511627776 (sizes below 65536 use the 65536-byte minimum)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w1s_vcf_invint",
			"string",
			"': expected an optional sign followed by decimal digits (e.g. -42)\n",
		},
		[]any{alSym("data"), "rt_d_w1s_fl_dd", "string", "--"},
		[]any{alSym("data"), "rt_d_w1s_fl_gcsz", "string", "--gc-size"},
		[]any{alSym("data"), "rt_d_w1s_fl_gcth", "string", "--gc-thresh"},
		[]any{alSym("data"), "rt_d_w1s_fl_s", "string", "-s"},
		[]any{alSym("data"), "rt_d_w1s_fl_bench", "string", "--bench"},
		[]any{alSym("data"), "rt_d_w1s_fl_intarg", "string", "--int-arg"},
		[]any{alSym("data"), "rt_d_w1s_fl_call", "string", "--call"},
		[]any{alSym("data"), "rt_d_w1s_fl_arg", "string", "--arg"},
		[]any{alSym("data"), "rt_d_w1s_fl_args", "string", "--args"},
		[]any{alSym("data"), "rt_d_w1s_fl_filearg", "string", "--file-arg"},
		[]any{alSym("data"), "rt_d_w1s_fl_filearg2", "string", "--file-arg2"},
		[]any{alSym("data"), "rt_d_w1s_fl_alnfile", "string", "--aln-file-arg"},
		[]any{alSym("data"), "rt_d_w1s_fl_alnman", "string", "--aln-manifest"},
		[]any{alSym("data"), "rt_d_w1s_fl_out", "string", "--out"},
		[]any{alSym("data"), "rt_d_w1s_fl_outelf", "string", "--out-elf"},
		[]any{alSym("data"), "rt_d_w1s_fl_outhex", "string", "--out-elf-hex"},
		[]any{alSym("data"), "rt_d_w1s_fl_jitaln", "string", "--jit-aln"},
		[]any{alSym("data"), "rt_d_w1s_fl_rinit", "string", "--repl-init"},
		[]any{alSym("data"), "rt_d_w1s_fl_rstep", "string", "--repl-step"},
		[]any{alSym("data"), "rt_d_w1s_fl_rreply", "string", "--repl-reply"},
		[]any{alSym("data"), "rt_d_w1s_fl_tsep", "string", "--turn-sep"},
		[]any{alSym("data"), "rt_d_w1s_fl_sfile", "string", "--script-file"},
		[]any{alSym("data"), "rt_d_w1s_fl_raw", "string", "--raw"},
		[]any{alSym("data"), "rt_d_w1s_fl_fmtp", "string", "--format-program"},
		[]any{alSym("data"), "rt_d_w1s_fl_gcst", "string", "--gc-stats"},
		[]any{alSym("data"), "rt_d_w1s_fl_prof", "string", "--profile"},
		[]any{alSym("data"), "rt_d_w1s_fl_profj", "string", "--profile-json"},
		[]any{alSym("data"), "rt_d_w1s_fl_sbw", "string", "--sandbox-worker"},
		[]any{alSym("data"), "rt_d_w1s_fl_compd", "string", "--compile-daemon"},
		[]any{alSym("data"), "rt_d_w1s_fl_notc", "string", "--no-typecheck"},
		[]any{alSym("data"), "rt_d_w1s_fl_strict", "string", "--strict-types"},
		[]any{alSym("data"), "rt_d_w1s_env_syncexit", "string", "ALIEN_SYNC_EXIT="},
		[]any{alSym("data"), "rt_d_w1s_env_noprefault", "string", "ALIEN_NO_PREFAULT="},
	})
}

// Returns Wave 1 System closure allocation, funcall/apply (with >1030-arg streaming fast paths),
// list helpers (c*r, member, assoc), and FBIP in-place reverse/vec-set routines.
func xaAirRtW1sHofRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_alloc_clo",
			[]any{
				[]any{alSym("fn_ptr"), alSym("i64")},
				[]any{alSym("arity"), alSym("i64")},
				[]any{alSym("nenv"), alSym("i64")},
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
					[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 40, []any{alSym("*"), alSym("nenv"), 8}}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 32},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("fn_ptr")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("arity")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, alSym("nenv")},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("argc"), 1},
				[]any{alSym("tailcall"), "rt_w1s_err_arity_val"},
			},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("argc"), 2},
				[]any{alSym("tailcall"), "rt_w1s_err_arity_val"},
			},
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
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cw"), alSym("i64"), []any{alSym("val->i64"), alSym("clo")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("cw"), 7}, 4},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_notfn"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("entry"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cw"), 4}},
								8,
							},
						},
					},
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
				[]any{alSym("npfx"), alSym("i64")},
				[]any{alSym("prefix"), alSym("i64")},
				[]any{alSym("tick_p"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
						alSym("let"),
						[]any{
							[]any{
								alSym("arity"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cw"), 4}},
									16,
								},
							},
						},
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
									[]any{alSym("i"), alSym("i64"), 0},
									[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("tail")}},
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
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 7},
									},
									[]any{
										alSym("set!"),
										alSym("cur"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 15},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("cur"), 7},
										[]any{alSym("=="), alSym("i"), alSym("arity")},
									},
									[]any{alSym("tailcall"), "rt_call_clo", alSym("clo"), alSym("arity"), alSym("buf_i")},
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
		[]any{
			alSym("routine"),
			"rt_w1s_apply_slow",
			[]any{
				[]any{alSym("clo"), alSym("val")},
				[]any{alSym("tail"), alSym("val")},
				[]any{alSym("npfx"), alSym("i64")},
				[]any{alSym("prefix"), alSym("i64")},
				[]any{alSym("tick_p"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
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
					alSym("if"),
					[]any{alSym("u>"), alSym("cnt"), 1030},
					[]any{
						alSym("set!"),
						alSym("kind"),
						[]any{alSym("call"), "rt_w1s_large_apply_kind", alSym("clo")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("not"), alSym("do_tick")},
						[]any{alSym("u<="), alSym("cnt"), 1030},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("val->i64"), alSym("cur")}}},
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
						alSym("if"),
						[]any{alSym("=="), alSym("cnt"), 1031},
						[]any{
							alSym("set!"),
							alSym("kind"),
							[]any{alSym("call"), "rt_w1s_large_apply_kind", alSym("clo")},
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
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_err_expects",
							[]any{alSym("data"), "rt_d_ef_aplist"},
							[]any{alSym("val->i64"), alSym("cur")},
						},
						[]any{alSym("ret"), []any{nil}},
					},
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
							alSym("let"),
							[]any{
								[]any{
									alSym("arity"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cw"), 4}},
										16,
									},
								},
							},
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
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("cnt"), 8}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("vec"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
						[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
						[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("cnt")},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 7},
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
						alSym("if"),
						[]any{alSym("=="), alSym("kind"), 1},
						[]any{alSym("tailcall"), "rt_variadic_add", alSym("vec"), alSym("cnt"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("kind"), 2},
						[]any{alSym("tailcall"), "rt_variadic_mul", alSym("vec"), alSym("cnt"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("kind"), 3},
						[]any{alSym("tailcall"), "rt_variadic_list", alSym("vec"), alSym("cnt"), 0},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("kind"), 4}, []any{alSym("ret"), alSym("vec")}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("kind"), 5},
						[]any{alSym("tailcall"), "rt_variadic_append", alSym("vec"), alSym("cnt"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("kind"), 6},
						[]any{alSym("tailcall"), "rt_variadic_string_append", alSym("vec"), alSym("cnt"), 0},
					},
					[]any{alSym("tailcall"), "rt_call_clo_vec", alSym("clo"), alSym("vec")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_apply_tp",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_b_apply", alSym("argc"), alSym("argv")},
		},
		[]any{
			alSym("routine"),
			"rt_b_caar",
			[]any{[]any{alSym("p"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
					[]any{alSym("tailcall"), "rt_b_car", alSym("p")},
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
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 1},
						[]any{alSym("tailcall"), "rt_b_car", alSym("inner")},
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
		},
		[]any{
			alSym("routine"),
			"rt_b_cadr",
			[]any{[]any{alSym("p"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
					[]any{alSym("tailcall"), "rt_b_cdr", alSym("p")},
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
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 1},
						[]any{alSym("tailcall"), "rt_b_car", alSym("inner")},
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
		},
		[]any{
			alSym("routine"),
			"rt_b_cdar",
			[]any{[]any{alSym("p"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
					[]any{alSym("tailcall"), "rt_b_car", alSym("p")},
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
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 1},
						[]any{alSym("tailcall"), "rt_b_cdr", alSym("inner")},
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
			"rt_b_cddr",
			[]any{[]any{alSym("p"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("p")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 1},
					[]any{alSym("tailcall"), "rt_b_cdr", alSym("p")},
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
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 1},
						[]any{alSym("tailcall"), "rt_b_cdr", alSym("inner")},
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
							alSym("if"),
							[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("x"), alSym("hd")}, 0},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("xw"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("xw"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("tg"), 3},
							[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 0}, []any{alSym("!="), alSym("tg"), 7}},
						},
					},
					[]any{alSym("tailcall"), "rt_w1s_member_slow", alSym("x"), alSym("lst")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("-"), alSym("cur"), 1}, 7}, 0},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("val->i64"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cur")}, 7},
								},
								alSym("xw"),
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), alSym("cur")}},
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
									alSym("if"),
									[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("key"), alSym("ek")}, 0},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("kw"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("kw"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("tg"), 3},
							[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 0}, []any{alSym("!="), alSym("tg"), 7}},
						},
					},
					[]any{alSym("tailcall"), "rt_w1s_assoc_slow", alSym("key"), alSym("alist")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("alist")}}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("-"), alSym("cur"), 1}, 7}, 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ew"),
									alSym("i64"),
									[]any{
										alSym("val->i64"),
										[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cur")}, 7},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("-"), alSym("ew"), 1}, 7}, 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("val->i64"),
											[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("ew")}, 7},
										},
										alSym("kw"),
									},
									[]any{alSym("ret"), []any{alSym("i64->val"), alSym("ew")}},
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
					[]any{alSym("call-void"), "rt_sandbox_tick"},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sb"), 2},
						[]any{alSym("call-void"), "rt_sandbox_tick"},
					},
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
						[]any{alSym("set!"), alSym("cur"), alSym("tl")},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_rev_copy",
			[]any{[]any{alSym("lst"), alSym("val")}, []any{alSym("acc_in"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_w1s_rev_copy_slow", alSym("lst"), alSym("acc_in")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}},
					[]any{alSym("acc"), alSym("i64"), []any{alSym("val->i64"), alSym("acc_in")}},
					[]any{alSym("wp"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("lim"), alSym("i64"), []any{alSym("hl-get")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("lim"), 24},
					[]any{alSym("tailcall"), "rt_w1s_rev_copy_slow", alSym("lst"), alSym("acc_in")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("slim"), alSym("i64"), []any{alSym("-"), alSym("lim"), 24}}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("wp"), alSym("slim")},
							[]any{
								alSym("progn"),
								[]any{alSym("hp-set"), alSym("wp")},
								[]any{
									alSym("tailcall"),
									"rt_w1s_rev_copy_slow",
									[]any{alSym("i64->val"), alSym("cur")},
									[]any{alSym("i64->val"), alSym("acc")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hd"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 7},
								},
								[]any{
									alSym("tl"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 15},
								},
								[]any{alSym("wpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("wp")}},
							},
							[]any{alSym("store"), alSym("i64"), alSym("wpp"), 0, 6152},
							[]any{alSym("store"), alSym("i64"), alSym("wpp"), 8, alSym("hd")},
							[]any{alSym("store"), alSym("i64"), alSym("wpp"), 16, alSym("acc")},
							[]any{alSym("set!"), alSym("acc"), []any{alSym("or"), alSym("wp"), 1}},
							[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 24}},
							[]any{alSym("set!"), alSym("cur"), alSym("tl")},
						},
					},
					[]any{alSym("hp-set"), alSym("wp")},
					[]any{alSym("ret"), []any{alSym("i64->val"), alSym("acc")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_reverse",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("c0"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("-"), alSym("c0"), 1}, 7}, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("tailcall"), "rt_b_reverse", alSym("lst")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("c1"),
							alSym("i64"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("c0")}, 15},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("c1"), 7}, []any{alSym("ret"), alSym("lst")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("u<="), alSym("ab"), alSym("ns")}, alSym("ns"), alSym("ab")},
							},
							[]any{alSym("lo1"), alSym("i64"), []any{alSym("+"), alSym("lo"), 1}},
							[]any{
								alSym("span"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u>="), alSym("lo"), alSym("ne")},
									0,
									[]any{alSym("-"), alSym("ne"), alSym("lo")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), []any{alSym("-"), alSym("c0"), alSym("lo1")}, alSym("span")},
							[]any{alSym("tailcall"), "rt_w1s_rev_copy", alSym("lst"), []any{nil}},
						},
						[]any{
							alSym("store"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), alSym("c0")},
							15,
							[]any{alSym("i64->ptr"), 7},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("d1"), alSym("i64"), []any{alSym("-"), alSym("c1"), alSym("lo1")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("d1"), 7}, 0},
								[]any{alSym("ret"), alSym("lst")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("d1"), alSym("span")},
								[]any{alSym("tailcall"), "rt_w1s_rev_copy", []any{alSym("i64->val"), alSym("c1")}, alSym("lst")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c2"),
										alSym("ptr"),
										[]any{alSym("load"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("c1")}, 15},
									},
								},
								[]any{
									alSym("store"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), alSym("c1")},
									15,
									[]any{alSym("i64->ptr"), alSym("c0")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("ptr->i64"), alSym("c2")}, 7},
									[]any{alSym("ret"), []any{alSym("i64->val"), alSym("c1")}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("cur"), alSym("ptr"), alSym("c2")},
										[]any{alSym("acc"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("c1")}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("=="), 1, 1},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("da"),
													alSym("i64"),
													[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, alSym("lo1")},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), []any{alSym("and"), alSym("da"), 7}, 0},
												[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("acc")}}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u>="), alSym("da"), alSym("span")},
												[]any{
													alSym("tailcall"),
													"rt_w1s_rev_copy",
													[]any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("cur")}},
													[]any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("acc")}},
												},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("ca"), alSym("ptr"), []any{alSym("load"), alSym("ptr"), alSym("cur"), 15}}},
												[]any{alSym("store"), alSym("ptr"), alSym("cur"), 15, alSym("acc")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("db"),
															alSym("i64"),
															[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("ca")}, alSym("lo1")},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), []any{alSym("and"), alSym("db"), 7}, 0},
														[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("cur")}}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("u>="), alSym("db"), alSym("span")},
														[]any{
															alSym("tailcall"),
															"rt_w1s_rev_copy",
															[]any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("ca")}},
															[]any{alSym("i64->val"), []any{alSym("ptr->i64"), alSym("cur")}},
														},
													},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("cb"), alSym("ptr"), []any{alSym("load"), alSym("ptr"), alSym("ca"), 15}}},
														[]any{alSym("store"), alSym("ptr"), alSym("ca"), 15, alSym("cur")},
														[]any{alSym("set!"), alSym("acc"), alSym("ca")},
														[]any{alSym("set!"), alSym("cur"), alSym("cb")},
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
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_b_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
					[]any{alSym("tailcall"), "rt_b_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("wv"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
								248,
							},
							104,
						},
						[]any{alSym("tailcall"), "rt_b_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("u>"), alSym("ab"), alSym("ns")}, alSym("ab"), alSym("ns")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>="), alSym("lo"), alSym("ne")},
								[]any{
									alSym("u>="),
									[]any{alSym("-"), alSym("obj"), alSym("lo")},
									[]any{alSym("-"), alSym("ne"), alSym("lo")},
								},
							},
							[]any{alSym("tailcall"), "rt_b_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("tailcall"), "rt_prim_oob_val"},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
								},
								[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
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
	}
}

// Returns Wave 1 System 2-generation copying GC, remembered-set write barrier, scoped arena
// enter/evacuate/exit, weak-future/shared-bin sweeping, const freezing, and startup/CLI routines.
func xaAirRtW1sGcArenaRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_err_arena_depth",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_arena_depth"}},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fatal_sb_mem",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 424}},
				0,
				1,
			},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_sb_mem"}},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_rem_try_grow",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cnt"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-count")}},
					[]any{alSym("cap"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-cap")}},
					[]any{alSym("buf"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-buf")}},
					[]any{
						alSym("ncap"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("cap"), 0},
							512,
							[]any{alSym("shl"), alSym("cap"), 1},
						},
					},
					[]any{alSym("nbytes"), alSym("i64"), []any{alSym("shl"), alSym("ncap"), 3}},
					[]any{
						alSym("m"),
						alSym("i64"),
						[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, 34, -1, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("!="), alSym("buf"), 0}, []any{alSym(">"), alSym("cnt"), 0}},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("m")},
						[]any{alSym("i64->ptr"), alSym("buf")},
						[]any{alSym("shl"), alSym("cnt"), 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("!="), alSym("buf"), 0}, []any{alSym(">"), alSym("cap"), 0}},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), []any{alSym("shl"), alSym("cap"), 3}},
				},
				[]any{alSym("tc-store"), alSym("remset-buf"), alSym("m")},
				[]any{alSym("tc-store"), alSym("remset-cap"), alSym("ncap")},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_rem_grow_and_push",
			[]any{[]any{alSym("slot_addr"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("call"), "rt_w1s_rem_try_grow"}, 0},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret")}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-count")}}},
				[]any{
					alSym("storex"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("tc-load"), alSym("remset-buf")}},
					alSym("cnt"),
					8,
					0,
					alSym("slot_addr"),
				},
				[]any{alSym("tc-store"), alSym("remset-count"), []any{alSym("+"), alSym("cnt"), 1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_rem_slot",
			[]any{[]any{alSym("slot_addr"), alSym("i64")}, []any{alSym("vw"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("slot_addr")},
				0,
				alSym("vw"),
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("vw"), 7}}},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), []any{alSym("-"), alSym("tg"), 1}, 6},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
						[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
						[]any{alSym("nsz"), alSym("i64"), []any{alSym("-"), alSym("ne"), alSym("ns")}},
						[]any{alSym("adepth"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("adepth"), 0},
							[]any{alSym("u<"), []any{alSym("-"), alSym("slot_addr"), alSym("ns")}, alSym("nsz")},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("vw"), alSym("tg")}}},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("adepth"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("a0_hp"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
											0,
										},
									},
									[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("u>="), alSym("obj"), alSym("a0_hp")},
										[]any{alSym("u<"), alSym("obj"), alSym("cur_hp")},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("abase"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("u<"), alSym("slot_addr"), alSym("abase")},
												[]any{alSym("u>="), alSym("slot_addr"), alSym("cur_hp")},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("top_ent"),
														alSym("i64"),
														[]any{
															alSym("+"),
															[]any{alSym("+"), alSym("tc"), 63424},
															[]any{alSym("shl"), []any{alSym("-"), alSym("adepth"), 1}, 5},
														},
													},
													[]any{
														alSym("fl"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("top_ent")}, 16},
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("top_ent")},
													16,
													[]any{alSym("or"), alSym("fl"), 1},
												},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), []any{alSym("-"), alSym("slot_addr"), alSym("ns")}, alSym("nsz")},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("cnt"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-count")}},
								[]any{alSym("cap"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-cap")}},
								[]any{alSym("buf"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-buf")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("buf"), 0},
									[]any{alSym(">="), alSym("cnt"), alSym("cap")},
								},
								[]any{alSym("tailcall"), "rt_w1s_rem_grow_and_push", alSym("slot_addr")},
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("buf")},
								alSym("cnt"),
								8,
								0,
								alSym("slot_addr"),
							},
							[]any{alSym("tc-store"), alSym("remset-count"), []any{alSym("+"), alSym("cnt"), 1}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_arena_enter",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("depth"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("depth"), 64},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_arena_depth"}, []any{alSym("ret")}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{
							alSym("ent"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), alSym("tc"), 63424}, []any{alSym("shl"), alSym("depth"), 5}},
						},
						[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{
							alSym("caller_fp"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("fp-get")}}, 0},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 0, alSym("cur_hp")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("ent")},
						8,
						[]any{
							alSym("or"),
							[]any{
								alSym("and"),
								[]any{
									alSym("+"),
									[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
									[]any{alSym("tc-load"), alSym("gc-major-cnt")},
								},
								4294967295,
							},
							[]any{alSym("shl"), []any{alSym("tc-load"), alSym("remset-count")}, 32},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("ent")},
						16,
						[]any{alSym("shl"), []any{alSym("tc-load"), alSym("catch-top")}, 1},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("ent")},
						24,
						alSym("caller_fp"),
					},
					[]any{alSym("tc-store"), alSym("arena-base"), alSym("cur_hp")},
					[]any{alSym("tc-store"), alSym("arena-depth"), []any{alSym("+"), alSym("depth"), 1}},
					[]any{alSym("ret")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_arena_unwind_to",
			[]any{[]any{alSym("fp"), alSym("i64")}, []any{alSym("cb"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("depth"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}},
					[]any{
						alSym("arr"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 63424},
					},
					[]any{alSym("new_abase"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("depth"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ent"),
								alSym("i64"),
								[]any{alSym("+"), alSym("arr"), []any{alSym("shl"), []any{alSym("-"), alSym("depth"), 1}, 5}},
							},
							[]any{
								alSym("efp"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 24},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("efp"), alSym("fp")},
							[]any{alSym("set!"), alSym("depth"), []any{alSym("-"), alSym("depth"), 1}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("efp"), alSym("fp")},
									[]any{alSym("!="), alSym("cb"), 0},
									[]any{
										alSym("u>="),
										[]any{
											alSym("shr"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 16},
											1,
										},
										alSym("cb"),
									},
								},
								[]any{alSym("set!"), alSym("depth"), []any{alSym("-"), alSym("depth"), 1}},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ent")},
										16,
										[]any{
											alSym("or"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 16},
											1,
										},
									},
									[]any{
										alSym("set!"),
										alSym("new_abase"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 0},
									},
									[]any{alSym("break")},
								},
							},
						},
					},
				},
				[]any{alSym("tc-store"), alSym("arena-depth"), alSym("depth")},
				[]any{alSym("tc-store"), alSym("arena-base"), alSym("new_abase")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_arena_unwind_to_depth",
			[]any{[]any{alSym("target_depth"), alSym("i64")}, []any{alSym("mark_dirty"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("depth"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("depth"), alSym("target_depth")},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{alSym("arr"), alSym("i64"), []any{alSym("+"), alSym("tc"), 63424}},
						[]any{alSym("dirty"), alSym("i64"), alSym("mark_dirty")},
						[]any{alSym("k"), alSym("i64"), alSym("target_depth")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("depth")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("fl"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("arr"), []any{alSym("shl"), alSym("k"), 5}}},
										16,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 3}, 0},
								[]any{alSym("set!"), alSym("dirty"), 1},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("tc-store"), alSym("arena-depth"), alSym("target_depth")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("target_depth"), 0},
						[]any{alSym("progn"), []any{alSym("tc-store"), alSym("arena-base"), 0}, []any{alSym("ret")}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ent"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("arr"),
									[]any{alSym("shl"), []any{alSym("-"), alSym("target_depth"), 1}, 5},
								},
							},
						},
						[]any{
							alSym("tc-store"),
							alSym("arena-base"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("dirty"), 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("ent")},
								16,
								[]any{
									alSym("or"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 16},
									1,
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_sync_arenas",
			[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("base_hp"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("depth"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("depth"), 0}, []any{alSym("ret")}},
				[]any{alSym("tc-store"), alSym("arena-base"), alSym("base_hp")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ent"), alSym("i64"), []any{alSym("+"), alSym("tc"), 63424}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("depth")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 0, alSym("base_hp")},
						[]any{alSym("set!"), alSym("ent"), []any{alSym("+"), alSym("ent"), 32}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_rlim_inf",
			[]any{[]any{alSym("res"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("rl"), alSym("ptr"), []any{alSym("alloca"), 16}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("sys"),
							alSym("prlimit64"),
							0,
							alSym("res"),
							0,
							[]any{alSym("ptr->i64"), alSym("rl")},
						},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("rl"), 0}, -1},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_thp_hint",
			[]any{
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("sz"), alSym("i64")},
				[]any{alSym("skip"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("linux-kernel"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tcb"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>"), alSym("sz"), alSym("skip")},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcb"), 122888}},
										0,
									},
									0,
								},
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcb"), 123000}},
										0,
									},
									0,
								},
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_opt_sbworker"}},
										0,
									},
									0,
								},
							},
							[]any{
								alSym("sys-void"),
								alSym("madvise"),
								[]any{alSym("+"), alSym("base"), alSym("skip")},
								[]any{alSym("-"), alSym("sz"), alSym("skip")},
								14,
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_thp_hint_heap",
			[]any{[]any{alSym("base"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_w1s_thp_hint",
				alSym("base"),
				alSym("sz"),
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u>="), alSym("sz"), 16777216},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 0},
					},
					0,
					2097152,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_map_nursery",
			[]any{[]any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym(">"), alSym("sz"), 0},
					[]any{alSym("u<="), alSym("sz"), 1073741824},
					[]any{
						alSym("=="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_opt_sbworker"}},
							0,
						},
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("call"), "rt_w1s_rlim_inf", 9}, 0},
						[]any{alSym("!="), []any{alSym("call"), "rt_w1s_rlim_inf", 2}, 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("rsz"), alSym("i64"), []any{alSym("shl"), alSym("sz"), 2}},
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("rsz"), 3, 16418, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("m"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("m"), alSym("rsz"), 2097152},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
									0,
									alSym("m"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_end"}},
									0,
									[]any{alSym("+"), alSym("m"), alSym("rsz")},
								},
								[]any{alSym("ret"), alSym("m")},
							},
						},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("sys"), alSym("mmap"), 0, alSym("sz"), 3, 34, -1, 0}},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_init_heap",
			[]any{[]any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 8}}},
				[]any{alSym("store"), alSym("i64"), alSym("sbuf"), 0, -7046029254386353131},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("got"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("getrandom"), []any{alSym("ptr->i64"), alSym("sbuf")}, 8, 0},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
						0,
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("got"), 8},
							[]any{alSym("load"), alSym("i64"), alSym("sbuf"), 0},
							-7046029254386353131,
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tab"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 131072, 3, 34, -1, 0}}},
				[]any{alSym("if"), []any{alSym("<="), alSym("tab"), 0}, []any{alSym("ret"), alSym("tab")}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
					0,
					alSym("tab"),
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("nb"), alSym("i64"), []any{alSym("call"), "rt_w1s_map_nursery", alSym("sz")}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nb"), 0},
						[]any{alSym("call-void"), "rt_w1s_prefault_init", alSym("nb"), alSym("sz")},
					},
					[]any{alSym("ret"), alSym("nb")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_grow",
			[]any{[]any{alSym("need"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("step"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}},
					[]any{
						alSym("rb"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
							0,
						},
					},
					[]any{
						alSym("re"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_end"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("rb"), 0},
						[]any{alSym("!="), alSym("ns"), alSym("rb")},
						[]any{alSym("!="), []any{alSym("hl-get")}, alSym("ne")},
						[]any{alSym("<="), alSym("step"), 0},
						[]any{alSym("u<="), alSym("need"), alSym("ne")},
						[]any{alSym("u>"), alSym("need"), alSym("re")},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("nne"), alSym("i64"), []any{alSym("+"), alSym("ne"), alSym("step")}}},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("nne"), alSym("need")},
						[]any{alSym("set!"), alSym("nne"), []any{alSym("+"), alSym("nne"), alSym("step")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("nne"), alSym("re")},
						[]any{alSym("set!"), alSym("nne"), alSym("re")},
					},
					[]any{alSym("tc-store"), alSym("nursery-end"), alSym("nne")},
					[]any{alSym("hl-set"), alSym("nne")},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_nursery_soft_end",
			[]any{[]any{alSym("ns"), alSym("i64")}, []any{alSym("ne"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rb"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("rb"), 0},
						[]any{alSym("!="), alSym("ns"), alSym("rb")},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("ret"), alSym("ne")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("se"),
							alSym("i64"),
							[]any{alSym("+"), alSym("ns"), []any{alSym("tc-load"), alSym("nursery-size")}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("if"), []any{alSym("u<"), alSym("se"), alSym("ne")}, alSym("se"), alSym("ne")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_nursery_shrink",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{
						alSym("se"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1s_nursery_soft_end", alSym("ns"), alSym("ne")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u<"), alSym("se"), alSym("ne")},
						[]any{alSym("u<="), []any{alSym("hp-get")}, alSym("se")},
						[]any{alSym("=="), []any{alSym("hl-get")}, alSym("ne")},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("tc-store"), alSym("nursery-end"), alSym("se")},
						[]any{alSym("hl-set"), alSym("se")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_nursery_unmap",
			[]any{[]any{alSym("ns"), alSym("i64")}, []any{alSym("ne"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("rbp_a"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
					},
					[]any{
						alSym("rep_a"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_end"}},
					},
					[]any{alSym("rb"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("rbp_a"), 0}},
					[]any{alSym("re"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("rep_a"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("rb"), 0},
						[]any{alSym("=="), alSym("ns"), alSym("rb")},
						[]any{alSym("u>"), alSym("re"), alSym("rb")},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("store-rel"), alSym("i64"), alSym("rbp_a"), 0, 0},
						[]any{alSym("store-rel"), alSym("i64"), alSym("rep_a"), 0, 0},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("rb"),
							[]any{alSym("-"), alSym("re"), alSym("rb")},
						},
					},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("ns"),
						[]any{alSym("-"), alSym("ne"), alSym("ns")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_do_reset",
			[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("saved_hp"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
						0,
					},
					0,
				},
				[]any{
					alSym("call-void"),
					"rt_w1s_fut_weak_sweep",
					alSym("tc"),
					alSym("saved_hp"),
					[]any{alSym("hp-get")},
					0,
					0,
					0,
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("mode"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("mode"), 2},
					[]any{
						alSym("progn"),
						[]any{alSym("hp-set"), alSym("saved_hp")},
						[]any{alSym("call-void"), "rt_w1s_nursery_shrink"},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
						[]any{
							alSym("sbhp"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("cur_hp"), alSym("sbhp")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("recl"), alSym("i64"), []any{alSym("-"), alSym("cur_hp"), alSym("sbhp")}},
								[]any{
									alSym("mlft"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("recl"), alSym("mlft")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
										0,
										0,
									},
									[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
									[]any{alSym("ret")},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
								0,
								[]any{alSym("-"), alSym("mlft"), alSym("recl")},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
						0,
						alSym("saved_hp"),
					},
					[]any{alSym("hp-set"), alSym("saved_hp")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("sb_hl"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
									0,
								},
							},
							[]any{
								alSym("mlft2"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
									0,
								},
							},
							[]any{
								alSym("avail"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u>="), alSym("sb_hl"), alSym("saved_hp")},
									[]any{alSym("-"), alSym("sb_hl"), alSym("saved_hp")},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("mlft2"), alSym("avail")},
							[]any{alSym("hl-set"), []any{alSym("+"), alSym("saved_hp"), alSym("mlft2")}},
							[]any{alSym("hl-set"), alSym("sb_hl")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_old_try_init",
			[]any{[]any{alSym("isz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("m"),
						alSym("i64"),
						[]any{alSym("sys"), alSym("mmap"), 0, alSym("isz"), 3, 34, -1, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("m"), alSym("isz"), 2097152},
				[]any{alSym("tc-store"), alSym("old-start"), alSym("m")},
				[]any{alSym("tc-store"), alSym("old-bump"), alSym("m")},
				[]any{alSym("tc-store"), alSym("old-end"), []any{alSym("+"), alSym("m"), alSym("isz")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("semi-size")}, 0},
					[]any{alSym("tc-store"), alSym("semi-size"), alSym("isz")},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_old_alloc",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("nbytes"), 536870912},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("nbytes"), 0},
							8,
							[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 7}, -8},
						},
					},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("os"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("alt_s"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
							[]any{alSym("alt_e"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("alt_s"), 1}, 0},
							[]any{alSym("call-void"), "rt_w1s_ring_leave", 0, 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("alt_s"), 0},
									[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("alt_s"),
										[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
									},
									[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
									[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("nsz"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}},
								[]any{
									alSym("base_sz"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("u>"), alSym("nsz"), 1048576}, alSym("nsz"), 1048576},
								},
								[]any{
									alSym("need_sz"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("sz"), 4095}, -4096},
								},
								[]any{
									alSym("isz"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("base_sz"), alSym("need_sz")},
										alSym("need_sz"),
										alSym("base_sz"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("call"), "rt_w1s_old_try_init", alSym("isz")}, 0},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ob"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
						[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), []any{alSym("+"), alSym("ob"), alSym("sz")}, alSym("oe")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
										0,
									},
									2,
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
										[]any{
											alSym("sbhp"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>"), alSym("cur_hp"), alSym("sbhp")},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("used"), alSym("i64"), []any{alSym("-"), alSym("cur_hp"), alSym("sbhp")}},
												[]any{
													alSym("mlft"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
														0,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u>"), alSym("used"), alSym("mlft")},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
														0,
														0,
													},
													[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
													[]any{alSym("ret"), 0},
												},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
												0,
												[]any{alSym("-"), alSym("mlft"), alSym("used")},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
												0,
												alSym("cur_hp"),
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("orig_hl"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("orig_hl"), 0},
											[]any{alSym("hl-set"), alSym("orig_hl")},
										},
									},
								},
							},
							[]any{alSym("tc-store"), alSym("is-major"), alSym("sz")},
							[]any{alSym("call-void"), "rt_gc_entry"},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
										0,
									},
									2,
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("nhp"), alSym("i64"), []any{alSym("hp-get")}},
										[]any{alSym("nhl"), alSym("i64"), []any{alSym("hl-get")}},
										[]any{
											alSym("mlft2"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
												0,
											},
										},
										[]any{
											alSym("avail2"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("u>="), alSym("nhl"), alSym("nhp")},
												[]any{alSym("-"), alSym("nhl"), alSym("nhp")},
												0,
											},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
										0,
										alSym("nhl"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
										0,
										alSym("nhp"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
										0,
										alSym("nhp"),
									},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("mlft2"), alSym("avail2")},
										[]any{alSym("hl-set"), []any{alSym("+"), alSym("nhp"), alSym("mlft2")}},
									},
								},
							},
							[]any{alSym("set!"), alSym("ob"), []any{alSym("tc-load"), alSym("old-bump")}},
							[]any{alSym("set!"), alSym("oe"), []any{alSym("tc-load"), alSym("old-end")}},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("ob"), alSym("sz")}, alSym("oe")},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
							},
						},
					},
					[]any{alSym("tc-store"), alSym("old-bump"), []any{alSym("+"), alSym("ob"), alSym("sz")}},
					[]any{
						alSym("tc-store"),
						alSym("gc-bytes-alloc"),
						[]any{alSym("+"), []any{alSym("tc-load"), alSym("gc-bytes-alloc")}, alSym("sz")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("tc-load"), alSym("old-alt-start")}, 1}, 0},
						[]any{
							alSym("memset"),
							[]any{alSym("i64->ptr"), alSym("ob")},
							[]any{alSym("trunc"), alSym("i8"), 0},
							alSym("sz"),
						},
					},
					[]any{alSym("ret"), alSym("ob")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_evac_copy",
			[]any{
				[]any{alSym("v"), alSym("i64")},
				[]any{alSym("a_s"), alSym("i64")},
				[]any{alSym("a_e"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("v"), 7}}},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), []any{alSym("-"), alSym("tg"), 1}, 6},
					[]any{alSym("ret"), alSym("v")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("v"), alSym("tg")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("u>="),
							[]any{alSym("-"), alSym("obj"), alSym("a_s")},
							[]any{alSym("-"), alSym("a_e"), alSym("a_s")},
						},
						[]any{alSym("ret"), alSym("v")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
							[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
							[]any{alSym("ret"), []any{alSym("or"), []any{alSym("-"), alSym("hdr"), 1}, alSym("tg")}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
								[]any{alSym("dst"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
							},
							[]any{alSym("tc-store"), alSym("old-bump"), []any{alSym("+"), alSym("dst"), alSym("totb")}},
							[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("hdr")},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("totb"), 24},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										8,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										16,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("totb"), 16},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										8,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("totb"), 32},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												8,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												16,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												24,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 24},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("totb"), 40},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													8,
													[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													16,
													[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													24,
													[]any{alSym("load"), alSym("i64"), alSym("op"), 24},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													32,
													[]any{alSym("load"), alSym("i64"), alSym("op"), 32},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("totb"), 48},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														8,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														16,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														24,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 24},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														32,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 32},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														40,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("obj"), 8}},
														[]any{alSym("wp"), alSym("i64"), []any{alSym("+"), alSym("dst"), 8}},
														[]any{alSym("end_p"), alSym("i64"), []any{alSym("+"), alSym("dst"), alSym("totb")}},
													},
													[]any{
														alSym("while"),
														[]any{alSym("u<="), []any{alSym("+"), alSym("wp"), 16}, alSym("end_p")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("wp")},
															0,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("wp")},
															8,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
														},
														[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 16}},
														[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 16}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("u<"), alSym("wp"), alSym("end_p")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("wp")},
															0,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
														},
													},
												},
											},
										},
									},
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 0, []any{alSym("or"), alSym("dst"), 1}},
							[]any{alSym("ret"), []any{alSym("or"), alSym("dst"), alSym("tg")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_evac_val",
			[]any{
				[]any{alSym("v_i"), alSym("i64")},
				[]any{alSym("a_s"), alSym("i64")},
				[]any{alSym("a_e"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("ob0"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
					[]any{
						alSym("root_i"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1s_arena_evac_copy", alSym("v_i"), alSym("a_s"), alSym("a_e")},
					},
					[]any{alSym("asz"), alSym("i64"), []any{alSym("-"), alSym("a_e"), alSym("a_s")}},
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ns"), 0},
								[]any{alSym("u>"), alSym("ne"), alSym("ns")},
							},
							[]any{alSym("-"), alSym("ne"), alSym("ns")},
							0,
						},
					},
					[]any{alSym("scan"), alSym("i64"), alSym("ob0")},
					[]any{alSym("to_p"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("scan"), alSym("to_p")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 0},
							},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
							[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
							[]any{alSym("sb"), alSym("i64"), 0},
							[]any{alSym("se"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 8},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 8}},
								[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 24}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 232},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
									[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 104},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("n"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 8},
											},
										},
										[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
										[]any{
											alSym("set!"),
											alSym("se"),
											[]any{alSym("+"), []any{alSym("+"), alSym("scan"), 16}, []any{alSym("shl"), alSym("n"), 3}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 16},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
											[]any{alSym("continue")},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 168},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
												[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 24}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 32},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 32}},
													[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), alSym("sub"), 24},
														[]any{alSym("=="), alSym("sub"), 40},
														[]any{alSym("=="), alSym("sub"), 120},
														[]any{alSym("=="), alSym("sub"), 152},
														[]any{alSym("=="), alSym("sub"), 176},
														[]any{alSym("=="), alSym("sub"), 200},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 8}},
														[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 16}},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
														[]any{alSym("continue")},
													},
												},
											},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("sb"), alSym("se")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ov"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 0},
									},
									[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov"), 7}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("ov"), alSym("tg")}}},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("a_s")}, alSym("asz")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("chdr"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("sb")},
														0,
														[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_p")}, 0, alSym("chdr")},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("ctot"), 24},
																[]any{
																	alSym("progn"),
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("to_p")},
																		8,
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("to_p")},
																		16,
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("ctot"), 16},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("to_p")},
																		8,
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 32},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("to_p")},
																				8,
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("to_p")},
																				16,
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("to_p")},
																				24,
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 24},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("ctot"), 40},
																			[]any{
																				alSym("progn"),
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					[]any{alSym("i64->ptr"), alSym("to_p")},
																					8,
																					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
																				},
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					[]any{alSym("i64->ptr"), alSym("to_p")},
																					16,
																					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
																				},
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					[]any{alSym("i64->ptr"), alSym("to_p")},
																					24,
																					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 24},
																				},
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					[]any{alSym("i64->ptr"), alSym("to_p")},
																					32,
																					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 32},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("=="), alSym("ctot"), 48},
																				[]any{
																					alSym("progn"),
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						[]any{alSym("i64->ptr"), alSym("to_p")},
																						8,
																						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
																					},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						[]any{alSym("i64->ptr"), alSym("to_p")},
																						16,
																						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
																					},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						[]any{alSym("i64->ptr"), alSym("to_p")},
																						24,
																						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 24},
																					},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						[]any{alSym("i64->ptr"), alSym("to_p")},
																						32,
																						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 32},
																					},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						[]any{alSym("i64->ptr"), alSym("to_p")},
																						40,
																						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 40},
																					},
																				},
																				[]any{
																					alSym("let"),
																					[]any{[]any{alSym("off"), alSym("i64"), 8}},
																					[]any{
																						alSym("while"),
																						[]any{alSym("u<"), alSym("off"), alSym("ctot")},
																						[]any{
																							alSym("store"),
																							alSym("i64"),
																							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("to_p"), alSym("off")}},
																							0,
																							[]any{
																								alSym("load"),
																								alSym("i64"),
																								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), alSym("off")}},
																								0,
																							},
																						},
																						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
																					},
																				},
																			},
																		},
																	},
																},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("obj")},
																0,
																[]any{alSym("or"), alSym("to_p"), 1},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("sb")},
																0,
																[]any{alSym("or"), alSym("to_p"), alSym("tg")},
															},
															[]any{alSym("set!"), alSym("to_p"), []any{alSym("+"), alSym("to_p"), alSym("ctot")}},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("=="), []any{alSym("tc-load"), alSym("remset-buf")}, 0},
															[]any{
																alSym(">="),
																[]any{alSym("tc-load"), alSym("remset-count")},
																[]any{alSym("tc-load"), alSym("remset-cap")},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), []any{alSym("call"), "rt_w1s_rem_try_grow"}, 0},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("call-void"),
																	"rt_w1s_arena_evac_abort",
																	alSym("v_i"),
																	alSym("ob0"),
																	alSym("to_p"),
																	alSym("a_s"),
																	alSym("asz"),
																},
																[]any{alSym("ret"), alSym("root_i")},
															},
														},
													},
													[]any{alSym("call-void"), "rt_rem_slot", alSym("sb"), alSym("ov")},
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("sb"), 8}},
						},
					},
				},
				[]any{alSym("tc-store"), alSym("old-bump"), alSym("to_p")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("evac_bytes"), alSym("i64"), []any{alSym("-"), alSym("to_p"), alSym("ob0")}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
								[]any{
									alSym("sbhp"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
										0,
									},
								},
								[]any{
									alSym("used"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("u>"), alSym("cur_hp"), alSym("sbhp")},
										[]any{alSym("-"), alSym("cur_hp"), alSym("sbhp")},
										0,
									},
								},
								[]any{
									alSym("charge"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("u>"), alSym("evac_bytes"), alSym("used")},
										alSym("evac_bytes"),
										alSym("used"),
									},
								},
								[]any{
									alSym("mlft"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("charge"), alSym("mlft")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
										0,
										0,
									},
									[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
									[]any{alSym("ret"), alSym("root_i")},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
								0,
								[]any{alSym("-"), alSym("mlft"), alSym("charge")},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
								0,
								alSym("cur_hp"),
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w1s_arena_do_reset", alSym("tc"), alSym("a_s")},
				[]any{alSym("ret"), alSym("root_i")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_evac_slots",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("hdr"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 8},
					[]any{alSym("ret"), []any{alSym("+"), alSym("p"), 8}, []any{alSym("+"), alSym("p"), 24}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 232}, []any{alSym("=="), alSym("sub"), 32}},
					[]any{
						alSym("ret"),
						[]any{alSym("+"), alSym("p"), []any{alSym("if"), []any{alSym("=="), alSym("sub"), 32}, 32, 16}},
						[]any{alSym("+"), alSym("p"), []any{alSym("shr"), alSym("hdr"), 8}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 104},
					[]any{
						alSym("ret"),
						[]any{alSym("+"), alSym("p"), 16},
						[]any{
							alSym("+"),
							[]any{alSym("+"), alSym("p"), 16},
							[]any{
								alSym("shl"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8},
								3,
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 168},
					[]any{alSym("ret"), []any{alSym("+"), alSym("p"), 16}, []any{alSym("+"), alSym("p"), 24}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("sub"), 24},
						[]any{alSym("=="), alSym("sub"), 40},
						[]any{alSym("=="), alSym("sub"), 120},
						[]any{alSym("=="), alSym("sub"), 152},
						[]any{alSym("=="), alSym("sub"), 176},
						[]any{alSym("=="), alSym("sub"), 200},
					},
					[]any{alSym("ret"), []any{alSym("+"), alSym("p"), 8}, []any{alSym("+"), alSym("p"), 16}},
				},
				[]any{alSym("ret"), alSym("p"), alSym("p")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_evac_unfwd",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("a_s"), alSym("i64")},
				[]any{alSym("asz"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), []any{alSym("-"), alSym("tg"), 1}, 6},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), alSym("tg")}}},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), []any{alSym("-"), alSym("obj"), alSym("a_s")}, alSym("asz")},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("h"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("h"), 1}, 0},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("obj")},
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("h"), 1}},
								0,
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("h"), 1}},
							0,
							alSym("obj"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_evac_abort",
			[]any{
				[]any{alSym("v_i"), alSym("i64")},
				[]any{alSym("ob0"), alSym("i64")},
				[]any{alSym("to_p"), alSym("i64")},
				[]any{alSym("a_s"), alSym("i64")},
				[]any{alSym("asz"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_w1s_evac_unfwd", alSym("v_i"), alSym("a_s"), alSym("asz")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("scan"), alSym("i64"), alSym("ob0")}},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("scan"), alSym("to_p")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("o"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), []any{alSym("-"), alSym("o"), alSym("a_s")}, alSym("asz")},
							[]any{alSym("break")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("hdr"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("o")}, 0},
								},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("se"), alSym("i64")}},
								[]any{alSym("call"), "rt_w1s_evac_slots", alSym("o"), alSym("hdr")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("sp"), alSym("i64"), alSym("sb")}},
									[]any{
										alSym("while"),
										[]any{alSym("u<"), alSym("sp"), alSym("se")},
										[]any{
											alSym("call-void"),
											"rt_w1s_evac_unfwd",
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
											alSym("a_s"),
											alSym("asz"),
										},
										[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 8}},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("scan"),
								[]any{alSym("+"), alSym("scan"), []any{alSym("shr"), alSym("hdr"), 8}},
							},
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cnt"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-count")}},
					[]any{alSym("rbuf"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-buf")}},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("cnt"), 0},
						[]any{
							alSym("u<"),
							[]any{
								alSym("-"),
								[]any{
									alSym("loadx"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("rbuf")},
									[]any{alSym("-"), alSym("cnt"), 1},
									8,
									0,
								},
								alSym("ob0"),
							},
							[]any{alSym("-"), alSym("to_p"), alSym("ob0")},
						},
					},
					[]any{alSym("set!"), alSym("cnt"), []any{alSym("-"), alSym("cnt"), 1}},
				},
				[]any{alSym("tc-store"), alSym("remset-count"), alSym("cnt")},
			},
			[]any{alSym("tc-store"), alSym("old-bump"), alSym("ob0")},
			[]any{alSym("tailcall"), "rt_gc_oom"},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_remset_ptr_obj_p",
			[]any{[]any{alSym("from"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("rcnt"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-count")}},
					[]any{alSym("rbuf"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-buf")}},
					[]any{alSym("ri"), alSym("i64"), alSym("from")},
					[]any{alSym("wi"), alSym("i64"), alSym("from")},
					[]any{alSym("found"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("rbuf"), 0},
						[]any{alSym(">="), alSym("from"), alSym("rcnt")},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("ri"), alSym("rcnt")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("e"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rbuf")}, alSym("ri"), 8, 0},
							},
							[]any{alSym("keep"), alSym("i64"), 1},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("e"), 1}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("hdr"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("e"), 1}},
											0,
										},
									},
									[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 1}, 0},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("sub"), 8},
											[]any{alSym("=="), alSym("sub"), 24},
											[]any{alSym("=="), alSym("sub"), 32},
											[]any{alSym("=="), alSym("sub"), 40},
											[]any{alSym("=="), alSym("sub"), 104},
											[]any{alSym("=="), alSym("sub"), 120},
											[]any{alSym("=="), alSym("sub"), 152},
											[]any{alSym("=="), alSym("sub"), 168},
											[]any{alSym("=="), alSym("sub"), 176},
											[]any{alSym("=="), alSym("sub"), 200},
											[]any{alSym("=="), alSym("sub"), 232},
										},
										[]any{alSym("set!"), alSym("found"), 1},
										[]any{alSym("set!"), alSym("keep"), 0},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("keep"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("rbuf")},
									alSym("wi"),
									8,
									0,
									alSym("e"),
								},
								[]any{alSym("set!"), alSym("wi"), []any{alSym("+"), alSym("wi"), 1}},
							},
						},
					},
					[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
				},
				[]any{alSym("tc-store"), alSym("remset-count"), alSym("wi")},
				[]any{alSym("ret"), alSym("found")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_arena_exit_mv",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("depth"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("depth"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{alSym("new_depth"), alSym("i64"), []any{alSym("-"), alSym("depth"), 1}},
						[]any{alSym("arr"), alSym("i64"), []any{alSym("+"), alSym("tc"), 63424}},
						[]any{
							alSym("new_abase"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("new_depth"), 0},
								0,
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{
											alSym("+"),
											alSym("arr"),
											[]any{alSym("shl"), []any{alSym("-"), alSym("new_depth"), 1}, 5},
										},
									},
									0,
								},
							},
						},
					},
					[]any{alSym("tc-store"), alSym("arena-depth"), alSym("new_depth")},
					[]any{alSym("tc-store"), alSym("arena-base"), alSym("new_abase")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("new_depth"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("outer"),
									alSym("i64"),
									[]any{
										alSym("+"),
										alSym("arr"),
										[]any{alSym("shl"), []any{alSym("-"), alSym("new_depth"), 1}, 5},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("outer")},
								16,
								[]any{
									alSym("or"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("outer")}, 16},
									1,
								},
							},
							[]any{alSym("ret")},
						},
						[]any{alSym("tailcall"), "rt_w1s_nursery_shrink"},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_reset_ret",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("saved_hp"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_arena_do_reset", alSym("tc"), alSym("saved_hp")},
			[]any{alSym("ret"), alSym("v")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_exit_evac",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("saved_hp"), alSym("i64")},
				[]any{alSym("cur_hp"), alSym("i64")},
				[]any{alSym("new_depth"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("arr"), alSym("i64"), []any{alSym("+"), alSym("tc"), 63424}},
					[]any{alSym("max_need"), alSym("i64"), []any{alSym("-"), alSym("cur_hp"), alSym("saved_hp")}},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("os"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("alt_s"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
							[]any{alSym("alt_e"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("alt_s"), 1}, 0},
							[]any{alSym("call-void"), "rt_w1s_ring_leave", 0, 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("alt_s"), 0},
									[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("alt_s"),
										[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
									},
									[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
									[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("nsz"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}},
								[]any{
									alSym("base_sz"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("u>"), alSym("nsz"), 1048576}, alSym("nsz"), 1048576},
								},
								[]any{
									alSym("need_sz"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("max_need"), 4095}, -4096},
								},
								[]any{
									alSym("isz"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("base_sz"), alSym("need_sz")},
										alSym("need_sz"),
										alSym("base_sz"),
									},
								},
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("mmap"), 0, alSym("isz"), 3, 34, -1, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), alSym("v")}},
							},
							[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("m"), alSym("isz"), 2097152},
							[]any{alSym("tc-store"), alSym("old-start"), alSym("m")},
							[]any{alSym("tc-store"), alSym("old-bump"), alSym("m")},
							[]any{alSym("tc-store"), alSym("old-end"), []any{alSym("+"), alSym("m"), alSym("isz")}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("semi-size")}, 0},
								[]any{alSym("tc-store"), alSym("semi-size"), alSym("isz")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("u>"),
						[]any{alSym("+"), []any{alSym("tc-load"), alSym("old-bump")}, alSym("max_need")},
						[]any{alSym("tc-load"), alSym("old-end")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("kept"), alSym("val"), alSym("v")}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("sbhp"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("cur_hp"), alSym("sbhp")},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("recl"), alSym("i64"), []any{alSym("-"), alSym("cur_hp"), alSym("sbhp")}},
											[]any{
												alSym("mlft"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("u>"), alSym("recl"), alSym("mlft")},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
													0,
													0,
												},
												[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
												[]any{alSym("ret"), alSym("kept")},
											},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
											0,
											[]any{alSym("-"), alSym("mlft"), alSym("recl")},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
											0,
											alSym("cur_hp"),
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("orig_hl"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("orig_hl"), 0},
										[]any{alSym("hl-set"), alSym("orig_hl")},
									},
								},
							},
						},
						[]any{alSym("tc-store"), alSym("is-major"), 1},
						[]any{alSym("call-void"), "rt_gc_entry"},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("nhp"), alSym("i64"), []any{alSym("hp-get")}},
									[]any{alSym("nhl"), alSym("i64"), []any{alSym("hl-get")}},
									[]any{
										alSym("mlft2"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
											0,
										},
									},
									[]any{
										alSym("avail2"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("u>="), alSym("nhl"), alSym("nhp")},
											[]any{alSym("-"), alSym("nhl"), alSym("nhp")},
											0,
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
									0,
									alSym("nhl"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
									0,
									alSym("nhp"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
									0,
									alSym("nhp"),
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("mlft2"), alSym("avail2")},
									[]any{alSym("hl-set"), []any{alSym("+"), alSym("nhp"), alSym("mlft2")}},
								},
							},
						},
						[]any{alSym("ret"), alSym("kept")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("evac_v"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1s_arena_evac_val",
								[]any{alSym("val->i64"), alSym("v")},
								alSym("saved_hp"),
								alSym("cur_hp"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("new_depth"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("outer"),
									alSym("i64"),
									[]any{
										alSym("+"),
										alSym("arr"),
										[]any{alSym("shl"), []any{alSym("-"), alSym("new_depth"), 1}, 5},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("outer")},
								16,
								[]any{
									alSym("or"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("outer")}, 16},
									1,
								},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), alSym("evac_v")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_exit_remchk",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("depth"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("new_depth"), alSym("i64"), []any{alSym("-"), alSym("depth"), 1}},
					[]any{alSym("arr"), alSym("i64"), []any{alSym("+"), alSym("tc"), 63424}},
					[]any{
						alSym("ent"),
						alSym("i64"),
						[]any{alSym("+"), alSym("arr"), []any{alSym("shl"), alSym("new_depth"), 5}},
					},
					[]any{
						alSym("saved_hp"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 0},
					},
					[]any{
						alSym("saved_ep"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 8},
					},
					[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_w1s_remset_ptr_obj_p", []any{alSym("shr"), alSym("saved_ep"), 32}},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_arena_exit_mv"},
						[]any{alSym("ret"), alSym("v")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("new_abase"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("new_depth"), 0},
								0,
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{
											alSym("+"),
											alSym("arr"),
											[]any{alSym("shl"), []any{alSym("-"), alSym("new_depth"), 1}, 5},
										},
									},
									0,
								},
							},
						},
					},
					[]any{alSym("tc-store"), alSym("arena-depth"), alSym("new_depth")},
					[]any{alSym("tc-store"), alSym("arena-base"), alSym("new_abase")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("vw"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("vw"), 7}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
							[]any{
								alSym("u<"),
								[]any{alSym("-"), []any{alSym("-"), alSym("vw"), alSym("tg")}, alSym("saved_hp")},
								[]any{alSym("-"), alSym("cur_hp"), alSym("saved_hp")},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1s_arena_exit_evac",
							alSym("v"),
							alSym("saved_hp"),
							alSym("cur_hp"),
							alSym("new_depth"),
						},
					},
				},
				[]any{alSym("call-void"), "rt_w1s_arena_do_reset", alSym("tc"), alSym("saved_hp")},
				[]any{alSym("ret"), alSym("v")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_exit_dirty",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("depth"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("new_depth"), alSym("i64"), []any{alSym("-"), alSym("depth"), 1}},
					[]any{
						alSym("ent"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("+"), alSym("tc"), 63424},
							[]any{alSym("shl"), alSym("new_depth"), 5},
						},
					},
				},
				[]any{alSym("tc-store"), alSym("arena-depth"), alSym("new_depth")},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("new_depth"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("outer"), alSym("i64"), []any{alSym("-"), alSym("ent"), 32}}},
						[]any{
							alSym("tc-store"),
							alSym("arena-base"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("outer")}, 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("outer")},
							16,
							[]any{
								alSym("or"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("outer")}, 16},
								1,
							},
						},
						[]any{alSym("ret"), alSym("v")},
					},
				},
				[]any{alSym("tc-store"), alSym("arena-base"), 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("u<"),
							[]any{
								alSym("+"),
								[]any{alSym("tc-load"), alSym("nursery-start")},
								[]any{alSym("tc-load"), alSym("nursery-size")},
							},
							[]any{alSym("tc-load"), alSym("nursery-end")},
						},
					},
					[]any{alSym("tailcall"), "rt_w1s_arena_shrink_ret", alSym("v")},
				},
				[]any{alSym("ret"), alSym("v")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_arena_shrink_ret",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_nursery_shrink"},
			[]any{alSym("ret"), alSym("v")},
		},
		[]any{
			alSym("routine"),
			"rt_arena_exit",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("depth"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("depth"), 0}, []any{alSym("ret"), alSym("v")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{alSym("new_depth"), alSym("i64"), []any{alSym("-"), alSym("depth"), 1}},
						[]any{
							alSym("ent"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("tc"), 63424},
								[]any{alSym("shl"), alSym("new_depth"), 5},
							},
						},
						[]any{
							alSym("flags"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 16},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 1}, 0},
						[]any{alSym("tailcall"), "rt_w1s_arena_exit_dirty", alSym("v")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 8},
								4294967295,
							},
							[]any{
								alSym("and"),
								[]any{
									alSym("+"),
									[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
									[]any{alSym("tc-load"), alSym("gc-major-cnt")},
								},
								4294967295,
							},
						},
						[]any{alSym("tailcall"), "rt_w1s_arena_exit_dirty", alSym("v")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("saved_hp"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 0},
							},
							[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("cur_hp"), alSym("saved_hp")},
							[]any{alSym("tailcall"), "rt_w1s_arena_exit_dirty", alSym("v")},
						},
						[]any{alSym("tc-store"), alSym("mv-roots"), 0, []any{nil}},
						[]any{alSym("tc-store"), alSym("mv-roots"), 1, []any{nil}},
						[]any{alSym("tc-store"), alSym("mv-roots"), 2, []any{nil}},
						[]any{alSym("tc-store"), alSym("mv-roots"), 3, []any{nil}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 2}, 0},
							[]any{alSym("tailcall"), "rt_w1s_arena_exit_remchk", alSym("v")},
						},
						[]any{alSym("tc-store"), alSym("arena-depth"), alSym("new_depth")},
						[]any{
							alSym("tc-store"),
							alSym("arena-base"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("new_depth"), 0},
								0,
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ent"), 32}},
									0,
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("vw"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
								[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("vw"), 7}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
									[]any{
										alSym("u<"),
										[]any{alSym("-"), []any{alSym("-"), alSym("vw"), alSym("tg")}, alSym("saved_hp")},
										[]any{alSym("-"), alSym("cur_hp"), alSym("saved_hp")},
									},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1s_arena_exit_evac",
									alSym("v"),
									alSym("saved_hp"),
									alSym("cur_hp"),
									alSym("new_depth"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
										0,
									},
									0,
								},
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							},
							[]any{alSym("tailcall"), "rt_w1s_arena_reset_ret", alSym("v"), alSym("tc"), alSym("saved_hp")},
						},
						[]any{alSym("hp-set"), alSym("saved_hp")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("new_depth"), 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("u<"),
									[]any{
										alSym("+"),
										[]any{alSym("tc-load"), alSym("nursery-start")},
										[]any{alSym("tc-load"), alSym("nursery-size")},
									},
									[]any{alSym("tc-load"), alSym("nursery-end")},
								},
								[]any{alSym("tailcall"), "rt_w1s_arena_shrink_ret", alSym("v")},
							},
						},
						[]any{alSym("ret"), alSym("v")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_sbin_mark",
			[]any{[]any{alSym("m"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69648}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("len"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
						},
						[]any{alSym("ep"), alSym("i64"), []any{alSym("+"), alSym("tab"), 16}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("len")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), alSym("i"), 4}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, alSym("off")},
									alSym("m"),
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ep")},
										[]any{alSym("+"), alSym("off"), 8},
										1,
									},
									[]any{alSym("ret")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_sbin_sweep",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("len"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
						},
						[]any{alSym("ep"), alSym("i64"), []any{alSym("+"), alSym("tab"), 16}},
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("w"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("len")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), alSym("i"), 4}},
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, alSym("off")},
								},
								[]any{
									alSym("mk"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ep")},
										[]any{alSym("+"), alSym("off"), 8},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("mk"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("woff"), alSym("i64"), []any{alSym("shl"), alSym("w"), 4}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("w"), alSym("i")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("ep")},
											alSym("woff"),
											alSym("m"),
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ep")},
										[]any{alSym("+"), alSym("woff"), 8},
										0,
									},
									[]any{alSym("set!"), alSym("w"), []any{alSym("+"), alSym("w"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, -1},
										1,
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("m"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 0},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8, alSym("w")},
				},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
				0,
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fut_release_blk",
			[]any{[]any{alSym("blk"), alSym("i64")}, []any{alSym("tab"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("if"), []any{alSym("<="), alSym("blk"), 2}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("old"),
						alSym("i64"),
						[]any{
							alSym("xadd"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 56}},
							0,
							-1,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("old"), 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("enc"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 40}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("and"), alSym("enc"), 7}, 0},
								[]any{alSym("!="), alSym("enc"), 7},
								[]any{alSym("!="), []any{alSym("and"), alSym("enc"), -8}, 0},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("em"), alSym("i64"), []any{alSym("and"), alSym("enc"), -8}},
									[]any{
										alSym("fl"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("em")}, 16},
									},
									[]any{
										alSym("eab"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("em")}, 8},
									},
									[]any{
										alSym("need_w2p"),
										alSym("b1"),
										[]any{
											alSym("or"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), []any{alSym("and"), []any{alSym("shr"), alSym("fl"), 62}, 1}, 0},
												[]any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), alSym("fl"), 60}, 1}, 0},
											},
											[]any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), alSym("fl"), 61}, 1}, 0},
											[]any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), alSym("fl"), 58}, 1}, 0},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), alSym("need_w2p"), []any{alSym("!="), alSym("tab"), 0}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("blk")},
											0,
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 16},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 16, alSym("blk")},
										[]any{alSym("ret")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("eab"), 0},
									[]any{
										alSym("impl"),
										[]any{alSym("apple"), []any{alSym("call-void"), "rt_pal_munmap_raw", alSym("em"), alSym("eab")}},
										[]any{alSym("portable"), []any{alSym("sys-void"), alSym("munmap"), alSym("em"), alSym("eab")}},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("bsz"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
								},
							},
							[]any{
								alSym("impl"),
								[]any{
									alSym("apple"),
									[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("blk"), alSym("bsz")},
								},
								[]any{alSym("portable"), []any{alSym("sys-void"), alSym("munmap"), alSym("blk"), alSym("bsz")}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fut_weak_reg_tc",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("fut_obj"), alSym("i64")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("free_fn"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("tab"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("len"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
							},
							[]any{
								alSym("cap"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("len"), alSym("cap")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("old_bytes"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{alSym("+"), []any{alSym("+"), 32, []any{alSym("*"), alSym("cap"), 24}}, 4095},
											-4096,
										},
									},
									[]any{alSym("new_bytes"), alSym("i64"), []any{alSym("shl"), alSym("old_bytes"), 1}},
									[]any{
										alSym("new_cap"),
										alSym("i64"),
										[]any{alSym("udiv"), []any{alSym("-"), alSym("new_bytes"), 32}, 24},
									},
									[]any{
										alSym("ntab"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("mmap"), 0, alSym("new_bytes"), 3, 34, -1, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("<="), alSym("ntab"), 0},
										[]any{alSym("u>"), alSym("ntab"), -4096},
									},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("ntab")},
									[]any{alSym("i64->ptr"), alSym("tab")},
									[]any{alSym("+"), 32, []any{alSym("*"), alSym("len"), 24}},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("tab"), alSym("old_bytes")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("ntab")},
									0,
									alSym("new_cap"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
									0,
									alSym("ntab"),
								},
								[]any{alSym("set!"), alSym("tab"), alSym("ntab")},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("tab"), []any{alSym("sys"), alSym("mmap"), 0, 4096, 3, 34, -1, 0}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("tab"), 0}, []any{alSym("u>"), alSym("tab"), -4096}},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0, 169},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 16, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 24, 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
							alSym("tab"),
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("len2"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
						},
						[]any{
							alSym("ep"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("+"), alSym("tab"), 32}, []any{alSym("*"), alSym("len2"), 24}},
							},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("ep"), 0, alSym("fut_obj")},
					[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, alSym("blk")},
					[]any{alSym("store"), alSym("i64"), alSym("ep"), 16, 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("tab")},
						8,
						[]any{alSym("+"), alSym("len2"), 1},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fut_weak_reg",
			[]any{
				[]any{alSym("fut_obj"), alSym("i64")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("free_fn"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_w1s_fut_weak_reg_tc",
				[]any{alSym("tc-load"), alSym("base")},
				alSym("fut_obj"),
				alSym("blk"),
				alSym("free_fn"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fut_weak_unreg",
			[]any{[]any{alSym("blk"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("len"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
						},
						[]any{alSym("ep"), alSym("i64"), []any{alSym("+"), alSym("tab"), 32}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("len")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("*"), alSym("i"), 24}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ep")},
										[]any{alSym("+"), alSym("off"), 8},
									},
									alSym("blk"),
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("len"), 1}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("i"), alSym("last")},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("loff"), alSym("i64"), []any{alSym("*"), alSym("last"), 24}}},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ep")},
												alSym("off"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, alSym("loff")},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ep")},
												[]any{alSym("+"), alSym("off"), 8},
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ep")},
													[]any{alSym("+"), alSym("loff"), 8},
												},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ep")},
												[]any{alSym("+"), alSym("off"), 16},
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ep")},
													[]any{alSym("+"), alSym("loff"), 16},
												},
											},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8, alSym("last")},
									[]any{alSym("ret")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fut_weak_sweep",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("ne"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("oe"), alSym("i64")},
				[]any{alSym("is_maj"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("len"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
						},
						[]any{alSym("ep"), alSym("i64"), []any{alSym("+"), alSym("tab"), 32}},
						[]any{alSym("nsz"), alSym("i64"), []any{alSym("-"), alSym("ne"), alSym("ns")}},
						[]any{alSym("osz"), alSym("i64"), []any{alSym("-"), alSym("oe"), alSym("os")}},
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("w"), alSym("i64"), 0},
						[]any{alSym("has_old"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("len")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("off"), alSym("i64"), []any{alSym("*"), alSym("i"), 24}},
								[]any{
									alSym("fobj"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, alSym("off")},
								},
								[]any{
									alSym("blk"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ep")},
										[]any{alSym("+"), alSym("off"), 8},
									},
								},
								[]any{
									alSym("in_n"),
									alSym("b1"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ns"), 0},
										[]any{alSym("u<"), []any{alSym("-"), alSym("fobj"), alSym("ns")}, alSym("nsz")},
									},
								},
								[]any{
									alSym("in_o"),
									alSym("b1"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("is_maj"), 0},
										[]any{alSym("!="), alSym("os"), 0},
										[]any{alSym("u<"), []any{alSym("-"), alSym("fobj"), alSym("os")}, alSym("osz")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), alSym("in_n"), alSym("in_o")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hdr"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("moved"), alSym("i64"), []any{alSym("-"), alSym("hdr"), 1}},
												[]any{alSym("woff"), alSym("i64"), []any{alSym("*"), alSym("w"), 24}},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ep")},
												alSym("woff"),
												alSym("moved"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ep")},
												[]any{alSym("+"), alSym("woff"), 8},
												alSym("blk"),
											},
											[]any{alSym("set!"), alSym("w"), []any{alSym("+"), alSym("w"), 1}},
										},
										[]any{alSym("call-void"), "rt_w1s_fut_release_blk", alSym("blk"), alSym("tab")},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("woff"), alSym("i64"), []any{alSym("*"), alSym("w"), 24}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("w"), alSym("i")},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ep")},
												alSym("woff"),
												alSym("fobj"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ep")},
												[]any{alSym("+"), alSym("woff"), 8},
												alSym("blk"),
											},
										},
									},
									[]any{alSym("set!"), alSym("w"), []any{alSym("+"), alSym("w"), 1}},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("os"), 0},
											[]any{alSym("u<"), []any{alSym("-"), alSym("fobj"), alSym("os")}, alSym("osz")},
										},
										[]any{alSym("set!"), alSym("has_old"), 1},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8, alSym("w")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("is_maj"), 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("tab")},
							24,
							[]any{alSym("shl"), alSym("w"), 32},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("os"), 0}, []any{alSym("!="), alSym("has_old"), 0}},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("tab")},
								24,
								[]any{
									alSym("+"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 24},
									1,
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fut_weak_release_all",
			[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("unmap_tab"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("len"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
						},
						[]any{
							alSym("cap"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0},
						},
						[]any{alSym("ep"), alSym("i64"), []any{alSym("+"), alSym("tab"), 32}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("len")},
						[]any{
							alSym("call-void"),
							"rt_w1s_fut_release_blk",
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("ep")},
								[]any{alSym("+"), []any{alSym("*"), alSym("i"), 24}, 8},
							},
							alSym("tab"),
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 24, 0},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("unmap_tab"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("bytes"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{alSym("+"), []any{alSym("+"), 32, []any{alSym("*"), alSym("cap"), 24}}, 4095},
										-4096,
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
								0,
								0,
							},
							[]any{
								alSym("impl"),
								[]any{
									alSym("apple"),
									[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("tab"), alSym("bytes")},
								},
								[]any{
									alSym("portable"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("tab"), alSym("bytes")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fut_weak_unmap_tab",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("cap"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0},
						},
						[]any{
							alSym("bytes"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), 32, []any{alSym("*"), alSym("cap"), 24}}, 4095},
								-4096,
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
						0,
						0,
					},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("tab"), alSym("bytes")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_copy_2gen",
			[]any{
				[]any{alSym("v"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("ne"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("oe"), alSym("i64")},
				[]any{alSym("to_slot"), alSym("i64")},
				[]any{alSym("is_maj"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("v"), 7}}},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), []any{alSym("-"), alSym("tg"), 1}, 6},
					[]any{alSym("ret"), alSym("v")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("v"), alSym("tg")}},
						[]any{
							alSym("nsz"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ns"), 0},
									[]any{alSym("u>"), alSym("ne"), alSym("ns")},
								},
								[]any{alSym("-"), alSym("ne"), alSym("ns")},
								0,
							},
						},
						[]any{
							alSym("osz"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("is_maj"), 0},
									[]any{alSym("!="), alSym("os"), 0},
									[]any{alSym("u>"), alSym("oe"), alSym("os")},
								},
								[]any{alSym("-"), alSym("oe"), alSym("os")},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("not"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("os")}, alSym("osz")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("tg"), 2},
									[]any{alSym("or"), []any{alSym("!="), alSym("is_maj"), 0}, []any{alSym("=="), alSym("os"), 0}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69648}},
											0,
										},
										0,
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("and"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
												248,
											},
											144,
										},
										[]any{alSym("call-void"), "rt_w1s_sbin_mark", []any{alSym("-"), alSym("obj"), 16}},
									},
								},
							},
							[]any{alSym("ret"), alSym("v")},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
							[]any{alSym("ret"), []any{alSym("or"), []any{alSym("-"), alSym("hdr"), 1}, alSym("tg")}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
								[]any{
									alSym("dst"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_slot")}, 0},
								},
								[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("to_slot")},
								0,
								[]any{alSym("+"), alSym("dst"), alSym("totb")},
							},
							[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("hdr")},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("totb"), 24},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										8,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										16,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("totb"), 16},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										8,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("totb"), 32},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												8,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												16,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												24,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 24},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("totb"), 40},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													8,
													[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													16,
													[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													24,
													[]any{alSym("load"), alSym("i64"), alSym("op"), 24},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													32,
													[]any{alSym("load"), alSym("i64"), alSym("op"), 32},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("totb"), 48},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														8,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														16,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														24,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 24},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														32,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 32},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("dp"),
														40,
														[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("obj"), 8}},
														[]any{alSym("wp"), alSym("i64"), []any{alSym("+"), alSym("dst"), 8}},
														[]any{alSym("end_p"), alSym("i64"), []any{alSym("+"), alSym("dst"), alSym("totb")}},
													},
													[]any{
														alSym("while"),
														[]any{alSym("u<="), []any{alSym("+"), alSym("wp"), 16}, alSym("end_p")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("wp")},
															0,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("wp")},
															8,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
														},
														[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 16}},
														[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 16}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("u<"), alSym("wp"), alSym("end_p")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("wp")},
															0,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
														},
													},
												},
											},
										},
									},
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("op"), 0, []any{alSym("or"), alSym("dst"), 1}},
							[]any{alSym("ret"), []any{alSym("or"), alSym("dst"), alSym("tg")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_scan_range_2gen",
			[]any{
				[]any{alSym("s_i"), alSym("i64")},
				[]any{alSym("e_i"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("ne"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("oe"), alSym("i64")},
				[]any{alSym("to_slot"), alSym("i64")},
				[]any{alSym("is_maj"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), alSym("s_i")},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ns"), 0},
								[]any{alSym("u>"), alSym("ne"), alSym("ns")},
							},
							[]any{alSym("-"), alSym("ne"), alSym("ns")},
							0,
						},
					},
					[]any{
						alSym("osz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("is_maj"), 0},
								[]any{alSym("!="), alSym("os"), 0},
								[]any{alSym("u>"), alSym("oe"), alSym("os")},
							},
							[]any{alSym("-"), alSym("oe"), alSym("os")},
							0,
						},
					},
					[]any{
						alSym("sbin_tab"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("!="), alSym("is_maj"), 0}, []any{alSym("=="), alSym("os"), 0}},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69648}},
								0,
							},
							0,
						},
					},
					[]any{
						alSym("to_p"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_slot")}, 0},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("cur"), alSym("e_i")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ov"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
							[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov"), 7}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("ov"), alSym("tg")}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("os")}, alSym("osz")},
										[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("chdr"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("cur")},
												0,
												[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_p")}, 0, alSym("chdr")},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("ctot"), 24},
														[]any{
															alSym("progn"),
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("to_p")},
																8,
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("to_p")},
																16,
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("ctot"), 16},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("to_p")},
																8,
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
															},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("ctot"), 32},
																[]any{
																	alSym("progn"),
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("to_p")},
																		8,
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("to_p")},
																		16,
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("to_p")},
																		24,
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 24},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("ctot"), 40},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), alSym("to_p")},
																			8,
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
																		},
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), alSym("to_p")},
																			16,
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
																		},
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), alSym("to_p")},
																			24,
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 24},
																		},
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), alSym("to_p")},
																			32,
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 32},
																		},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 48},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("to_p")},
																				8,
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("to_p")},
																				16,
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("to_p")},
																				24,
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 24},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("to_p")},
																				32,
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 32},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("to_p")},
																				40,
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 40},
																			},
																		},
																		[]any{
																			alSym("let"),
																			[]any{[]any{alSym("off"), alSym("i64"), 8}},
																			[]any{
																				alSym("while"),
																				[]any{alSym("u<"), alSym("off"), alSym("ctot")},
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("to_p"), alSym("off")}},
																					0,
																					[]any{
																						alSym("load"),
																						alSym("i64"),
																						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), alSym("off")}},
																						0,
																					},
																				},
																				[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
																			},
																		},
																	},
																},
															},
														},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("obj")},
														0,
														[]any{alSym("or"), alSym("to_p"), 1},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														0,
														[]any{alSym("or"), alSym("to_p"), alSym("tg")},
													},
													[]any{alSym("set!"), alSym("to_p"), []any{alSym("+"), alSym("to_p"), alSym("ctot")}},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("tg"), 2},
											[]any{alSym("!="), alSym("sbin_tab"), 0},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{
													alSym("and"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
													248,
												},
												144,
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{alSym("m"), alSym("i64"), []any{alSym("-"), alSym("obj"), 16}},
													[]any{
														alSym("slen"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sbin_tab")}, 8},
													},
													[]any{alSym("sep"), alSym("i64"), []any{alSym("+"), alSym("sbin_tab"), 16}},
													[]any{alSym("si"), alSym("i64"), 0},
												},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("si"), alSym("slen")},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("soff"), alSym("i64"), []any{alSym("shl"), alSym("si"), 4}}},
														[]any{
															alSym("if"),
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sep")}, alSym("soff")},
																alSym("m"),
															},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("sep")},
																	[]any{alSym("+"), alSym("soff"), 8},
																	1,
																},
																[]any{alSym("break")},
															},
														},
													},
													[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 8}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("to_slot")},
					0,
					alSym("to_p"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_scan_major_loop",
			[]any{
				[]any{alSym("scan_s"), alSym("i64")},
				[]any{alSym("to_p_in"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("osz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("scan"), alSym("i64"), alSym("scan_s")},
					[]any{alSym("to_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("to_p_in")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("scan"), []any{alSym("ptr->i64"), alSym("to_p")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 0},
							},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 8},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("ps"), alSym("i64"), alSym("scan")},
									[]any{
										alSym("ov0"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 8},
									},
									[]any{
										alSym("ov1"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 16},
									},
								},
								[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), 24}},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), []any{alSym("-"), alSym("ov0"), alSym("os")}, alSym("osz")},
										[]any{alSym("u<"), []any{alSym("-"), alSym("ov0"), alSym("ns")}, alSym("nsz")},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov0"), 7}}},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("op"),
														alSym("ptr"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ov0"), alSym("tg")}},
													},
													[]any{alSym("chdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ps"), 8}},
														0,
														[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("store"), alSym("i64"), alSym("to_p"), 0, alSym("chdr")},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("ctot"), 24},
																[]any{
																	alSym("vstore"),
																	[]any{alSym("vec"), alSym("i8"), 16},
																	alSym("to_p"),
																	8,
																	[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("ctot"), 16},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("to_p"),
																		8,
																		[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 32},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("to_p"),
																				8,
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																			},
																			[]any{
																				alSym("vstore"),
																				[]any{alSym("vec"), alSym("i8"), 16},
																				alSym("to_p"),
																				16,
																				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("ctot"), 40},
																			[]any{
																				alSym("progn"),
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					8,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																				},
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					24,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("=="), alSym("ctot"), 48},
																				[]any{
																					alSym("progn"),
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						8,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																					},
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						24,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																					},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						alSym("to_p"),
																						40,
																						[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
																					},
																				},
																				[]any{
																					alSym("if"),
																					[]any{alSym("u>="), alSym("ctot"), 56},
																					[]any{
																						alSym("let"),
																						[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("-"), alSym("ctot"), 16}}},
																						[]any{
																							alSym("while"),
																							[]any{alSym(">="), alSym("off"), 8},
																							[]any{
																								alSym("vstore"),
																								[]any{alSym("vec"), alSym("i8"), 16},
																								alSym("to_p"),
																								alSym("off"),
																								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("off")},
																							},
																							[]any{alSym("set!"), alSym("off"), []any{alSym("-"), alSym("off"), 16}},
																						},
																						[]any{
																							alSym("vstore"),
																							[]any{alSym("vec"), alSym("i8"), 16},
																							alSym("to_p"),
																							8,
																							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																						},
																					},
																				},
																			},
																		},
																	},
																},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																alSym("op"),
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, 1},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ps"), 8}},
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, alSym("tg")},
															},
															[]any{alSym("set!"), alSym("to_p"), []any{alSym("ptr+"), alSym("to_p"), alSym("ctot")}},
														},
													},
												},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), []any{alSym("-"), alSym("ov1"), alSym("os")}, alSym("osz")},
										[]any{alSym("u<"), []any{alSym("-"), alSym("ov1"), alSym("ns")}, alSym("nsz")},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov1"), 7}}},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("op"),
														alSym("ptr"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ov1"), alSym("tg")}},
													},
													[]any{alSym("chdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ps"), 16}},
														0,
														[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("store"), alSym("i64"), alSym("to_p"), 0, alSym("chdr")},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("ctot"), 24},
																[]any{
																	alSym("vstore"),
																	[]any{alSym("vec"), alSym("i8"), 16},
																	alSym("to_p"),
																	8,
																	[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("ctot"), 16},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("to_p"),
																		8,
																		[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 32},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("to_p"),
																				8,
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																			},
																			[]any{
																				alSym("vstore"),
																				[]any{alSym("vec"), alSym("i8"), 16},
																				alSym("to_p"),
																				16,
																				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("ctot"), 40},
																			[]any{
																				alSym("progn"),
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					8,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																				},
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					24,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("=="), alSym("ctot"), 48},
																				[]any{
																					alSym("progn"),
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						8,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																					},
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						24,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																					},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						alSym("to_p"),
																						40,
																						[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
																					},
																				},
																				[]any{
																					alSym("if"),
																					[]any{alSym("u>="), alSym("ctot"), 56},
																					[]any{
																						alSym("let"),
																						[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("-"), alSym("ctot"), 16}}},
																						[]any{
																							alSym("while"),
																							[]any{alSym(">="), alSym("off"), 8},
																							[]any{
																								alSym("vstore"),
																								[]any{alSym("vec"), alSym("i8"), 16},
																								alSym("to_p"),
																								alSym("off"),
																								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("off")},
																							},
																							[]any{alSym("set!"), alSym("off"), []any{alSym("-"), alSym("off"), 16}},
																						},
																						[]any{
																							alSym("vstore"),
																							[]any{alSym("vec"), alSym("i8"), 16},
																							alSym("to_p"),
																							8,
																							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																						},
																					},
																				},
																			},
																		},
																	},
																},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																alSym("op"),
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, 1},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ps"), 16}},
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, alSym("tg")},
															},
															[]any{alSym("set!"), alSym("to_p"), []any{alSym("ptr+"), alSym("to_p"), alSym("ctot")}},
														},
													},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
									[]any{alSym("sb"), alSym("i64"), 0},
									[]any{alSym("se"), alSym("i64"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 232},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
										[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 16},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
											[]any{alSym("continue")},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 104},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("n"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 8},
													},
												},
												[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
												[]any{
													alSym("set!"),
													alSym("se"),
													[]any{alSym("+"), []any{alSym("+"), alSym("scan"), 16}, []any{alSym("shl"), alSym("n"), 3}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 168},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
													[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 24}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("sub"), 32},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 32}},
														[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("=="), alSym("sub"), 24},
															[]any{alSym("=="), alSym("sub"), 40},
															[]any{alSym("=="), alSym("sub"), 120},
															[]any{alSym("=="), alSym("sub"), 152},
															[]any{alSym("=="), alSym("sub"), 176},
															[]any{alSym("=="), alSym("sub"), 200},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 8}},
															[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 16}},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
															[]any{alSym("continue")},
														},
													},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("sb"), alSym("se")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ov"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("ov"), alSym("os")}, alSym("osz")},
												[]any{alSym("u<"), []any{alSym("-"), alSym("ov"), alSym("ns")}, alSym("nsz")},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov"), 7}}},
												[]any{
													alSym("if"),
													[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("op"),
																alSym("ptr"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ov"), alSym("tg")}},
															},
															[]any{alSym("chdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("sb")},
																0,
																[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
															},
															[]any{
																alSym("progn"),
																[]any{alSym("store"), alSym("i64"), alSym("to_p"), 0, alSym("chdr")},
																[]any{
																	alSym("let"),
																	[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 24},
																		[]any{
																			alSym("vstore"),
																			[]any{alSym("vec"), alSym("i8"), 16},
																			alSym("to_p"),
																			8,
																			[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("ctot"), 16},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("to_p"),
																				8,
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("=="), alSym("ctot"), 32},
																				[]any{
																					alSym("progn"),
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						alSym("to_p"),
																						8,
																						[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																					},
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						16,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16},
																					},
																				},
																				[]any{
																					alSym("if"),
																					[]any{alSym("=="), alSym("ctot"), 40},
																					[]any{
																						alSym("progn"),
																						[]any{
																							alSym("vstore"),
																							[]any{alSym("vec"), alSym("i8"), 16},
																							alSym("to_p"),
																							8,
																							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																						},
																						[]any{
																							alSym("vstore"),
																							[]any{alSym("vec"), alSym("i8"), 16},
																							alSym("to_p"),
																							24,
																							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																						},
																					},
																					[]any{
																						alSym("if"),
																						[]any{alSym("=="), alSym("ctot"), 48},
																						[]any{
																							alSym("progn"),
																							[]any{
																								alSym("vstore"),
																								[]any{alSym("vec"), alSym("i8"), 16},
																								alSym("to_p"),
																								8,
																								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																							},
																							[]any{
																								alSym("vstore"),
																								[]any{alSym("vec"), alSym("i8"), 16},
																								alSym("to_p"),
																								24,
																								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																							},
																							[]any{
																								alSym("store"),
																								alSym("i64"),
																								alSym("to_p"),
																								40,
																								[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
																							},
																						},
																						[]any{
																							alSym("if"),
																							[]any{alSym("u>="), alSym("ctot"), 56},
																							[]any{
																								alSym("let"),
																								[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("-"), alSym("ctot"), 16}}},
																								[]any{
																									alSym("while"),
																									[]any{alSym(">="), alSym("off"), 8},
																									[]any{
																										alSym("vstore"),
																										[]any{alSym("vec"), alSym("i8"), 16},
																										alSym("to_p"),
																										alSym("off"),
																										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("off")},
																									},
																									[]any{alSym("set!"), alSym("off"), []any{alSym("-"), alSym("off"), 16}},
																								},
																								[]any{
																									alSym("vstore"),
																									[]any{alSym("vec"), alSym("i8"), 16},
																									alSym("to_p"),
																									8,
																									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																								},
																							},
																						},
																					},
																				},
																			},
																		},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("op"),
																		0,
																		[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, 1},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("sb")},
																		0,
																		[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, alSym("tg")},
																	},
																	[]any{alSym("set!"), alSym("to_p"), []any{alSym("ptr+"), alSym("to_p"), alSym("ctot")}},
																},
															},
														},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("sb"), 8}},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("ptr->i64"), alSym("to_p")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_scan_major_loop_sbin",
			[]any{
				[]any{alSym("scan_s"), alSym("i64")},
				[]any{alSym("to_p_in"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("osz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("scan"), alSym("i64"), alSym("scan_s")},
					[]any{
						alSym("sbin_tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69648}},
							0,
						},
					},
					[]any{alSym("to_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("to_p_in")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("scan"), []any{alSym("ptr->i64"), alSym("to_p")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 0},
							},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
							[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
							[]any{alSym("sb"), alSym("i64"), 0},
							[]any{alSym("se"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 8},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 8}},
								[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 24}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 232},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
									[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 16},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
										[]any{alSym("continue")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 104},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("n"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 8},
												},
											},
											[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
											[]any{
												alSym("set!"),
												alSym("se"),
												[]any{alSym("+"), []any{alSym("+"), alSym("scan"), 16}, []any{alSym("shl"), alSym("n"), 3}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 168},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
												[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 24}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 32},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 32}},
													[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), alSym("sub"), 24},
														[]any{alSym("=="), alSym("sub"), 40},
														[]any{alSym("=="), alSym("sub"), 120},
														[]any{alSym("=="), alSym("sub"), 152},
														[]any{alSym("=="), alSym("sub"), 176},
														[]any{alSym("=="), alSym("sub"), 200},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 8}},
														[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 16}},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
														[]any{alSym("continue")},
													},
												},
											},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("sb"), alSym("se")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ov"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 0},
									},
									[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov"), 7}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("ov"), alSym("tg")}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("os")}, alSym("osz")},
												[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
													[]any{alSym("chdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("sb")},
														0,
														[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("store"), alSym("i64"), alSym("to_p"), 0, alSym("chdr")},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("ctot"), 24},
																[]any{
																	alSym("vstore"),
																	[]any{alSym("vec"), alSym("i8"), 16},
																	alSym("to_p"),
																	8,
																	[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("ctot"), 16},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("to_p"),
																		8,
																		[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 32},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("to_p"),
																				8,
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																			},
																			[]any{
																				alSym("vstore"),
																				[]any{alSym("vec"), alSym("i8"), 16},
																				alSym("to_p"),
																				16,
																				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("ctot"), 40},
																			[]any{
																				alSym("progn"),
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					8,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																				},
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					24,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("=="), alSym("ctot"), 48},
																				[]any{
																					alSym("progn"),
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						8,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																					},
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						24,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																					},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						alSym("to_p"),
																						40,
																						[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
																					},
																				},
																				[]any{
																					alSym("let"),
																					[]any{
																						[]any{alSym("end"), alSym("i64"), []any{alSym("-"), alSym("ctot"), 16}},
																						[]any{alSym("off"), alSym("i64"), 8},
																					},
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						alSym("end"),
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("end")},
																					},
																					[]any{
																						alSym("while"),
																						[]any{alSym("<"), alSym("off"), alSym("end")},
																						[]any{
																							alSym("vstore"),
																							[]any{alSym("vec"), alSym("i8"), 16},
																							alSym("to_p"),
																							alSym("off"),
																							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("off")},
																						},
																						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 16}},
																					},
																				},
																			},
																		},
																	},
																},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																alSym("op"),
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, 1},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("sb")},
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, alSym("tg")},
															},
															[]any{alSym("set!"), alSym("to_p"), []any{alSym("ptr+"), alSym("to_p"), alSym("ctot")}},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("tg"), 2},
													[]any{alSym("!="), alSym("sbin_tab"), 0},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{
															alSym("and"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
															248,
														},
														144,
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{alSym("m"), alSym("i64"), []any{alSym("-"), alSym("obj"), 16}},
															[]any{
																alSym("slen"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sbin_tab")}, 8},
															},
															[]any{alSym("sep"), alSym("i64"), []any{alSym("+"), alSym("sbin_tab"), 16}},
															[]any{alSym("si"), alSym("i64"), 0},
														},
														[]any{
															alSym("while"),
															[]any{alSym("<"), alSym("si"), alSym("slen")},
															[]any{
																alSym("let"),
																[]any{[]any{alSym("soff"), alSym("i64"), []any{alSym("shl"), alSym("si"), 4}}},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("=="),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sep")}, alSym("soff")},
																		alSym("m"),
																	},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), alSym("sep")},
																			[]any{alSym("+"), alSym("soff"), 8},
																			1,
																		},
																		[]any{alSym("break")},
																	},
																},
															},
															[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
														},
													},
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("sb"), 8}},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("ptr->i64"), alSym("to_p")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_scan_obj_2gen",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("ne"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("oe"), alSym("i64")},
				[]any{alSym("to_slot"), alSym("i64")},
				[]any{alSym("is_maj"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("hdr"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
					},
					[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 8},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_w1s_gc_scan_range_2gen",
							[]any{alSym("+"), alSym("p"), 8},
							[]any{alSym("+"), alSym("p"), 24},
							alSym("ns"),
							alSym("ne"),
							alSym("os"),
							alSym("oe"),
							alSym("to_slot"),
							alSym("is_maj"),
						},
						[]any{alSym("ret"), []any{alSym("+"), alSym("p"), 24}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sub"), 24},
							[]any{alSym("=="), alSym("sub"), 40},
							[]any{alSym("=="), alSym("sub"), 120},
							[]any{alSym("=="), alSym("sub"), 152},
							[]any{alSym("=="), alSym("sub"), 176},
							[]any{alSym("=="), alSym("sub"), 200},
						},
						[]any{
							alSym("call-void"),
							"rt_w1s_gc_scan_range_2gen",
							[]any{alSym("+"), alSym("p"), 8},
							[]any{alSym("+"), alSym("p"), 16},
							alSym("ns"),
							alSym("ne"),
							alSym("os"),
							alSym("oe"),
							alSym("to_slot"),
							alSym("is_maj"),
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 32},
							[]any{
								alSym("call-void"),
								"rt_w1s_gc_scan_range_2gen",
								[]any{alSym("+"), alSym("p"), 32},
								[]any{alSym("+"), alSym("p"), alSym("totb")},
								alSym("ns"),
								alSym("ne"),
								alSym("os"),
								alSym("oe"),
								alSym("to_slot"),
								alSym("is_maj"),
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("n"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 8}},
												0,
											},
										},
									},
									[]any{
										alSym("call-void"),
										"rt_w1s_gc_scan_range_2gen",
										[]any{alSym("+"), alSym("p"), 16},
										[]any{alSym("+"), alSym("p"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
										alSym("ns"),
										alSym("ne"),
										alSym("os"),
										alSym("oe"),
										alSym("to_slot"),
										alSym("is_maj"),
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 168},
									[]any{
										alSym("call-void"),
										"rt_w1s_gc_scan_range_2gen",
										[]any{alSym("+"), alSym("p"), 16},
										[]any{alSym("+"), alSym("p"), 24},
										alSym("ns"),
										alSym("ne"),
										alSym("os"),
										alSym("oe"),
										alSym("to_slot"),
										alSym("is_maj"),
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 232},
										[]any{
											alSym("call-void"),
											"rt_w1s_gc_scan_range_2gen",
											[]any{alSym("+"), alSym("p"), 16},
											[]any{alSym("+"), alSym("p"), alSym("totb")},
											alSym("ns"),
											alSym("ne"),
											alSym("os"),
											alSym("oe"),
											alSym("to_slot"),
											alSym("is_maj"),
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("+"), alSym("p"), alSym("totb")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_copy_nursery",
			[]any{
				[]any{alSym("obj"), alSym("i64")},
				[]any{alSym("tg"), alSym("i64")},
				[]any{alSym("to_slot"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
					[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
					[]any{alSym("ret"), []any{alSym("or"), []any{alSym("-"), alSym("hdr"), 1}, alSym("tg")}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
						[]any{
							alSym("dst"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_slot")}, 0},
						},
						[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("to_slot")},
						0,
						[]any{alSym("+"), alSym("dst"), alSym("totb")},
					},
					[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("hdr")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("totb"), 24},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("dp"),
								8,
								[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("dp"),
								16,
								[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("totb"), 16},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("dp"),
								8,
								[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("totb"), 32},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										8,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										16,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										24,
										[]any{alSym("load"), alSym("i64"), alSym("op"), 24},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("totb"), 40},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dp"),
											8,
											[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dp"),
											16,
											[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dp"),
											24,
											[]any{alSym("load"), alSym("i64"), alSym("op"), 24},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dp"),
											32,
											[]any{alSym("load"), alSym("i64"), alSym("op"), 32},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("totb"), 48},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												8,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												16,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 16},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												24,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 24},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												32,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 32},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												40,
												[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("obj"), 8}},
												[]any{alSym("wp"), alSym("i64"), []any{alSym("+"), alSym("dst"), 8}},
												[]any{alSym("end_p"), alSym("i64"), []any{alSym("+"), alSym("dst"), alSym("totb")}},
											},
											[]any{
												alSym("while"),
												[]any{alSym("u<="), []any{alSym("+"), alSym("wp"), 16}, alSym("end_p")},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("wp")},
													0,
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("wp")},
													8,
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
												},
												[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 16}},
												[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 16}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("wp"), alSym("end_p")},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("wp")},
													0,
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("op"), 0, []any{alSym("or"), alSym("dst"), 1}},
					[]any{alSym("ret"), []any{alSym("or"), alSym("dst"), alSym("tg")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_scan_range_minor",
			[]any{
				[]any{alSym("s_i"), alSym("i64")},
				[]any{alSym("e_i"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
				[]any{alSym("to_slot"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), alSym("s_i")},
					[]any{
						alSym("to_p"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_slot")}, 0},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("cur"), alSym("e_i")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ov"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), []any{alSym("-"), alSym("ov"), alSym("ns")}, alSym("nsz")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov"), 7}}},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("op"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ov"), alSym("tg")}},
											},
											[]any{alSym("chdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("cur")},
												0,
												[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), alSym("to_p"), 0, alSym("chdr")},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("ctot"), 24},
														[]any{
															alSym("vstore"),
															[]any{alSym("vec"), alSym("i8"), 16},
															alSym("to_p"),
															8,
															[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("ctot"), 16},
															[]any{
																alSym("store"),
																alSym("i64"),
																alSym("to_p"),
																8,
																[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
															},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("ctot"), 32},
																[]any{
																	alSym("progn"),
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("to_p"),
																		8,
																		[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																	},
																	[]any{
																		alSym("vstore"),
																		[]any{alSym("vec"), alSym("i8"), 16},
																		alSym("to_p"),
																		16,
																		[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("ctot"), 40},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("vstore"),
																			[]any{alSym("vec"), alSym("i8"), 16},
																			alSym("to_p"),
																			8,
																			[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																		},
																		[]any{
																			alSym("vstore"),
																			[]any{alSym("vec"), alSym("i8"), 16},
																			alSym("to_p"),
																			24,
																			[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																		},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 48},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("vstore"),
																				[]any{alSym("vec"), alSym("i8"), 16},
																				alSym("to_p"),
																				8,
																				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																			},
																			[]any{
																				alSym("vstore"),
																				[]any{alSym("vec"), alSym("i8"), 16},
																				alSym("to_p"),
																				24,
																				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("to_p"),
																				40,
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("u>="), alSym("ctot"), 56},
																			[]any{
																				alSym("let"),
																				[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("-"), alSym("ctot"), 16}}},
																				[]any{
																					alSym("while"),
																					[]any{alSym(">="), alSym("off"), 8},
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						alSym("off"),
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("off")},
																					},
																					[]any{alSym("set!"), alSym("off"), []any{alSym("-"), alSym("off"), 16}},
																				},
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					8,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																				},
																			},
																		},
																	},
																},
															},
														},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("op"),
														0,
														[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, 1},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														0,
														[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, alSym("tg")},
													},
													[]any{alSym("set!"), alSym("to_p"), []any{alSym("ptr+"), alSym("to_p"), alSym("ctot")}},
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 8}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("to_slot")},
					0,
					[]any{alSym("ptr->i64"), alSym("to_p")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_scan_minor_loop",
			[]any{
				[]any{alSym("scan_s"), alSym("i64")},
				[]any{alSym("to_p_in"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("scan"), alSym("i64"), alSym("scan_s")},
					[]any{alSym("to_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("to_p_in")}},
					[]any{
						alSym("tagged_span"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), alSym("nsz"), 7}, -8},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("scan"), []any{alSym("ptr->i64"), alSym("to_p")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 0},
							},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 8},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("ps"), alSym("i64"), alSym("scan")},
									[]any{
										alSym("ov0"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 8},
									},
									[]any{
										alSym("ov1"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 16},
									},
								},
								[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), 24}},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("ov0"), alSym("ns")}, alSym("tagged_span")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov0"), 7}}},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("op"),
														alSym("ptr"),
														[]any{alSym("i64->ptr"), []any{alSym("and"), alSym("ov0"), -8}},
													},
													[]any{alSym("chdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ps"), 8}},
														0,
														[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("store"), alSym("i64"), alSym("to_p"), 0, alSym("chdr")},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("ctot"), 24},
																[]any{
																	alSym("vstore"),
																	[]any{alSym("vec"), alSym("i8"), 16},
																	alSym("to_p"),
																	8,
																	[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("ctot"), 16},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("to_p"),
																		8,
																		[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 32},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("to_p"),
																				8,
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																			},
																			[]any{
																				alSym("vstore"),
																				[]any{alSym("vec"), alSym("i8"), 16},
																				alSym("to_p"),
																				16,
																				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("ctot"), 40},
																			[]any{
																				alSym("progn"),
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					8,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																				},
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					24,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("=="), alSym("ctot"), 48},
																				[]any{
																					alSym("progn"),
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						8,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																					},
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						24,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																					},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						alSym("to_p"),
																						40,
																						[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
																					},
																				},
																				[]any{
																					alSym("if"),
																					[]any{alSym("u>="), alSym("ctot"), 56},
																					[]any{
																						alSym("let"),
																						[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("-"), alSym("ctot"), 16}}},
																						[]any{
																							alSym("while"),
																							[]any{alSym(">="), alSym("off"), 8},
																							[]any{
																								alSym("vstore"),
																								[]any{alSym("vec"), alSym("i8"), 16},
																								alSym("to_p"),
																								alSym("off"),
																								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("off")},
																							},
																							[]any{alSym("set!"), alSym("off"), []any{alSym("-"), alSym("off"), 16}},
																						},
																						[]any{
																							alSym("vstore"),
																							[]any{alSym("vec"), alSym("i8"), 16},
																							alSym("to_p"),
																							8,
																							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																						},
																					},
																				},
																			},
																		},
																	},
																},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																alSym("op"),
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, 1},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ps"), 8}},
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, alSym("tg")},
															},
															[]any{alSym("set!"), alSym("to_p"), []any{alSym("ptr+"), alSym("to_p"), alSym("ctot")}},
														},
													},
												},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("ov1"), alSym("ns")}, alSym("tagged_span")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov1"), 7}}},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("op"),
														alSym("ptr"),
														[]any{alSym("i64->ptr"), []any{alSym("and"), alSym("ov1"), -8}},
													},
													[]any{alSym("chdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ps"), 16}},
														0,
														[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("store"), alSym("i64"), alSym("to_p"), 0, alSym("chdr")},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("ctot"), 24},
																[]any{
																	alSym("vstore"),
																	[]any{alSym("vec"), alSym("i8"), 16},
																	alSym("to_p"),
																	8,
																	[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("ctot"), 16},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("to_p"),
																		8,
																		[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 32},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("to_p"),
																				8,
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																			},
																			[]any{
																				alSym("vstore"),
																				[]any{alSym("vec"), alSym("i8"), 16},
																				alSym("to_p"),
																				16,
																				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("ctot"), 40},
																			[]any{
																				alSym("progn"),
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					8,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																				},
																				[]any{
																					alSym("vstore"),
																					[]any{alSym("vec"), alSym("i8"), 16},
																					alSym("to_p"),
																					24,
																					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("=="), alSym("ctot"), 48},
																				[]any{
																					alSym("progn"),
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						8,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																					},
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						24,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																					},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						alSym("to_p"),
																						40,
																						[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
																					},
																				},
																				[]any{
																					alSym("if"),
																					[]any{alSym("u>="), alSym("ctot"), 56},
																					[]any{
																						alSym("let"),
																						[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("-"), alSym("ctot"), 16}}},
																						[]any{
																							alSym("while"),
																							[]any{alSym(">="), alSym("off"), 8},
																							[]any{
																								alSym("vstore"),
																								[]any{alSym("vec"), alSym("i8"), 16},
																								alSym("to_p"),
																								alSym("off"),
																								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("off")},
																							},
																							[]any{alSym("set!"), alSym("off"), []any{alSym("-"), alSym("off"), 16}},
																						},
																						[]any{
																							alSym("vstore"),
																							[]any{alSym("vec"), alSym("i8"), 16},
																							alSym("to_p"),
																							8,
																							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																						},
																					},
																				},
																			},
																		},
																	},
																},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																alSym("op"),
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, 1},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ps"), 16}},
																0,
																[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, alSym("tg")},
															},
															[]any{alSym("set!"), alSym("to_p"), []any{alSym("ptr+"), alSym("to_p"), alSym("ctot")}},
														},
													},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
									[]any{alSym("sb"), alSym("i64"), 0},
									[]any{alSym("se"), alSym("i64"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 232},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
										[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 16},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
											[]any{alSym("continue")},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 104},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("n"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 8},
													},
												},
												[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
												[]any{
													alSym("set!"),
													alSym("se"),
													[]any{alSym("+"), []any{alSym("+"), alSym("scan"), 16}, []any{alSym("shl"), alSym("n"), 3}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 168},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 16}},
													[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 24}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("sub"), 32},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 32}},
														[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{alSym("and"), []any{alSym("shr"), 38305832, []any{alSym("shr"), alSym("sub"), 3}}, 1},
															0,
														},
														[]any{
															alSym("progn"),
															[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("scan"), 8}},
															[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("scan"), 16}},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
															[]any{alSym("continue")},
														},
													},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("sb"), alSym("se")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ov"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("ov"), alSym("ns")}, alSym("tagged_span")},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov"), 7}}},
												[]any{
													alSym("if"),
													[]any{alSym("u<"), []any{alSym("-"), alSym("tg"), 1}, 6},
													[]any{
														alSym("let*"),
														[]any{
															[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("and"), alSym("ov"), -8}}},
															[]any{alSym("chdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1}, 0},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("sb")},
																0,
																[]any{alSym("or"), []any{alSym("-"), alSym("chdr"), 1}, alSym("tg")},
															},
															[]any{
																alSym("progn"),
																[]any{alSym("store"), alSym("i64"), alSym("to_p"), 0, alSym("chdr")},
																[]any{
																	alSym("let"),
																	[]any{[]any{alSym("ctot"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("ctot"), 24},
																		[]any{
																			alSym("vstore"),
																			[]any{alSym("vec"), alSym("i8"), 16},
																			alSym("to_p"),
																			8,
																			[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("ctot"), 16},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("to_p"),
																				8,
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("=="), alSym("ctot"), 32},
																				[]any{
																					alSym("progn"),
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						alSym("to_p"),
																						8,
																						[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																					},
																					[]any{
																						alSym("vstore"),
																						[]any{alSym("vec"), alSym("i8"), 16},
																						alSym("to_p"),
																						16,
																						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16},
																					},
																				},
																				[]any{
																					alSym("if"),
																					[]any{alSym("=="), alSym("ctot"), 40},
																					[]any{
																						alSym("progn"),
																						[]any{
																							alSym("vstore"),
																							[]any{alSym("vec"), alSym("i8"), 16},
																							alSym("to_p"),
																							8,
																							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																						},
																						[]any{
																							alSym("vstore"),
																							[]any{alSym("vec"), alSym("i8"), 16},
																							alSym("to_p"),
																							24,
																							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																						},
																					},
																					[]any{
																						alSym("if"),
																						[]any{alSym("=="), alSym("ctot"), 48},
																						[]any{
																							alSym("progn"),
																							[]any{
																								alSym("vstore"),
																								[]any{alSym("vec"), alSym("i8"), 16},
																								alSym("to_p"),
																								8,
																								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																							},
																							[]any{
																								alSym("vstore"),
																								[]any{alSym("vec"), alSym("i8"), 16},
																								alSym("to_p"),
																								24,
																								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
																							},
																							[]any{
																								alSym("store"),
																								alSym("i64"),
																								alSym("to_p"),
																								40,
																								[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
																							},
																						},
																						[]any{
																							alSym("if"),
																							[]any{alSym("u>="), alSym("ctot"), 56},
																							[]any{
																								alSym("let"),
																								[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("-"), alSym("ctot"), 16}}},
																								[]any{
																									alSym("while"),
																									[]any{alSym(">="), alSym("off"), 8},
																									[]any{
																										alSym("vstore"),
																										[]any{alSym("vec"), alSym("i8"), 16},
																										alSym("to_p"),
																										alSym("off"),
																										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("off")},
																									},
																									[]any{alSym("set!"), alSym("off"), []any{alSym("-"), alSym("off"), 16}},
																								},
																								[]any{
																									alSym("vstore"),
																									[]any{alSym("vec"), alSym("i8"), 16},
																									alSym("to_p"),
																									8,
																									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
																								},
																							},
																						},
																					},
																				},
																			},
																		},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("op"),
																		0,
																		[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, 1},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("sb")},
																		0,
																		[]any{alSym("or"), []any{alSym("ptr->i64"), alSym("to_p")}, alSym("tg")},
																	},
																	[]any{alSym("set!"), alSym("to_p"), []any{alSym("ptr+"), alSym("to_p"), alSym("ctot")}},
																},
															},
														},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("sb"), 8}},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("ptr->i64"), alSym("to_p")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_scan_obj_minor",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
				[]any{alSym("to_slot"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 0}},
					[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 8},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ov0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}},
							[]any{alSym("tg0"), alSym("i64"), []any{alSym("and"), alSym("ov0"), 7}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("tg0"), 0}, []any{alSym("!="), alSym("ov0"), 7}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("obj0"), alSym("i64"), []any{alSym("-"), alSym("ov0"), alSym("tg0")}}},
								[]any{
									alSym("if"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("obj0"), alSym("ns")}, alSym("nsz")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("pp"),
										8,
										[]any{alSym("call"), "rt_w1s_gc_copy_nursery", alSym("obj0"), alSym("tg0"), alSym("to_slot")},
									},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("ov1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}},
								[]any{alSym("tg1"), alSym("i64"), []any{alSym("and"), alSym("ov1"), 7}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("!="), alSym("tg1"), 0}, []any{alSym("!="), alSym("ov1"), 7}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("obj1"), alSym("i64"), []any{alSym("-"), alSym("ov1"), alSym("tg1")}}},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), []any{alSym("-"), alSym("obj1"), alSym("ns")}, alSym("nsz")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("pp"),
											16,
											[]any{alSym("call"), "rt_w1s_gc_copy_nursery", alSym("obj1"), alSym("tg1"), alSym("to_slot")},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("+"), alSym("p"), 24}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sub"), 24},
							[]any{alSym("=="), alSym("sub"), 40},
							[]any{alSym("=="), alSym("sub"), 120},
							[]any{alSym("=="), alSym("sub"), 152},
							[]any{alSym("=="), alSym("sub"), 176},
							[]any{alSym("=="), alSym("sub"), 200},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("ov"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}},
								[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov"), 7}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 0}, []any{alSym("!="), alSym("ov"), 7}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("ov"), alSym("tg")}}},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("pp"),
											8,
											[]any{alSym("call"), "rt_w1s_gc_copy_nursery", alSym("obj"), alSym("tg"), alSym("to_slot")},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 32},
							[]any{
								alSym("call-void"),
								"rt_w1s_gc_scan_range_minor",
								[]any{alSym("+"), alSym("p"), 32},
								[]any{alSym("+"), alSym("p"), alSym("totb")},
								alSym("ns"),
								alSym("nsz"),
								alSym("to_slot"),
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}}},
									[]any{
										alSym("call-void"),
										"rt_w1s_gc_scan_range_minor",
										[]any{alSym("+"), alSym("p"), 16},
										[]any{alSym("+"), alSym("p"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
										alSym("ns"),
										alSym("nsz"),
										alSym("to_slot"),
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 168},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("ov"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}},
											[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov"), 7}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 0}, []any{alSym("!="), alSym("ov"), 7}},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("ov"), alSym("tg")}}},
												[]any{
													alSym("if"),
													[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("pp"),
														16,
														[]any{alSym("call"), "rt_w1s_gc_copy_nursery", alSym("obj"), alSym("tg"), alSym("to_slot")},
													},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 232},
										[]any{
											alSym("call-void"),
											"rt_w1s_gc_scan_range_minor",
											[]any{alSym("+"), alSym("p"), 16},
											[]any{alSym("+"), alSym("p"), alSym("totb")},
											alSym("ns"),
											alSym("nsz"),
											alSym("to_slot"),
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("+"), alSym("p"), alSym("totb")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_scan_all_roots_minor",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
				[]any{alSym("to_slot"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur_fp"), alSym("i64"), []any{alSym("fp-get")}}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("cur_fp"), 0},
						[]any{alSym("=="), []any{alSym("and"), alSym("cur_fp"), 7}, 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("nslots"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur_fp"), 8}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("nslots"), 0},
								[]any{alSym("<"), alSym("nslots"), 65536},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("s_beg"),
										alSym("i64"),
										[]any{alSym("-"), alSym("cur_fp"), []any{alSym("*"), []any{alSym("+"), alSym("nslots"), 1}, 8}},
									},
									[]any{alSym("s_end"), alSym("i64"), []any{alSym("-"), alSym("cur_fp"), 8}},
								},
								[]any{
									alSym("call-void"),
									"rt_w1s_gc_scan_range_minor",
									alSym("s_beg"),
									alSym("s_end"),
									alSym("ns"),
									alSym("nsz"),
									alSym("to_slot"),
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur_fp"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_fp")}, 0},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("seg"), alSym("i64"), []any{alSym("tc-load"), alSym("ffi-saved-fp")}}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("seg"), 0},
						[]any{alSym("=="), []any{alSym("and"), alSym("seg"), 7}, 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sfp"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("seg")}, 8},
							},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("sfp"), 0},
								[]any{alSym("=="), []any{alSym("and"), alSym("sfp"), 7}, 0},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nslots"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sfp"), 8}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">"), alSym("nslots"), 0},
										[]any{alSym("<"), alSym("nslots"), 65536},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("s_beg"),
												alSym("i64"),
												[]any{alSym("-"), alSym("sfp"), []any{alSym("*"), []any{alSym("+"), alSym("nslots"), 1}, 8}},
											},
											[]any{alSym("s_end"), alSym("i64"), []any{alSym("-"), alSym("sfp"), 8}},
										},
										[]any{
											alSym("call-void"),
											"rt_w1s_gc_scan_range_minor",
											alSym("s_beg"),
											alSym("s_end"),
											alSym("ns"),
											alSym("nsz"),
											alSym("to_slot"),
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("sfp"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sfp")}, 0},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("seg"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("seg")}, 0},
					},
				},
			},
			[]any{
				alSym("call-void"),
				"rt_w1s_gc_scan_range_minor",
				[]any{alSym("+"), alSym("tc"), 232},
				[]any{alSym("+"), alSym("tc"), 264},
				alSym("ns"),
				alSym("nsz"),
				alSym("to_slot"),
			},
			[]any{
				alSym("call-void"),
				"rt_w1s_gc_scan_range_minor",
				[]any{alSym("+"), alSym("tc"), 65480},
				[]any{alSym("+"), alSym("tc"), 65488},
				alSym("ns"),
				alSym("nsz"),
				alSym("to_slot"),
			},
			[]any{
				alSym("call-void"),
				"rt_w1s_gc_scan_range_minor",
				[]any{alSym("+"), alSym("tc"), 69744},
				[]any{alSym("+"), alSym("tc"), 69800},
				alSym("ns"),
				alSym("nsz"),
				alSym("to_slot"),
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("jrs"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
							0,
						},
					},
					[]any{
						alSym("jre"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
							0,
						},
					},
					[]any{
						alSym("jrs2"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
							0,
						},
					},
					[]any{
						alSym("jre2"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("jrs"), 0},
						[]any{alSym("u<"), alSym("jrs"), alSym("jre")},
					},
					[]any{
						alSym("call-void"),
						"rt_w1s_gc_scan_range_minor",
						alSym("jrs"),
						alSym("jre"),
						alSym("ns"),
						alSym("nsz"),
						alSym("to_slot"),
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("jrs2"), 0},
						[]any{alSym("u<"), alSym("jrs2"), alSym("jre2")},
					},
					[]any{
						alSym("call-void"),
						"rt_w1s_gc_scan_range_minor",
						alSym("jrs2"),
						alSym("jre2"),
						alSym("ns"),
						alSym("nsz"),
						alSym("to_slot"),
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("jnode"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
								0,
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("jnode"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cs"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jnode"), 33554408}},
										0,
									},
								},
								[]any{
									alSym("ce"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jnode"), 33554416}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u<"), alSym("cs"), alSym("ce")},
									[]any{alSym("!="), alSym("cs"), alSym("jrs")},
									[]any{alSym("!="), alSym("cs"), alSym("jrs2")},
								},
								[]any{
									alSym("call-void"),
									"rt_w1s_gc_scan_range_minor",
									alSym("cs"),
									alSym("ce"),
									alSym("ns"),
									alSym("nsz"),
									alSym("to_slot"),
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("jnode"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jnode"), 33554424}},
								0,
							},
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("eargc"), alSym("i64"), []any{alSym("tc-load"), alSym("extra-argc")}}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("eargc"), 0},
					[]any{
						alSym("call-void"),
						"rt_w1s_gc_scan_range_minor",
						[]any{alSym("+"), alSym("tc"), 512},
						[]any{alSym("+"), alSym("tc"), []any{alSym("+"), 512, []any{alSym("*"), alSym("eargc"), 8}}},
						alSym("ns"),
						alSym("nsz"),
						alSym("to_slot"),
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("non-main")}, 0},
				[]any{
					alSym("progn"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sr_s"), alSym("i64"), []any{alSym("sym-addr"), "rt_static_roots_start"}},
							[]any{alSym("sr_e"), alSym("i64"), []any{alSym("sym-addr"), "rt_static_roots_end"}},
							[]any{alSym("mg_s"), alSym("i64"), []any{alSym("sym-addr"), "xa_mut_globals_start"}},
							[]any{alSym("mg_e"), alSym("i64"), []any{alSym("sym-addr"), "xa_mut_globals_end"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("sr_s"), alSym("sr_e")},
							[]any{
								alSym("call-void"),
								"rt_w1s_gc_scan_range_minor",
								alSym("sr_s"),
								alSym("sr_e"),
								alSym("ns"),
								alSym("nsz"),
								alSym("to_slot"),
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("mg_s"), alSym("mg_e")},
							[]any{
								alSym("call-void"),
								"rt_w1s_gc_scan_range_minor",
								alSym("mg_s"),
								alSym("mg_e"),
								alSym("ns"),
								alSym("nsz"),
								alSym("to_slot"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
								0,
							},
							0,
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("cg_s"), alSym("i64"), []any{alSym("sym-addr"), "xa_const_globals_start"}},
								[]any{alSym("cg_e"), alSym("i64"), []any{alSym("sym-addr"), "xa_const_globals_end"}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("cg_s"), alSym("cg_e")},
								[]any{
									alSym("call-void"),
									"rt_w1s_gc_scan_range_minor",
									alSym("cg_s"),
									alSym("cg_e"),
									alSym("ns"),
									alSym("nsz"),
									alSym("to_slot"),
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("rcnt"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-count")}},
					[]any{alSym("rbuf"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-buf")}},
					[]any{alSym("ri"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("!="), alSym("rbuf"), 0}, []any{alSym(">"), alSym("rcnt"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("ri"), alSym("rcnt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("slot_addr"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rbuf")}, alSym("ri"), 8, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("slot_addr"), 1}, 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("wob"), alSym("i64"), []any{alSym("-"), alSym("slot_addr"), 1}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("and"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wob")}, 0},
												1,
											},
											0,
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("_wnx"),
													alSym("i64"),
													[]any{
														alSym("call"),
														"rt_w1s_gc_scan_obj_minor",
														alSym("wob"),
														alSym("ns"),
														alSym("nsz"),
														alSym("to_slot"),
													},
												},
											},
											[]any{alSym("set!"), alSym("_wnx"), 0},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ov"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot_addr")}, 0},
										},
										[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("ov"), 7}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 0}, []any{alSym("!="), alSym("ov"), 7}},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("ov"), alSym("tg")}}},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("slot_addr")},
													0,
													[]any{alSym("call"), "rt_w1s_gc_copy_nursery", alSym("obj"), alSym("tg"), alSym("to_slot")},
												},
											},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_sweep_syms_2gen",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("ne"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("oe"), alSym("i64")},
				[]any{alSym("is_maj"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("prev_addr"), alSym("i64"), []any{alSym("+"), alSym("tc"), 104}},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-head")}},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ns"), 0},
								[]any{alSym("u>"), alSym("ne"), alSym("ns")},
							},
							[]any{alSym("-"), alSym("ne"), alSym("ns")},
							0,
						},
					},
					[]any{
						alSym("osz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("is_maj"), 0},
								[]any{alSym("!="), alSym("os"), 0},
								[]any{alSym("u>"), alSym("oe"), alSym("os")},
							},
							[]any{alSym("-"), alSym("oe"), alSym("os")},
							0,
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("nxt"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 24}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("cur"), alSym("ns")}, alSym("nsz")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("cur"), alSym("os")}, alSym("osz")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hdr"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("moved"), alSym("i64"), []any{alSym("-"), alSym("hdr"), 1}}},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("prev_addr")},
											0,
											alSym("moved"),
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("moved"), 24}},
											0,
											alSym("nxt"),
										},
										[]any{alSym("set!"), alSym("prev_addr"), []any{alSym("+"), alSym("moved"), 24}},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("prev_addr")},
											0,
											alSym("nxt"),
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("wsp"),
													alSym("ptr"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_weak_swept"}},
												},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("wsp"),
												0,
												[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("wsp"), 0}, 1},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("prev_addr"), []any{alSym("+"), alSym("cur"), 24}},
						},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{
					alSym("if"),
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
					[]any{
						alSym("let"),
						[]any{[]any{alSym("dirty"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-dirty")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("dirty"), 1}, 0},
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("is_maj"), 0},
									[]any{alSym("!="), []any{alSym("and"), alSym("dirty"), 2}, 0},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("bkts"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
											0,
										},
									},
									[]any{alSym("bend"), alSym("i64"), []any{alSym("+"), alSym("bkts"), 131072}},
									[]any{alSym("bp"), alSym("i64"), alSym("bkts")},
									[]any{alSym("any_surv"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("bp"), alSym("bend")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("scur"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("scur"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("pa"), alSym("i64"), alSym("bp")}},
												[]any{
													alSym("while"),
													[]any{alSym("!="), alSym("scur"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("snxt"),
																alSym("i64"),
																[]any{
																	alSym("load"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("scur"), 24}},
																	0,
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("u<"), []any{alSym("-"), alSym("scur"), alSym("ns")}, alSym("nsz")},
																[]any{alSym("u<"), []any{alSym("-"), alSym("scur"), alSym("os")}, alSym("osz")},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("hdr"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scur")}, 0},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
																	[]any{
																		alSym("let"),
																		[]any{[]any{alSym("moved"), alSym("i64"), []any{alSym("-"), alSym("hdr"), 1}}},
																		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0, alSym("moved")},
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("moved"), 24}},
																			0,
																			alSym("snxt"),
																		},
																		[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("moved"), 24}},
																		[]any{alSym("set!"), alSym("any_surv"), 1},
																	},
																	[]any{
																		alSym("progn"),
																		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0, alSym("snxt")},
																		[]any{
																			alSym("let"),
																			[]any{
																				[]any{
																					alSym("wsp"),
																					alSym("ptr"),
																					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_weak_swept"}},
																				},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("wsp"),
																				0,
																				[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("wsp"), 0}, 1},
																			},
																		},
																	},
																},
															},
															[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("scur"), 24}},
														},
														[]any{alSym("set!"), alSym("scur"), alSym("snxt")},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("bp"), []any{alSym("+"), alSym("bp"), 8}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("is_maj"), 0},
									[]any{
										alSym("tc-store"),
										alSym("weak-sym-dirty"),
										[]any{alSym("if"), []any{alSym("!="), alSym("any_surv"), 0}, 2, 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("old-start")}, 0},
										[]any{
											alSym("tc-store"),
											alSym("weak-sym-dirty"),
											[]any{alSym("if"), []any{alSym("!="), alSym("any_surv"), 0}, 1, 0},
										},
										[]any{
											alSym("tc-store"),
											alSym("weak-sym-dirty"),
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("!="), alSym("any_surv"), 0},
													[]any{alSym("!="), []any{alSym("and"), alSym("dirty"), 2}, 0},
												},
												2,
												0,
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
			"rt_gc_scan_obj",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("from_s"), alSym("i64")},
				[]any{alSym("from_e"), alSym("i64")},
				[]any{alSym("to_ptr_slot"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_w1s_gc_scan_obj_2gen",
				alSym("p"),
				alSym("from_s"),
				alSym("from_e"),
				0,
				0,
				alSym("to_ptr_slot"),
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_gc_scan_all_roots",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("ne"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("oe"), alSym("i64")},
				[]any{alSym("to_slot"), alSym("i64")},
				[]any{alSym("is_maj"), alSym("i64")},
				[]any{alSym("scan_rem"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur_fp"), alSym("i64"), []any{alSym("fp-get")}}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("cur_fp"), 0},
						[]any{alSym("=="), []any{alSym("and"), alSym("cur_fp"), 7}, 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("nslots"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur_fp"), 8}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("nslots"), 0},
								[]any{alSym("<"), alSym("nslots"), 65536},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("s_beg"),
										alSym("i64"),
										[]any{alSym("-"), alSym("cur_fp"), []any{alSym("*"), []any{alSym("+"), alSym("nslots"), 1}, 8}},
									},
									[]any{alSym("s_end"), alSym("i64"), []any{alSym("-"), alSym("cur_fp"), 8}},
								},
								[]any{
									alSym("call-void"),
									"rt_w1s_gc_scan_range_2gen",
									alSym("s_beg"),
									alSym("s_end"),
									alSym("ns"),
									alSym("ne"),
									alSym("os"),
									alSym("oe"),
									alSym("to_slot"),
									alSym("is_maj"),
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur_fp"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_fp")}, 0},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("seg"), alSym("i64"), []any{alSym("tc-load"), alSym("ffi-saved-fp")}}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("seg"), 0},
						[]any{alSym("=="), []any{alSym("and"), alSym("seg"), 7}, 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sfp"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("seg")}, 8},
							},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("sfp"), 0},
								[]any{alSym("=="), []any{alSym("and"), alSym("sfp"), 7}, 0},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nslots"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sfp"), 8}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">"), alSym("nslots"), 0},
										[]any{alSym("<"), alSym("nslots"), 65536},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("s_beg"),
												alSym("i64"),
												[]any{alSym("-"), alSym("sfp"), []any{alSym("*"), []any{alSym("+"), alSym("nslots"), 1}, 8}},
											},
											[]any{alSym("s_end"), alSym("i64"), []any{alSym("-"), alSym("sfp"), 8}},
										},
										[]any{
											alSym("call-void"),
											"rt_w1s_gc_scan_range_2gen",
											alSym("s_beg"),
											alSym("s_end"),
											alSym("ns"),
											alSym("ne"),
											alSym("os"),
											alSym("oe"),
											alSym("to_slot"),
											alSym("is_maj"),
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("sfp"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sfp")}, 0},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("seg"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("seg")}, 0},
					},
				},
			},
			[]any{
				alSym("call-void"),
				"rt_w1s_gc_scan_range_2gen",
				[]any{alSym("+"), alSym("tc"), 232},
				[]any{alSym("+"), alSym("tc"), 264},
				alSym("ns"),
				alSym("ne"),
				alSym("os"),
				alSym("oe"),
				alSym("to_slot"),
				alSym("is_maj"),
			},
			[]any{
				alSym("call-void"),
				"rt_w1s_gc_scan_range_2gen",
				[]any{alSym("+"), alSym("tc"), 65480},
				[]any{alSym("+"), alSym("tc"), 65488},
				alSym("ns"),
				alSym("ne"),
				alSym("os"),
				alSym("oe"),
				alSym("to_slot"),
				alSym("is_maj"),
			},
			[]any{
				alSym("call-void"),
				"rt_w1s_gc_scan_range_2gen",
				[]any{alSym("+"), alSym("tc"), 69744},
				[]any{alSym("+"), alSym("tc"), 69800},
				alSym("ns"),
				alSym("ne"),
				alSym("os"),
				alSym("oe"),
				alSym("to_slot"),
				alSym("is_maj"),
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("jrs"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
							0,
						},
					},
					[]any{
						alSym("jre"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
							0,
						},
					},
					[]any{
						alSym("jrs2"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
							0,
						},
					},
					[]any{
						alSym("jre2"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("jrs"), 0},
						[]any{alSym("u<"), alSym("jrs"), alSym("jre")},
					},
					[]any{
						alSym("call-void"),
						"rt_w1s_gc_scan_range_2gen",
						alSym("jrs"),
						alSym("jre"),
						alSym("ns"),
						alSym("ne"),
						alSym("os"),
						alSym("oe"),
						alSym("to_slot"),
						alSym("is_maj"),
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("jrs2"), 0},
						[]any{alSym("u<"), alSym("jrs2"), alSym("jre2")},
					},
					[]any{
						alSym("call-void"),
						"rt_w1s_gc_scan_range_2gen",
						alSym("jrs2"),
						alSym("jre2"),
						alSym("ns"),
						alSym("ne"),
						alSym("os"),
						alSym("oe"),
						alSym("to_slot"),
						alSym("is_maj"),
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("jnode"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
								0,
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("jnode"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cs"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jnode"), 33554408}},
										0,
									},
								},
								[]any{
									alSym("ce"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jnode"), 33554416}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u<"), alSym("cs"), alSym("ce")},
									[]any{alSym("!="), alSym("cs"), alSym("jrs")},
									[]any{alSym("!="), alSym("cs"), alSym("jrs2")},
								},
								[]any{
									alSym("call-void"),
									"rt_w1s_gc_scan_range_2gen",
									alSym("cs"),
									alSym("ce"),
									alSym("ns"),
									alSym("ne"),
									alSym("os"),
									alSym("oe"),
									alSym("to_slot"),
									alSym("is_maj"),
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("jnode"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jnode"), 33554424}},
								0,
							},
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("eargc"), alSym("i64"), []any{alSym("tc-load"), alSym("extra-argc")}}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("eargc"), 0},
					[]any{
						alSym("call-void"),
						"rt_w1s_gc_scan_range_2gen",
						[]any{alSym("+"), alSym("tc"), 512},
						[]any{alSym("+"), alSym("tc"), []any{alSym("+"), 512, []any{alSym("*"), alSym("eargc"), 8}}},
						alSym("ns"),
						alSym("ne"),
						alSym("os"),
						alSym("oe"),
						alSym("to_slot"),
						alSym("is_maj"),
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("non-main")}, 0},
				[]any{
					alSym("progn"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sr_s"), alSym("i64"), []any{alSym("sym-addr"), "rt_static_roots_start"}},
							[]any{alSym("sr_e"), alSym("i64"), []any{alSym("sym-addr"), "rt_static_roots_end"}},
							[]any{alSym("mg_s"), alSym("i64"), []any{alSym("sym-addr"), "xa_mut_globals_start"}},
							[]any{alSym("mg_e"), alSym("i64"), []any{alSym("sym-addr"), "xa_mut_globals_end"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("sr_s"), alSym("sr_e")},
							[]any{
								alSym("call-void"),
								"rt_w1s_gc_scan_range_2gen",
								alSym("sr_s"),
								alSym("sr_e"),
								alSym("ns"),
								alSym("ne"),
								alSym("os"),
								alSym("oe"),
								alSym("to_slot"),
								alSym("is_maj"),
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("mg_s"), alSym("mg_e")},
							[]any{
								alSym("call-void"),
								"rt_w1s_gc_scan_range_2gen",
								alSym("mg_s"),
								alSym("mg_e"),
								alSym("ns"),
								alSym("ne"),
								alSym("os"),
								alSym("oe"),
								alSym("to_slot"),
								alSym("is_maj"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
								0,
							},
							0,
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("cg_s"), alSym("i64"), []any{alSym("sym-addr"), "xa_const_globals_start"}},
								[]any{alSym("cg_e"), alSym("i64"), []any{alSym("sym-addr"), "xa_const_globals_end"}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("cg_s"), alSym("cg_e")},
								[]any{
									alSym("call-void"),
									"rt_w1s_gc_scan_range_2gen",
									alSym("cg_s"),
									alSym("cg_e"),
									alSym("ns"),
									alSym("ne"),
									alSym("os"),
									alSym("oe"),
									alSym("to_slot"),
									alSym("is_maj"),
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("scan_rem"), 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("rcnt"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-count")}},
						[]any{alSym("rbuf"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-buf")}},
						[]any{alSym("ri"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("rbuf"), 0}, []any{alSym(">"), alSym("rcnt"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("ri"), alSym("rcnt")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("slot_addr"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rbuf")}, alSym("ri"), 8, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("slot_addr"), 1}, 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("wob"), alSym("i64"), []any{alSym("-"), alSym("slot_addr"), 1}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("is_maj"), 0},
												[]any{
													alSym("=="),
													[]any{
														alSym("and"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wob")}, 0},
														1,
													},
													0,
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("_wnx"),
														alSym("i64"),
														[]any{
															alSym("call"),
															"rt_w1s_gc_scan_obj_2gen",
															alSym("wob"),
															alSym("ns"),
															alSym("ne"),
															alSym("os"),
															alSym("oe"),
															alSym("to_slot"),
															alSym("is_maj"),
														},
													},
												},
												[]any{alSym("set!"), alSym("_wnx"), 0},
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ov"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot_addr")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), []any{alSym("and"), alSym("ov"), 7}, 0},
												[]any{alSym("!="), alSym("ov"), 7},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("nv"),
														alSym("i64"),
														[]any{
															alSym("call"),
															"rt_w1s_gc_copy_2gen",
															alSym("ov"),
															alSym("ns"),
															alSym("ne"),
															alSym("os"),
															alSym("oe"),
															alSym("to_slot"),
															alSym("is_maj"),
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("nv"), alSym("ov")},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("slot_addr")},
														0,
														alSym("nv"),
													},
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_gc_run",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("sz0"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sz0"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("ne"), alSym("ns")},
								[]any{alSym("-"), alSym("ne"), alSym("ns")},
								65536,
							},
							alSym("sz0"),
						},
					},
					[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{
						alSym("used_n"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ns"), 0},
								[]any{alSym("u>="), alSym("cur_hp"), alSym("ns")},
							},
							[]any{alSym("-"), alSym("cur_hp"), alSym("ns")},
							0,
						},
					},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
					[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
					[]any{alSym("ob"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
					[]any{alSym("alt_s"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
					[]any{alSym("alt_e"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
					[]any{alSym("maj_req"), alSym("i64"), []any{alSym("tc-load"), alSym("is-major")}},
				},
				[]any{alSym("tc-store"), alSym("is-major"), 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("and"), alSym("alt_s"), 1}, 0},
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("os"), 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_w1s_ring_ok", alSym("ns")}, 0},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_ring_leave", alSym("os"), alSym("oe")},
						[]any{alSym("set!"), alSym("alt_s"), 0},
						[]any{alSym("set!"), alSym("alt_e"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("maj_req"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
									0,
								},
								0,
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("sb_bytes"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
											0,
										},
									},
									[]any{
										alSym("sb_cnt"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
											0,
										},
									},
									[]any{
										alSym("sb_thresh"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("u>"), alSym("nsz"), 16777216}, alSym("nsz"), 16777216},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>="), alSym("sb_bytes"), alSym("sb_thresh")},
										[]any{alSym("u>="), alSym("sb_cnt"), 128},
									},
									[]any{alSym("set!"), alSym("maj_req"), 1},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ftab"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("maj_req"), 0},
									[]any{alSym("!="), alSym("ftab"), 0},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("flen"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ftab")}, 8},
										},
										[]any{
											alSym("fhd"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ftab")}, 24},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{
												alSym("and"),
												[]any{alSym(">="), alSym("flen"), 64},
												[]any{alSym(">="), alSym("flen"), []any{alSym("shl"), []any{alSym("shr"), alSym("fhd"), 32}, 1}},
											},
											[]any{alSym(">="), []any{alSym("and"), alSym("fhd"), 4294967295}, 64},
										},
										[]any{alSym("set!"), alSym("maj_req"), 1},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("tc-store"),
					alSym("gc-bytes-alloc"),
					[]any{alSym("+"), []any{alSym("tc-load"), alSym("gc-bytes-alloc")}, alSym("used_n")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("os"), 0},
						[]any{alSym("!="), alSym("ns"), 0},
						[]any{alSym("=="), alSym("maj_req"), 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("init_osz"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
										[]any{alSym("u>="), alSym("nsz"), 1048576},
									},
									[]any{alSym("shl"), alSym("nsz"), 1},
									[]any{alSym("if"), []any{alSym("u<"), alSym("nsz"), 65536}, 65536, alSym("nsz")},
								},
							},
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("init_osz"), 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{
								alSym("progn"),
								[]any{alSym("tc-store"), alSym("is-major"), 0},
								[]any{alSym("call-void"), "rt_gc_oom"},
								[]any{alSym("ret")},
							},
						},
						[]any{alSym("tc-store"), alSym("old-start"), alSym("m")},
						[]any{alSym("tc-store"), alSym("old-bump"), alSym("m")},
						[]any{alSym("tc-store"), alSym("old-end"), []any{alSym("+"), alSym("m"), alSym("init_osz")}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("semi-size")}, 0},
							[]any{alSym("tc-store"), alSym("semi-size"), alSym("init_osz")},
						},
						[]any{alSym("set!"), alSym("os"), alSym("m")},
						[]any{alSym("set!"), alSym("ob"), alSym("m")},
						[]any{alSym("set!"), alSym("oe"), []any{alSym("+"), alSym("m"), alSym("init_osz")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("=="), alSym("os"), 0}, []any{alSym("=="), alSym("ns"), 0}},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("to_s"), alSym("i64"), alSym("alt_s")},
							[]any{alSym("to_e"), alSym("i64"), alSym("alt_e")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("to_s"), 0},
								[]any{alSym("u<"), []any{alSym("-"), alSym("to_e"), alSym("to_s")}, alSym("nsz")},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
								[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("to_s"), 0},
										[]any{alSym("u>"), alSym("to_e"), alSym("to_s")},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("to_s"),
										[]any{alSym("-"), alSym("to_e"), alSym("to_s")},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("mmap"), 0, alSym("nsz"), 3, 34, -1, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
										[]any{
											alSym("progn"),
											[]any{alSym("tc-store"), alSym("is-major"), 0},
											[]any{alSym("call-void"), "rt_gc_oom"},
											[]any{alSym("ret")},
										},
									},
									[]any{alSym("set!"), alSym("to_s"), alSym("m")},
									[]any{alSym("set!"), alSym("to_e"), []any{alSym("+"), alSym("m"), alSym("nsz")}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("to_slot"), alSym("i64"), []any{alSym("+"), alSym("tc"), 56}}},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("to_slot")},
								0,
								alSym("to_s"),
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("new_hp"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_slot")}, 0},
									},
								},
								[]any{alSym("tc-store"), alSym("nursery-start"), alSym("to_s")},
								[]any{alSym("tc-store"), alSym("nursery-end"), alSym("to_e")},
								[]any{alSym("tc-store"), alSym("nursery-size"), []any{alSym("-"), alSym("to_e"), alSym("to_s")}},
								[]any{alSym("tc-store"), alSym("old-alt-start"), alSym("ns")},
								[]any{alSym("tc-store"), alSym("old-alt-end"), alSym("ne")},
								[]any{alSym("tc-store"), alSym("old-bump"), 0},
								[]any{alSym("tc-store"), alSym("remset-count"), 0},
								[]any{
									alSym("tc-store"),
									alSym("gc-minor-cnt"),
									[]any{alSym("+"), []any{alSym("tc-load"), alSym("gc-minor-cnt")}, 1},
								},
								[]any{
									alSym("tc-store"),
									alSym("gc-bytes-live"),
									[]any{alSym("-"), alSym("new_hp"), alSym("to_s")},
								},
								[]any{alSym("hp-set"), alSym("new_hp")},
								[]any{alSym("hl-set"), alSym("to_e")},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
											0,
											alSym("to_e"),
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
											0,
											alSym("new_hp"),
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
											0,
											alSym("new_hp"),
										},
									},
								},
								[]any{alSym("call-void"), "rt_w1s_sync_arenas", alSym("tc"), alSym("new_hp")},
								[]any{alSym("ret")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("maj_req"), 0},
						[]any{alSym("!="), alSym("ns"), 0},
						[]any{alSym("!="), alSym("os"), 0},
						[]any{alSym("u<="), []any{alSym("+"), alSym("ob"), alSym("used_n")}, alSym("oe")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("to_slot"), alSym("i64"), []any{alSym("+"), alSym("tc"), 56}},
							[]any{alSym("scan_s"), alSym("i64"), alSym("ob")},
							[]any{
								alSym("nsz_cur"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("ne"), alSym("ns")},
									[]any{alSym("-"), alSym("ne"), alSym("ns")},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ob"), alSym("os")},
							[]any{
								alSym("call-void"),
								"rt_w1s_thp_hint_heap",
								alSym("os"),
								[]any{alSym("-"), alSym("oe"), alSym("os")},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1s_gc_scan_all_roots_minor",
							alSym("tc"),
							alSym("ns"),
							alSym("nsz_cur"),
							alSym("to_slot"),
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("new_ob"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1s_gc_scan_minor_loop",
										alSym("scan_s"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("to_slot")}, 0},
										alSym("ns"),
										alSym("nsz_cur"),
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("to_slot")},
								0,
								alSym("new_ob"),
							},
							[]any{
								alSym("call-void"),
								"rt_w1s_gc_sweep_syms_2gen",
								alSym("tc"),
								alSym("ns"),
								alSym("ne"),
								0,
								0,
								0,
							},
							[]any{
								alSym("call-void"),
								"rt_w1s_fut_weak_sweep",
								alSym("tc"),
								alSym("ns"),
								alSym("ne"),
								alSym("os"),
								alSym("oe"),
								0,
							},
							[]any{alSym("tc-store"), alSym("remset-count"), 0},
							[]any{
								alSym("tc-store"),
								alSym("gc-minor-cnt"),
								[]any{alSym("+"), []any{alSym("tc-load"), alSym("gc-minor-cnt")}, 1},
							},
							[]any{
								alSym("tc-store"),
								alSym("gc-bytes-live"),
								[]any{alSym("-"), alSym("new_ob"), alSym("os")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("alt_s"), 0},
									[]any{alSym("=="), []any{alSym("and"), alSym("alt_s"), 1}, 0},
									[]any{alSym("!="), alSym("alt_s"), alSym("os")},
									[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("u>"), []any{alSym("-"), alSym("alt_e"), alSym("alt_s")}, alSym("nsz")},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w1s_nursery_unmap", alSym("ns"), alSym("ne")},
											[]any{alSym("set!"), alSym("ns"), alSym("alt_s")},
											[]any{alSym("set!"), alSym("ne"), alSym("alt_e")},
											[]any{alSym("tc-store"), alSym("nursery-start"), alSym("alt_s")},
											[]any{alSym("tc-store"), alSym("nursery-end"), alSym("alt_e")},
											[]any{
												alSym("tc-store"),
												alSym("nursery-size"),
												[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
											},
										},
										[]any{
											alSym("sys-void"),
											alSym("munmap"),
											alSym("alt_s"),
											[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
										},
									},
									[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
									[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
								},
							},
							[]any{
								alSym("set!"),
								alSym("ne"),
								[]any{alSym("call"), "rt_w1s_nursery_soft_end", alSym("ns"), alSym("ne")},
							},
							[]any{alSym("tc-store"), alSym("nursery-end"), alSym("ne")},
							[]any{alSym("hp-set"), alSym("ns")},
							[]any{alSym("hl-set"), alSym("ne")},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
										0,
										alSym("ne"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
										0,
										alSym("ns"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
										0,
										alSym("ns"),
									},
								},
							},
							[]any{alSym("call-void"), "rt_w1s_sync_arenas", alSym("tc"), alSym("ns")},
							[]any{alSym("ret")},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("old_used"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("u>="), alSym("ob"), alSym("os")},
								[]any{alSym("-"), alSym("ob"), alSym("os")},
								0,
							},
						},
						[]any{
							alSym("extra_need"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym(">"), alSym("maj_req"), 1}, alSym("maj_req"), 0},
						},
						[]any{
							alSym("need0"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), []any{alSym("+"), alSym("old_used"), alSym("used_n")}, alSym("extra_need")},
								4096,
							},
						},
						[]any{alSym("room"), alSym("i64"), []any{alSym("call"), "rt_w1s_req_room", alSym("extra_need")}},
						[]any{
							alSym("need"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("room"), alSym("need0")},
								alSym("room"),
								alSym("need0"),
							},
						},
						[]any{alSym("semi0"), alSym("i64"), []any{alSym("tc-load"), alSym("semi-size")}},
						[]any{
							alSym("new_sz"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("u<"), []any{alSym("+"), alSym("semi0"), alSym("nsz")}, 65536},
								65536,
								[]any{alSym("+"), alSym("semi0"), alSym("nsz")},
							},
						},
						[]any{alSym("ring_keep"), alSym("i64"), []any{alSym("and"), alSym("alt_s"), 1}},
						[]any{alSym("ring_use"), alSym("i64"), 0},
						[]any{alSym("new_old"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("new_sz"), alSym("need")},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("new_sz"), 4294967296},
							[]any{
								alSym("progn"),
								[]any{alSym("tc-store"), alSym("is-major"), 0},
								[]any{alSym("call-void"), "rt_gc_oom"},
								[]any{alSym("ret")},
							},
						},
						[]any{alSym("set!"), alSym("new_sz"), []any{alSym("shl"), alSym("new_sz"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("ring_keep"), 0},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("new_sz"), 1073741824},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("new_old"), []any{alSym("and"), alSym("alt_s"), -2}},
								[]any{alSym("set!"), alSym("ring_use"), 1},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_ring_leave", alSym("os"), alSym("oe")},
								[]any{alSym("set!"), alSym("ring_keep"), 0},
								[]any{alSym("set!"), alSym("alt_s"), 0},
								[]any{alSym("set!"), alSym("alt_e"), 0},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("new_old"), 0},
							[]any{alSym("=="), alSym("alt_s"), 0},
							[]any{alSym("u<="), alSym("new_sz"), 1073741824},
							[]any{alSym("!="), []any{alSym("call"), "rt_w1s_ring_ok", alSym("ns")}, 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rm"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("mmap"), 0, 1073741824, 3, 16418, -1, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym(">"), alSym("rm"), 0}, []any{alSym("u<="), alSym("rm"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("new_old"), alSym("rm")},
									[]any{alSym("set!"), alSym("ring_use"), 1},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("new_old"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("new_old"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("new_sz"), 3, 34, -1, 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<="), alSym("new_old"), 0},
									[]any{alSym("u>"), alSym("new_old"), -4096},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("min_sz"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("arch-id")}, 1},
												[]any{alSym("and"), []any{alSym("+"), alSym("need0"), 16383}, -16384},
												[]any{alSym("and"), []any{alSym("+"), alSym("need0"), 4095}, -4096},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("min_sz"), alSym("new_sz")},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("new_sz"), alSym("min_sz")},
											[]any{
												alSym("set!"),
												alSym("new_old"),
												[]any{alSym("sys"), alSym("mmap"), 0, alSym("new_sz"), 3, 34, -1, 0},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<="), alSym("new_old"), 0},
									[]any{alSym("u>"), alSym("new_old"), -4096},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("tc-store"), alSym("is-major"), 0},
									[]any{alSym("call-void"), "rt_gc_oom"},
									[]any{alSym("ret")},
								},
							},
						},
					},
					[]any{alSym("call-void"), "rt_w1s_thp_hint_heap", alSym("new_old"), alSym("new_sz")},
					[]any{
						alSym("progn"),
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tmp_slot"), alSym("ptr"), []any{alSym("alloca"), 8}},
								[]any{alSym("to_slot"), alSym("i64"), []any{alSym("ptr->i64"), alSym("tmp_slot")}},
								[]any{
									alSym("nsz_cur"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("ns"), 0},
											[]any{alSym("u>"), alSym("ne"), alSym("ns")},
										},
										[]any{alSym("-"), alSym("ne"), alSym("ns")},
										0,
									},
								},
								[]any{
									alSym("osz_cur"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("os"), 0},
											[]any{alSym("u>"), alSym("oe"), alSym("os")},
										},
										[]any{alSym("-"), alSym("oe"), alSym("os")},
										0,
									},
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("tmp_slot"), 0, alSym("new_old")},
							[]any{
								alSym("call-void"),
								"rt_w1s_gc_scan_all_roots",
								alSym("tc"),
								alSym("ns"),
								alSym("ne"),
								alSym("os"),
								alSym("oe"),
								alSym("to_slot"),
								1,
								0,
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("to_p0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("tmp_slot"), 0}},
									[]any{
										alSym("final_to"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
													0,
												},
												0,
											},
											[]any{
												alSym("call"),
												"rt_w1s_gc_scan_major_loop",
												alSym("new_old"),
												alSym("to_p0"),
												alSym("ns"),
												alSym("nsz_cur"),
												alSym("os"),
												alSym("osz_cur"),
											},
											[]any{
												alSym("call"),
												"rt_w1s_gc_scan_major_loop_sbin",
												alSym("new_old"),
												alSym("to_p0"),
												alSym("ns"),
												alSym("nsz_cur"),
												alSym("os"),
												alSym("osz_cur"),
											},
										},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_w1s_gc_sweep_syms_2gen",
									alSym("tc"),
									alSym("ns"),
									alSym("ne"),
									alSym("os"),
									alSym("oe"),
									1,
								},
								[]any{
									alSym("call-void"),
									"rt_w1s_fut_weak_sweep",
									alSym("tc"),
									alSym("ns"),
									alSym("ne"),
									alSym("os"),
									alSym("oe"),
									1,
								},
								[]any{alSym("call-void"), "rt_w1s_sbin_sweep", alSym("tc")},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("os"), 0},
										[]any{alSym("u>"), alSym("oe"), alSym("os")},
										[]any{alSym("=="), alSym("ring_keep"), 0},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("os"),
										[]any{alSym("-"), alSym("oe"), alSym("os")},
									},
								},
								[]any{alSym("tc-store"), alSym("old-start"), alSym("new_old")},
								[]any{alSym("tc-store"), alSym("old-end"), []any{alSym("+"), alSym("new_old"), alSym("new_sz")}},
								[]any{alSym("tc-store"), alSym("old-bump"), alSym("final_to")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("live_o"), alSym("i64"), []any{alSym("-"), alSym("final_to"), alSym("new_old")}},
										[]any{alSym("s_need"), alSym("i64"), []any{alSym("shl"), alSym("live_o"), 1}},
										[]any{
											alSym("s_cur"),
											alSym("i64"),
											[]any{alSym("if"), []any{alSym("=="), alSym("semi0"), 0}, alSym("new_sz"), alSym("semi0")},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("u<="), alSym("s_cur"), alSym("s_need")},
										[]any{alSym("set!"), alSym("s_cur"), []any{alSym("shl"), alSym("s_cur"), 1}},
									},
									[]any{alSym("tc-store"), alSym("semi-size"), alSym("s_cur")},
									[]any{alSym("tc-store"), alSym("gc-bytes-live"), alSym("live_o")},
								},
								[]any{alSym("tc-store"), alSym("remset-count"), 0},
								[]any{
									alSym("tc-store"),
									alSym("gc-major-cnt"),
									[]any{alSym("+"), []any{alSym("tc-load"), alSym("gc-major-cnt")}, 1},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("alt_s"), 0},
										[]any{alSym("=="), alSym("ring_keep"), 0},
										[]any{alSym("!="), alSym("alt_s"), alSym("os")},
										[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("ns"), 0},
											[]any{alSym("u>"), []any{alSym("-"), alSym("alt_e"), alSym("alt_s")}, alSym("nsz")},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w1s_nursery_unmap", alSym("ns"), alSym("ne")},
											[]any{alSym("set!"), alSym("ns"), alSym("alt_s")},
											[]any{alSym("set!"), alSym("ne"), alSym("alt_e")},
											[]any{alSym("tc-store"), alSym("nursery-start"), alSym("alt_s")},
											[]any{alSym("tc-store"), alSym("nursery-end"), alSym("alt_e")},
											[]any{
												alSym("tc-store"),
												alSym("nursery-size"),
												[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
											},
										},
										[]any{
											alSym("sys-void"),
											alSym("munmap"),
											alSym("alt_s"),
											[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
										},
									},
								},
								[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
								[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("ns"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("ne"),
											[]any{alSym("call"), "rt_w1s_nursery_soft_end", alSym("ns"), alSym("ne")},
										},
										[]any{alSym("tc-store"), alSym("nursery-end"), alSym("ne")},
										[]any{alSym("hp-set"), alSym("ns")},
										[]any{alSym("hl-set"), alSym("ne")},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
													0,
													alSym("ne"),
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
													0,
													alSym("ns"),
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
													0,
													alSym("ns"),
												},
											},
										},
										[]any{alSym("call-void"), "rt_w1s_sync_arenas", alSym("tc"), alSym("ns")},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ysz"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("ns"), 0},
												[]any{alSym("-"), alSym("ne"), alSym("ns")},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("ring_use"), 0},
										[]any{
											alSym("call-void"),
											"rt_w1s_old_trim",
											alSym("new_old"),
											alSym("new_sz"),
											[]any{alSym("-"), alSym("final_to"), alSym("new_old")},
											alSym("extra_need"),
											alSym("ysz"),
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("tc-store"),
												alSym("old-end"),
												[]any{
													alSym("+"),
													alSym("new_old"),
													[]any{
														alSym("call"),
														"rt_w1s_old_keep",
														alSym("new_sz"),
														[]any{alSym("-"), alSym("final_to"), alSym("new_old")},
														alSym("extra_need"),
														alSym("ysz"),
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("ring_keep"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("tc-store"), alSym("old-alt-start"), []any{alSym("or"), alSym("os"), 1}},
													[]any{alSym("tc-store"), alSym("old-alt-end"), []any{alSym("+"), alSym("os"), 1073741824}},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("rm2"),
															alSym("i64"),
															[]any{alSym("sys"), alSym("mmap"), 0, 1073741824, 3, 16418, -1, 0},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym(">"), alSym("rm2"), 0},
															[]any{alSym("u<="), alSym("rm2"), -4096},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("tc-store"), alSym("old-alt-start"), []any{alSym("or"), alSym("rm2"), 1}},
															[]any{alSym("tc-store"), alSym("old-alt-end"), []any{alSym("+"), alSym("rm2"), 1073741824}},
														},
														[]any{
															alSym("let*"),
															[]any{
																[]any{alSym("oe0"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
																[]any{
																	alSym("te"),
																	alSym("i64"),
																	[]any{
																		alSym("+"),
																		alSym("new_old"),
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), []any{alSym("arch-id")}, 1},
																			[]any{
																				alSym("and"),
																				[]any{alSym("+"), []any{alSym("-"), alSym("oe0"), alSym("new_old")}, 16383},
																				-16384,
																			},
																			[]any{
																				alSym("and"),
																				[]any{alSym("+"), []any{alSym("-"), alSym("oe0"), alSym("new_old")}, 4095},
																				-4096,
																			},
																		},
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{alSym("u<"), alSym("te"), []any{alSym("+"), alSym("new_old"), 1073741824}},
																[]any{
																	alSym("sys-void"),
																	alSym("munmap"),
																	alSym("te"),
																	[]any{alSym("-"), []any{alSym("+"), alSym("new_old"), 1073741824}, alSym("te")},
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
			"rt_w1s_req_room",
			[]any{[]any{alSym("req"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("req"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("r4"), alSym("i64"), []any{alSym("shl"), alSym("req"), 2}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 320}},
							0,
						},
						2,
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cap"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("req"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 336}},
										0,
									},
								},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("if"), []any{alSym("u<"), alSym("cap"), alSym("r4")}, alSym("cap"), alSym("r4")},
						},
					},
				},
				[]any{alSym("ret"), alSym("r4")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_old_keep",
			[]any{
				[]any{alSym("new_sz"), alSym("i64")},
				[]any{alSym("live_o"), alSym("i64")},
				[]any{alSym("req"), alSym("i64")},
				[]any{alSym("young"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("nsz"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}},
					[]any{
						alSym("yz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("young"), alSym("nsz")},
							alSym("young"),
							alSym("nsz"),
						},
					},
					[]any{
						alSym("live_k"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							alSym("live_o"),
							[]any{alSym("shl"), alSym("live_o"), 1},
						},
					},
					[]any{
						alSym("k0"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("+"), alSym("live_k"), []any{alSym("call"), "rt_w1s_req_room", alSym("req")}},
							4096,
						},
					},
					[]any{alSym("semi"), alSym("i64"), []any{alSym("tc-load"), alSym("semi-size")}},
					[]any{
						alSym("k1"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("if"), []any{alSym("u>"), alSym("semi"), alSym("k0")}, alSym("semi"), alSym("k0")},
							alSym("yz"),
						},
					},
					[]any{
						alSym("keep"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("arch-id")}, 1},
							[]any{alSym("and"), []any{alSym("+"), alSym("k1"), 16383}, -16384},
							[]any{alSym("and"), []any{alSym("+"), alSym("k1"), 4095}, -4096},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("keep"), alSym("new_sz")},
						alSym("keep"),
						alSym("new_sz"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_old_trim",
			[]any{
				[]any{alSym("new_old"), alSym("i64")},
				[]any{alSym("new_sz"), alSym("i64")},
				[]any{alSym("live_o"), alSym("i64")},
				[]any{alSym("req"), alSym("i64")},
				[]any{alSym("young"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("keep"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_w1s_old_keep",
							alSym("new_sz"),
							alSym("live_o"),
							alSym("req"),
							alSym("young"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("keep"), alSym("new_sz")},
					[]any{
						alSym("progn"),
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							[]any{alSym("+"), alSym("new_old"), alSym("keep")},
							[]any{alSym("-"), alSym("new_sz"), alSym("keep")},
						},
						[]any{alSym("tc-store"), alSym("old-end"), []any{alSym("+"), alSym("new_old"), alSym("keep")}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ring_ok",
			[]any{[]any{alSym("ns"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("ns"), 0},
					[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 0},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rb"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
							0,
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("rb"), 0},
							[]any{alSym("=="), alSym("rb"), alSym("ns")},
						},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ring_leave",
			[]any{[]any{alSym("os"), alSym("i64")}, []any{alSym("oe"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("rs"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
					[]any{alSym("sb"), alSym("i64"), []any{alSym("and"), alSym("rs"), -2}},
					[]any{
						alSym("rr"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("tc-load"), alSym("old-alt-end")}, alSym("sb")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("rs"), 1}, 0},
					[]any{alSym("ret")},
				},
				[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
				[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("sb"), alSym("rr")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("os"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("te"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("os"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("arch-id")}, 1},
										[]any{
											alSym("and"),
											[]any{alSym("+"), []any{alSym("-"), alSym("oe"), alSym("os")}, 16383},
											-16384,
										},
										[]any{alSym("and"), []any{alSym("+"), []any{alSym("-"), alSym("oe"), alSym("os")}, 4095}, -4096},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("te"), []any{alSym("+"), alSym("os"), alSym("rr")}},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								alSym("te"),
								[]any{alSym("-"), []any{alSym("+"), alSym("os"), alSym("rr")}, alSym("te")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_gc_grow_for",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cur_s"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("cur_e"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{
						alSym("live"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("cur_s"), 0},
								[]any{alSym("u>="), alSym("cur_hp"), alSym("cur_s")},
							},
							[]any{alSym("-"), alSym("cur_hp"), alSym("cur_s")},
							0,
						},
					},
					[]any{alSym("need"), alSym("i64"), []any{alSym("+"), alSym("live"), alSym("nbytes")}},
					[]any{
						alSym("cur_sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("cur_s"), 0},
								[]any{alSym("u>"), alSym("cur_e"), alSym("cur_s")},
							},
							[]any{alSym("-"), alSym("cur_e"), alSym("cur_s")},
							65536,
						},
					},
					[]any{
						alSym("new_sz"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("u<"), alSym("cur_sz"), 65536}, 65536, alSym("cur_sz")},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("new_sz"), alSym("need")},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("new_sz"), 2147483648},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret")}},
					},
					[]any{alSym("set!"), alSym("new_sz"), []any{alSym("shl"), alSym("new_sz"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("tc-load"), alSym("old-alt-start")}, 1}, 0},
					[]any{
						alSym("call-void"),
						"rt_w1s_ring_leave",
						[]any{alSym("tc-load"), alSym("old-start")},
						[]any{alSym("tc-load"), alSym("old-end")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("alt_s"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
						[]any{alSym("alt_e"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
						[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("alt_s"), 0},
							[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
							[]any{alSym("!="), alSym("alt_s"), alSym("os")},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								alSym("alt_s"),
								[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
							},
							[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
							[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("m"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("new_sz"), 3, 34, -1, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cur_s"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("tc-store"), alSym("nursery-start"), alSym("m")},
							[]any{alSym("tc-store"), alSym("nursery-end"), []any{alSym("+"), alSym("m"), alSym("new_sz")}},
							[]any{alSym("tc-store"), alSym("nursery-size"), alSym("new_sz")},
							[]any{alSym("hp-set"), alSym("m")},
							[]any{alSym("hl-set"), []any{alSym("+"), alSym("m"), alSym("new_sz")}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
										0,
										[]any{alSym("+"), alSym("m"), alSym("new_sz")},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
										0,
										alSym("m"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
										0,
										alSym("m"),
									},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("tc-store"), alSym("old-alt-start"), alSym("m")},
							[]any{alSym("tc-store"), alSym("old-alt-end"), []any{alSym("+"), alSym("m"), alSym("new_sz")}},
							[]any{alSym("call-void"), "rt_gc_entry"},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_perm_alloc",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("nbytes"), 536870912},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("nbytes"), 0},
							8,
							[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 7}, -8},
						},
					},
					[]any{
						alSym("lp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_lock"}},
					},
					[]any{
						alSym("lkp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 432}},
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
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("lkp"),
					0,
					[]any{alSym("or"), []any{alSym("load"), alSym("i64"), alSym("lkp"), 0}, 1},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("pp_addr"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_ptr"}},
						},
						[]any{
							alSym("pe_addr"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_end"}},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp_addr"), 0}},
						[]any{alSym("pend"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pe_addr"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), []any{alSym("+"), alSym("p"), alSym("sz")}, alSym("pend")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("need"), alSym("i64"), []any{alSym("+"), alSym("sz"), 16}},
								[]any{
									alSym("chunk"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("need"), 8388608},
										8388608,
										[]any{alSym("and"), []any{alSym("+"), alSym("need"), 4095}, -4096},
									},
								},
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("mmap"), 0, alSym("chunk"), 3, 34, -1, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("lkp"),
										0,
										[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("lkp"), 0}, -2},
									},
									[]any{alSym("store-rel"), alSym("i64"), alSym("lp"), 0, 0},
									[]any{alSym("call-void"), "rt_gc_oom"},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{
								alSym("impl"),
								[]any{
									alSym("static"),
									[]any{alSym("set!"), alSym("p"), alSym("m")},
									[]any{alSym("set!"), alSym("pend"), []any{alSym("+"), alSym("m"), alSym("chunk")}},
									[]any{alSym("store"), alSym("i64"), alSym("pe_addr"), 0, alSym("pend")},
								},
								[]any{
									alSym("portable"),
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("hp_addr"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_chunk_head"}},
											},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("m")},
											0,
											[]any{alSym("load"), alSym("i64"), alSym("hp_addr"), 0},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, alSym("chunk")},
										[]any{alSym("store"), alSym("i64"), alSym("hp_addr"), 0, alSym("m")},
									},
									[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("m"), 16}},
									[]any{alSym("set!"), alSym("pend"), []any{alSym("+"), alSym("m"), alSym("chunk")}},
									[]any{alSym("store"), alSym("i64"), alSym("pe_addr"), 0, alSym("pend")},
								},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp_addr"),
						0,
						[]any{alSym("+"), alSym("p"), alSym("sz")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("lkp"),
						0,
						[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("lkp"), 0}, -2},
					},
					[]any{alSym("store-rel"), alSym("i64"), alSym("lp"), 0, 0},
					[]any{alSym("ret"), alSym("p")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_perm_alloc_grow_try_nolock",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("u>"), alSym("nbytes"), 536870912}, []any{alSym("ret"), 0, 1}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("nbytes"), 0},
							8,
							[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 7}, -8},
						},
					},
					[]any{alSym("need"), alSym("i64"), []any{alSym("+"), alSym("sz"), 16}},
					[]any{
						alSym("chunk"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("need"), 8388608},
							8388608,
							[]any{alSym("and"), []any{alSym("+"), alSym("need"), 4095}, -4096},
						},
					},
					[]any{
						alSym("m"),
						alSym("i64"),
						[]any{alSym("sys"), alSym("mmap"), 0, alSym("chunk"), 3, 34, -1, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
					[]any{alSym("ret"), 0, 2},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("static"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_end"}},
							0,
							[]any{alSym("+"), alSym("m"), alSym("chunk")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_ptr"}},
							0,
							[]any{alSym("+"), alSym("m"), alSym("sz")},
						},
						[]any{alSym("ret"), alSym("m"), 0},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("hp_addr"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_chunk_head"}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("m")},
								0,
								[]any{alSym("load"), alSym("i64"), alSym("hp_addr"), 0},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, alSym("chunk")},
							[]any{alSym("store"), alSym("i64"), alSym("hp_addr"), 0, alSym("m")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_end"}},
							0,
							[]any{alSym("+"), alSym("m"), alSym("chunk")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_ptr"}},
							0,
							[]any{alSym("+"), []any{alSym("+"), alSym("m"), 16}, alSym("sz")},
						},
						[]any{alSym("ret"), []any{alSym("+"), alSym("m"), 16}, 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_perm_alloc_grow_nolock",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("err"), alSym("i64")}},
				[]any{alSym("call"), "rt_w1s_perm_alloc_grow_try_nolock", alSym("nbytes")},
				[]any{alSym("if"), []any{alSym("=="), alSym("err"), 0}, []any{alSym("ret"), alSym("p")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("lkp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 432}},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("lkp"),
						0,
						[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("lkp"), 0}, -2},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_lock"}},
						0,
						0,
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("err"), 1},
						[]any{alSym("call-void"), "rt_prim_oob"},
						[]any{alSym("call-void"), "rt_gc_oom"},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_freeze_copy_nolock",
			[]any{
				[]any{alSym("v"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("osz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("v"), 7}}},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), []any{alSym("-"), alSym("tg"), 1}, 6},
					[]any{alSym("ret"), alSym("v"), 0},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("v"), alSym("tg")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("not"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("os")}, alSym("osz")},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("tg"), 2},
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
											248,
										},
										144,
									},
								},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("obj"), 16}},
									8,
									1,
								},
							},
							[]any{alSym("ret"), alSym("v"), 0},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
							[]any{alSym("ret"), []any{alSym("or"), []any{alSym("-"), alSym("hdr"), 1}, alSym("tg")}, 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
								[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
								[]any{
									alSym("sz"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("<="), alSym("totb"), 0},
										8,
										[]any{alSym("and"), []any{alSym("+"), alSym("totb"), 7}, -8},
									},
								},
								[]any{alSym("pp_i"), alSym("i64"), []any{alSym("sym-addr"), "rt_perm_ptr"}},
								[]any{alSym("pe_i"), alSym("i64"), []any{alSym("sym-addr"), "rt_perm_end"}},
								[]any{
									alSym("p0"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pp_i")}, 0},
								},
								[]any{
									alSym("pend"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pe_i")}, 0},
								},
								[]any{alSym("dst"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("sz"), []any{alSym("-"), alSym("pend"), alSym("p0")}},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("pp_i")},
										0,
										[]any{alSym("+"), alSym("p0"), alSym("sz")},
									},
									[]any{alSym("set!"), alSym("dst"), alSym("p0")},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("gdst"), alSym("i64")}, []any{alSym("gerr"), alSym("i64")}},
									[]any{alSym("call"), "rt_w1s_perm_alloc_grow_try_nolock", alSym("sz")},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("gerr"), 0},
										[]any{alSym("ret"), alSym("v"), alSym("gerr")},
									},
									[]any{alSym("set!"), alSym("dst"), alSym("gdst")},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
									[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("hdr")},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("totb"), 24},
									[]any{
										alSym("vstore"),
										[]any{alSym("vec"), alSym("i8"), 16},
										alSym("dp"),
										8,
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("totb"), 16},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dp"),
											8,
											[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("totb"), 32},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("dp"),
													8,
													[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
												},
												[]any{
													alSym("vstore"),
													[]any{alSym("vec"), alSym("i8"), 16},
													alSym("dp"),
													16,
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 16},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("totb"), 40},
												[]any{
													alSym("progn"),
													[]any{
														alSym("vstore"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("dp"),
														8,
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
													},
													[]any{
														alSym("vstore"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("dp"),
														24,
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("totb"), 48},
													[]any{
														alSym("progn"),
														[]any{
															alSym("vstore"),
															[]any{alSym("vec"), alSym("i8"), 16},
															alSym("dp"),
															8,
															[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
														},
														[]any{
															alSym("vstore"),
															[]any{alSym("vec"), alSym("i8"), 16},
															alSym("dp"),
															24,
															[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 24},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															alSym("dp"),
															40,
															[]any{alSym("load"), alSym("i64"), alSym("op"), 40},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("u>="), alSym("totb"), 56},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("off"), alSym("i64"), []any{alSym("-"), alSym("totb"), 16}}},
															[]any{
																alSym("while"),
																[]any{alSym(">="), alSym("off"), 8},
																[]any{
																	alSym("vstore"),
																	[]any{alSym("vec"), alSym("i8"), 16},
																	alSym("dp"),
																	alSym("off"),
																	[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), alSym("off")},
																},
																[]any{alSym("set!"), alSym("off"), []any{alSym("-"), alSym("off"), 16}},
															},
															[]any{
																alSym("vstore"),
																[]any{alSym("vec"), alSym("i8"), 16},
																alSym("dp"),
																8,
																[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("op"), 8},
															},
														},
													},
												},
											},
										},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("op"), 0, []any{alSym("or"), alSym("dst"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{alSym("and"), []any{alSym("shr"), 577282106, []any{alSym("shr"), alSym("sub"), 3}}, 1},
									0,
								},
								[]any{alSym("ret"), []any{alSym("or"), alSym("dst"), alSym("tg")}, alSym("dst")},
							},
							[]any{alSym("ret"), []any{alSym("or"), alSym("dst"), alSym("tg")}, 0},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_freeze_wl_grow",
			[]any{
				[]any{alSym("wl_ptr"), alSym("i64")},
				[]any{alSym("wl_cap"), alSym("i64")},
				[]any{alSym("wl_len"), alSym("i64")},
				[]any{alSym("wl_is_mmap"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("u>="), alSym("wl_cap"), 67108864}, []any{alSym("ret"), 0, 0}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ncap"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("wl_is_mmap"), 0},
							1024,
							[]any{alSym("shl"), alSym("wl_cap"), 1},
						},
					},
					[]any{alSym("nbytes"), alSym("i64"), []any{alSym("shl"), alSym("ncap"), 3}},
					[]any{
						alSym("m"),
						alSym("i64"),
						[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, 34, -1, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
					[]any{alSym("ret"), 0, 0},
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), alSym("m")},
					[]any{alSym("i64->ptr"), alSym("wl_ptr")},
					[]any{alSym("shl"), alSym("wl_len"), 3},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("wl_is_mmap"), 0},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("wl_ptr"),
						[]any{alSym("shl"), alSym("wl_cap"), 3},
					},
				},
				[]any{alSym("ret"), alSym("m"), alSym("ncap")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_freeze_val_nolock",
			[]any{
				[]any{alSym("v"), alSym("i64")},
				[]any{alSym("depth"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("osz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("root_v"), alSym("i64")}, []any{alSym("root_st"), alSym("i64")}},
				[]any{
					alSym("call"),
					"rt_w1s_freeze_copy_nolock",
					alSym("v"),
					alSym("ns"),
					alSym("nsz"),
					alSym("os"),
					alSym("osz"),
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("root_st"), 0},
					[]any{alSym("ret"), alSym("root_v")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("root_st"), 2},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lkp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 432}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("lkp"),
							0,
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("lkp"), 0}, -2},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_lock"}},
							0,
							0,
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("root_st"), 1},
							[]any{alSym("call-void"), "rt_prim_oob"},
							[]any{alSym("call-void"), "rt_gc_oom"},
						},
						[]any{alSym("ret"), alSym("v")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wl_ptr"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1024}}},
						[]any{alSym("wl_cap"), alSym("i64"), 128},
						[]any{alSym("wl_len"), alSym("i64"), 0},
						[]any{alSym("wl_mmap"), alSym("i64"), 0},
						[]any{alSym("cur"), alSym("i64"), alSym("root_st")},
						[]any{alSym("err"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hdr"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
								[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
								[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
								[]any{alSym("sb"), alSym("i64"), 0},
								[]any{alSym("se"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 8},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("cur"), 8}},
									[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("cur"), 24}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 232},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("cur"), 16}},
										[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 104},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("n"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
												},
											},
											[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("cur"), 16}},
											[]any{
												alSym("set!"),
												alSym("se"),
												[]any{alSym("+"), []any{alSym("+"), alSym("cur"), 16}, []any{alSym("shl"), alSym("n"), 3}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 32},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("cur"), 32}},
												[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("cur"), alSym("totb")}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 168},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("cur"), 16}},
													[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("cur"), 24}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("and"), []any{alSym("shr"), 38305832, []any{alSym("shr"), alSym("sub"), 3}}, 1},
														0,
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("cur"), 8}},
														[]any{alSym("set!"), alSym("se"), []any{alSym("+"), alSym("cur"), 16}},
													},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("next_cur"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("sb"), alSym("se")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("ev"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 0},
											},
											[]any{alSym("etg"), alSym("i64"), []any{alSym("and"), alSym("ev"), 7}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("etg"), 1}, 6},
											[]any{
												alSym("let-mv"),
												[]any{[]any{alSym("fev"), alSym("i64")}, []any{alSym("est"), alSym("i64")}},
												[]any{
													alSym("call"),
													"rt_w1s_freeze_copy_nolock",
													alSym("ev"),
													alSym("ns"),
													alSym("nsz"),
													alSym("os"),
													alSym("osz"),
												},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym("!="), alSym("est"), 0}, []any{alSym("u<="), alSym("est"), 2}},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("err"), alSym("est")}, []any{alSym("break")}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("fev"), alSym("ev")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 0, alSym("fev")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("est"), 0},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("next_cur"), 0},
														[]any{alSym("set!"), alSym("next_cur"), alSym("est")},
														[]any{
															alSym("progn"),
															[]any{
																alSym("if"),
																[]any{alSym(">="), alSym("wl_len"), alSym("wl_cap")},
																[]any{
																	alSym("let-mv"),
																	[]any{[]any{alSym("np"), alSym("i64")}, []any{alSym("nc"), alSym("i64")}},
																	[]any{
																		alSym("call"),
																		"rt_w1s_freeze_wl_grow",
																		alSym("wl_ptr"),
																		alSym("wl_cap"),
																		alSym("wl_len"),
																		alSym("wl_mmap"),
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("np"), 0},
																		[]any{alSym("progn"), []any{alSym("set!"), alSym("err"), 2}, []any{alSym("break")}},
																	},
																	[]any{alSym("set!"), alSym("wl_ptr"), alSym("np")},
																	[]any{alSym("set!"), alSym("wl_cap"), alSym("nc")},
																	[]any{alSym("set!"), alSym("wl_mmap"), 1},
																},
															},
															[]any{
																alSym("storex"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("wl_ptr")},
																alSym("wl_len"),
																8,
																0,
																alSym("est"),
															},
															[]any{alSym("set!"), alSym("wl_len"), []any{alSym("+"), alSym("wl_len"), 1}},
														},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("sb"), []any{alSym("+"), alSym("sb"), 8}},
								},
								[]any{alSym("if"), []any{alSym("!="), alSym("err"), 0}, []any{alSym("break")}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("next_cur"), 0},
									[]any{alSym("set!"), alSym("cur"), alSym("next_cur")},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("wl_len"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("wl_len"), []any{alSym("-"), alSym("wl_len"), 1}},
											[]any{
												alSym("set!"),
												alSym("cur"),
												[]any{
													alSym("loadx"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("wl_ptr")},
													alSym("wl_len"),
													8,
													0,
												},
											},
										},
										[]any{alSym("break")},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wl_mmap"), 0},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("wl_ptr"),
							[]any{alSym("shl"), alSym("wl_cap"), 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("err"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("lkp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 432}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("lkp"),
								0,
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("lkp"), 0}, -2},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_lock"}},
								0,
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("err"), 1},
								[]any{alSym("call-void"), "rt_prim_oob"},
								[]any{alSym("call-void"), "rt_gc_oom"},
							},
						},
					},
					[]any{alSym("ret"), alSym("root_v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_freeze_val",
			[]any{[]any{alSym("v"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("v"), 7}}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("v"), 7}},
					[]any{alSym("ret"), alSym("v")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("v"), alSym("tg")}},
						[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
						[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
						[]any{
							alSym("nsz"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ns"), 0},
									[]any{alSym("u>"), alSym("ne"), alSym("ns")},
								},
								[]any{alSym("-"), alSym("ne"), alSym("ns")},
								0,
							},
						},
						[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
						[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
						[]any{
							alSym("osz"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("os"), 0},
									[]any{alSym("u>"), alSym("oe"), alSym("os")},
								},
								[]any{alSym("-"), alSym("oe"), alSym("os")},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("not"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
								[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("os")}, alSym("osz")},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("tg"), 2},
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
											248,
										},
										144,
									},
								},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("obj"), 16}},
									8,
									1,
								},
							},
							[]any{alSym("ret"), alSym("v")},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
							[]any{alSym("ret"), []any{alSym("or"), []any{alSym("-"), alSym("hdr"), 1}, alSym("tg")}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("lp_i"), alSym("i64"), []any{alSym("sym-addr"), "rt_perm_lock"}},
							[]any{
								alSym("lkp_i"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 432},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lp_i")}, 0, 0, 1},
								[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
							},
							[]any{alSym("spin-hint")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("lkp_i")},
							0,
							[]any{
								alSym("or"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lkp_i")}, 0},
								1,
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("res"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1s_freeze_val_nolock",
										alSym("v"),
										0,
										alSym("ns"),
										alSym("nsz"),
										alSym("os"),
										alSym("osz"),
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("lkp_i")},
								0,
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lkp_i")}, 0},
									-2,
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lp_i")}, 0, 0},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fwd_range",
			[]any{[]any{alSym("s"), alSym("i64")}, []any{alSym("e"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ns"), 0},
								[]any{alSym("u>"), alSym("ne"), alSym("ns")},
							},
							[]any{alSym("-"), alSym("ne"), alSym("ns")},
							0,
						},
					},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
					[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
					[]any{
						alSym("osz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("os"), 0},
								[]any{alSym("u>"), alSym("oe"), alSym("os")},
							},
							[]any{alSym("-"), alSym("oe"), alSym("os")},
							0,
						},
					},
					[]any{alSym("cur"), alSym("i64"), alSym("s")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("cur"), alSym("e")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
							[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("v"), 7}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 0}, []any{alSym("!="), alSym("v"), 7}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("v"), alSym("tg")}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("ns")}, alSym("nsz")},
										[]any{alSym("u<"), []any{alSym("-"), alSym("obj"), alSym("os")}, alSym("osz")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("hdr"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("cur")},
												0,
												[]any{alSym("or"), []any{alSym("-"), alSym("hdr"), 1}, alSym("tg")},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 8}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fwd_all_roots",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("cur_fp"), alSym("i64"), []any{alSym("fp-get")}},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("cur_fp"), 0},
						[]any{alSym("=="), []any{alSym("and"), alSym("cur_fp"), 7}, 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("nslots"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur_fp"), 8}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("nslots"), 0},
								[]any{alSym("<"), alSym("nslots"), 65536},
							},
							[]any{
								alSym("call-void"),
								"rt_w1s_fwd_range",
								[]any{alSym("-"), alSym("cur_fp"), []any{alSym("*"), []any{alSym("+"), alSym("nslots"), 1}, 8}},
								[]any{alSym("-"), alSym("cur_fp"), 8},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur_fp"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_fp")}, 0},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("seg"), alSym("i64"), []any{alSym("tc-load"), alSym("ffi-saved-fp")}}},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("seg"), 0},
							[]any{alSym("=="), []any{alSym("and"), alSym("seg"), 7}, 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sfp"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("seg")}, 8},
								},
							},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("sfp"), 0},
									[]any{alSym("=="), []any{alSym("and"), alSym("sfp"), 7}, 0},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nslots"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sfp"), 8}},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">"), alSym("nslots"), 0},
											[]any{alSym("<"), alSym("nslots"), 65536},
										},
										[]any{
											alSym("call-void"),
											"rt_w1s_fwd_range",
											[]any{alSym("-"), alSym("sfp"), []any{alSym("*"), []any{alSym("+"), alSym("nslots"), 1}, 8}},
											[]any{alSym("-"), alSym("sfp"), 8},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("sfp"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sfp")}, 0},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("seg"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("seg")}, 0},
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w1s_fwd_range",
					[]any{alSym("+"), alSym("tc"), 232},
					[]any{alSym("+"), alSym("tc"), 264},
				},
				[]any{
					alSym("call-void"),
					"rt_w1s_fwd_range",
					[]any{alSym("+"), alSym("tc"), 65480},
					[]any{alSym("+"), alSym("tc"), 65488},
				},
				[]any{
					alSym("call-void"),
					"rt_w1s_fwd_range",
					[]any{alSym("+"), alSym("tc"), 69744},
					[]any{alSym("+"), alSym("tc"), 69800},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("jrs"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
								0,
							},
						},
						[]any{
							alSym("jre"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
								0,
							},
						},
						[]any{
							alSym("jrs2"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
								0,
							},
						},
						[]any{
							alSym("jre2"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("jrs"), 0},
							[]any{alSym("u<"), alSym("jrs"), alSym("jre")},
						},
						[]any{alSym("call-void"), "rt_w1s_fwd_range", alSym("jrs"), alSym("jre")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("jrs2"), 0},
							[]any{alSym("u<"), alSym("jrs2"), alSym("jre2")},
						},
						[]any{alSym("call-void"), "rt_w1s_fwd_range", alSym("jrs2"), alSym("jre2")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("jnode"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
									0,
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("jnode"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cs"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jnode"), 33554408}},
											0,
										},
									},
									[]any{
										alSym("ce"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jnode"), 33554416}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("u<"), alSym("cs"), alSym("ce")},
										[]any{alSym("!="), alSym("cs"), alSym("jrs")},
										[]any{alSym("!="), alSym("cs"), alSym("jrs2")},
									},
									[]any{alSym("call-void"), "rt_w1s_fwd_range", alSym("cs"), alSym("ce")},
								},
							},
							[]any{
								alSym("set!"),
								alSym("jnode"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jnode"), 33554424}},
									0,
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("eargc"), alSym("i64"), []any{alSym("tc-load"), alSym("extra-argc")}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("eargc"), 0},
						[]any{
							alSym("call-void"),
							"rt_w1s_fwd_range",
							[]any{alSym("+"), alSym("tc"), 512},
							[]any{alSym("+"), alSym("tc"), []any{alSym("+"), 512, []any{alSym("*"), alSym("eargc"), 8}}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("non-main")}, 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sr_s"), alSym("i64"), []any{alSym("sym-addr"), "rt_static_roots_start"}},
							[]any{alSym("sr_e"), alSym("i64"), []any{alSym("sym-addr"), "rt_static_roots_end"}},
							[]any{alSym("mg_s"), alSym("i64"), []any{alSym("sym-addr"), "xa_mut_globals_start"}},
							[]any{alSym("mg_e"), alSym("i64"), []any{alSym("sym-addr"), "xa_mut_globals_end"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("sr_s"), alSym("sr_e")},
							[]any{alSym("call-void"), "rt_w1s_fwd_range", alSym("sr_s"), alSym("sr_e")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("mg_s"), alSym("mg_e")},
							[]any{alSym("call-void"), "rt_w1s_fwd_range", alSym("mg_s"), alSym("mg_e")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("rcnt"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-count")}},
						[]any{alSym("rbuf"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-buf")}},
						[]any{alSym("ri"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("rbuf"), 0}, []any{alSym(">"), alSym("rcnt"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("ri"), alSym("rcnt")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("slot_addr"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rbuf")}, alSym("ri"), 8, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("slot_addr"), 1}, 0},
									[]any{alSym("call-void"), "rt_w1s_fwd_obj", []any{alSym("-"), alSym("slot_addr"), 1}},
									[]any{
										alSym("call-void"),
										"rt_w1s_fwd_range",
										alSym("slot_addr"),
										[]any{alSym("+"), alSym("slot_addr"), 8},
									},
								},
							},
							[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fwd_obj",
			[]any{[]any{alSym("p"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("hdr"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
					},
					[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 8},
					[]any{
						alSym("call-void"),
						"rt_w1s_fwd_range",
						[]any{alSym("+"), alSym("p"), 8},
						[]any{alSym("+"), alSym("p"), 24},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("shr"), 38305832, []any{alSym("shr"), alSym("sub"), 3}}, 1},
							0,
						},
						[]any{
							alSym("call-void"),
							"rt_w1s_fwd_range",
							[]any{alSym("+"), alSym("p"), 8},
							[]any{alSym("+"), alSym("p"), 16},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 32},
							[]any{
								alSym("call-void"),
								"rt_w1s_fwd_range",
								[]any{alSym("+"), alSym("p"), 32},
								[]any{alSym("+"), alSym("p"), alSym("totb")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{
									alSym("call-void"),
									"rt_w1s_fwd_range",
									[]any{alSym("+"), alSym("p"), 16},
									[]any{
										alSym("+"),
										alSym("p"),
										[]any{
											alSym("+"),
											16,
											[]any{
												alSym("shl"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8},
												3,
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 168},
									[]any{
										alSym("call-void"),
										"rt_w1s_fwd_range",
										[]any{alSym("+"), alSym("p"), 16},
										[]any{alSym("+"), alSym("p"), 24},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 232},
										[]any{
											alSym("call-void"),
											"rt_w1s_fwd_range",
											[]any{alSym("+"), alSym("p"), 16},
											[]any{alSym("+"), alSym("p"), alSym("totb")},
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
			"rt_w1s_promote_init_prefix",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("nsz"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}},
					[]any{
						alSym("rb"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
							0,
						},
					},
					[]any{
						alSym("re"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_end"}},
							0,
						},
					},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{
						alSym("nb"),
						alSym("i64"),
						[]any{
							alSym("+"),
							alSym("ns"),
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("cur"), alSym("ns")},
								0,
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("arch-id")}, 1},
									[]any{
										alSym("and"),
										[]any{alSym("+"), []any{alSym("-"), alSym("cur"), alSym("ns")}, 16383},
										-16384,
									},
									[]any{
										alSym("and"),
										[]any{alSym("+"), []any{alSym("-"), alSym("cur"), alSym("ns")}, 4095},
										-4096,
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("rb"), 0},
						[]any{alSym("!="), alSym("ns"), alSym("rb")},
						[]any{alSym("<"), alSym("nsz"), 65536},
						[]any{
							alSym("!="),
							[]any{alSym("tc-load"), alSym("nursery-end")},
							[]any{alSym("+"), alSym("ns"), alSym("nsz")},
						},
						[]any{alSym("!="), []any{alSym("hl-get")}, []any{alSym("+"), alSym("ns"), alSym("nsz")}},
						[]any{alSym("u<"), alSym("cur"), alSym("ns")},
						[]any{alSym("u>"), []any{alSym("+"), alSym("nb"), alSym("nsz")}, alSym("re")},
						[]any{alSym("u<"), []any{alSym("+"), alSym("nb"), alSym("nsz")}, alSym("nb")},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("old-start")}, 0},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("remset-count")}, 0},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("gc-minor-cnt")}, 0},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("gc-major-cnt")}, 0},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 0},
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
								0,
							},
							0,
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("tc-store"),
					alSym("gc-bytes-alloc"),
					[]any{
						alSym("+"),
						[]any{alSym("tc-load"), alSym("gc-bytes-alloc")},
						[]any{alSym("-"), alSym("cur"), alSym("ns")},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
					0,
					alSym("nb"),
				},
				[]any{alSym("tc-store"), alSym("nursery-start"), alSym("nb")},
				[]any{alSym("tc-store"), alSym("nursery-end"), []any{alSym("+"), alSym("nb"), alSym("nsz")}},
				[]any{alSym("hp-set"), alSym("nb")},
				[]any{alSym("hl-set"), []any{alSym("+"), alSym("nb"), alSym("nsz")}},
				[]any{alSym("tc-store"), alSym("weak-sym-dirty"), 0},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_freeze_const_globals",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("call"), "rt_w1s_promote_init_prefix"}, 0},
				[]any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
						0,
						1,
					},
					[]any{alSym("call-void"), "rt_w1s_prefault_nursery"},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ns"), 0},
								[]any{alSym("u>"), alSym("ne"), alSym("ns")},
							},
							[]any{alSym("-"), alSym("ne"), alSym("ns")},
							0,
						},
					},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
					[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
					[]any{
						alSym("osz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("os"), 0},
								[]any{alSym("u>"), alSym("oe"), alSym("os")},
							},
							[]any{alSym("-"), alSym("oe"), alSym("os")},
							0,
						},
					},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("sym-addr"), "xa_const_globals_start"}},
					[]any{alSym("end"), alSym("i64"), []any{alSym("sym-addr"), "xa_const_globals_end"}},
					[]any{alSym("sr_cur"), alSym("i64"), []any{alSym("sym-addr"), "rt_static_roots_start"}},
					[]any{alSym("sr_end"), alSym("i64"), []any{alSym("sym-addr"), "rt_static_roots_end"}},
					[]any{alSym("tv_addr"), alSym("i64"), []any{alSym("sym-addr"), "rt_val_t"}},
					[]any{
						alSym("tv"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tv_addr")}, 0},
					},
					[]any{
						alSym("has_tv"),
						alSym("b1"),
						[]any{alSym("and"), []any{alSym("!="), alSym("tv"), 0}, []any{alSym("!="), alSym("tv"), 7}},
					},
					[]any{
						alSym("bkts0"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("cur"), alSym("end")},
						[]any{alSym("u<"), alSym("sr_cur"), alSym("sr_end")},
						alSym("has_tv"),
						[]any{alSym("!="), alSym("bkts0"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("lp_i"), alSym("i64"), []any{alSym("sym-addr"), "rt_perm_lock"}},
							[]any{alSym("lkp_i"), alSym("i64"), []any{alSym("+"), alSym("tc"), 432}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lp_i")}, 0, 0, 1},
								[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
							},
							[]any{alSym("spin-hint")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("lkp_i")},
							0,
							[]any{
								alSym("or"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lkp_i")}, 0},
								1,
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("cur"), alSym("end")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("v"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
									[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("v"), 7}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 0}, []any{alSym("!="), alSym("v"), 7}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("fv"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_w1s_freeze_val_nolock",
													alSym("v"),
													0,
													alSym("ns"),
													alSym("nsz"),
													alSym("os"),
													alSym("osz"),
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("fv"), alSym("v")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, alSym("fv")},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 8}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("sr_cur"), alSym("sr_end")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("sv"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sr_cur")}, 0},
									},
									[]any{alSym("stg"), alSym("i64"), []any{alSym("and"), alSym("sv"), 7}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("!="), alSym("stg"), 0}, []any{alSym("!="), alSym("sv"), 7}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("fsv"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_w1s_freeze_val_nolock",
													alSym("sv"),
													0,
													alSym("ns"),
													alSym("nsz"),
													alSym("os"),
													alSym("osz"),
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("fsv"), alSym("sv")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sr_cur")}, 0, alSym("fsv")},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("sr_cur"), []any{alSym("+"), alSym("sr_cur"), 8}},
						},
						[]any{
							alSym("if"),
							alSym("has_tv"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ftv"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w1s_freeze_val_nolock",
											alSym("tv"),
											0,
											alSym("ns"),
											alSym("nsz"),
											alSym("os"),
											alSym("osz"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("ftv"), alSym("tv")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tv_addr")}, 0, alSym("ftv")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("bkts0"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("bend0"), alSym("i64"), []any{alSym("+"), alSym("bkts0"), 131072}},
									[]any{alSym("bp0"), alSym("i64"), alSym("bkts0")},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("bp0"), alSym("bend0")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("sc0"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp0")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("sc0"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("pa0"), alSym("i64"), alSym("bp0")}},
												[]any{
													alSym("while"),
													[]any{alSym("!="), alSym("sc0"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("snxt0"),
																alSym("i64"),
																[]any{
																	alSym("load"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc0"), 24}},
																	0,
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("u<"), []any{alSym("-"), alSym("sc0"), alSym("ns")}, alSym("nsz")},
																[]any{alSym("u<"), []any{alSym("-"), alSym("sc0"), alSym("os")}, alSym("osz")},
															},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{
																		alSym("fv0"),
																		alSym("i64"),
																		[]any{
																			alSym("call"),
																			"rt_w1s_freeze_val_nolock",
																			[]any{alSym("or"), alSym("sc0"), 5},
																			0,
																			alSym("ns"),
																			alSym("nsz"),
																			alSym("os"),
																			alSym("osz"),
																		},
																	},
																	[]any{alSym("mv0"), alSym("i64"), []any{alSym("and"), alSym("fv0"), -8}},
																},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa0")}, 0, alSym("mv0")},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("mv0"), 24}},
																	0,
																	alSym("snxt0"),
																},
																[]any{alSym("set!"), alSym("pa0"), []any{alSym("+"), alSym("mv0"), 24}},
															},
															[]any{alSym("set!"), alSym("pa0"), []any{alSym("+"), alSym("sc0"), 24}},
														},
														[]any{alSym("set!"), alSym("sc0"), alSym("snxt0")},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("bp0"), []any{alSym("+"), alSym("bp0"), 8}},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("lkp_i")},
							0,
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lkp_i")}, 0},
								-2,
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lp_i")}, 0, 0},
					},
				},
				[]any{alSym("call-void"), "rt_w1s_fwd_all_roots"},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("has_heap_sym"), alSym("i64"), 0},
						[]any{alSym("prev_addr"), alSym("i64"), []any{alSym("+"), alSym("tc"), 104}},
						[]any{alSym("sym_cur"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-head")}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("sym_cur"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nxt"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sym_cur"), 24}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), []any{alSym("-"), alSym("sym_cur"), alSym("ns")}, alSym("nsz")},
									[]any{alSym("u<"), []any{alSym("-"), alSym("sym_cur"), alSym("os")}, alSym("osz")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hdr"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sym_cur")}, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("moved"), alSym("i64"), []any{alSym("-"), alSym("hdr"), 1}}},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("prev_addr")},
												0,
												alSym("moved"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("moved"), 24}},
												0,
												alSym("nxt"),
											},
											[]any{alSym("set!"), alSym("prev_addr"), []any{alSym("+"), alSym("moved"), 24}},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("has_heap_sym"), 1},
											[]any{alSym("set!"), alSym("prev_addr"), []any{alSym("+"), alSym("sym_cur"), 24}},
										},
									},
								},
								[]any{alSym("set!"), alSym("prev_addr"), []any{alSym("+"), alSym("sym_cur"), 24}},
							},
							[]any{alSym("set!"), alSym("sym_cur"), alSym("nxt")},
						},
					},
					[]any{
						alSym("if"),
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
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("bkts"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
										0,
									},
								},
								[]any{alSym("bend"), alSym("i64"), []any{alSym("+"), alSym("bkts"), 131072}},
								[]any{alSym("bp"), alSym("i64"), alSym("bkts")},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("bp"), alSym("bend")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("sc"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("sc"), 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("pa"), alSym("i64"), alSym("bp")}},
											[]any{
												alSym("while"),
												[]any{alSym("!="), alSym("sc"), 0},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("snxt"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 24}},
																0,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("u<"), []any{alSym("-"), alSym("sc"), alSym("ns")}, alSym("nsz")},
															[]any{alSym("u<"), []any{alSym("-"), alSym("sc"), alSym("os")}, alSym("osz")},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("hdr"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 0},
																},
															},
															[]any{
																alSym("if"),
																[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
																[]any{
																	alSym("let"),
																	[]any{[]any{alSym("moved"), alSym("i64"), []any{alSym("-"), alSym("hdr"), 1}}},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0, alSym("moved")},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("moved"), 24}},
																		0,
																		alSym("snxt"),
																	},
																	[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("moved"), 24}},
																},
																[]any{
																	alSym("progn"),
																	[]any{alSym("set!"), alSym("has_heap_sym"), 1},
																	[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("sc"), 24}},
																},
															},
														},
														[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("sc"), 24}},
													},
													[]any{alSym("set!"), alSym("sc"), alSym("snxt")},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("bp"), []any{alSym("+"), alSym("bp"), 8}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("has_heap_sym"), 0},
								[]any{alSym("tc-store"), alSym("weak-sym-dirty"), 0},
							},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
					0,
					1,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_sigaction_ign_pipe",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sa"), alSym("ptr"), []any{alSym("alloca"), 32}}},
				[]any{alSym("memset"), alSym("sa"), 0, 32},
				[]any{alSym("store"), alSym("i64"), alSym("sa"), 0, 1},
				[]any{alSym("sys-void"), alSym("rt_sigaction"), 13, []any{alSym("ptr->i64"), alSym("sa")}, 0, 8},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_sig_dfl_child",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sa"), alSym("ptr"), []any{alSym("alloca"), 32}}},
						[]any{alSym("memset"), alSym("sa"), 0, 32},
						[]any{alSym("sys-void"), alSym("rt_sigaction"), 13, []any{alSym("ptr->i64"), alSym("sa")}, 0, 8},
						[]any{alSym("sys-void"), alSym("rt_sigaction"), 25, []any{alSym("ptr->i64"), alSym("sa")}, 0, 8},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_init_main_stk",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("lim"), alSym("i64"), []any{alSym("call"), "rt_pal_stack_limit"}}},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_main_stk_limit"}},
							0,
							alSym("lim"),
						},
						[]any{alSym("tc-store"), alSym("stack-limit"), alSym("lim")},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("rlim"), alSym("ptr"), []any{alSym("alloca"), 16}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("getrlimit"), 3, []any{alSym("ptr->i64"), alSym("rlim")}},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("rc"), 0}, []any{alSym("ret")}},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("slim0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("rlim"), 0}},
								[]any{
									alSym("slim"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("u>"), alSym("slim0"), 1073741824}, 1073741824, alSym("slim0")},
								},
								[]any{
									alSym("envp"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
										0,
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("envp")}, 0},
									0,
								},
								[]any{alSym("set!"), alSym("envp"), []any{alSym("+"), alSym("envp"), 8}},
							},
							[]any{alSym("set!"), alSym("envp"), []any{alSym("+"), alSym("envp"), 8}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("execfn"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("=="), 1, 1},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("atype"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("envp")}, 0},
											},
											[]any{
												alSym("aval"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("envp")}, 8},
											},
										},
										[]any{alSym("set!"), alSym("envp"), []any{alSym("+"), alSym("envp"), 16}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("atype"), 31},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("execfn"), alSym("aval")},
												[]any{alSym("break")},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("atype"), 0}, []any{alSym("break")}},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("top"), alSym("i64"), 0}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("execfn"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("let"),
												[]any{[]any{alSym("p"), alSym("i64"), alSym("execfn")}},
												[]any{
													alSym("while"),
													[]any{
														alSym("!="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
														},
														0,
													},
													[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
												},
												[]any{alSym("set!"), alSym("top"), []any{alSym("+"), alSym("p"), 1}},
											},
										},
										[]any{
											alSym("set!"),
											alSym("top"),
											[]any{
												alSym("+"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argv"}},
													0,
												},
												[]any{alSym("+"), []any{alSym("shr"), alSym("slim"), 2}, 16384},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("top"),
										[]any{alSym("and"), []any{alSym("+"), alSym("top"), 4103}, -4096},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("bot"), alSym("i64"), []any{alSym("-"), alSym("top"), alSym("slim")}},
											[]any{
												alSym("rsv"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("slim"), 1048576},
													[]any{alSym("shr"), alSym("slim"), 2},
													262144,
												},
											},
											[]any{alSym("lim"), alSym("i64"), []any{alSym("+"), alSym("bot"), alSym("rsv")}},
											[]any{
												alSym("argv0"),
												alSym("i64"),
												[]any{
													alSym("-"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argv"}},
														0,
													},
													8,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("lim"), alSym("argv0")},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_main_stk_limit"}},
													0,
													alSym("lim"),
												},
												[]any{alSym("tc-store"), alSym("stack-limit"), alSym("lim")},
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
			"rt_b_cli_args",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{
				alSym("ret"),
				[]any{
					alSym("load"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_user_cli_list"}},
					0,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_argv",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("argc"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argc"}},
							0,
						},
					},
					[]any{
						alSym("argv_base"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argv"}},
							0,
						},
					},
					[]any{alSym("i"), alSym("i64"), []any{alSym("-"), alSym("argc"), 1}},
					[]any{alSym("acc"), alSym("val"), []any{nil}},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">="), alSym("i"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("cstr"),
								alSym("i64"),
								[]any{
									alSym("loadx"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("argv_base")},
									alSym("i"),
									8,
									0,
								},
							},
							[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_w1s_str_from_cstr", alSym("cstr")}},
						},
						[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("s"), alSym("acc")}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_time_ns",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tot"), alSym("i64"), []any{alSym("call"), "rt_pal_clock_ns"}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("tot"), 0},
								[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("tot"), 3}, 3}, alSym("tot")},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("tot"), 3}}},
						},
						[]any{alSym("ret"), []any{alSym("call-rt"), "rt_u64_to_val", alSym("tot")}},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("clock_gettime"), 1, []any{alSym("ptr->i64"), alSym("ts")}},
							},
							[]any{alSym("sec"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ts"), 0}},
							[]any{alSym("nsec"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ts"), 8}},
							[]any{
								alSym("tot"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("*"), alSym("sec"), 1000000000}, alSym("nsec")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("tot"), 0},
								[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("tot"), 3}, 3}, alSym("tot")},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("tot"), 3}}},
						},
						[]any{alSym("ret"), []any{alSym("call-rt"), "rt_u64_to_val", alSym("tot")}},
					},
				},
			},
		},
	}
}

// Returns Wave 1 System capability-checked file I/O, mmap-file, ELF chunk output,
// filesystem syscalls (stat/mkdir/rename/unlink/readdir), and path-restricted sys-exec routines.
func xaAirRtW1sOsIoRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1s_io_err",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_io"}},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_chk_cap",
			[]any{[]any{alSym("need"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("need"), 0},
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, alSym("need")},
							alSym("need"),
						},
					},
					[]any{alSym("call-void"), "rt_sb_cap_err"},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_sb_tick",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_sandbox_tick"},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_str_check_no_nul",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_str"}, []any{alSym("ret")}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 2}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
						},
						[]any{alSym("base"), alSym("i64"), []any{alSym("+"), alSym("obj"), 16}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("q"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), alSym("i")}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{
											alSym("and"),
											[]any{alSym("-"), alSym("q"), 72340172838076673},
											[]any{alSym("xor"), alSym("q"), -1},
										},
										-9187201950435737472,
									},
									0,
								},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1s_io_err"}, []any{alSym("ret")}},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base")}, alSym("i")},
								},
								0,
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1s_io_err"}, []any{alSym("ret")}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_file_str_storage",
			[]any{[]any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("nsz"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("sz"), 65536},
						[]any{alSym("u<"), alSym("nsz"), 4194304},
						[]any{alSym("u>"), alSym("sz"), alSym("nsz")},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("gc-major-cnt")}, 0},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("old-alt-start")}, 0},
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_w1s_ring_ok", []any{alSym("tc-load"), alSym("nursery-start")}},
							0,
						},
					},
					[]any{alSym("tailcall"), "rt_alloc", alSym("sz")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("old-start")}, 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("isz"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("nsz"), 33554432},
									[]any{alSym("shl"), alSym("nsz"), 1},
									67108864,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("call"), "rt_w1s_old_try_init", alSym("isz")}, 0},
							[]any{alSym("tailcall"), "rt_alloc", alSym("sz")},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ob"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
						[]any{alSym("next"), alSym("i64"), []any{alSym("+"), alSym("ob"), alSym("sz")}},
						[]any{
							alSym("budget"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("nsz"), 33554432},
								[]any{alSym("+"), alSym("nsz"), []any{alSym("shr"), alSym("nsz"), 1}},
								50331648,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("u>"),
								[]any{alSym("-"), alSym("next"), []any{alSym("tc-load"), alSym("old-start")}},
								alSym("budget"),
							},
							[]any{alSym("u>"), alSym("next"), []any{alSym("tc-load"), alSym("old-end")}},
						},
						[]any{alSym("tailcall"), "rt_alloc", alSym("sz")},
					},
					[]any{alSym("tc-store"), alSym("old-bump"), alSym("next")},
					[]any{
						alSym("tc-store"),
						alSym("gc-bytes-alloc"),
						[]any{alSym("+"), []any{alSym("tc-load"), alSym("gc-bytes-alloc")}, alSym("sz")},
					},
					[]any{alSym("ret"), alSym("ob")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_str_alloc_large",
			[]any{[]any{alSym("nbytes"), alSym("i64")}, []any{alSym("file_snapshot"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("nbytes"), 0},
					[]any{alSym("u>"), alSym("nbytes"), 536870888},
				},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("nbytes"), 0},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("totb"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 24}, -8},
					},
					[]any{
						alSym("p"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("file_snapshot"), 0},
							[]any{alSym("call"), "rt_w1s_file_str_storage", alSym("totb")},
							[]any{alSym("call"), "rt_alloc", alSym("totb")},
						},
					},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 16},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("nbytes")},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("pp"),
					[]any{alSym("+"), 16, alSym("nbytes")},
					[]any{alSym("trunc"), alSym("i8"), 0},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_str_from_buf",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("<="), alSym("n"), 0},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("out"),
						alSym("val"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("n"), 67108864},
							[]any{alSym("call"), "rt_w1s_str_alloc_large", alSym("n"), 0},
							[]any{alSym("call"), "rt_str_alloc", alSym("n")},
						},
					},
				},
				[]any{
					alSym("memcpy"),
					[]any{
						alSym("i64->ptr"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
					},
					[]any{alSym("i64->ptr"), alSym("buf")},
					alSym("n"),
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_str_from_cstr",
			[]any{[]any{alSym("p"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("n"), alSym("i64"), 0}},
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
				[]any{alSym("tailcall"), "rt_w1s_str_from_buf", alSym("p"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_write_all_chk",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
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
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{alSym("if"), []any{alSym("<="), alSym("rc"), 0}, []any{alSym("ret"), -1}},
						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_out_oflags",
			[]any{[]any{alSym("sb"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("sb"), 2}, []any{alSym("ret"), 526913}},
			[]any{
				alSym("impl"),
				[]any{alSym("linux-kernel"), []any{alSym("ret"), 524353}},
				[]any{alSym("portable"), []any{alSym("ret"), 524865}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_trunc_tail",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("wrc"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("linux-kernel"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wrc"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("zrc"), alSym("i64"), -4}},
							[]any{
								alSym("while"),
								[]any{alSym("=="), alSym("zrc"), -4},
								[]any{alSym("set!"), alSym("zrc"), []any{alSym("sys"), alSym("ftruncate"), alSym("fd"), 0}},
							},
							[]any{alSym("ret"), alSym("wrc")},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rc"), alSym("i64"), -4}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("rc"), -4},
							[]any{
								alSym("set!"),
								alSym("rc"),
								[]any{alSym("sys"), alSym("ftruncate"), alSym("fd"), alSym("n")},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{
								alSym("src"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("src"), 0},
								[]any{
									alSym("!="),
									[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}, 61440},
									32768,
								},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("ret"), -1},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), alSym("wrc")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_mmap_anon",
			[]any{[]any{alSym("nbytes"), alSym("i64")}, []any{alSym("noreserve"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("flags"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("!="), alSym("noreserve"), 0}, 16418, 34},
					},
					[]any{
						alSym("m"),
						alSym("i64"),
						[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, alSym("flags"), -1, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
					[]any{alSym("ret"), -1},
				},
				[]any{alSym("ret"), alSym("m")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_grow_buf",
			[]any{
				[]any{alSym("old_p"), alSym("i64")},
				[]any{alSym("used"), alSym("i64")},
				[]any{alSym("cap"), alSym("i64")},
				[]any{alSym("other_cap"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ncap"), alSym("i64"), []any{alSym("shl"), alSym("cap"), 1}}},
				[]any{alSym("if"), []any{alSym("<="), alSym("ncap"), 0}, []any{alSym("ret"), -1}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
							[]any{
								alSym("used_sb"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{alSym("hp-get")},
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
										0,
									},
								},
							},
							[]any{
								alSym("mlft"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
									0,
								},
							},
						},
						[]any{alSym("if"), []any{alSym("u>"), alSym("used_sb"), alSym("mlft")}, []any{alSym("ret"), -2}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("mlft"), alSym("used_sb")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u>"), alSym("ncap"), alSym("rem")},
									[]any{alSym("u>"), alSym("other_cap"), alSym("rem")},
									[]any{alSym("u>"), []any{alSym("+"), alSym("ncap"), alSym("other_cap")}, alSym("rem")},
								},
								[]any{alSym("ret"), -2},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("nbuf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", alSym("ncap"), 0}}},
					[]any{alSym("if"), []any{alSym("<="), alSym("nbuf"), 0}, []any{alSym("ret"), -1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("used"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("nbuf")},
							[]any{alSym("i64->ptr"), alSym("old_p")},
							alSym("used"),
						},
					},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("old_p"), alSym("cap")},
					[]any{alSym("ret"), alSym("nbuf")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_read_stream",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 4096}},
					[]any{alSym("off"), alSym("i64"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
					0,
					[]any{alSym("+"), alSym("fd"), 1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sb_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("sbuf")}}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("off"), 4096},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{
										alSym("sys"),
										alSym("read"),
										alSym("fd"),
										[]any{alSym("+"), alSym("sb_i"), alSym("off")},
										[]any{alSym("-"), 4096, alSym("off")},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
										0,
										0,
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("call-void"), "rt_w1s_io_err"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("rc"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
										0,
										0,
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("off"), 0},
										[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
										[]any{alSym("ret"), []any{alSym("call"), "rt_w1s_str_from_buf", alSym("sb_i"), alSym("off")}},
									},
								},
							},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", 67112960, 1}}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("m"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
									0,
									0,
								},
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
							0,
							alSym("m"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
							0,
							67112960,
						},
						[]any{alSym("memcpy"), []any{alSym("i64->ptr"), alSym("m")}, alSym("sbuf"), alSym("off")},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), 67108865, alSym("off")}},
									[]any{
										alSym("chunk"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym(">"), alSym("rem"), 65536}, 65536, alSym("rem")},
									},
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{
											alSym("sys"),
											alSym("read"),
											alSym("fd"),
											[]any{alSym("+"), alSym("m"), alSym("off")},
											alSym("chunk"),
										},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rc"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
											0,
											0,
										},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), 67112960},
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("call-void"), "rt_w1s_io_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
								[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("off"), 67108864},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
											0,
											0,
										},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), 67112960},
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_rf_toolarge"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
							0,
							0,
						},
						[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("s"),
									alSym("val"),
									[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("m"), alSym("off")},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
								0,
								0,
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), 67112960},
							[]any{alSym("ret"), alSym("s")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_stat_at",
			[]any{
				[]any{alSym("dirfd"), alSym("i64")},
				[]any{alSym("cpath"), alSym("i64")},
				[]any{alSym("stx_flags"), alSym("i64")},
				[]any{alSym("fstat_flags"), alSym("i64")},
				[]any{alSym("out"), alSym("ptr")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("android"),
					[]any{
						alSym("tailcall"),
						"rt_w1s_fstatat_out",
						alSym("dirfd"),
						alSym("cpath"),
						alSym("fstat_flags"),
						alSym("out"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 256}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sys"),
									alSym("statx"),
									alSym("dirfd"),
									alSym("cpath"),
									alSym("stx_flags"),
									2047,
									[]any{alSym("ptr->i64"), alSym("buf")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rc"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("out"),
									0,
									[]any{
										alSym("and"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("buf"), 28}},
										65535,
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("out"),
									8,
									[]any{alSym("load"), alSym("i64"), alSym("buf"), 40},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("out"),
									16,
									[]any{alSym("load"), alSym("i64"), alSym("buf"), 112},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("out"),
									24,
									[]any{alSym("load"), alSym("i64"), alSym("buf"), 32},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("out"),
									32,
									[]any{
										alSym("or"),
										[]any{
											alSym("shl"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 136}},
											32,
										},
										[]any{
											alSym("and"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 140}},
											4294967295,
										},
									},
								},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("rc"), -38}, []any{alSym("=="), alSym("rc"), -1}},
							[]any{
								alSym("tailcall"),
								"rt_w1s_fstatat_out",
								alSym("dirfd"),
								alSym("cpath"),
								alSym("fstat_flags"),
								alSym("out"),
							},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fstatat_out",
			[]any{
				[]any{alSym("dirfd"), alSym("i64")},
				[]any{alSym("cpath"), alSym("i64")},
				[]any{alSym("fstat_flags"), alSym("i64")},
				[]any{alSym("out"), alSym("ptr")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 256}},
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("newfstatat"),
							alSym("dirfd"),
							alSym("cpath"),
							[]any{alSym("ptr->i64"), alSym("buf")},
							alSym("fstat_flags"),
						},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("st_dev"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("buf"), 0}},
						[]any{
							alSym("maj"),
							alSym("i64"),
							[]any{
								alSym("or"),
								[]any{alSym("and"), []any{alSym("shr"), alSym("st_dev"), 8}, 4095},
								[]any{alSym("and"), []any{alSym("shr"), alSym("st_dev"), 32}, 4294963200},
							},
						},
						[]any{
							alSym("min"),
							alSym("i64"),
							[]any{
								alSym("or"),
								[]any{alSym("and"), alSym("st_dev"), 255},
								[]any{alSym("and"), []any{alSym("shr"), alSym("st_dev"), 12}, 4294967040},
							},
						},
						[]any{
							alSym("mode"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("arch-id")}, 0},
								[]any{
									alSym("and"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 24}},
									4294967295,
								},
								[]any{
									alSym("and"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 16}},
									4294967295,
								},
							},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("out"), 0, alSym("mode")},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("out"),
						8,
						[]any{alSym("load"), alSym("i64"), alSym("buf"), 48},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("out"),
						16,
						[]any{alSym("load"), alSym("i64"), alSym("buf"), 88},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("out"),
						24,
						[]any{alSym("load"), alSym("i64"), alSym("buf"), 8},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("out"),
						32,
						[]any{alSym("or"), []any{alSym("shl"), alSym("maj"), 32}, alSym("min")},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_stat_fd",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("out"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ps"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_pal_fstat", alSym("fd"), []any{alSym("ptr->i64"), alSym("ps")}},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							0,
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("ps"), 0}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							8,
							[]any{alSym("load"), alSym("i64"), alSym("ps"), 8},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							16,
							[]any{alSym("load"), alSym("i64"), alSym("ps"), 16},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							24,
							[]any{alSym("load"), alSym("i64"), alSym("ps"), 32},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							32,
							[]any{alSym("load"), alSym("i64"), alSym("ps"), 40},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("emp_c"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_empty"}}, 2},
									16,
								},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1s_stat_at",
							alSym("fd"),
							alSym("emp_c"),
							4096,
							4096,
							alSym("out"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_stat_path",
			[]any{
				[]any{alSym("cpath"), alSym("i64")},
				[]any{alSym("nofollow"), alSym("i64")},
				[]any{alSym("out"), alSym("ptr")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ps"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_pal_stat",
									alSym("cpath"),
									alSym("nofollow"),
									[]any{alSym("ptr->i64"), alSym("ps")},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							0,
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("ps"), 0}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							8,
							[]any{alSym("load"), alSym("i64"), alSym("ps"), 8},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							16,
							[]any{alSym("load"), alSym("i64"), alSym("ps"), 16},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							24,
							[]any{alSym("load"), alSym("i64"), alSym("ps"), 32},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("out"),
							32,
							[]any{alSym("load"), alSym("i64"), alSym("ps"), 40},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("stx_fl"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("!="), alSym("nofollow"), 0}, 2304, 2048},
							},
							[]any{
								alSym("fstat_fl"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("!="), alSym("nofollow"), 0}, 256, 0},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1s_stat_at",
							-100,
							alSym("cpath"),
							alSym("stx_fl"),
							alSym("fstat_fl"),
							alSym("out"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_read_file",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 2}, 2},
						[]any{alSym("call-void"), "rt_sb_cap_err"},
					},
				},
				[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("oflags"),
							alSym("i64"),
							[]any{alSym("+"), 524288, []any{alSym("if"), []any{alSym("=="), alSym("sb"), 2}, 2048, 0}},
						},
						[]any{
							alSym("fd"),
							alSym("i64"),
							[]any{
								alSym("sys"),
								alSym("openat"),
								-100,
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
								alSym("oflags"),
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("fd"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{
								alSym("src"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
							},
							[]any{
								alSym("mode"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("src"), 0},
									0,
									[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
								},
							},
							[]any{
								alSym("fsize"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("src"), 0},
									0,
									[]any{alSym("load"), alSym("i64"), alSym("st"), 8},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("src"), 0},
								[]any{alSym("=="), []any{alSym("and"), alSym("mode"), 61440}, 16384},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("mode"), 61440}, 32768},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sb"), 2},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("call-void"), "rt_w1s_io_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{alSym("tailcall"), "rt_w1s_read_stream", alSym("fd")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("fsize"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sb"), 2},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
									},
								},
								[]any{alSym("tailcall"), "rt_w1s_read_stream", alSym("fd")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("fsize"), 268435456},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("totb"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), alSym("fsize"), 24}, -8},
									},
									[]any{
										alSym("used_sb"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{alSym("hp-get")},
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
												0,
											},
										},
									},
									[]any{
										alSym("mlft"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
										[]any{alSym("u>"), alSym("totb"), []any{alSym("-"), alSym("mlft"), alSym("used_sb")}},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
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
								[]any{alSym("+"), alSym("fd"), 1},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("out"),
										alSym("val"),
										[]any{alSym("call"), "rt_w1s_str_alloc_large", alSym("fsize"), 1},
									},
									[]any{alSym("off"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("off"), alSym("fsize")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("buf"),
												alSym("i64"),
												[]any{
													alSym("+"),
													[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
													16,
													alSym("off"),
												},
											},
											[]any{
												alSym("rc"),
												alSym("i64"),
												[]any{
													alSym("sys"),
													alSym("read"),
													alSym("fd"),
													alSym("buf"),
													[]any{alSym("-"), alSym("fsize"), alSym("off")},
												},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("rc"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
													0,
													0,
												},
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{alSym("call-void"), "rt_w1s_io_err"},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
										[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("off"), alSym("fsize")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}}},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oo")}, 8, alSym("off")},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
											alSym("off"),
											[]any{alSym("trunc"), alSym("i8"), 0},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
									0,
									0,
								},
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("ret"), alSym("out")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_write_file",
			[]any{[]any{alSym("path"), alSym("val")}, []any{alSym("content"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("path")}, 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("content")}, 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
					[]any{
						alSym("oflags"),
						alSym("i64"),
						[]any{alSym("+"), 524865, []any{alSym("if"), []any{alSym("=="), alSym("sb"), 2}, 2048, 0}},
					},
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("openat"),
							-100,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
							alSym("oflags"),
							420,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("fd"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{
								alSym("src"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
							},
							[]any{
								alSym("mode"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("src"), 0},
									0,
									[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("src"), 0},
								[]any{alSym("!="), []any{alSym("and"), alSym("mode"), 61440}, 32768},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("co"),
							alSym("i64"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("content")}, 2},
						},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("co")}, 8},
						},
						[]any{
							alSym("wrc"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1s_write_all_chk",
								alSym("fd"),
								[]any{alSym("+"), alSym("co"), 16},
								alSym("slen"),
							},
						},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("wrc"), 0},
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
		[]any{
			alSym("routine"),
			"rt_b_append_file",
			[]any{[]any{alSym("path"), alSym("val")}, []any{alSym("content"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("path")}, 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("content")}, 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
					[]any{
						alSym("base_flags"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 656449, 558145},
					},
					[]any{
						alSym("oflags"),
						alSym("i64"),
						[]any{
							alSym("+"),
							alSym("base_flags"),
							[]any{alSym("if"), []any{alSym("=="), alSym("sb"), 2}, 2048, 0},
						},
					},
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("openat"),
							-100,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
							alSym("oflags"),
							420,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("fd"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{
								alSym("src"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
							},
							[]any{
								alSym("mode"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("src"), 0},
									0,
									[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("src"), 0},
								[]any{alSym("!="), []any{alSym("and"), alSym("mode"), 61440}, 32768},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("co"),
							alSym("i64"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("content")}, 2},
						},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("co")}, 8},
						},
						[]any{
							alSym("wrc"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1s_write_all_chk",
								alSym("fd"),
								[]any{alSym("+"), alSym("co"), 16},
								alSym("slen"),
							},
						},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("wrc"), 0},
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
		[]any{
			alSym("routine"),
			"rt_b_mmap_file",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_sb_mmap"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("openat"),
							-100,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
							526336,
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("fd"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
						[]any{
							alSym("src"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
						},
						[]any{
							alSym("mode"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("src"), 0},
								0,
								[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
							},
						},
						[]any{
							alSym("fsize"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("src"), 0},
								0,
								[]any{alSym("load"), alSym("i64"), alSym("st"), 8},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("src"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("mode"), 61440}, 32768},
						[]any{
							alSym("progn"),
							[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_mmf_notreg"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("fsize"), 536870888},
						[]any{
							alSym("progn"),
							[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("fsize"), 0},
						[]any{alSym("tailcall"), "rt_w1s_read_stream", alSym("fd")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
							0,
							[]any{alSym("+"), alSym("fd"), 1},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("out"),
									alSym("val"),
									[]any{alSym("call"), "rt_w1s_str_alloc_large", alSym("fsize"), 1},
								},
								[]any{alSym("off"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("off"), alSym("fsize")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("buf"),
											alSym("i64"),
											[]any{
												alSym("+"),
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2},
												16,
												alSym("off"),
											},
										},
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{
												alSym("sys"),
												alSym("read"),
												alSym("fd"),
												alSym("buf"),
												[]any{alSym("-"), alSym("fsize"), alSym("off")},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("rc"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
												0,
												0,
											},
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{alSym("call-void"), "rt_w1s_io_err"},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
									[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}}},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oo")}, 8, alSym("off")},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
									alSym("off"),
									[]any{alSym("trunc"), alSym("i8"), 0},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
								0,
								0,
							},
							[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_rl_lookahead",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("bp"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("seen_cr"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("read"), alSym("fd"), alSym("bp"), 1},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rc"), 0},
							[]any{alSym("ret"), []any{alSym("if"), []any{alSym("!="), alSym("seen_cr"), 0}, 2, 1}},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), 4}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("b"), 10},
								[]any{alSym("ret"), []any{alSym("if"), []any{alSym("!="), alSym("seen_cr"), 0}, 2, 1}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("!="), alSym("b"), 13}, []any{alSym("!="), alSym("seen_cr"), 0}},
								[]any{alSym("ret"), 3},
							},
							[]any{alSym("set!"), alSym("seen_cr"), 1},
						},
					},
				},
				[]any{alSym("ret"), 3},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_rl_poison",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("call-void"), "rt_w1s_proc_lock"},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("ctx"), 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_rl_stdin_poison"}},
					0,
					1,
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
									[]any{alSym("shl"), []any{alSym("and"), alSym("ctx"), 63}, 5},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("ctx")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ofd"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}}},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("ofd"), 0},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("sp"),
									24,
									[]any{alSym("or"), alSym("ofd"), 4294967296},
								},
							},
						},
					},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fd_read_line",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("ctx"), 0},
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_rl_stdin_poison"}},
								0,
							},
							0,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_rl_toolarge"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("used_sb"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{alSym("hp-get")},
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
										0,
									},
								},
							},
							[]any{
								alSym("mlft"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
								[]any{alSym("u>"), 65536, []any{alSym("-"), alSym("mlft"), alSym("used_sb")}},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_sandbox_mem_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("buf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", 65536, 0}}},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("buf"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("cap"), alSym("i64"), 65536},
							[]any{alSym("n"), alSym("i64"), 0},
							[]any{alSym("got"), alSym("i64"), 0},
							[]any{alSym("lim"), alSym("i64"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
							0,
							alSym("buf"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
							0,
							alSym("cap"),
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("n"), alSym("cap")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("cap"), 16777216},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("lim"), []any{alSym("call"), "rt_w1s_rl_lookahead", alSym("fd")}},
											[]any{alSym("break")},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("ncap"), alSym("i64"), []any{alSym("shl"), alSym("cap"), 1}}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("used_sb"),
														alSym("i64"),
														[]any{
															alSym("-"),
															[]any{alSym("hp-get")},
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
																0,
															},
														},
													},
													[]any{
														alSym("mlft"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
															0,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
														[]any{
															alSym("u>"),
															[]any{alSym("+"), alSym("cap"), alSym("ncap")},
															[]any{alSym("-"), alSym("mlft"), alSym("used_sb")},
														},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
															0,
															0,
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
															0,
															0,
														},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
														[]any{alSym("call-void"), "rt_sandbox_mem_err"},
														[]any{alSym("ret"), []any{nil}},
													},
												},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("nbuf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", alSym("ncap"), 0}}},
											[]any{
												alSym("if"),
												[]any{alSym("<="), alSym("nbuf"), 0},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
														0,
														0,
													},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
													[]any{alSym("call-void"), "rt_w1s_io_err"},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("memcpy"),
												[]any{alSym("i64->ptr"), alSym("nbuf")},
												[]any{alSym("i64->ptr"), alSym("buf")},
												alSym("n"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
												0,
												alSym("nbuf"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
												0,
												alSym("ncap"),
											},
											[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
											[]any{alSym("set!"), alSym("buf"), alSym("nbuf")},
											[]any{alSym("set!"), alSym("cap"), alSym("ncap")},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("read"), alSym("fd"), []any{alSym("+"), alSym("buf"), alSym("n")}, 1},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rc"), 0},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("got"), 0}, []any{alSym("break")}},
								},
								[]any{alSym("set!"), alSym("got"), 1},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("n")},
										},
										10,
									},
									[]any{alSym("break")},
								},
								[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("lim"), 3},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
									0,
									0,
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
								[]any{alSym("call-void"), "rt_w1s_rl_poison", alSym("ctx")},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_rl_toolarge"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("lim"), 4}, []any{alSym("set!"), alSym("got"), 0}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("got"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
									0,
									0,
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("lim"), 2},
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("n"), 0},
									[]any{
										alSym("=="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("buf")},
												[]any{alSym("-"), alSym("n"), 1},
											},
										},
										13,
									},
								},
							},
							[]any{alSym("set!"), alSym("n"), []any{alSym("-"), alSym("n"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("used_sb"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{alSym("hp-get")},
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
												0,
											},
										},
									},
									[]any{
										alSym("mlft"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
										[]any{
											alSym("u>"),
											[]any{alSym("+"), alSym("cap"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8}},
											[]any{alSym("-"), alSym("mlft"), alSym("used_sb")},
										},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
											0,
											0,
										},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
										[]any{alSym("call-void"), "rt_sandbox_mem_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("s"),
									alSym("val"),
									[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf"), alSym("n")},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
								0,
								0,
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
							[]any{alSym("ret"), alSym("s")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_read_line",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{alSym("tailcall"), "rt_w1s_fd_read_line", 0, 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_unpack_i64pair",
			[]any{
				[]any{alSym("p_in"), alSym("i64")},
				[]any{alSym("dst_end"), alSym("i64")},
				[]any{alSym("pobj"), alSym("i64")},
				[]any{alSym("robj"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("plen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pobj")}, 8},
					},
					[]any{
						alSym("rlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("robj")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("plen"), 0},
						[]any{alSym("<"), alSym("rlen"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("rlen"), 1}, 0},
						[]any{alSym("u>"), alSym("plen"), 67108864},
						[]any{alSym("u>"), alSym("rlen"), 67108864},
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("p"), alSym("i64"), alSym("p_in")},
						[]any{alSym("pi"), alSym("i64"), 0},
						[]any{alSym("ri"), alSym("i64"), 0},
						[]any{
							alSym("next_rel"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), 0, alSym("rlen")},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("robj")}, 16},
								-1,
							},
						},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("pobj"), 16}}},
						[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("robj"), 16}}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pi"), alSym("plen")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("v"), alSym("i64"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("pi"), alSym("next_rel")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("v"),
										[]any{alSym("loadx"), alSym("i64"), alSym("rp"), []any{alSym("+"), alSym("ri"), 1}, 8, 0},
									},
									[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 2}},
									[]any{
										alSym("set!"),
										alSym("next_rel"),
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("ri"), alSym("rlen")},
											[]any{alSym("loadx"), alSym("i64"), alSym("rp"), alSym("ri"), 8, 0},
											-1,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("v"),
									[]any{alSym("loadx"), alSym("i64"), alSym("pp"), alSym("pi"), 8, 0},
								},
							},
							[]any{alSym("set!"), alSym("pi"), []any{alSym("+"), alSym("pi"), 1}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("v"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("zc"), alSym("i64"), []any{alSym("-"), 0, alSym("v")}}},
									[]any{
										alSym("if"),
										[]any{alSym("u>"), alSym("zc"), []any{alSym("-"), alSym("dst_end"), alSym("p")}},
										[]any{alSym("ret"), -1},
									},
									[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), alSym("zc")}},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("shr"), alSym("v"), 56}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("u>"), alSym("cnt"), 7},
											[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dst_end"), alSym("p")}},
										},
										[]any{alSym("ret"), -1},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("val_u"),
												alSym("i64"),
												[]any{
													alSym("and"),
													alSym("v"),
													[]any{alSym("-"), []any{alSym("shl"), 1, []any{alSym("shl"), alSym("cnt"), 3}}, 1},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), []any{alSym("-"), alSym("dst_end"), alSym("p")}, 8},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, alSym("val_u")},
												[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), alSym("cnt")}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("cnt")},
													[]any{
														alSym("store"),
														alSym("i8"),
														[]any{alSym("i64->ptr"), alSym("p")},
														0,
														[]any{alSym("trunc"), alSym("i8"), alSym("val_u")},
													},
													[]any{alSym("set!"), alSym("val_u"), []any{alSym("shr"), alSym("val_u"), 8}},
													[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("!="), alSym("ri"), alSym("rlen")}, []any{alSym("ret"), -1}},
					[]any{alSym("ret"), alSym("p")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_unpack_chunks",
			[]any{
				[]any{alSym("dst_start"), alSym("i64")},
				[]any{alSym("chunks"), alSym("val")},
				[]any{alSym("dst_end"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("i64"), alSym("dst_start")},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("chunks")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("el"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 7},
							},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 15},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("el"), 7}, 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("el"), 3}}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("v"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("zc"), alSym("i64"), []any{alSym("-"), 0, alSym("v")}}},
										[]any{
											alSym("if"),
											[]any{alSym("u>"), alSym("zc"), []any{alSym("-"), alSym("dst_end"), alSym("p")}},
											[]any{alSym("ret"), -1},
										},
										[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), alSym("zc")}},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("shr"), alSym("v"), 56}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("u>"), alSym("cnt"), 7},
												[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dst_end"), alSym("p")}},
											},
											[]any{alSym("ret"), -1},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("val_u"),
													alSym("i64"),
													[]any{
														alSym("and"),
														alSym("v"),
														[]any{alSym("-"), []any{alSym("shl"), 1, []any{alSym("shl"), alSym("cnt"), 3}}, 1},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">="), []any{alSym("-"), alSym("dst_end"), alSym("p")}, 8},
												[]any{
													alSym("progn"),
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, alSym("val_u")},
													[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), alSym("cnt")}},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("k"), alSym("i64"), 0}},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("k"), alSym("cnt")},
														[]any{
															alSym("store"),
															alSym("i8"),
															[]any{alSym("i64->ptr"), alSym("p")},
															0,
															[]any{alSym("trunc"), alSym("i8"), alSym("val_u")},
														},
														[]any{alSym("set!"), alSym("val_u"), []any{alSym("shr"), alSym("val_u"), 8}},
														[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
														[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
													},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("el"), 7}, 2},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("sobj"), alSym("i64"), []any{alSym("-"), alSym("el"), 2}},
										[]any{
											alSym("slen"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sobj")}, 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>"), alSym("slen"), []any{alSym("-"), alSym("dst_end"), alSym("p")}},
										[]any{alSym("ret"), -1},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("slen"), 0},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), alSym("p")},
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sobj"), 16}},
											alSym("slen"),
										},
									},
									[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), alSym("slen")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), alSym("el"), 7}, 5},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("vobj"), alSym("i64"), []any{alSym("-"), alSym("el"), 5}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("and"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vobj")}, 0},
													248,
												},
												104,
											},
											[]any{alSym("ret"), -1},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vobj")}, 8},
												2,
											},
											[]any{alSym("ret"), -1},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("pv"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vobj")}, 16},
												},
												[]any{
													alSym("rv"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vobj")}, 24},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("!="), []any{alSym("and"), alSym("pv"), 7}, 5},
													[]any{alSym("!="), []any{alSym("and"), alSym("rv"), 7}, 5},
												},
												[]any{alSym("ret"), -1},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{alSym("pobj"), alSym("i64"), []any{alSym("-"), alSym("pv"), 5}},
													[]any{alSym("robj"), alSym("i64"), []any{alSym("-"), alSym("rv"), 5}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{
															alSym("!="),
															[]any{
																alSym("and"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pobj")}, 0},
																248,
															},
															136,
														},
														[]any{
															alSym("!="),
															[]any{
																alSym("and"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("robj")}, 0},
																248,
															},
															136,
														},
													},
													[]any{alSym("ret"), -1},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("np"),
															alSym("i64"),
															[]any{
																alSym("call"),
																"rt_w1s_unpack_i64pair",
																alSym("p"),
																alSym("dst_end"),
																alSym("pobj"),
																alSym("robj"),
															},
														},
													},
													[]any{alSym("if"), []any{alSym("<"), alSym("np"), 0}, []any{alSym("ret"), -1}},
													[]any{alSym("set!"), alSym("p"), alSym("np")},
												},
											},
										},
									},
									[]any{alSym("ret"), -1},
								},
							},
						},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("cur"), 7}, []any{alSym("ret"), -1}},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_write_elf_raw",
			[]any{[]any{alSym("path"), alSym("val")}, []any{alSym("chunks"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("chunks")}, 7}, 1},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("co"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("chunks")}, 1},
					},
					[]any{
						alSym("hdr_w"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("co")}, 8},
					},
					[]any{
						alSym("tail"),
						alSym("val"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("co")}, 16},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hdr_w"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tsz"), alSym("i64"), []any{alSym("sar"), alSym("hdr_w"), 3}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("tsz"), 0},
							[]any{alSym("u>"), alSym("tsz"), 268435456},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("msz"), alSym("i64"), []any{alSym("+"), alSym("tsz"), 4096}},
							[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("used_sb"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{alSym("hp-get")},
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
												0,
											},
										},
									},
									[]any{
										alSym("mlft"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
										[]any{alSym("u>"), alSym("msz"), []any{alSym("-"), alSym("mlft"), alSym("used_sb")}},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_sandbox_mem_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("buf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", alSym("msz"), 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("buf"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1s_io_err"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
								0,
								alSym("buf"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
								0,
								alSym("msz"),
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("call"),
										"rt_w1s_unpack_chunks",
										alSym("buf"),
										alSym("tail"),
										[]any{alSym("+"), alSym("buf"), alSym("tsz")},
									},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
										0,
										0,
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
										0,
										0,
									},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("msz")},
									[]any{alSym("call-void"), "rt_w1s_io_err"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
									[]any{alSym("oflags"), alSym("i64"), []any{alSym("call"), "rt_w1s_out_oflags", alSym("sb")}},
									[]any{
										alSym("fd"),
										alSym("i64"),
										[]any{
											alSym("sys"),
											alSym("openat"),
											-100,
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
											alSym("oflags"),
											493,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("fd"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
											0,
											0,
										},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("msz")},
										[]any{alSym("call-void"), "rt_w1s_io_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sb"), 2},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
											[]any{
												alSym("src"),
												alSym("i64"),
												[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
											},
											[]any{
												alSym("mode"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("<"), alSym("src"), 0},
													0,
													[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("<"), alSym("src"), 0},
												[]any{alSym("!="), []any{alSym("and"), alSym("mode"), 61440}, 32768},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
													0,
													0,
												},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("msz")},
												[]any{alSym("call-void"), "rt_w1s_io_err"},
												[]any{alSym("ret"), []any{nil}},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("wrc"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w1s_write_all_chk", alSym("fd"), alSym("buf"), alSym("tsz")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("oflags"), 512}, 0},
										[]any{
											alSym("set!"),
											alSym("wrc"),
											[]any{
												alSym("call"),
												"rt_w1s_trunc_tail",
												alSym("fd"),
												[]any{alSym("if"), []any{alSym("=="), alSym("wrc"), 0}, alSym("tsz"), 0},
												alSym("wrc"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("wrc"), 0},
										[]any{alSym("sys-void"), alSym("fchmod"), alSym("fd"), 493},
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
										0,
										0,
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
										0,
										0,
									},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("msz")},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("wrc"), 0},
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
			"rt_b_sys_stat",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 2}, 2},
					[]any{alSym("call-void"), "rt_sb_cap_err"},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
					[]any{
						alSym("cpath"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
					},
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1s_stat_path", alSym("cpath"), 0, alSym("st")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("rc"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("rc"), -2},
							[]any{alSym("=="), alSym("rc"), -20},
							[]any{alSym("=="), alSym("rc"), -36},
						},
						[]any{alSym("ret"), []any{nil}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("mode"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
						[]any{alSym("fsize"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}},
						[]any{alSym("mtime"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 16}},
						[]any{
							alSym("dir_v"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("mode"), 61440}, 16384},
								[]any{alSym("true")},
								[]any{nil},
							},
						},
						[]any{alSym("l1"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("dir_v"), []any{nil}}},
						[]any{
							alSym("l2"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_b_cons",
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("mode"), 3}},
								alSym("l1"),
							},
						},
						[]any{
							alSym("mt_v"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("mtime"), -1152921504606846976},
									[]any{alSym("<="), alSym("mtime"), 1152921504606846975},
								},
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("mtime"), 3}},
								[]any{alSym("call"), "rt_i64_to_val", alSym("mtime")},
							},
						},
						[]any{alSym("l3"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("mt_v"), alSym("l2")}},
						[]any{
							alSym("sz_v"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("fsize"), -1152921504606846976},
									[]any{alSym("<="), alSym("fsize"), 1152921504606846975},
								},
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("fsize"), 3}},
								[]any{alSym("call"), "rt_i64_to_val", alSym("fsize")},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_b_cons", alSym("sz_v"), alSym("l3")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_lstat",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 2}, 2},
					[]any{alSym("call-void"), "rt_sb_cap_err"},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
					[]any{
						alSym("cpath"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
					},
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1s_stat_path", alSym("cpath"), 1, alSym("st")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("rc"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("rc"), -2},
							[]any{alSym("=="), alSym("rc"), -20},
							[]any{alSym("=="), alSym("rc"), -36},
						},
						[]any{alSym("ret"), []any{nil}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("mode"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
						[]any{alSym("fsize"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}},
						[]any{alSym("mtime"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 16}},
						[]any{
							alSym("dir_v"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("mode"), 61440}, 16384},
								[]any{alSym("true")},
								[]any{nil},
							},
						},
						[]any{alSym("l1"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("dir_v"), []any{nil}}},
						[]any{
							alSym("l2"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_b_cons",
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("mode"), 3}},
								alSym("l1"),
							},
						},
						[]any{
							alSym("mt_v"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("mtime"), -1152921504606846976},
									[]any{alSym("<="), alSym("mtime"), 1152921504606846975},
								},
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("mtime"), 3}},
								[]any{alSym("call"), "rt_i64_to_val", alSym("mtime")},
							},
						},
						[]any{alSym("l3"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("mt_v"), alSym("l2")}},
						[]any{
							alSym("sz_v"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("fsize"), -1152921504606846976},
									[]any{alSym("<="), alSym("fsize"), 1152921504606846975},
								},
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("fsize"), 3}},
								[]any{alSym("call"), "rt_i64_to_val", alSym("fsize")},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_b_cons", alSym("sz_v"), alSym("l3")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_readlink",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 4096}},
					[]any{alSym("buf_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("buf")}},
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("readlinkat"),
							-100,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
							alSym("buf_i"),
							4096,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym(">="), alSym("rc"), 4096}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf_i"), alSym("rc")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_getcwd",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 4096}},
					[]any{alSym("buf_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("buf")}},
					[]any{alSym("rc"), alSym("i64"), []any{alSym("sys"), alSym("getcwd"), alSym("buf_i"), 4096}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("rc"), 2},
						[]any{
							alSym("!="),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), 0}},
							47,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf_i"), []any{alSym("-"), alSym("rc"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_write_stdout",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("so"), alSym("i64"), []any{alSym("-"), alSym("ws"), 2}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
						},
						[]any{
							alSym("wrc"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1s_write_all_chk",
								1,
								[]any{alSym("+"), alSym("so"), 16},
								alSym("slen"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("wrc"), 0},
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
		[]any{
			alSym("routine"),
			"rt_b_sys_fd_read_bytes",
			[]any{[]any{alSym("fdv"), alSym("val")}, []any{alSym("nv"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_val_to_raw_i64", alSym("fdv")}},
					[]any{alSym("max_n"), alSym("i64"), []any{alSym("call"), "rt_val_to_raw_i64", alSym("nv")}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1s_chk_cap",
					[]any{alSym("if"), []any{alSym("u<="), alSym("fd"), 2}, 1, 3},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("fd"), 0},
						[]any{alSym(">"), alSym("fd"), 2147483647},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("max_n"), 0},
						[]any{alSym("u>"), alSym("max_n"), 268435456},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("max_n"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("raw"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("raw")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), 16, 8}, 248},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, 0},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("raw"), 5}}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("max_n"), 4096},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
							[]any{alSym("r"), alSym("i64"), -4},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("r"), -4},
							[]any{
								alSym("set!"),
								alSym("r"),
								[]any{alSym("call"), "rt_pal_read", alSym("fd"), alSym("sbuf"), alSym("max_n")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("r"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("totb"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("r")}, 7}, -8},
								},
								[]any{alSym("raw"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("raw")}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("pp"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
							},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("r")},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("r"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("raw"), 16}},
										[]any{alSym("i64->ptr"), alSym("sbuf")},
										alSym("r"),
									},
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("raw"), 5}}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("sz"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), alSym("max_n"), 4095}, -4096},
						},
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("used_sb"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{alSym("hp-get")},
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
											0,
										},
									},
								},
								[]any{
									alSym("mlft"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
									[]any{alSym("u>"), alSym("sz"), []any{alSym("-"), alSym("mlft"), alSym("used_sb")}},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_sandbox_mem_err"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("buf"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon", alSym("sz")}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("buf"), 0}, []any{alSym("u>"), alSym("buf"), -4096}},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
							0,
							alSym("buf"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
							0,
							alSym("sz"),
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("r"), alSym("i64"), -4}},
							[]any{
								alSym("while"),
								[]any{alSym("=="), alSym("r"), -4},
								[]any{
									alSym("set!"),
									alSym("r"),
									[]any{alSym("call"), "rt_pal_read", alSym("fd"), alSym("buf"), alSym("max_n")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("r"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
										0,
										0,
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
										0,
										0,
									},
									[]any{alSym("call"), "rt_pal_munmap", alSym("buf"), alSym("sz")},
									[]any{alSym("call-void"), "rt_w1s_io_err"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("totb"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("r")}, 7}, -8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("used_sb"),
												alSym("i64"),
												[]any{
													alSym("-"),
													[]any{alSym("hp-get")},
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
														0,
													},
												},
											},
											[]any{
												alSym("mlft"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
												[]any{
													alSym("u>"),
													[]any{alSym("+"), alSym("sz"), alSym("totb")},
													[]any{alSym("-"), alSym("mlft"), alSym("used_sb")},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
													0,
													0,
												},
												[]any{alSym("call"), "rt_pal_munmap", alSym("buf"), alSym("sz")},
												[]any{alSym("call-void"), "rt_sandbox_mem_err"},
												[]any{alSym("ret"), []any{nil}},
											},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("raw"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
										[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("raw")}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("pp"),
										0,
										[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
									},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("r")},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("r"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
											[]any{
												alSym("memcpy"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("raw"), 16}},
												[]any{alSym("i64->ptr"), alSym("buf")},
												alSym("r"),
											},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
										0,
										0,
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
										0,
										0,
									},
									[]any{alSym("call"), "rt_pal_munmap", alSym("buf"), alSym("sz")},
									[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("raw"), 5}}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_fd_write_bytes",
			[]any{
				[]any{alSym("fdv"), alSym("val")},
				[]any{alSym("buf"), alSym("val")},
				[]any{alSym("offv"), alSym("val")},
				[]any{alSym("lenv"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_val_to_raw_i64", alSym("fdv")}},
					[]any{alSym("off"), alSym("i64"), []any{alSym("call"), "rt_val_to_raw_i64", alSym("offv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_val_to_raw_i64", alSym("lenv")}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1s_chk_cap",
					[]any{alSym("if"), []any{alSym("u<="), alSym("fd"), 2}, 1, 5},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("fd"), 0},
						[]any{alSym(">"), alSym("fd"), 2147483647},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("buf")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
						[]any{alSym("obj"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 2},
						[]any{alSym("set!"), alSym("obj"), []any{alSym("-"), alSym("w"), 2}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tg"), 5},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("o5"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("o5")}, 0},
											248,
										},
										248,
									},
									[]any{alSym("set!"), alSym("obj"), alSym("o5")},
									[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
								},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("blen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("off"), 0},
								[]any{alSym("<"), alSym("n"), 0},
								[]any{alSym(">"), alSym("off"), alSym("blen")},
								[]any{alSym(">"), alSym("n"), []any{alSym("-"), alSym("blen"), alSym("off")}},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("sent"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("sent"), alSym("n")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("wrc"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_pal_write",
												alSym("fd"),
												[]any{
													alSym("+"),
													[]any{alSym("+"), alSym("obj"), 16},
													[]any{alSym("+"), alSym("off"), alSym("sent")},
												},
												[]any{alSym("-"), alSym("n"), alSym("sent")},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("wrc"), -4}, []any{alSym("continue")}},
									[]any{
										alSym("if"),
										[]any{alSym("<="), alSym("wrc"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w1s_io_err"},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("set!"), alSym("sent"), []any{alSym("+"), alSym("sent"), alSym("wrc")}},
								},
							},
							[]any{alSym("tailcall"), "rt_i64_to_val", alSym("sent")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_mkdir",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("mkdirat"),
							-100,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
							493,
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("=="), alSym("rc"), -17}},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_rename",
			[]any{[]any{alSym("src"), alSym("val")}, []any{alSym("dst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("src")},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("dst")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("renameat"),
							-100,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 2}, 16},
							-100,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 2}, 16},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("true")}, []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_unlink",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("unlinkat"),
							-100,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
							0,
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("true")}, []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_readdir",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("tailcall"),
						"rt_pal_dir_list",
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
					},
				},
				[]any{alSym("portable")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("oflags"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 540672, 589824},
					},
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("openat"),
							-100,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
							alSym("oflags"),
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{alSym("buf_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
						[]any{alSym("acc"), alSym("val"), []any{nil}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
						0,
						[]any{alSym("+"), alSym("fd"), 1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nread"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("getdents64"), alSym("fd"), alSym("buf_i"), 4096},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("nread"), -4}, []any{alSym("continue")}},
							[]any{alSym("if"), []any{alSym("<="), alSym("nread"), 0}, []any{alSym("break")}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("pos"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("nread")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("ent"), alSym("i64"), []any{alSym("+"), alSym("buf_i"), alSym("pos")}},
											[]any{
												alSym("b0"),
												alSym("i64"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ent")}, 16},
												},
											},
											[]any{
												alSym("b1"),
												alSym("i64"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ent")}, 17},
												},
											},
											[]any{
												alSym("reclen"),
												alSym("i64"),
												[]any{alSym("or"), alSym("b0"), []any{alSym("shl"), alSym("b1"), 8}},
											},
										},
										[]any{alSym("if"), []any{alSym("<="), alSym("reclen"), 0}, []any{alSym("break")}},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), alSym("reclen")}},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("name_p"), alSym("i64"), []any{alSym("+"), alSym("ent"), 19}},
												[]any{
													alSym("c0"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("name_p")}, 0},
													},
												},
												[]any{alSym("skip"), alSym("i64"), 0},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("c0"), 46},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("c1"),
															alSym("i64"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("name_p")}, 1},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("c1"), 0},
														[]any{alSym("set!"), alSym("skip"), 1},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("c1"), 46},
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("zext"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("name_p")}, 2},
																	},
																	0,
																},
															},
															[]any{alSym("set!"), alSym("skip"), 1},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("skip"), 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_w1s_str_from_cstr", alSym("name_p")}}},
													[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("s"), alSym("acc")}},
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
						0,
						0,
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_close_gt2",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("fd"), 2},
				[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_exec_fail_p",
			[]any{[]any{alSym("rc"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("rc"), -2},
					[]any{alSym("=="), alSym("rc"), -13},
					[]any{alSym("=="), alSym("rc"), -8},
					[]any{alSym("=="), alSym("rc"), -20},
					[]any{alSym("=="), alSym("rc"), -40},
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("rc"), -36},
					[]any{alSym("=="), alSym("rc"), -21},
					[]any{alSym("=="), alSym("rc"), -7},
					[]any{alSym("=="), alSym("rc"), -26},
					[]any{alSym("=="), alSym("rc"), -5},
				},
				[]any{alSym("ret"), 1},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_exec_fail_text",
			[]any{
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("cap"), alSym("i64")},
				[]any{alSym("cmd0"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("clen"), alSym("i64"), 0},
					[]any{alSym("has_slash"), alSym("i64"), 0},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("clen"), 4096},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("cmd0")}, alSym("clen")},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("break")}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("c"), 47},
							[]any{alSym("set!"), alSym("has_slash"), 1},
						},
					},
					[]any{alSym("set!"), alSym("clen"), []any{alSym("+"), alSym("clen"), 1}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("pre"),
							alSym("i64"),
							[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1s_sexec_pre"}}, 2},
						},
						[]any{
							alSym("post"),
							alSym("i64"),
							[]any{
								alSym("-"),
								[]any{
									alSym("val->i64"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("has_slash"), 0},
										[]any{alSym("data"), "rt_d_w1s_sexec_post2"},
										[]any{alSym("data"), "rt_d_w1s_sexec_post"},
									},
								},
								2,
							},
						},
						[]any{
							alSym("prel"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pre")}, 8},
						},
						[]any{
							alSym("postl"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("post")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym(">"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("prel"), alSym("clen")},
								[]any{alSym("+"), alSym("postl"), 1},
							},
							alSym("cap"),
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("buf")},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pre"), 16}},
						alSym("prel"),
					},
					[]any{alSym("set!"), alSym("n"), alSym("prel")},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("n")}},
						[]any{alSym("i64->ptr"), alSym("cmd0")},
						alSym("clen"),
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), alSym("clen")}},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("n")}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("post"), 16}},
						alSym("postl"),
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), alSym("postl")}},
					[]any{
						alSym("store"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("n")}},
						0,
						[]any{alSym("trunc"), alSym("i8"), 10},
					},
					[]any{alSym("ret"), []any{alSym("+"), alSym("n"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_exec_try_pfx",
			[]any{
				[]any{alSym("pfx"), alSym("val")},
				[]any{alSym("cmd_cstr"), alSym("i64")},
				[]any{alSym("pbuf"), alSym("i64")},
				[]any{alSym("av_ptr"), alSym("i64")},
				[]any{alSym("envp"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("po"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pfx")}, 2}},
					[]any{
						alSym("plen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("po")}, 8},
					},
					[]any{alSym("clen"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("cmd_cstr")}, alSym("clen")},
						},
						0,
					},
					[]any{alSym("set!"), alSym("clen"), []any{alSym("+"), alSym("clen"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), []any{alSym("+"), alSym("plen"), alSym("clen"), 1}, 512},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), alSym("pbuf")},
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("po"), 16}},
					alSym("plen"),
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pbuf"), alSym("plen")}},
					[]any{alSym("i64->ptr"), alSym("cmd_cstr")},
					[]any{alSym("+"), alSym("clen"), 1},
				},
				[]any{alSym("sys-void"), alSym("execve"), alSym("pbuf"), alSym("av_ptr"), alSym("envp")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_exec",
			[]any{[]any{alSym("argv"), alSym("val")}, []any{alSym("stdin_str"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("stdin_str")}, 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("argv")}, 7}, 1},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2064}}},
					[]any{alSym("cur"), alSym("val"), alSym("argv")},
					[]any{alSym("argc"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("argc"), 256},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("elem"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									8,
								},
							},
						},
						[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("elem")},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("av_buf")},
							alSym("argc"),
							8,
							0,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("elem")}, 2}, 16},
						},
						[]any{alSym("set!"), alSym("argc"), []any{alSym("+"), alSym("argc"), 1}},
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
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("storex"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("av_buf")},
					alSym("argc"),
					8,
					0,
					0,
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p1"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
						[]any{alSym("p2"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
						[]any{alSym("p3"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
						[]any{alSym("r1"), alSym("i64"), []any{alSym("sys"), alSym("pipe2"), alSym("p1"), 524288}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("r1"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("r2"), alSym("i64"), []any{alSym("sys"), alSym("pipe2"), alSym("p2"), 524288}}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("r2"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("sys-void"),
									alSym("close"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p1")}, 0},
									},
								},
								[]any{
									alSym("sys-void"),
									alSym("close"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p1")}, 4},
									},
								},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("r3"), alSym("i64"), []any{alSym("sys"), alSym("pipe2"), alSym("p3"), 524288}}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("r3"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("sys-void"),
									alSym("close"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p1")}, 0},
									},
								},
								[]any{
									alSym("sys-void"),
									alSym("close"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p1")}, 4},
									},
								},
								[]any{
									alSym("sys-void"),
									alSym("close"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p2")}, 0},
									},
								},
								[]any{
									alSym("sys-void"),
									alSym("close"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p2")}, 4},
									},
								},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("in_rd"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p1")}, 0},
								},
							},
							[]any{
								alSym("in_wr"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p1")}, 4},
								},
							},
							[]any{
								alSym("out_rd"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p2")}, 0},
								},
							},
							[]any{
								alSym("out_wr"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p2")}, 4},
								},
							},
							[]any{
								alSym("err_rd"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p3")}, 0},
								},
							},
							[]any{
								alSym("err_wr"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p3")}, 4},
								},
							},
							[]any{alSym("pid"), alSym("i64"), []any{alSym("sys"), alSym("clone"), 17, 0, 0, 0, 0}},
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
										alSym("err_wr"),
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("call"), "rt_w1s_exec_fail_p", alSym("pid")}, 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("mb"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4608}}},
											[]any{
												alSym("ml"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_w1s_exec_fail_text",
													alSym("mb"),
													4608,
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("av_buf")}, 0},
												},
											},
										},
										[]any{alSym("sys-void"), alSym("close"), alSym("in_rd")},
										[]any{alSym("sys-void"), alSym("close"), alSym("in_wr")},
										[]any{alSym("sys-void"), alSym("close"), alSym("out_rd")},
										[]any{alSym("sys-void"), alSym("close"), alSym("out_wr")},
										[]any{alSym("sys-void"), alSym("close"), alSym("err_rd")},
										[]any{alSym("sys-void"), alSym("close"), alSym("err_wr")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("err_s"),
													alSym("val"),
													[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("mb"), alSym("ml")},
												},
												[]any{alSym("l1"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("err_s"), []any{nil}}},
												[]any{
													alSym("l2"),
													alSym("val"),
													[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_empty"}, alSym("l1")},
												},
											},
											[]any{
												alSym("ret"),
												[]any{
													alSym("call"),
													"rt_b_cons",
													[]any{alSym("fix-word"), []any{alSym("shl"), 127, 3}},
													alSym("l2"),
												},
											},
										},
									},
								},
							},
							[]any{alSym("portable")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("pid"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("in_rd")},
								[]any{alSym("sys-void"), alSym("close"), alSym("in_wr")},
								[]any{alSym("sys-void"), alSym("close"), alSym("out_rd")},
								[]any{alSym("sys-void"), alSym("close"), alSym("out_wr")},
								[]any{alSym("sys-void"), alSym("close"), alSym("err_rd")},
								[]any{alSym("sys-void"), alSym("close"), alSym("err_wr")},
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("pid"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cmd0"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("av_buf")}, 0},
									},
									[]any{
										alSym("envp"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
											0,
										},
									},
									[]any{alSym("pbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
								},
								[]any{alSym("call-void"), "rt_w1s_sig_dfl_child"},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("in_rd"), 0},
									[]any{alSym("sys-void"), alSym("dup3"), alSym("in_rd"), 0, 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("out_wr"), 1},
									[]any{alSym("sys-void"), alSym("dup3"), alSym("out_wr"), 1, 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("err_wr"), 2},
									[]any{alSym("sys-void"), alSym("dup3"), alSym("err_wr"), 2, 0},
								},
								[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("in_rd")},
								[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("in_wr")},
								[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("out_rd")},
								[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("out_wr")},
								[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("err_rd")},
								[]any{alSym("call-void"), "rt_w1s_close_gt2", alSym("err_wr")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("has_slash"), alSym("i64"), 0}, []any{alSym("clen"), alSym("i64"), 0}},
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
										alSym("if"),
										[]any{alSym("!="), alSym("has_slash"), 0},
										[]any{alSym("sys-void"), alSym("execve"), alSym("cmd0"), alSym("av_buf"), alSym("envp")},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("clen"), 0},
											[]any{
												alSym("progn"),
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
									},
									[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_w1s_sexec_pre"}},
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
						[]any{alSym("sys-void"), alSym("close"), alSym("err_wr")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("sobj0"),
									alSym("i64"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("stdin_str")}, 2},
								},
								[]any{
									alSym("sin_len"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sobj0")}, 8},
								},
								[]any{alSym("sin_off"), alSym("i64"), 0},
								[]any{alSym("in_open"), alSym("i64"), 0},
								[]any{alSym("out_open"), alSym("i64"), 1},
								[]any{alSym("err_open"), alSym("i64"), 1},
								[]any{alSym("out_buf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", 65536, 0}},
								[]any{alSym("out_used"), alSym("i64"), 0},
								[]any{alSym("out_cap"), alSym("i64"), 65536},
								[]any{alSym("err_buf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", 65536, 0}},
								[]any{alSym("err_used"), alSym("i64"), 0},
								[]any{alSym("err_cap"), alSym("i64"), 65536},
								[]any{alSym("grow_rc"), alSym("i64"), 0},
								[]any{alSym("pfd"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 24}}},
								[]any{alSym("wst"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("sin_len"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("fcntl"), alSym("in_wr"), 4, 2048},
									[]any{alSym("set!"), alSym("in_open"), 1},
								},
								[]any{alSym("sys-void"), alSym("close"), alSym("in_wr")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<="), alSym("out_buf"), 0},
									[]any{alSym("<="), alSym("err_buf"), 0},
								},
								[]any{alSym("set!"), alSym("grow_rc"), -1},
								[]any{
									alSym("while"),
									[]any{
										alSym("!="),
										[]any{alSym("or"), alSym("out_open"), alSym("err_open"), alSym("in_open")},
										0,
									},
									[]any{
										alSym("store"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("pfd")},
										0,
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("if"), []any{alSym("!="), alSym("out_open"), 0}, alSym("out_rd"), -1},
										},
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("pfd")},
										4,
										[]any{
											alSym("trunc"),
											alSym("i16"),
											[]any{alSym("if"), []any{alSym("!="), alSym("out_open"), 0}, 1, 0},
										},
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("pfd")},
										6,
										[]any{alSym("trunc"), alSym("i16"), 0},
									},
									[]any{
										alSym("store"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("pfd")},
										8,
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("if"), []any{alSym("!="), alSym("err_open"), 0}, alSym("err_rd"), -1},
										},
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("pfd")},
										12,
										[]any{
											alSym("trunc"),
											alSym("i16"),
											[]any{alSym("if"), []any{alSym("!="), alSym("err_open"), 0}, 1, 0},
										},
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("pfd")},
										14,
										[]any{alSym("trunc"), alSym("i16"), 0},
									},
									[]any{
										alSym("store"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("pfd")},
										16,
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("if"), []any{alSym("!="), alSym("in_open"), 0}, alSym("in_wr"), -1},
										},
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("pfd")},
										20,
										[]any{
											alSym("trunc"),
											alSym("i16"),
											[]any{alSym("if"), []any{alSym("!="), alSym("in_open"), 0}, 4, 0},
										},
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("pfd")},
										22,
										[]any{alSym("trunc"), alSym("i16"), 0},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("prc"), alSym("i64"), []any{alSym("sys"), alSym("ppoll"), alSym("pfd"), 3, 0, 0, 8}}},
										[]any{alSym("if"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym("continue")}},
										[]any{alSym("if"), []any{alSym("<"), alSym("prc"), 0}, []any{alSym("break")}},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("in_open"), 0},
												[]any{
													alSym("!="),
													[]any{
														alSym("and"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("pfd")}, 22},
														},
														65535,
													},
													0,
												},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("rem_in"), alSym("i64"), []any{alSym("-"), alSym("sin_len"), alSym("sin_off")}}},
												[]any{
													alSym("if"),
													[]any{alSym("<="), alSym("rem_in"), 0},
													[]any{
														alSym("progn"),
														[]any{alSym("sys-void"), alSym("close"), alSym("in_wr")},
														[]any{alSym("set!"), alSym("in_open"), 0},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("wrc"),
																alSym("i64"),
																[]any{
																	alSym("sys"),
																	alSym("write"),
																	alSym("in_wr"),
																	[]any{
																		alSym("+"),
																		[]any{alSym("-"), []any{alSym("val->i64"), alSym("stdin_str")}, 2},
																		16,
																		alSym("sin_off"),
																	},
																	alSym("rem_in"),
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("and"), []any{alSym("!="), alSym("wrc"), -4}, []any{alSym("!="), alSym("wrc"), -11}},
															[]any{
																alSym("if"),
																[]any{alSym("<="), alSym("wrc"), 0},
																[]any{
																	alSym("progn"),
																	[]any{alSym("sys-void"), alSym("close"), alSym("in_wr")},
																	[]any{alSym("set!"), alSym("in_open"), 0},
																},
																[]any{
																	alSym("progn"),
																	[]any{alSym("set!"), alSym("sin_off"), []any{alSym("+"), alSym("sin_off"), alSym("wrc")}},
																	[]any{
																		alSym("if"),
																		[]any{alSym("u>="), alSym("sin_off"), alSym("sin_len")},
																		[]any{
																			alSym("progn"),
																			[]any{alSym("sys-void"), alSym("close"), alSym("in_wr")},
																			[]any{alSym("set!"), alSym("in_open"), 0},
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
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("out_open"), 0},
												[]any{
													alSym("!="),
													[]any{
														alSym("and"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("pfd")}, 6},
														},
														65535,
													},
													0,
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("u>"), []any{alSym("+"), alSym("out_used"), 4096}, alSym("out_cap")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("nb"),
																alSym("i64"),
																[]any{
																	alSym("call"),
																	"rt_w1s_grow_buf",
																	alSym("out_buf"),
																	alSym("out_used"),
																	alSym("out_cap"),
																	alSym("err_cap"),
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<="), alSym("nb"), 0},
															[]any{
																alSym("progn"),
																[]any{alSym("set!"), alSym("grow_rc"), alSym("nb")},
																[]any{alSym("break")},
															},
														},
														[]any{alSym("set!"), alSym("out_buf"), alSym("nb")},
														[]any{alSym("set!"), alSym("out_cap"), []any{alSym("shl"), alSym("out_cap"), 1}},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("rrc"),
															alSym("i64"),
															[]any{
																alSym("sys"),
																alSym("read"),
																alSym("out_rd"),
																[]any{alSym("+"), alSym("out_buf"), alSym("out_used")},
																4096,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("rrc"), -4},
														[]any{
															alSym("if"),
															[]any{alSym("<="), alSym("rrc"), 0},
															[]any{
																alSym("progn"),
																[]any{alSym("sys-void"), alSym("close"), alSym("out_rd")},
																[]any{alSym("set!"), alSym("out_open"), 0},
															},
															[]any{alSym("set!"), alSym("out_used"), []any{alSym("+"), alSym("out_used"), alSym("rrc")}},
														},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("err_open"), 0},
												[]any{
													alSym("!="),
													[]any{
														alSym("and"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("pfd")}, 14},
														},
														65535,
													},
													0,
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("u>"), []any{alSym("+"), alSym("err_used"), 4096}, alSym("err_cap")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("nb"),
																alSym("i64"),
																[]any{
																	alSym("call"),
																	"rt_w1s_grow_buf",
																	alSym("err_buf"),
																	alSym("err_used"),
																	alSym("err_cap"),
																	alSym("out_cap"),
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<="), alSym("nb"), 0},
															[]any{
																alSym("progn"),
																[]any{alSym("set!"), alSym("grow_rc"), alSym("nb")},
																[]any{alSym("break")},
															},
														},
														[]any{alSym("set!"), alSym("err_buf"), alSym("nb")},
														[]any{alSym("set!"), alSym("err_cap"), []any{alSym("shl"), alSym("err_cap"), 1}},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("rrc"),
															alSym("i64"),
															[]any{
																alSym("sys"),
																alSym("read"),
																alSym("err_rd"),
																[]any{alSym("+"), alSym("err_buf"), alSym("err_used")},
																4096,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("rrc"), -4},
														[]any{
															alSym("if"),
															[]any{alSym("<="), alSym("rrc"), 0},
															[]any{
																alSym("progn"),
																[]any{alSym("sys-void"), alSym("close"), alSym("err_rd")},
																[]any{alSym("set!"), alSym("err_open"), 0},
															},
															[]any{alSym("set!"), alSym("err_used"), []any{alSym("+"), alSym("err_used"), alSym("rrc")}},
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
								[]any{alSym("!="), alSym("in_open"), 0},
								[]any{alSym("sys-void"), alSym("close"), alSym("in_wr")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("out_open"), 0},
								[]any{alSym("sys-void"), alSym("close"), alSym("out_rd")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("err_open"), 0},
								[]any{alSym("sys-void"), alSym("close"), alSym("err_rd")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("grow_rc"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("kill"), alSym("pid"), 9},
									[]any{
										alSym("while"),
										[]any{alSym("=="), []any{alSym("sys"), alSym("wait4"), alSym("pid"), alSym("wst"), 0, 0}, -4},
										[]any{alSym("set!"), alSym("grow_rc"), alSym("grow_rc")},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("out_buf"), 0},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("out_buf"), alSym("out_cap")},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("err_buf"), 0},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("err_buf"), alSym("err_cap")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("grow_rc"), -2},
										[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
										[]any{alSym("call-void"), "rt_w1s_io_err"},
									},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wst")}, 0, 0},
							[]any{
								alSym("while"),
								[]any{alSym("=="), []any{alSym("sys"), alSym("wait4"), alSym("pid"), alSym("wst"), 0, 0}, -4},
								[]any{alSym("set!"), alSym("pid"), alSym("pid")},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("status"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("wst")}, 0},
											},
											65535,
										},
									},
									[]any{alSym("sig"), alSym("i64"), []any{alSym("and"), alSym("status"), 127}},
									[]any{
										alSym("code"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sig"), 0},
											[]any{alSym("and"), []any{alSym("shr"), alSym("status"), 8}, 255},
											[]any{alSym("-"), 0, alSym("sig")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("out_used"), 536870880},
										[]any{alSym("u>"), alSym("err_used"), 536870880},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("out_buf"), 0},
											[]any{alSym("sys-void"), alSym("munmap"), alSym("out_buf"), alSym("out_cap")},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("err_buf"), 0},
											[]any{alSym("sys-void"), alSym("munmap"), alSym("err_buf"), alSym("err_cap")},
										},
										[]any{alSym("call-void"), "rt_prim_oob"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
											[]any{alSym("need"), alSym("i64"), []any{alSym("+"), alSym("out_used"), alSym("err_used"), 256}},
											[]any{
												alSym("used_sb"),
												alSym("i64"),
												[]any{
													alSym("-"),
													[]any{alSym("hp-get")},
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
														0,
													},
												},
											},
											[]any{
												alSym("mlft"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
												[]any{alSym("u>"), alSym("need"), []any{alSym("-"), alSym("mlft"), alSym("used_sb")}},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("out_buf"), 0},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("out_buf"), alSym("out_cap")},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("err_buf"), 0},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("err_buf"), alSym("err_cap")},
												},
												[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
												[]any{alSym("ret"), []any{nil}},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("err_used"), 0},
											[]any{alSym(">"), alSym("err_buf"), 0},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("munmap"), alSym("err_buf"), alSym("err_cap")},
											[]any{alSym("set!"), alSym("err_buf"), 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("out_buf"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
												0,
												alSym("out_buf"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
												0,
												alSym("out_cap"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("err_buf"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65504}},
												0,
												alSym("err_buf"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65512}},
												0,
												alSym("err_cap"),
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("out_s"),
												alSym("val"),
												[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("out_buf"), alSym("out_used")},
											},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
											0,
											0,
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("out_buf"), 0},
											[]any{alSym("sys-void"), alSym("munmap"), alSym("out_buf"), alSym("out_cap")},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("err_s"),
													alSym("val"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("err_used"), 0},
														[]any{alSym("data"), "rt_d_empty"},
														[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("err_buf"), alSym("err_used")},
													},
												},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65504}},
												0,
												0,
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65512}},
												0,
												0,
											},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("err_buf"), 0},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("err_buf"), alSym("err_cap")},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("l1"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("err_s"), []any{nil}}},
													[]any{alSym("l2"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("out_s"), alSym("l1")}},
												},
												[]any{
													alSym("tailcall"),
													"rt_b_cons",
													[]any{alSym("fix-word"), []any{alSym("shl"), alSym("code"), 3}},
													alSym("l2"),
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
	}
}

// Returns Wave 1 System Unix domain socket builtins (listen/connect/accept/read-line/write/close)
// with a lock-protected FD table, capability checks, and ppoll-based bounded timeouts.
func xaAirRtW1sUnixRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1s_ux_sb_chk",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1s_chk_cap", 8},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ux_lock",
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
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_ux_fd_lock"}},
					},
					[]any{
						alSym("lkp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 432}},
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
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("lkp"),
					0,
					[]any{alSym("or"), []any{alSym("load"), alSym("i64"), alSym("lkp"), 0}, 16},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ux_unlock",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("lkp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 432}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("lkp"),
					0,
					[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("lkp"), 0}, -17},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_ux_fd_lock"}},
					0,
					0,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ux_fd_publish",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("u>="), alSym("fd"), 4096}},
				[]any{
					alSym("progn"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("fd"), 0},
						[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_ux_lock"},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("gp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_ux_fd_generation"}},
					},
					[]any{alSym("gen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("gp"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("gen"), 281474976710655},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
						[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("set!"), alSym("gen"), []any{alSym("+"), alSym("gen"), 1}},
				[]any{alSym("store"), alSym("i64"), alSym("gp"), 0, alSym("gen")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("handle"),
							alSym("i64"),
							[]any{alSym("or"), []any{alSym("shl"), alSym("gen"), 12}, alSym("fd")},
						},
					},
					[]any{
						alSym("storex"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_unix_fd_tab"}},
						alSym("fd"),
						8,
						0,
						alSym("handle"),
					},
					[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("handle"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ux_fd_get",
			[]any{[]any{alSym("handle_i"), alSym("i64")}, []any{alSym("remove_p"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<"), alSym("handle_i"), 4096}, []any{alSym("ret"), -1}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("and"), alSym("handle_i"), 4095}}},
				[]any{alSym("call-void"), "rt_w1s_ux_lock"},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("tab"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_unix_fd_tab"}},
						},
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i64"), alSym("tab"), alSym("fd"), 8, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("cur"), alSym("handle_i")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1s_ux_unlock"}, []any{alSym("ret"), -1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("remove_p"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("storex"), alSym("i64"), alSym("tab"), alSym("fd"), 8, 0, 0},
							[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
							[]any{alSym("ret"), alSym("fd")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("dupfd"), alSym("i64"), []any{alSym("sys"), alSym("fcntl"), alSym("fd"), 1030, 0}}},
							[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
							[]any{alSym("ret"), alSym("dupfd")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fill_sockaddr",
			[]any{[]any{alSym("addr"), alSym("i64")}, []any{alSym("path"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("addr")}, 0, 112},
			[]any{
				alSym("store"),
				alSym("i16"),
				[]any{alSym("i64->ptr"), alSym("addr")},
				0,
				[]any{alSym("trunc"), alSym("i16"), 1},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("po"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("po")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("slen"), 0},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("addr"), 2}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("po"), 16}},
						alSym("slen"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_now_ns",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{alSym("sys"), alSym("clock_gettime"), 1, []any{alSym("ptr->i64"), alSym("ts")}},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("+"),
						[]any{alSym("*"), []any{alSym("load"), alSym("i64"), alSym("ts"), 0}, 1000000000},
						[]any{alSym("load"), alSym("i64"), alSym("ts"), 8},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ppoll_fd",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events"), alSym("i64")},
				[]any{alSym("tmo_ns"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("pfd"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("pfd"),
					0,
					[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
				},
				[]any{
					alSym("store"),
					alSym("i16"),
					alSym("pfd"),
					4,
					[]any{alSym("trunc"), alSym("i16"), alSym("events")},
				},
				[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("ts"),
					0,
					[]any{alSym("sdiv"), alSym("tmo_ns"), 1000000000},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("ts"),
					8,
					[]any{alSym("srem"), alSym("tmo_ns"), 1000000000},
				},
				[]any{
					alSym("ret"),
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
		},
		[]any{
			alSym("routine"),
			"rt_b_unix_listen",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("path")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("slen"), 1}, []any{alSym(">"), alSym("slen"), 107}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sfd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 1, 524289, 0}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("sfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("sfd"), 4096},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("sa"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 112}}},
								[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
								[]any{
									alSym("path_cstr"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
								},
							},
							[]any{alSym("call-void"), "rt_w1s_fill_sockaddr", alSym("sa"), alSym("path")},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("bind"), alSym("sfd"), alSym("sa"), 110}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("<"),
									[]any{alSym("call"), "rt_w1s_stat_path", alSym("path_cstr"), 1, alSym("st")},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("mode"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
									[]any{alSym("ino"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 24}},
									[]any{alSym("dev"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("mode"), 61440}, 49152},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("<"), []any{alSym("sys"), alSym("fchmodat"), -100, alSym("path_cstr"), 384, 0}, 0},
										[]any{alSym("<"), []any{alSym("sys"), alSym("listen"), alSym("sfd"), 16}, 0},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("call"), "rt_w1s_stat_path", alSym("path_cstr"), 1, alSym("st")},
												0,
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{alSym("cur_mode"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
													[]any{alSym("cur_ino"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 24}},
													[]any{alSym("cur_dev"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), []any{alSym("and"), alSym("cur_mode"), 61440}, 49152},
														[]any{alSym("=="), alSym("cur_ino"), alSym("ino")},
														[]any{alSym("=="), alSym("cur_dev"), alSym("dev")},
													},
													[]any{alSym("sys-void"), alSym("unlinkat"), -100, alSym("path_cstr"), 0},
												},
											},
										},
										[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("pub"), alSym("val"), []any{alSym("call"), "rt_w1s_ux_fd_publish", alSym("sfd")}}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("val->i64"), alSym("pub")}, 7},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("pc2"),
													alSym("i64"),
													[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("call"), "rt_w1s_stat_path", alSym("pc2"), 1, alSym("st")}, 0},
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("cur_mode"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
														[]any{alSym("cur_ino"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 24}},
														[]any{alSym("cur_dev"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), []any{alSym("and"), alSym("cur_mode"), 61440}, 49152},
															[]any{alSym("=="), alSym("cur_ino"), alSym("ino")},
															[]any{alSym("=="), alSym("cur_dev"), alSym("dev")},
														},
														[]any{alSym("sys-void"), alSym("unlinkat"), -100, alSym("pc2"), 0},
													},
												},
											},
										},
									},
									[]any{alSym("ret"), alSym("pub")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_unix_connect",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("path")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("slen"), 1}, []any{alSym(">"), alSym("slen"), 107}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sfd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 1, 524289, 0}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("sfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("sfd"), 4096},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("sa"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 112}}},
								[]any{alSym("rc"), alSym("i64"), -4},
							},
							[]any{alSym("call-void"), "rt_w1s_fill_sockaddr", alSym("sa"), alSym("path")},
							[]any{
								alSym("while"),
								[]any{alSym("=="), alSym("rc"), -4},
								[]any{
									alSym("set!"),
									alSym("rc"),
									[]any{alSym("sys"), alSym("connect"), alSym("sfd"), alSym("sa"), 110},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("tailcall"), "rt_w1s_ux_fd_publish", alSym("sfd")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_unix_accept",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{alSym("call-void"), "rt_w1s_helper_reap", 100},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("lfd"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_ux_fd_get", []any{alSym("sar"), alSym("hw"), 3}, 0},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("lfd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("cfd"), alSym("i64"), -4}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("cfd"), -4},
							[]any{
								alSym("set!"),
								alSym("cfd"),
								[]any{alSym("sys"), alSym("accept4"), alSym("lfd"), 0, 0, 524288},
							},
						},
						[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
						[]any{alSym("if"), []any{alSym("<"), alSym("cfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{alSym("tailcall"), "rt_w1s_ux_fd_publish", alSym("cfd")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ux_read_line_impl",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("max_b"), alSym("i64")},
				[]any{alSym("tmo_ms"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("fd"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_ux_fd_get", []any{alSym("sar"), alSym("hw"), 3}, 0},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
							[]any{alSym("deadline"), alSym("i64"), -1},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
							0,
							[]any{alSym("+"), alSym("fd"), 1},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("tmo_ms"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("now"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
											0,
											0,
										},
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("dl"), alSym("i64")}, []any{alSym("ovf"), alSym("b1")}},
									[]any{alSym("add-ovf"), alSym("now"), []any{alSym("*"), alSym("tmo_ms"), 1000000}},
									[]any{
										alSym("if"),
										alSym("ovf"),
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
												0,
												0,
											},
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("set!"), alSym("deadline"), alSym("dl")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cap"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("tmo_ms"), 0},
										[]any{alSym("+"), alSym("max_b"), 1},
										alSym("max_b"),
									},
								},
								[]any{alSym("buf"), alSym("i64"), 0},
								[]any{alSym("sbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
								0,
								0,
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("n"), alSym("i64"), 0},
									[]any{alSym("got"), alSym("i64"), 0},
									[]any{alSym("failed"), alSym("i64"), 0},
									[]any{alSym("peek_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
									[]any{
										alSym("pflags"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym(">="), alSym("deadline"), 0}, 66, 2},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("=="), 1, 1},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("deadline"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("left"),
													alSym("i64"),
													[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<="), alSym("left"), 0},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("n"), alSym("cap")},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("rem_cap"), alSym("i64"), []any{alSym("-"), alSym("cap"), alSym("n")}},
											[]any{
												alSym("want"),
												alSym("i64"),
												[]any{alSym("if"), []any{alSym(">"), alSym("rem_cap"), 4096}, 4096, alSym("rem_cap")},
											},
											[]any{
												alSym("rc"),
												alSym("i64"),
												[]any{
													alSym("sys"),
													alSym("recvfrom"),
													alSym("fd"),
													alSym("peek_buf"),
													alSym("want"),
													alSym("pflags"),
													0,
													0,
												},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym(">="), alSym("deadline"), 0},
												[]any{alSym("=="), alSym("rc"), -11},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("left"),
														alSym("i64"),
														[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("<="), alSym("left"), 0},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("prc"),
															alSym("i64"),
															[]any{alSym("call"), "rt_w1s_ppoll_fd", alSym("fd"), 1, alSym("left")},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("or"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym(">"), alSym("prc"), 0}},
														[]any{alSym("continue")},
													},
													[]any{alSym("set!"), alSym("failed"), 1},
													[]any{alSym("break")},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("rc"), 0},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rc"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("deadline"), 0},
													[]any{alSym("set!"), alSym("failed"), 1},
												},
												[]any{alSym("break")},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("j"), alSym("i64"), 0}, []any{alSym("found_nl"), alSym("i64"), 0}},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("j"), alSym("rc")},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("peek_buf")}, alSym("j")},
														},
														10,
													},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("found_nl"), 1}, []any{alSym("break")}},
												},
												[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("consume"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("found_nl"), 0},
															[]any{alSym("+"), alSym("j"), 1},
															alSym("rc"),
														},
													},
													[]any{
														alSym("cflags"),
														alSym("i64"),
														[]any{alSym("if"), []any{alSym(">="), alSym("deadline"), 0}, 64, 0},
													},
													[]any{alSym("off"), alSym("i64"), 0},
													[]any{alSym("c_err"), alSym("i64"), 0},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("buf"), 0},
														[]any{alSym(">"), []any{alSym("+"), alSym("n"), alSym("consume")}, 4096},
													},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("mb"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", alSym("cap"), 0}}},
														[]any{
															alSym("if"),
															[]any{alSym("<="), alSym("mb"), 0},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
														},
														[]any{alSym("set!"), alSym("buf"), alSym("mb")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
															0,
															alSym("buf"),
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
															0,
															alSym("cap"),
														},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("ci"), alSym("i64"), 0}},
															[]any{
																alSym("while"),
																[]any{alSym("<"), alSym("ci"), alSym("n")},
																[]any{
																	alSym("store"),
																	alSym("i8"),
																	[]any{alSym("i64->ptr"), alSym("buf")},
																	alSym("ci"),
																	[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sbuf")}, alSym("ci")},
																},
																[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
															},
														},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("dst"),
															alSym("i64"),
															[]any{alSym("if"), []any{alSym("!="), alSym("buf"), 0}, alSym("buf"), alSym("sbuf")},
														},
													},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("off"), alSym("consume")},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("crc"),
																	alSym("i64"),
																	[]any{
																		alSym("sys"),
																		alSym("recvfrom"),
																		alSym("fd"),
																		[]any{alSym("+"), []any{alSym("+"), alSym("dst"), alSym("n")}, alSym("off")},
																		[]any{alSym("-"), alSym("consume"), alSym("off")},
																		alSym("cflags"),
																		0,
																		0,
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("crc"), -4},
																[]any{
																	alSym("progn"),
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("and"),
																			[]any{alSym(">="), alSym("deadline"), 0},
																			[]any{
																				alSym("<="),
																				[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
																				0,
																			},
																		},
																		[]any{alSym("progn"), []any{alSym("set!"), alSym("c_err"), 1}, []any{alSym("break")}},
																	},
																	[]any{alSym("continue")},
																},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym(">="), alSym("deadline"), 0},
																	[]any{alSym("=="), alSym("crc"), -11},
																},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{
																			alSym("left"),
																			alSym("i64"),
																			[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
																		},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("<="), alSym("left"), 0},
																		[]any{alSym("progn"), []any{alSym("set!"), alSym("c_err"), 1}, []any{alSym("break")}},
																	},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("prc"),
																				alSym("i64"),
																				[]any{alSym("call"), "rt_w1s_ppoll_fd", alSym("fd"), 1, alSym("left")},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("or"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym(">"), alSym("prc"), 0}},
																			[]any{alSym("continue")},
																		},
																		[]any{alSym("set!"), alSym("c_err"), 1},
																		[]any{alSym("break")},
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{alSym("<="), alSym("crc"), 0},
																[]any{alSym("progn"), []any{alSym("set!"), alSym("c_err"), 1}, []any{alSym("break")}},
															},
															[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("crc")}},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("c_err"), 0},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
												},
												[]any{alSym("set!"), alSym("got"), 1},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("found_nl"), 0},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), alSym("j")}},
														[]any{alSym("break")},
													},
												},
												[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), alSym("consume")}},
											},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
									0,
									0,
								},
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("!="), alSym("failed"), 0}, []any{alSym("=="), alSym("got"), 0}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("buf"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
													0,
													0,
												},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
											},
										},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("src"),
											alSym("i64"),
											[]any{alSym("if"), []any{alSym("!="), alSym("buf"), 0}, alSym("buf"), alSym("sbuf")},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">"), alSym("n"), 0},
											[]any{
												alSym("=="),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i8"),
														[]any{alSym("i64->ptr"), alSym("src")},
														[]any{alSym("-"), alSym("n"), 1},
													},
												},
												13,
											},
										},
										[]any{alSym("set!"), alSym("n"), []any{alSym("-"), alSym("n"), 1}},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("s"),
												alSym("val"),
												[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("src"), alSym("n")},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("buf"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
													0,
													0,
												},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
											},
										},
										[]any{alSym("ret"), alSym("s")},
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
			"rt_b_unix_read_line",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_w1s_ux_read_line_impl", alSym("h"), 16777216, -1},
		},
		[]any{
			alSym("routine"),
			"rt_b_unix_read_line_bounded",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("max_bytes"), alSym("val")},
				[]any{alSym("timeout_ms"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("max_bytes")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("mw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("mb"), alSym("i64"), []any{alSym("sar"), alSym("mw"), 3}},
						[]any{alSym("tm"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("mb"), 1},
							[]any{alSym(">"), alSym("mb"), 16777216},
							[]any{alSym("<"), alSym("tm"), 1},
							[]any{alSym(">"), alSym("tm"), 60000},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{alSym("tailcall"), "rt_w1s_ux_read_line_impl", alSym("h"), alSym("mb"), alSym("tm")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_unix_write",
			[]any{[]any{alSym("h"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}},
					[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("fd"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_ux_fd_get", []any{alSym("sar"), alSym("hw"), 3}, 0},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("so"), alSym("i64"), []any{alSym("-"), alSym("sw"), 2}},
							[]any{
								alSym("slen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("+"), alSym("so"), 16}},
							[]any{alSym("rem"), alSym("i64"), alSym("slen")},
							[]any{alSym("ok"), alSym("i64"), 1},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("rem"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("sendto"), alSym("fd"), alSym("p"), alSym("rem"), 16384, 0, 0},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("rc"), 0},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
								},
								[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), alSym("rc")}},
								[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), alSym("rc")}},
							},
						},
						[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
						[]any{
							alSym("ret"),
							[]any{alSym("if"), []any{alSym("!="), alSym("ok"), 0}, []any{alSym("true")}, []any{nil}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_unix_write_bounded",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("timeout_ms"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}},
					[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tm"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("tm"), 1}, []any{alSym(">"), alSym("tm"), 60000}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fd"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_ux_fd_get", []any{alSym("sar"), alSym("hw"), 3}, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("now"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("deadline"), alSym("i64"), 0}},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("dl"), alSym("i64")}, []any{alSym("ovf"), alSym("b1")}},
									[]any{alSym("add-ovf"), alSym("now"), []any{alSym("*"), alSym("tm"), 1000000}},
									[]any{
										alSym("if"),
										alSym("ovf"),
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("set!"), alSym("deadline"), alSym("dl")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("so"), alSym("i64"), []any{alSym("-"), alSym("sw"), 2}},
										[]any{
											alSym("rem"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
										},
										[]any{alSym("p"), alSym("i64"), []any{alSym("+"), alSym("so"), 16}},
										[]any{alSym("ok"), alSym("i64"), 1},
									},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("rem"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("left"),
													alSym("i64"),
													[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<="), alSym("left"), 0},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("rc"),
													alSym("i64"),
													[]any{alSym("sys"), alSym("sendto"), alSym("fd"), alSym("p"), alSym("rem"), 16448, 0, 0},
												},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("rc"), -11},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("left"),
															alSym("i64"),
															[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("<="), alSym("left"), 0},
														[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("prc"),
																alSym("i64"),
																[]any{alSym("call"), "rt_w1s_ppoll_fd", alSym("fd"), 4, alSym("left")},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("or"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym(">"), alSym("prc"), 0}},
															[]any{alSym("continue")},
														},
														[]any{alSym("set!"), alSym("ok"), 0},
														[]any{alSym("break")},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<="), alSym("rc"), 0},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
											},
											[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), alSym("rc")}},
											[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), alSym("rc")}},
										},
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{
										alSym("ret"),
										[]any{alSym("if"), []any{alSym("!="), alSym("ok"), 0}, []any{alSym("true")}, []any{nil}},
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
			"rt_b_unix_close",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("fd"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_ux_fd_get", []any{alSym("sar"), alSym("hw"), 3}, 1},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_shm_sb_chk",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("call-void"), "rt_sb_cap_err"},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_shm_unmap",
			[]any{
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("sz"), alSym("i64")},
				[]any{alSym("fd1"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym(">"), alSym("base"), 0}, []any{alSym(">"), alSym("sz"), 0}},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("base"), alSym("sz")},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("fd1"), 0},
				[]any{alSym("sys-void"), alSym("close"), []any{alSym("-"), alSym("fd1"), 1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_shm_peer_dead",
			[]any{[]any{alSym("fd1"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("fd1"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("ret"), 0}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("flock"), []any{alSym("-"), alSym("fd1"), 1}, 5},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rc"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("flock"), []any{alSym("-"), alSym("fd1"), 1}, 8},
								[]any{alSym("ret"), 1},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_shm_release",
			[]any{[]any{alSym("idx"), alSym("i64")}, []any{alSym("poison"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_w1s_ux_lock"},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("sym-addr"), "rt_shm_tab"}, []any{alSym("shl"), alSym("idx"), 6}},
						},
					},
					[]any{alSym("st"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("st"), 1}, 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("base"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
							[]any{alSym("sz"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
							[]any{alSym("fd1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 48}},
						},
						[]any{alSym("memset"), alSym("sp"), 0, 64},
						[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
						[]any{alSym("call-void"), "rt_w1s_shm_unmap", alSym("base"), alSym("sz"), alSym("fd1")},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("sp"),
							24,
							[]any{alSym("if"), []any{alSym("!="), alSym("poison"), 0}, 4, 0},
						},
						[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_shm_ring_attach",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_shm_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("path")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
								8,
							},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("slen"), 1}, []any{alSym("ret"), []any{nil}}},
					[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
					[]any{
						alSym("impl"),
						[]any{alSym("apple"), []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("portable"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("oflags"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 655362, 557058},
									},
									[]any{
										alSym("p_cstr"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
									},
									[]any{alSym("fd"), alSym("i64"), -4},
								},
								[]any{
									alSym("while"),
									[]any{alSym("=="), alSym("fd"), -4},
									[]any{
										alSym("set!"),
										alSym("fd"),
										[]any{alSym("sys"), alSym("openat"), -100, alSym("p_cstr"), alSym("oflags"), 0},
									},
								},
								[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("stb"), alSym("ptr"), []any{alSym("alloca"), 48}},
										[]any{
											alSym("src"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("stb")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("src"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("mode"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stb"), 0}},
											[]any{alSym("fsize"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stb"), 8}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("!="), []any{alSym("and"), alSym("mode"), 61440}, 32768},
												[]any{alSym("<"), alSym("fsize"), 65536},
												[]any{alSym(">"), alSym("fsize"), 268435456},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("base"),
													alSym("i64"),
													[]any{alSym("sys"), alSym("mmap"), 0, alSym("fsize"), 3, 1, alSym("fd"), 0},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("<="), alSym("base"), 0},
													[]any{alSym("u>"), alSym("base"), -4096},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("base")}},
													[]any{
														alSym("m_lo"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 0}},
													},
													[]any{
														alSym("m_hi"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 4}},
													},
													[]any{
														alSym("ver"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 8}},
													},
													[]any{
														alSym("hflags"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 12}},
													},
													[]any{
														alSym("req_off"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 16}},
													},
													[]any{
														alSym("req_cap"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 20}},
													},
													[]any{
														alSym("resp_off"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 24}},
													},
													[]any{
														alSym("resp_cap"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 28}},
													},
													[]any{
														alSym("rq_seq"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 32}},
													},
													[]any{
														alSym("rs_seq"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 44}},
													},
													[]any{alSym("req_end"), alSym("i64"), []any{alSym("+"), alSym("req_off"), alSym("req_cap")}},
													[]any{alSym("resp_end"), alSym("i64"), []any{alSym("+"), alSym("resp_off"), alSym("resp_cap")}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("!="), alSym("m_lo"), 1313620312},
														[]any{alSym("!="), alSym("m_hi"), 827148371},
														[]any{alSym("!="), alSym("ver"), 2},
														[]any{alSym("!="), []any{alSym("and"), alSym("hflags"), 1}, 0},
														[]any{alSym("!="), alSym("rs_seq"), alSym("rq_seq")},
														[]any{alSym("u>"), alSym("rq_seq"), 2147483647},
														[]any{alSym("<"), alSym("req_off"), 64},
														[]any{alSym("!="), []any{alSym("and"), alSym("req_off"), 63}, 0},
														[]any{alSym("<"), alSym("req_cap"), 4096},
														[]any{alSym(">"), alSym("req_end"), alSym("fsize")},
														[]any{alSym("<"), alSym("resp_off"), 64},
														[]any{alSym("!="), []any{alSym("and"), alSym("resp_off"), 63}, 0},
														[]any{alSym("<"), alSym("resp_cap"), 4096},
														[]any{alSym(">"), alSym("resp_end"), alSym("fsize")},
														[]any{
															alSym("and"),
															[]any{alSym(">"), alSym("req_end"), alSym("resp_off")},
															[]any{alSym(">"), alSym("resp_end"), alSym("req_off")},
														},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("sys-void"), alSym("munmap"), alSym("base"), alSym("fsize")},
														[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
														[]any{alSym("ret"), []any{nil}},
													},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("fd1"), alSym("i64"), 0}},
													[]any{
														alSym("if"),
														[]any{alSym("!="), []any{alSym("and"), alSym("hflags"), 2}, 0},
														[]any{alSym("set!"), alSym("fd1"), []any{alSym("+"), alSym("fd"), 1}},
														[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), []any{alSym("call"), "rt_w1s_shm_peer_dead", alSym("fd1")}, 0},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_w1s_shm_unmap", alSym("base"), alSym("fsize"), alSym("fd1")},
															[]any{alSym("ret"), []any{nil}},
														},
													},
													[]any{alSym("call-void"), "rt_w1s_ux_lock"},
													[]any{
														alSym("let"),
														[]any{
															[]any{alSym("tab"), alSym("i64"), []any{alSym("sym-addr"), "rt_shm_tab"}},
															[]any{alSym("idx"), alSym("i64"), -1},
															[]any{alSym("i"), alSym("i64"), 0},
														},
														[]any{
															alSym("while"),
															[]any{alSym("<"), alSym("i"), 32},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("ep"),
																		alSym("ptr"),
																		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("i"), 6}}},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}, 0},
																		[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("ep"), 24}, 0},
																	},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("idx"), alSym("i")}, []any{alSym("break")}},
																},
															},
															[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("idx"), 0},
															[]any{
																alSym("progn"),
																[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
																[]any{alSym("call-void"), "rt_w1s_shm_unmap", alSym("base"), alSym("fsize"), alSym("fd1")},
																[]any{alSym("ret"), []any{nil}},
															},
														},
														[]any{
															alSym("let*"),
															[]any{
																[]any{
																	alSym("gp"),
																	alSym("ptr"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_shm_generation"}},
																},
																[]any{alSym("gen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("gp"), 0}},
															},
															[]any{
																alSym("if"),
																[]any{alSym("u>="), alSym("gen"), 18014398509481983},
																[]any{
																	alSym("progn"),
																	[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
																	[]any{alSym("call-void"), "rt_w1s_shm_unmap", alSym("base"), alSym("fsize"), alSym("fd1")},
																	[]any{alSym("ret"), []any{nil}},
																},
															},
															[]any{alSym("set!"), alSym("gen"), []any{alSym("+"), alSym("gen"), 1}},
															[]any{alSym("store"), alSym("i64"), alSym("gp"), 0, alSym("gen")},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("handle"),
																		alSym("i64"),
																		[]any{alSym("or"), []any{alSym("shl"), alSym("gen"), 5}, alSym("idx")},
																	},
																	[]any{
																		alSym("sp"),
																		alSym("ptr"),
																		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("idx"), 6}}},
																	},
																},
																[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, alSym("handle")},
																[]any{alSym("store"), alSym("i64"), alSym("sp"), 8, alSym("base")},
																[]any{alSym("store"), alSym("i64"), alSym("sp"), 16, alSym("fsize")},
																[]any{alSym("store"), alSym("i64"), alSym("sp"), 24, 0},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	alSym("sp"),
																	32,
																	[]any{alSym("or"), alSym("req_off"), []any{alSym("shl"), alSym("req_cap"), 32}},
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	alSym("sp"),
																	40,
																	[]any{alSym("or"), alSym("resp_off"), []any{alSym("shl"), alSym("resp_cap"), 32}},
																},
																[]any{alSym("store"), alSym("i64"), alSym("sp"), 48, alSym("fd1")},
																[]any{alSym("store"), alSym("i64"), alSym("sp"), 56, 0},
																[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
																[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("handle"), 3}}},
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
			"rt_w1s_shm_classify",
			[]any{
				[]any{alSym("bp"), alSym("ptr")},
				[]any{alSym("want"), alSym("i64")},
				[]any{alSym("rs"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("and"), alSym("rs"), 2147483647}, alSym("want")},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("rs"), 2147483648}, 0},
				[]any{alSym("ret"), 2},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 12}},
						1,
					},
					0,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 44}},
							2147483647,
						},
						alSym("want"),
					},
					[]any{alSym("ret"), 1},
					[]any{alSym("ret"), 2},
				},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_shm_deadline",
			[]any{[]any{alSym("tmo"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("tmo"), 0}, []any{alSym("ret"), -1}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
				[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, []any{alSym("ret"), -1}},
				[]any{alSym("ret"), []any{alSym("+"), alSym("now"), []any{alSym("*"), alSym("tmo"), 1000000}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_shm_call_begin",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("req"), alSym("val")},
				[]any{alSym("timeout_ms"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("call-void"), "rt_w1s_shm_sb_chk"},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}},
					[]any{alSym("rw"), alSym("i64"), []any{alSym("val->i64"), alSym("req")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), -1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("rw"), 7}, 2},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_str"}, []any{alSym("ret"), -1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}},
						[]any{alSym("tmo"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
						[]any{alSym("ro"), alSym("i64"), []any{alSym("-"), alSym("rw"), 2}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("hi"), 32},
							[]any{alSym("<"), alSym("tmo"), 0},
							[]any{alSym(">"), alSym("tmo"), 3600000},
						},
						[]any{alSym("ret"), -1},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("idx"), alSym("i64"), []any{alSym("and"), alSym("hi"), 31}},
							[]any{
								alSym("rlen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ro")}, 8},
							},
							[]any{alSym("base"), alSym("i64"), 0},
							[]any{alSym("reqw"), alSym("i64"), 0},
						},
						[]any{alSym("call-void"), "rt_w1s_ux_lock"},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sp"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("sym-addr"), "rt_shm_tab"}, []any{alSym("shl"), alSym("idx"), 6}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
									[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}, 0},
								},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1s_ux_unlock"}, []any{alSym("ret"), -1}},
							},
							[]any{alSym("set!"), alSym("reqw"), []any{alSym("load"), alSym("i64"), alSym("sp"), 32}},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("rlen"), []any{alSym("shr"), alSym("reqw"), 32}},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1s_ux_unlock"}, []any{alSym("ret"), -1}},
							},
							[]any{alSym("store"), alSym("i64"), alSym("sp"), 24, 2},
							[]any{alSym("set!"), alSym("base"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
							[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("base")}},
									[]any{
										alSym("cur_req"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 32}},
									},
									[]any{
										alSym("rs"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 44}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("!="),
											[]any{
												alSym("and"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 12}},
												1,
											},
											0,
										},
										[]any{alSym("u>"), alSym("cur_req"), 2147483647},
										[]any{alSym("!="), alSym("rs"), alSym("cur_req")},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1s_shm_release", alSym("idx"), 1},
										[]any{alSym("ret"), -1},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("rlen"), 0},
									[]any{
										alSym("memcpy"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("base"), []any{alSym("and"), alSym("reqw"), 4294967295}},
										},
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ro"), 16}},
										alSym("rlen"),
									},
								},
								[]any{
									alSym("store-rel"),
									alSym("i32"),
									alSym("bp"),
									36,
									[]any{alSym("trunc"), alSym("i32"), alSym("rlen")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("new_req"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("+"), alSym("cur_req"), 1}, 2147483647},
										},
									},
									[]any{alSym("store"), alSym("i64"), alSym("sp"), 56, alSym("new_req")},
									[]any{
										alSym("store-rel"),
										alSym("i32"),
										alSym("bp"),
										32,
										[]any{alSym("trunc"), alSym("i32"), alSym("new_req")},
									},
									[]any{alSym("fence")},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 40}},
											0,
										},
										[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("base"), 32}, 1, 1, 0, 0, 0},
									},
									[]any{alSym("ret"), alSym("idx")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_shm_call_wait",
			[]any{
				[]any{alSym("idx"), alSym("i64")},
				[]any{alSym("spin_iters"), alSym("i64")},
				[]any{alSym("deadline_ns"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("sym-addr"), "rt_shm_tab"}, []any{alSym("shl"), alSym("idx"), 6}},
						},
					},
					[]any{alSym("base"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
					[]any{alSym("fd1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 48}},
					[]any{alSym("want"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 56}},
					[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("base")}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("spin"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("spin"), alSym("spin_iters")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("s0"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_w1s_shm_classify",
									alSym("bp"),
									alSym("want"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 44}},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("s0"), 0}, []any{alSym("ret"), alSym("s0")}},
					},
					[]any{alSym("spin-hint")},
					[]any{alSym("set!"), alSym("spin"), []any{alSym("+"), alSym("spin"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("s1"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1s_shm_classify",
								alSym("bp"),
								alSym("want"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 44}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), alSym("s1"), 0},
							[]any{alSym("<"), alSym("deadline_ns"), 0},
						},
						[]any{alSym("ret"), alSym("s1")},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{alSym("store-rel"), alSym("i32"), alSym("bp"), 52, []any{alSym("trunc"), alSym("i32"), 1}},
					[]any{alSym("fence")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("rs"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 44}},
							},
							[]any{
								alSym("s2"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_shm_classify", alSym("bp"), alSym("want"), alSym("rs")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("s2"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store-rel"), alSym("i32"), alSym("bp"), 52, []any{alSym("trunc"), alSym("i32"), 0}},
								[]any{alSym("ret"), alSym("s2")},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("now"), 0},
									[]any{alSym(">="), alSym("now"), alSym("deadline_ns")},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("store-rel"), alSym("i32"), alSym("bp"), 52, []any{alSym("trunc"), alSym("i32"), 0}},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("slice"), alSym("i64"), []any{alSym("-"), alSym("deadline_ns"), alSym("now")}}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("slice"), 100000000},
									[]any{alSym("set!"), alSym("slice"), 100000000},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("ts"),
									0,
									[]any{alSym("sdiv"), alSym("slice"), 1000000000},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("ts"),
									8,
									[]any{alSym("srem"), alSym("slice"), 1000000000},
								},
								[]any{
									alSym("sys-void"),
									alSym("futex"),
									[]any{alSym("+"), alSym("base"), 44},
									0,
									alSym("rs"),
									[]any{alSym("ptr->i64"), alSym("ts")},
									0,
									0,
								},
								[]any{alSym("store-rel"), alSym("i32"), alSym("bp"), 52, []any{alSym("trunc"), alSym("i32"), 0}},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("s3"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_w1s_shm_classify",
												alSym("bp"),
												alSym("want"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 44}},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("!="), alSym("s3"), 0}, []any{alSym("ret"), alSym("s3")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("call"), "rt_w1s_shm_peer_dead", alSym("fd1")}, 0},
									[]any{alSym("ret"), 3},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_shm_call_finish",
			[]any{
				[]any{alSym("hi"), alSym("i64")},
				[]any{alSym("idx"), alSym("i64")},
				[]any{alSym("st"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("st"), 1},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_w1s_shm_release", alSym("idx"), 1},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ent"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("sym-addr"), "rt_shm_tab"}, []any{alSym("shl"), alSym("idx"), 6}},
					},
					[]any{
						alSym("base"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 8},
					},
					[]any{
						alSym("want"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 56},
					},
					[]any{
						alSym("respw"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 40},
					},
					[]any{
						alSym("rlen"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load-acq"), alSym("i32"), []any{alSym("i64->ptr"), alSym("base")}, 48},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("rlen"), []any{alSym("shr"), alSym("respw"), 32}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_shm_release", alSym("idx"), 1},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("call-void"), "rt_w1s_shm_release", alSym("idx"), 0},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("rlen"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("rlen"), 67108864},
								[]any{alSym("call"), "rt_w1s_str_alloc_large", alSym("rlen"), 0},
								[]any{alSym("call"), "rt_str_alloc", alSym("rlen")},
							},
						},
						[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ent")}},
						[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("base")}},
					},
					[]any{alSym("call-void"), "rt_w1s_ux_lock"},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}, 0},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 32}},
								alSym("want"),
							},
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load-acq"), alSym("i32"), alSym("bp"), 44}},
									2147483647,
								},
								alSym("want"),
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("sp"), 24, 2},
					[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
					[]any{
						alSym("memcpy"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
						},
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), alSym("base"), []any{alSym("and"), alSym("respw"), 4294967295}},
						},
						alSym("rlen"),
					},
					[]any{alSym("call-void"), "rt_w1s_shm_release", alSym("idx"), 0},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_shm_ring_call",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("req"), alSym("val")},
				[]any{alSym("timeout_ms"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("idx"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1s_shm_call_begin", alSym("h"), alSym("req"), alSym("timeout_ms")},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("idx"), 0}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("dl"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1s_shm_deadline",
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("timeout_ms")}, 3},
							},
						},
						[]any{
							alSym("st"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_shm_call_wait", alSym("idx"), 4000, alSym("dl")},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1s_shm_call_finish",
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("h")}, 3},
						alSym("idx"),
						alSym("st"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_shm_ring_close",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_shm_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{alSym("if"), []any{alSym("<"), alSym("hi"), 32}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("idx"), alSym("i64"), []any{alSym("and"), alSym("hi"), 31}}},
						[]any{alSym("call-void"), "rt_w1s_ux_lock"},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("sp"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("sym-addr"), "rt_shm_tab"}, []any{alSym("shl"), alSym("idx"), 6}},
									},
								},
								[]any{alSym("cur"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}},
								[]any{alSym("st"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("cur"), alSym("hi")},
									[]any{alSym("!="), []any{alSym("and"), alSym("st"), 1}, 0},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("st"), 2}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, 0},
									[]any{alSym("store"), alSym("i64"), alSym("sp"), 24, []any{alSym("or"), alSym("st"), 1}},
									[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("base"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
										[]any{alSym("sz"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
										[]any{alSym("fd1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 48}},
									},
									[]any{alSym("memset"), alSym("sp"), 0, 64},
									[]any{alSym("call-void"), "rt_w1s_ux_unlock"},
									[]any{alSym("call-void"), "rt_w1s_shm_unmap", alSym("base"), alSym("sz"), alSym("fd1")},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
						},
					},
				},
			},
		},
	}
}

// Returns Wave 1 System native parse-lisp reader (|...| symbols, dotted pairs, #(...) vectors)
// and 88-column format-program S-expression pretty-printer routines.
func xaAirRtW1sLispIoRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1s_str_join_rev",
			[]any{[]any{alSym("rchunks"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("val->i64"), alSym("rchunks")}, 7},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("tot"), alSym("i64"), 0},
					[]any{alSym("cnt"), alSym("i64"), 0},
					[]any{alSym("cur"), alSym("val"), alSym("rchunks")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("s"),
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
							alSym("set!"),
							alSym("tot"),
							[]any{
								alSym("+"),
								alSym("tot"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
									8,
								},
							},
						},
						[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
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
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cnt"), 1},
					[]any{
						alSym("ret"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rchunks")}, 1}},
							8,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("tot"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot")}},
						[]any{alSym("wp"), alSym("i64"), alSym("tot")},
						[]any{alSym("c2"), alSym("val"), alSym("rchunks")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("c2")}, 7}, 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("s"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
										8,
									},
								},
								[]any{alSym("so"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
								[]any{
									alSym("slen"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
								},
							},
							[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), alSym("slen")}},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("slen"), 0},
								[]any{
									alSym("memcpy"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16, alSym("wp")},
									},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("so"), 16}},
									alSym("slen"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("c2"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
									16,
								},
							},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_pl_unesc",
			[]any{
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("beg"), alSym("i64")},
				[]any{alSym("end_i"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("raw_len"), alSym("i64"), []any{alSym("-"), alSym("end_i"), alSym("beg")}},
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("raw_len")}},
					[]any{
						alSym("si"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 2}, 16},
					},
					[]any{
						alSym("di"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
					},
					[]any{alSym("i"), alSym("i64"), alSym("beg")},
					[]any{alSym("wp"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("end_i")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("si")}, alSym("i")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("c"), 92},
								[]any{alSym("<"), alSym("i"), alSym("end_i")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ec"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("si")}, alSym("i")},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("ec"), 110},
									[]any{alSym("set!"), alSym("c"), 10},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("ec"), 116},
										[]any{alSym("set!"), alSym("c"), 9},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("ec"), 114},
											[]any{alSym("set!"), alSym("c"), 13},
											[]any{alSym("set!"), alSym("c"), alSym("ec")},
										},
									},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("di")},
							alSym("wp"),
							[]any{alSym("trunc"), alSym("i8"), alSym("c")},
						},
						[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}}},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oo")}, 8, alSym("wp")},
					[]any{
						alSym("store"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
						alSym("wp"),
						[]any{alSym("trunc"), alSym("i8"), 0},
					},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_pl_is_fl",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{
						alSym("c0"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, 0},
						},
					},
					[]any{alSym("has_dot_exp"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("c0"), 45}, []any{alSym("=="), alSym("c0"), 43}},
					[]any{alSym("set!"), alSym("i"), 1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("d0"), alSym("i64"), alSym("i")}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("d"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
										},
										48,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
								[]any{alSym("break")},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("i"), alSym("d0")}, []any{alSym("ret"), 0}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
								},
								46,
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("d1"), alSym("i64"), alSym("i")}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("n")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("d"),
												alSym("i64"),
												[]any{
													alSym("-"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
													},
													48,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
											[]any{alSym("break")},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("i"), alSym("d1")}, []any{alSym("ret"), 0}},
								[]any{alSym("set!"), alSym("has_dot_exp"), 1},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("=="),
								[]any{
									alSym("or"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
									},
									32,
								},
								101,
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							[]any{alSym("if"), []any{alSym(">="), alSym("i"), alSym("n")}, []any{alSym("ret"), 0}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ec"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("ec"), 45}, []any{alSym("=="), alSym("ec"), 43}},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("d2"), alSym("i64"), alSym("i")}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("n")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("d"),
												alSym("i64"),
												[]any{
													alSym("-"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
													},
													48,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
											[]any{alSym("break")},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("i"), alSym("d2")}, []any{alSym("ret"), 0}},
								[]any{alSym("set!"), alSym("has_dot_exp"), 1},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("i"), alSym("n")},
							[]any{alSym("!="), alSym("has_dot_exp"), 0},
						},
						[]any{alSym("ret"), 1},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_pl_cache_syms",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("s0"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_quote"}},
					},
					[]any{
						alSym("s1"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_qq"}},
					},
					[]any{
						alSym("s2"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_unq"}},
					},
					[]any{
						alSym("s3"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_unqs"}},
					},
					[]any{
						alSym("s4"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_dot"}},
					},
					[]any{
						alSym("s5"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_veclit"}},
					},
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
					0,
					alSym("s0"),
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69760}},
					0,
					alSym("s1"),
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69768}},
					0,
					alSym("s2"),
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69776}},
					0,
					alSym("s3"),
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69784}},
					0,
					alSym("s4"),
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69792}},
					0,
					alSym("s5"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_pl_err",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
				[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("msg")},
				[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_pl_err_suffix",
			[]any{
				[]any{alSym("src"), alSym("val")},
				[]any{alSym("idx_in"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("msg"), alSym("val")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("idx"), alSym("i64"), alSym("idx_in")},
					[]any{
						alSym("delim_p"),
						alSym("i64"),
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1s_pl_delim"}},
					},
					[]any{
						alSym("is_sb"),
						alSym("b1"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("idx"), alSym("slen")},
					[]any{alSym("if"), alSym("is_sb"), []any{alSym("call-void"), "rt_w1s_sb_tick"}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("base_p"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 2}, 16},
							},
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base_p")}, alSym("idx")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("c"), 59},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nl"),
										alSym("i64"),
										[]any{
											alSym("sar"),
											[]any{
												alSym("val->i64"),
												[]any{
													alSym("call"),
													"rt_w1d_find_byte_short",
													[]any{alSym("i64->ptr"), alSym("base_p")},
													[]any{alSym("+"), alSym("idx"), 1},
													alSym("slen"),
													10,
												},
											},
											3,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("idx"),
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("nl"), 0},
										alSym("slen"),
										[]any{alSym("+"), alSym("nl"), 1},
									},
								},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("c"), 34}, []any{alSym("=="), alSym("c"), 124}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("term"), alSym("i64"), alSym("c")},
									[]any{alSym("j"), alSym("i64"), []any{alSym("+"), alSym("idx"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), alSym("slen")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ch"),
												alSym("i64"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base_p")}, alSym("j")},
												},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("ch"), alSym("term")}, []any{alSym("break")}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("ch"), 92},
											[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 2}},
											[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("j"), alSym("slen")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("term"), 34},
											[]any{alSym("call-void"), "rt_w1s_pl_err", []any{alSym("data"), "rt_d_w1s_pl_ustr"}},
											[]any{alSym("call-void"), "rt_w1s_pl_err", []any{alSym("data"), "rt_d_w1s_pl_ubar"}},
										},
										[]any{alSym("ret")},
									},
								},
								[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("j"), 1}},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("c"), 44},
								[]any{alSym("<"), []any{alSym("+"), alSym("idx"), 1}, alSym("slen")},
								[]any{
									alSym("=="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("base_p")},
											[]any{alSym("+"), alSym("idx"), 1},
										},
									},
									64,
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 2}},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("delim_p")}, alSym("c")},
								},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
								[]any{alSym("continue")},
							},
						},
						[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("idx"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ch"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base_p")}, alSym("idx")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("delim_p")}, alSym("ch")},
										},
										0,
									},
									[]any{alSym("break")},
								},
								[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w1s_pl_err", alSym("msg")},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_parse_lisp_core",
			[]any{[]any{alSym("src"), alSym("val")}, []any{alSym("as_val"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("src")}, 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 2}},
							8,
						},
					},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("is_sb"),
						alSym("b1"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
				},
				[]any{
					alSym("if"),
					alSym("is_sb"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("slim"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 504}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("slim"), 0},
								[]any{alSym("u<="), []any{alSym("fp-get")}, alSym("slim")},
							},
							[]any{alSym("call-void"), "rt_sb_stack_err"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("f"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
											0,
										},
										[]any{alSym("+"), alSym("slen"), 1},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
								0,
								alSym("f"),
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("f"), 0},
								[]any{alSym("call-void"), "rt_sandbox_fuel_err"},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
								0,
							},
							0,
						},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
					},
					[]any{alSym("call-void"), "rt_w1s_pl_cache_syms", alSym("tc")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("has_cache"),
							alSym("b1"),
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
									0,
								},
								0,
							},
						},
						[]any{
							alSym("sym_q"),
							alSym("val"),
							[]any{
								alSym("if"),
								alSym("has_cache"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
									0,
								},
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_quote"}},
							},
						},
						[]any{
							alSym("sym_qq"),
							alSym("val"),
							[]any{
								alSym("if"),
								alSym("has_cache"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69760}},
									0,
								},
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_qq"}},
							},
						},
						[]any{
							alSym("sym_unq"),
							alSym("val"),
							[]any{
								alSym("if"),
								alSym("has_cache"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69768}},
									0,
								},
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_unq"}},
							},
						},
						[]any{
							alSym("sym_unqs"),
							alSym("val"),
							[]any{
								alSym("if"),
								alSym("has_cache"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69776}},
									0,
								},
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_unqs"}},
							},
						},
						[]any{
							alSym("sym_dot"),
							alSym("val"),
							[]any{
								alSym("if"),
								alSym("has_cache"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69784}},
									0,
								},
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_dot"}},
							},
						},
						[]any{
							alSym("sym_veclit"),
							alSym("val"),
							[]any{
								alSym("if"),
								alSym("has_cache"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69792}},
									0,
								},
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_veclit"}},
							},
						},
						[]any{
							alSym("delim_p"),
							alSym("i64"),
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1s_pl_delim"}},
						},
						[]any{alSym("kbuf_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
						[]any{alSym("kstk_ovf"), alSym("val"), []any{nil}},
						[]any{alSym("depth"), alSym("i64"), 0},
						[]any{alSym("cur_k"), alSym("i64"), 0},
						[]any{alSym("stk"), alSym("val"), []any{nil}},
						[]any{alSym("cur_items"), alSym("val"), []any{nil}},
						[]any{alSym("qstk"), alSym("val"), []any{nil}},
						[]any{alSym("cur_q"), alSym("val"), []any{nil}},
						[]any{alSym("idx"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("slen"), 2},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sb_p"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 2}, 16},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{
										alSym("=="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sb_p")}, 0},
										},
										35,
									},
									[]any{
										alSym("=="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sb_p")}, 1},
										},
										33,
									},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("idx"), 2},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("idx"), alSym("slen")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("ch"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sb_p")}, alSym("idx")},
													},
												},
											},
											[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
											[]any{alSym("if"), []any{alSym("=="), alSym("ch"), 10}, []any{alSym("break")}},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("idx"), alSym("slen")},
						[]any{alSym("if"), alSym("is_sb"), []any{alSym("call-void"), "rt_w1s_sb_tick"}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("base_p"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 2}, 16},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("idx"), alSym("slen")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("wc"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base_p")}, alSym("idx")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("delim_p")}, alSym("wc")},
											},
											2,
										},
										[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
										[]any{alSym("break")},
									},
								},
							},
							[]any{alSym("if"), []any{alSym(">="), alSym("idx"), alSym("slen")}, []any{alSym("break")}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base_p")}, alSym("idx")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("c"), 59},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("nl"),
												alSym("i64"),
												[]any{
													alSym("sar"),
													[]any{
														alSym("val->i64"),
														[]any{
															alSym("call"),
															"rt_w1d_find_byte_short",
															[]any{alSym("i64->ptr"), alSym("base_p")},
															[]any{alSym("+"), alSym("idx"), 1},
															alSym("slen"),
															10,
														},
													},
													3,
												},
											},
										},
										[]any{
											alSym("set!"),
											alSym("idx"),
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("nl"), 0},
												alSym("slen"),
												[]any{alSym("+"), alSym("nl"), 1},
											},
										},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("c"), 39},
										[]any{alSym("=="), alSym("c"), 96},
										[]any{alSym("=="), alSym("c"), 44},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("qsym"),
												alSym("val"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("c"), 39},
													alSym("sym_q"),
													[]any{alSym("if"), []any{alSym("=="), alSym("c"), 96}, alSym("sym_qq"), alSym("sym_unq")},
												},
											},
										},
										[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("c"), 44},
												[]any{alSym("<"), alSym("idx"), alSym("slen")},
												[]any{
													alSym("=="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base_p")}, alSym("idx")},
													},
													64,
												},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("qsym"), alSym("sym_unqs")},
												[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
											},
										},
										[]any{
											alSym("set!"),
											alSym("cur_q"),
											[]any{alSym("call"), "rt_b_cons", alSym("qsym"), alSym("cur_q")},
										},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("is_vec_open"),
											alSym("b1"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("c"), 35},
												[]any{alSym("<"), []any{alSym("+"), alSym("idx"), 1}, alSym("slen")},
												[]any{
													alSym("=="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i8"),
															[]any{alSym("i64->ptr"), alSym("base_p")},
															[]any{alSym("+"), alSym("idx"), 1},
														},
													},
													40,
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("c"), 40}, alSym("is_vec_open")},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("idx"),
												[]any{alSym("+"), alSym("idx"), []any{alSym("if"), alSym("is_vec_open"), 2, 1}},
											},
											[]any{
												alSym("set!"),
												alSym("stk"),
												[]any{alSym("call"), "rt_b_cons", alSym("cur_items"), alSym("stk")},
											},
											[]any{alSym("set!"), alSym("cur_items"), []any{nil}},
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("depth"), 512},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("kbuf_i")},
													alSym("depth"),
													8,
													0,
													alSym("cur_k"),
												},
												[]any{
													alSym("set!"),
													alSym("kstk_ovf"),
													[]any{
														alSym("call"),
														"rt_b_cons",
														[]any{alSym("fix-word"), []any{alSym("shl"), alSym("cur_k"), 3}},
														alSym("kstk_ovf"),
													},
												},
											},
											[]any{alSym("set!"), alSym("depth"), []any{alSym("+"), alSym("depth"), 1}},
											[]any{alSym("set!"), alSym("cur_k"), []any{alSym("if"), alSym("is_vec_open"), 2, 1}},
											[]any{
												alSym("set!"),
												alSym("qstk"),
												[]any{alSym("call"), "rt_b_cons", alSym("cur_q"), alSym("qstk")},
											},
											[]any{alSym("set!"), alSym("cur_q"), []any{nil}},
											[]any{alSym("continue")},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("item"), alSym("val"), []any{nil}},
										[]any{alSym("is_dot"), alSym("i64"), 0},
										[]any{alSym("have_item"), alSym("i64"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("c"), 41},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("depth"), 0},
												[]any{
													alSym("progn"),
													[]any{
														alSym("call-void"),
														"rt_w1s_pl_err_suffix",
														alSym("src"),
														alSym("idx"),
														alSym("slen"),
														[]any{alSym("data"), "rt_d_w1s_pl_unexp"},
													},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur_q")}, 7},
												[]any{
													alSym("progn"),
													[]any{
														alSym("call-void"),
														"rt_w1s_pl_err_suffix",
														alSym("src"),
														alSym("idx"),
														alSym("slen"),
														[]any{alSym("data"), "rt_d_w1s_pl_dang"},
													},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("fl"), alSym("i64"), alSym("cur_k")},
													[]any{alSym("fkind"), alSym("i64"), []any{alSym("and"), alSym("fl"), 3}},
													[]any{
														alSym("dot_penult"),
														alSym("b1"),
														[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 8}, 0},
													},
													[]any{alSym("ritems"), alSym("val"), alSym("cur_items")},
												},
												[]any{alSym("set!"), alSym("cur_items"), []any{alSym("call"), "rt_b_car", alSym("stk")}},
												[]any{alSym("set!"), alSym("stk"), []any{alSym("call"), "rt_b_cdr", alSym("stk")}},
												[]any{alSym("set!"), alSym("depth"), []any{alSym("-"), alSym("depth"), 1}},
												[]any{
													alSym("if"),
													[]any{alSym("<"), alSym("depth"), 512},
													[]any{
														alSym("set!"),
														alSym("cur_k"),
														[]any{
															alSym("loadx"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("kbuf_i")},
															alSym("depth"),
															8,
															0,
														},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("set!"),
															alSym("cur_k"),
															[]any{
																alSym("sar"),
																[]any{alSym("val->i64"), []any{alSym("call"), "rt_b_car", alSym("kstk_ovf")}},
																3,
															},
														},
														[]any{alSym("set!"), alSym("kstk_ovf"), []any{alSym("call"), "rt_b_cdr", alSym("kstk_ovf")}},
													},
												},
												[]any{alSym("set!"), alSym("cur_q"), []any{alSym("call"), "rt_b_car", alSym("qstk")}},
												[]any{alSym("set!"), alSym("qstk"), []any{alSym("call"), "rt_b_cdr", alSym("qstk")}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("fkind"), 2},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															alSym("dot_penult"),
															[]any{
																alSym("progn"),
																[]any{
																	alSym("call-void"),
																	"rt_w1s_pl_err_suffix",
																	alSym("src"),
																	alSym("idx"),
																	alSym("slen"),
																	[]any{alSym("data"), "rt_d_w1s_pl_vdot"},
																},
																[]any{alSym("ret"), []any{nil}},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("as_val"), 0},
															[]any{
																alSym("let"),
																[]any{[]any{alSym("rev"), alSym("val"), []any{alSym("call"), "rt_fbip_reverse", alSym("ritems")}}},
																[]any{
																	alSym("set!"),
																	alSym("item"),
																	[]any{alSym("call"), "rt_b_cons", alSym("sym_veclit"), alSym("rev")},
																},
															},
															[]any{
																alSym("let"),
																[]any{[]any{alSym("vcnt"), alSym("i64"), 0}, []any{alSym("vc"), alSym("val"), alSym("ritems")}},
																[]any{
																	alSym("while"),
																	[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("vc")}, 7}, 1},
																	[]any{alSym("set!"), alSym("vcnt"), []any{alSym("+"), alSym("vcnt"), 1}},
																	[]any{
																		alSym("set!"),
																		alSym("vc"),
																		[]any{
																			alSym("load"),
																			alSym("val"),
																			[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("vc")}, 1}},
																			16,
																		},
																	},
																},
																[]any{
																	alSym("let*"),
																	[]any{
																		[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("vcnt"), 8}}},
																		[]any{alSym("vp"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
																		[]any{alSym("vi"), alSym("i64"), []any{alSym("-"), alSym("vcnt"), 1}},
																		[]any{alSym("vr"), alSym("val"), alSym("ritems")},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("vp")},
																		0,
																		[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
																	},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vp")}, 8, alSym("vcnt")},
																	[]any{
																		alSym("while"),
																		[]any{alSym(">="), alSym("vi"), 0},
																		[]any{
																			alSym("storex"),
																			alSym("val"),
																			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("vp"), 16}},
																			alSym("vi"),
																			8,
																			0,
																			[]any{
																				alSym("load"),
																				alSym("val"),
																				[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("vr")}, 1}},
																				8,
																			},
																		},
																		[]any{
																			alSym("set!"),
																			alSym("vr"),
																			[]any{
																				alSym("load"),
																				alSym("val"),
																				[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("vr")}, 1}},
																				16,
																			},
																		},
																		[]any{alSym("set!"), alSym("vi"), []any{alSym("-"), alSym("vi"), 1}},
																	},
																	[]any{
																		alSym("set!"),
																		alSym("item"),
																		[]any{alSym("i64->val"), []any{alSym("or"), alSym("vp"), 5}},
																	},
																},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															alSym("dot_penult"),
															[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("ritems")}, 7}, 1},
															[]any{
																alSym("=="),
																[]any{
																	alSym("and"),
																	[]any{alSym("val->i64"), []any{alSym("call"), "rt_b_cdr", alSym("ritems")}},
																	7,
																},
																1,
															},
															[]any{
																alSym("=="),
																[]any{
																	alSym("and"),
																	[]any{alSym("val->i64"), []any{alSym("call"), "rt_b_cddr", alSym("ritems")}},
																	7,
																},
																1,
															},
															[]any{
																alSym("=="),
																[]any{alSym("val->i64"), []any{alSym("call"), "rt_b_cadr", alSym("ritems")}},
																[]any{alSym("val->i64"), alSym("sym_dot")},
															},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{alSym("acc"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("ritems")}},
																[]any{alSym("rc"), alSym("val"), []any{alSym("call"), "rt_b_cddr", alSym("ritems")}},
															},
															[]any{
																alSym("while"),
																[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("rc")}, 7}, 1},
																[]any{
																	alSym("set!"),
																	alSym("acc"),
																	[]any{alSym("call"), "rt_b_cons", []any{alSym("call"), "rt_b_car", alSym("rc")}, alSym("acc")},
																},
																[]any{alSym("set!"), alSym("rc"), []any{alSym("call"), "rt_b_cdr", alSym("rc")}},
															},
															[]any{alSym("set!"), alSym("item"), alSym("acc")},
														},
														[]any{alSym("set!"), alSym("item"), []any{alSym("call"), "rt_fbip_reverse", alSym("ritems")}},
													},
												},
												[]any{alSym("set!"), alSym("have_item"), 1},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("have_item"), 0},
											[]any{alSym("or"), []any{alSym("=="), alSym("c"), 34}, []any{alSym("=="), alSym("c"), 124}},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("term"), alSym("i64"), alSym("c")},
												[]any{alSym("has_esc"), alSym("i64"), 0},
												[]any{alSym("beg"), alSym("i64"), []any{alSym("+"), alSym("idx"), 1}},
												[]any{alSym("j"), alSym("i64"), []any{alSym("+"), alSym("idx"), 1}},
											},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("j"), alSym("slen")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("ch"),
															alSym("i64"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base_p")}, alSym("j")},
															},
														},
													},
													[]any{alSym("if"), []any{alSym("=="), alSym("ch"), alSym("term")}, []any{alSym("break")}},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("ch"), 92},
														[]any{
															alSym("progn"),
															[]any{alSym("set!"), alSym("has_esc"), 1},
															[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 2}},
														},
														[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("j"), alSym("slen")},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("term"), 34},
														[]any{alSym("call-void"), "rt_w1s_pl_err", []any{alSym("data"), "rt_d_w1s_pl_ustr"}},
														[]any{alSym("call-void"), "rt_w1s_pl_err", []any{alSym("data"), "rt_d_w1s_pl_ubar"}},
													},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("j"), 1}},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("term"), 124},
													[]any{alSym("=="), alSym("has_esc"), 0},
													[]any{alSym("<="), []any{alSym("-"), alSym("j"), alSym("beg")}, 512},
												},
												[]any{
													alSym("set!"),
													alSym("item"),
													[]any{
														alSym("call"),
														"rt_intern_buf_ptr",
														[]any{alSym("+"), alSym("base_p"), alSym("beg")},
														[]any{alSym("-"), alSym("j"), alSym("beg")},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("sv"),
															alSym("val"),
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("has_esc"), 0},
																[]any{
																	alSym("call"),
																	"rt_b_substring",
																	alSym("src"),
																	[]any{alSym("fix-word"), []any{alSym("shl"), alSym("beg"), 3}},
																	[]any{alSym("fix-word"), []any{alSym("shl"), alSym("j"), 3}},
																},
																[]any{alSym("call"), "rt_w1s_pl_unesc", alSym("src"), alSym("beg"), alSym("j")},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("term"), 34},
														[]any{alSym("set!"), alSym("item"), alSym("sv")},
														[]any{alSym("set!"), alSym("item"), []any{alSym("call"), "rt_b_string_to_symbol", alSym("sv")}},
													},
												},
											},
											[]any{alSym("set!"), alSym("have_item"), 1},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("have_item"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("beg"), alSym("i64"), alSym("idx")},
												[]any{alSym("j"), alSym("i64"), []any{alSym("+"), alSym("idx"), 1}},
											},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("j"), alSym("slen")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("ch"),
															alSym("i64"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base_p")}, alSym("j")},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("delim_p")}, alSym("ch")},
															},
															0,
														},
														[]any{alSym("break")},
													},
													[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
												},
											},
											[]any{alSym("set!"), alSym("idx"), alSym("j")},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("alen"), alSym("i64"), []any{alSym("-"), alSym("j"), alSym("beg")}},
													[]any{alSym("ap"), alSym("i64"), []any{alSym("+"), alSym("base_p"), alSym("beg")}},
													[]any{alSym("c0"), alSym("i64"), alSym("c")},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("alen"), 1},
														[]any{alSym("=="), []any{alSym("or"), alSym("c0"), 32}, 116},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("item"), []any{alSym("true")}},
														[]any{alSym("set!"), alSym("have_item"), 1},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("have_item"), 0},
														[]any{alSym("=="), alSym("alen"), 3},
														[]any{alSym("=="), []any{alSym("or"), alSym("c0"), 32}, 110},
														[]any{
															alSym("=="),
															[]any{
																alSym("or"),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ap")}, 1},
																},
																32,
															},
															105,
														},
														[]any{
															alSym("=="),
															[]any{
																alSym("or"),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ap")}, 2},
																},
																32,
															},
															108,
														},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("item"), []any{nil}},
														[]any{alSym("set!"), alSym("have_item"), 1},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("have_item"), 0},
														[]any{alSym("=="), alSym("alen"), 1},
														[]any{alSym("=="), alSym("c0"), 46},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("item"), alSym("sym_dot")},
														[]any{alSym("set!"), alSym("is_dot"), 1},
														[]any{alSym("set!"), alSym("have_item"), 1},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("have_item"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{alSym("ni"), alSym("i64"), 0},
															[]any{alSym("neg"), alSym("i64"), 0},
															[]any{alSym("is_int"), alSym("i64"), 1},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("c0"), 45},
															[]any{
																alSym("if"),
																[]any{alSym("<="), alSym("alen"), 1},
																[]any{alSym("set!"), alSym("is_int"), 0},
																[]any{
																	alSym("progn"),
																	[]any{alSym("set!"), alSym("neg"), 1},
																	[]any{alSym("set!"), alSym("ni"), 1},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("is_int"), 0},
															[]any{
																alSym("let"),
																[]any{[]any{alSym("acc"), alSym("i64"), 0}},
																[]any{
																	alSym("while"),
																	[]any{alSym("<"), alSym("ni"), alSym("alen")},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("d"),
																				alSym("i64"),
																				[]any{
																					alSym("-"),
																					[]any{
																						alSym("zext"),
																						alSym("i64"),
																						[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ap")}, alSym("ni")},
																					},
																					48,
																				},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
																			[]any{alSym("progn"), []any{alSym("set!"), alSym("is_int"), 0}, []any{alSym("break")}},
																		},
																		[]any{
																			alSym("set!"),
																			alSym("acc"),
																			[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 10}, alSym("d")},
																		},
																		[]any{alSym("set!"), alSym("ni"), []any{alSym("+"), alSym("ni"), 1}},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), alSym("is_int"), 0},
																	[]any{
																		alSym("if"),
																		[]any{alSym("<="), alSym("alen"), 18},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("if"),
																				[]any{alSym("!="), alSym("neg"), 0},
																				[]any{alSym("set!"), alSym("acc"), []any{alSym("-"), 0, alSym("acc")}},
																			},
																			[]any{
																				alSym("set!"),
																				alSym("item"),
																				[]any{alSym("fix-word"), []any{alSym("shl"), alSym("acc"), 3}},
																			},
																			[]any{alSym("set!"), alSym("have_item"), 1},
																		},
																		[]any{
																			alSym("let"),
																			[]any{
																				[]any{
																					alSym("sub"),
																					alSym("val"),
																					[]any{
																						alSym("call"),
																						"rt_b_substring",
																						alSym("src"),
																						[]any{alSym("fix-word"), []any{alSym("shl"), alSym("beg"), 3}},
																						[]any{alSym("fix-word"), []any{alSym("shl"), alSym("j"), 3}},
																					},
																				},
																			},
																			[]any{alSym("set!"), alSym("item"), []any{alSym("call"), "rt_b_string_to_number", alSym("sub")}},
																			[]any{alSym("set!"), alSym("have_item"), 1},
																		},
																	},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("have_item"), 0},
																[]any{
																	alSym("or"),
																	[]any{alSym("u<="), []any{alSym("-"), alSym("c0"), 48}, 9},
																	[]any{alSym("=="), alSym("c0"), 45},
																	[]any{alSym("=="), alSym("c0"), 43},
																	[]any{alSym("=="), alSym("c0"), 46},
																},
																[]any{alSym("!="), []any{alSym("call"), "rt_w1s_pl_is_fl", alSym("ap"), alSym("alen")}, 0},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("sub"),
																		alSym("val"),
																		[]any{
																			alSym("call"),
																			"rt_b_substring",
																			alSym("src"),
																			[]any{alSym("fix-word"), []any{alSym("shl"), alSym("beg"), 3}},
																			[]any{alSym("fix-word"), []any{alSym("shl"), alSym("j"), 3}},
																		},
																	},
																},
																[]any{alSym("set!"), alSym("item"), []any{alSym("call-rt"), "rt_b_f64", alSym("sub")}},
																[]any{alSym("set!"), alSym("have_item"), 1},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("have_item"), 0},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("if"),
																	[]any{alSym("<="), alSym("alen"), 512},
																	[]any{
																		alSym("set!"),
																		alSym("item"),
																		[]any{alSym("call"), "rt_intern_buf_ptr", alSym("ap"), alSym("alen")},
																	},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("sub"),
																				alSym("val"),
																				[]any{
																					alSym("call"),
																					"rt_b_substring",
																					alSym("src"),
																					[]any{alSym("fix-word"), []any{alSym("shl"), alSym("beg"), 3}},
																					[]any{alSym("fix-word"), []any{alSym("shl"), alSym("j"), 3}},
																				},
																			},
																		},
																		[]any{alSym("set!"), alSym("item"), []any{alSym("call"), "rt_b_string_to_symbol", alSym("sub")}},
																	},
																},
																[]any{alSym("set!"), alSym("have_item"), 1},
															},
														},
													},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur_q")}, 7},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("qc"), alSym("val"), alSym("cur_q")}},
											[]any{alSym("set!"), alSym("is_dot"), 0},
											[]any{
												alSym("while"),
												[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("qc")}, 7}, 1},
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("qhead"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("qc")}},
														[]any{alSym("wrap"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("item"), []any{nil}}},
													},
													[]any{
														alSym("set!"),
														alSym("item"),
														[]any{alSym("call"), "rt_b_cons", alSym("qhead"), alSym("wrap")},
													},
													[]any{alSym("set!"), alSym("qc"), []any{alSym("call"), "rt_b_cdr", alSym("qc")}},
												},
											},
											[]any{alSym("set!"), alSym("cur_q"), []any{nil}},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("b8"),
												alSym("i64"),
												[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("cur_k"), 4}, 0}, 8, 0},
											},
											[]any{
												alSym("b4"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("is_dot"), 0},
														[]any{alSym("!="), []any{alSym("and"), alSym("cur_k"), 64}, 0},
													},
													4,
													0,
												},
											},
										},
										[]any{
											alSym("set!"),
											alSym("cur_k"),
											[]any{alSym("or"), []any{alSym("and"), alSym("cur_k"), 67}, alSym("b8"), alSym("b4"), 64},
										},
									},
									[]any{
										alSym("set!"),
										alSym("cur_items"),
										[]any{alSym("call"), "rt_b_cons", alSym("item"), alSym("cur_items")},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), alSym("depth"), 0},
							[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur_q")}, 7},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_pl_err", []any{alSym("data"), "rt_d_w1s_pl_uncl"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("tailcall"), "rt_fbip_reverse", alSym("cur_items")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_parse_lisp",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), []any{alSym("entry"), "rt_parse_lisp_val"}},
			[]any{alSym("tailcall"), "rt_w1s_parse_lisp_core", alSym("s"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_parse_lisp",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_w1s_parse_lisp_core", alSym("s"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_spaces",
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("<="), alSym("n"), 0},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("n")}}},
				[]any{
					alSym("memset"),
					[]any{
						alSym("i64->ptr"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
					},
					32,
					alSym("n"),
				},
				[]any{alSym("ret"), alSym("s")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_list_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("val->i64"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
								16,
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_proper_list_p",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("val->i64"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
								16,
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("=="), alSym("cur"), 7}, 1, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_args_list",
			[]any{[]any{alSym("forms"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("val->i64"), alSym("forms")}, 7},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("args"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("forms")}},
					[]any{alSym("rest"), alSym("val"), []any{alSym("call"), "rt_b_cdr", alSym("forms")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("rest")}, 7},
						[]any{alSym("=="), []any{alSym("call"), "rt_w1s_proper_list_p", alSym("args")}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_cli_args"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("ret"), alSym("args")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fmt_prog_push_rev",
			[]any{
				[]any{alSym("items"), alSym("val")},
				[]any{alSym("ind"), alSym("i64")},
				[]any{alSym("sep"), alSym("val")},
				[]any{alSym("stk"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("r"), alSym("val"), []any{alSym("call"), "rt_b_reverse", alSym("items")}},
					[]any{alSym("acc"), alSym("val"), alSym("stk")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("r")}, 7}, 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("itm"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("r")}},
							[]any{
								alSym("job_val"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_b_cons",
									alSym("itm"),
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("ind"), 3}},
								},
							},
							[]any{
								alSym("job"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_cons", []any{alSym("i64->val"), 8}, alSym("job_val")},
							},
							[]any{
								alSym("sep_val"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_cons", alSym("sep"), []any{alSym("i64->val"), 0}},
							},
							[]any{
								alSym("sep_job"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_cons", []any{alSym("i64->val"), 0}, alSym("sep_val")},
							},
						},
						[]any{
							alSym("set!"),
							alSym("acc"),
							[]any{
								alSym("call"),
								"rt_b_cons",
								alSym("sep_job"),
								[]any{alSym("call"), "rt_b_cons", alSym("job"), alSym("acc")},
							},
						},
						[]any{alSym("set!"), alSym("r"), []any{alSym("call"), "rt_b_cdr", alSym("r")}},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fmt_flat_list",
			[]any{[]any{alSym("xs"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("acc"), alSym("val"), []any{nil}},
					[]any{alSym("cur"), alSym("val"), alSym("xs")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("el"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("cur")}},
							[]any{alSym("s"), alSym("val"), []any{alSym("call-rt"), "rt_b_format_sexp", alSym("el")}},
							[]any{alSym("nxt"), alSym("val"), []any{alSym("call"), "rt_b_cdr", alSym("cur")}},
						},
						[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("s"), alSym("acc")}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("nxt")}, 7}, 1},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_sp"}, alSym("acc")},
							},
						},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{alSym("tailcall"), "rt_w1s_str_join_rev", alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_fmt_one_form",
			[]any{[]any{alSym("form"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("k_defun"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_defun_k"}},
					},
					[]any{
						alSym("k_let"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_let_k"}},
					},
					[]any{
						alSym("k_if"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_if_k"}},
					},
					[]any{
						alSym("k_list"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_list_k"}},
					},
					[]any{
						alSym("k_catch"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_catch_k"}},
					},
					[]any{
						alSym("k_while"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_while_k"}},
					},
					[]any{
						alSym("k_progn"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_progn_k"}},
					},
					[]any{
						alSym("k_and"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_and_k"}},
					},
					[]any{
						alSym("k_or"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w1s_or_k"}},
					},
					[]any{
						alSym("init_pair"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_cons", alSym("form"), []any{alSym("i64->val"), 0}},
					},
					[]any{
						alSym("init_job"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_cons", []any{alSym("i64->val"), 8}, alSym("init_pair")},
					},
					[]any{
						alSym("stk"),
						alSym("val"),
						[]any{alSym("call"), "rt_b_cons", alSym("init_job"), []any{nil}},
					},
					[]any{alSym("out"), alSym("val"), []any{nil}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("stk")}, 7}, 1},
					[]any{alSym("call-void"), "rt_w1s_sb_tick"},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("top"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("stk")}},
							[]any{alSym("rem"), alSym("val"), []any{alSym("call"), "rt_b_cdr", alSym("stk")}},
							[]any{
								alSym("tag"),
								alSym("i64"),
								[]any{alSym("sar"), []any{alSym("val->i64"), []any{alSym("call"), "rt_b_car", alSym("top")}}, 3},
							},
							[]any{alSym("payload"), alSym("val"), []any{alSym("call"), "rt_b_cdr", alSym("top")}},
							[]any{alSym("v"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("payload")}},
							[]any{
								alSym("ind"),
								alSym("i64"),
								[]any{
									alSym("sar"),
									[]any{alSym("val->i64"), []any{alSym("call"), "rt_b_cdr", alSym("payload")}},
									3,
								},
							},
						},
						[]any{alSym("set!"), alSym("stk"), alSym("rem")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tag"), 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("call"), "rt_b_cons", alSym("v"), alSym("out")}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("v")}, 7}, 1},
									[]any{alSym("=="), []any{alSym("call"), "rt_w1s_proper_list_p", alSym("v")}, 0},
								},
								[]any{
									alSym("set!"),
									alSym("out"),
									[]any{
										alSym("call"),
										"rt_b_cons",
										[]any{alSym("call-rt"), "rt_b_format_sexp", alSym("v")},
										alSym("out"),
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("hd"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("v")}},
										[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_w1s_list_len", alSym("v")}},
										[]any{alSym("handled"), alSym("i64"), 0},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{
												alSym("=="),
												[]any{alSym("val->i64"), alSym("hd")},
												[]any{alSym("val->i64"), alSym("k_defun")},
											},
											[]any{alSym(">="), alSym("n"), 4},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("nm"),
													alSym("val"),
													[]any{alSym("call-rt"), "rt_b_format_sexp", []any{alSym("call"), "rt_b_cadr", alSym("v")}},
												},
												[]any{
													alSym("ps"),
													alSym("val"),
													[]any{alSym("call"), "rt_b_cadr", []any{alSym("call"), "rt_b_cdr", alSym("v")}},
												},
												[]any{
													alSym("body"),
													alSym("val"),
													[]any{alSym("call"), "rt_b_cddr", []any{alSym("call"), "rt_b_cdr", alSym("v")}},
												},
												[]any{
													alSym("pstr"),
													alSym("val"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("val->i64"), alSym("ps")}, 7},
														[]any{alSym("data"), "rt_d_w1s_fp_empty_p"},
														[]any{alSym("call-rt"), "rt_b_format_sexp", alSym("ps")},
													},
												},
												[]any{
													alSym("hdr"),
													alSym("val"),
													[]any{
														alSym("call"),
														"rt_str_append2",
														[]any{
															alSym("call"),
															"rt_str_append2",
															[]any{alSym("data"), "rt_d_lparen"},
															[]any{alSym("data"), "rt_d_w1s_fp_defun_p"},
														},
														[]any{
															alSym("call"),
															"rt_str_append2",
															alSym("nm"),
															[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_sp"}, alSym("pstr")},
														},
													},
												},
												[]any{alSym("bflat"), alSym("val"), []any{alSym("call"), "rt_w1s_fmt_flat_list", alSym("body")}},
												[]any{
													alSym("flat"),
													alSym("val"),
													[]any{
														alSym("call"),
														"rt_str_append2",
														alSym("hdr"),
														[]any{
															alSym("call"),
															"rt_str_append2",
															[]any{alSym("data"), "rt_d_sp"},
															[]any{alSym("call"), "rt_str_append2", alSym("bflat"), []any{alSym("data"), "rt_d_rparen"}},
														},
													},
												},
												[]any{
													alSym("flen"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("flat")}, 2}},
														8,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<="), []any{alSym("+"), alSym("flen"), alSym("ind")}, 88},
												[]any{
													alSym("set!"),
													alSym("out"),
													[]any{alSym("call"), "rt_b_cons", alSym("flat"), alSym("out")},
												},
												[]any{
													alSym("let*"),
													[]any{
														[]any{alSym("nind"), alSym("i64"), []any{alSym("+"), alSym("ind"), 2}},
														[]any{
															alSym("pad"),
															alSym("val"),
															[]any{
																alSym("call"),
																"rt_str_append2",
																[]any{alSym("data"), "rt_d_nl"},
																[]any{alSym("call"), "rt_w1s_spaces", alSym("nind")},
															},
														},
														[]any{
															alSym("rp_job"),
															alSym("val"),
															[]any{
																alSym("call"),
																"rt_b_cons",
																[]any{alSym("i64->val"), 0},
																[]any{
																	alSym("call"),
																	"rt_b_cons",
																	[]any{alSym("data"), "rt_d_rparen"},
																	[]any{alSym("i64->val"), 0},
																},
															},
														},
													},
													[]any{
														alSym("set!"),
														alSym("stk"),
														[]any{
															alSym("call"),
															"rt_w1s_fmt_prog_push_rev",
															alSym("body"),
															alSym("nind"),
															alSym("pad"),
															[]any{alSym("call"), "rt_b_cons", alSym("rp_job"), alSym("stk")},
														},
													},
													[]any{
														alSym("set!"),
														alSym("out"),
														[]any{alSym("call"), "rt_b_cons", alSym("hdr"), alSym("out")},
													},
												},
											},
											[]any{alSym("set!"), alSym("handled"), 1},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("handled"), 0},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("flat"), alSym("val"), []any{alSym("call-rt"), "rt_b_format_sexp", alSym("v")}},
												[]any{
													alSym("flen"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("flat")}, 2}},
														8,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<="), []any{alSym("+"), alSym("flen"), alSym("ind")}, 88},
												[]any{
													alSym("set!"),
													alSym("out"),
													[]any{alSym("call"), "rt_b_cons", alSym("flat"), alSym("out")},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("rp_job"),
															alSym("val"),
															[]any{
																alSym("call"),
																"rt_b_cons",
																[]any{alSym("i64->val"), 0},
																[]any{
																	alSym("call"),
																	"rt_b_cons",
																	[]any{alSym("data"), "rt_d_rparen"},
																	[]any{alSym("i64->val"), 0},
																},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{
																alSym("=="),
																[]any{alSym("val->i64"), alSym("hd")},
																[]any{alSym("val->i64"), alSym("k_let")},
															},
															[]any{alSym(">="), alSym("n"), 3},
															[]any{
																alSym("=="),
																[]any{alSym("and"), []any{alSym("val->i64"), []any{alSym("call"), "rt_b_cadr", alSym("v")}}, 7},
																1,
															},
														},
														[]any{
															alSym("let*"),
															[]any{
																[]any{alSym("bnds"), alSym("val"), []any{alSym("call"), "rt_b_cadr", alSym("v")}},
																[]any{alSym("body"), alSym("val"), []any{alSym("call"), "rt_b_cddr", alSym("v")}},
																[]any{alSym("bindind"), alSym("i64"), []any{alSym("+"), alSym("ind"), 6}},
																[]any{alSym("bodyind"), alSym("i64"), []any{alSym("+"), alSym("ind"), 2}},
																[]any{
																	alSym("bpad"),
																	alSym("val"),
																	[]any{
																		alSym("call"),
																		"rt_str_append2",
																		[]any{alSym("data"), "rt_d_nl"},
																		[]any{alSym("call"), "rt_w1s_spaces", alSym("bindind")},
																	},
																},
																[]any{
																	alSym("pad"),
																	alSym("val"),
																	[]any{
																		alSym("call"),
																		"rt_str_append2",
																		[]any{alSym("data"), "rt_d_nl"},
																		[]any{alSym("call"), "rt_w1s_spaces", alSym("bodyind")},
																	},
																},
																[]any{
																	alSym("s1"),
																	alSym("val"),
																	[]any{alSym("call"), "rt_b_cons", alSym("rp_job"), alSym("stk")},
																},
																[]any{
																	alSym("s2"),
																	alSym("val"),
																	[]any{
																		alSym("call"),
																		"rt_w1s_fmt_prog_push_rev",
																		alSym("body"),
																		alSym("bodyind"),
																		alSym("pad"),
																		alSym("s1"),
																	},
																},
																[]any{
																	alSym("s3"),
																	alSym("val"),
																	[]any{alSym("call"), "rt_b_cons", alSym("rp_job"), alSym("s2")},
																},
																[]any{
																	alSym("s4"),
																	alSym("val"),
																	[]any{
																		alSym("call"),
																		"rt_w1s_fmt_prog_push_rev",
																		[]any{alSym("call"), "rt_b_cdr", alSym("bnds")},
																		alSym("bindind"),
																		alSym("bpad"),
																		alSym("s3"),
																	},
																},
																[]any{
																	alSym("b0"),
																	alSym("val"),
																	[]any{
																		alSym("call"),
																		"rt_b_cons",
																		[]any{alSym("call"), "rt_b_car", alSym("bnds")},
																		[]any{alSym("fix-word"), []any{alSym("shl"), alSym("bindind"), 3}},
																	},
																},
																[]any{
																	alSym("b0_job"),
																	alSym("val"),
																	[]any{alSym("call"), "rt_b_cons", []any{alSym("i64->val"), 8}, alSym("b0")},
																},
															},
															[]any{
																alSym("set!"),
																alSym("stk"),
																[]any{alSym("call"), "rt_b_cons", alSym("b0_job"), alSym("s4")},
															},
															[]any{
																alSym("set!"),
																alSym("out"),
																[]any{
																	alSym("call"),
																	"rt_b_cons",
																	[]any{
																		alSym("call"),
																		"rt_str_append2",
																		[]any{alSym("data"), "rt_d_lparen"},
																		[]any{alSym("data"), "rt_d_w1s_fp_let_p"},
																	},
																	alSym("out"),
																},
															},
															[]any{alSym("set!"), alSym("handled"), 1},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), alSym("handled"), 0},
															[]any{
																alSym("=="),
																[]any{alSym("val->i64"), alSym("hd")},
																[]any{alSym("val->i64"), alSym("k_if")},
															},
															[]any{alSym("or"), []any{alSym("=="), alSym("n"), 3}, []any{alSym("=="), alSym("n"), 4}},
														},
														[]any{
															alSym("let*"),
															[]any{
																[]any{alSym("tst"), alSym("val"), []any{alSym("call"), "rt_b_cadr", alSym("v")}},
																[]any{
																	alSym("thn"),
																	alSym("val"),
																	[]any{alSym("call"), "rt_b_cadr", []any{alSym("call"), "rt_b_cdr", alSym("v")}},
																},
																[]any{
																	alSym("r3"),
																	alSym("val"),
																	[]any{alSym("call"), "rt_b_cddr", []any{alSym("call"), "rt_b_cdr", alSym("v")}},
																},
																[]any{
																	alSym("pad"),
																	alSym("val"),
																	[]any{
																		alSym("call"),
																		"rt_str_append2",
																		[]any{alSym("data"), "rt_d_nl"},
																		[]any{alSym("call"), "rt_w1s_spaces", []any{alSym("+"), alSym("ind"), 2}},
																	},
																},
																[]any{
																	alSym("s1"),
																	alSym("val"),
																	[]any{alSym("call"), "rt_b_cons", alSym("rp_job"), alSym("stk")},
																},
																[]any{alSym("s2"), alSym("val"), alSym("s1")},
															},
															[]any{
																alSym("if"),
																[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("r3")}, 7}, 1},
																[]any{
																	alSym("let*"),
																	[]any{
																		[]any{
																			alSym("alt_job"),
																			alSym("val"),
																			[]any{
																				alSym("call"),
																				"rt_b_cons",
																				[]any{alSym("i64->val"), 8},
																				[]any{
																					alSym("call"),
																					"rt_b_cons",
																					[]any{alSym("call"), "rt_b_car", alSym("r3")},
																					[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("ind"), 2}, 3}},
																				},
																			},
																		},
																		[]any{
																			alSym("pad_job"),
																			alSym("val"),
																			[]any{
																				alSym("call"),
																				"rt_b_cons",
																				[]any{alSym("i64->val"), 0},
																				[]any{alSym("call"), "rt_b_cons", alSym("pad"), []any{alSym("i64->val"), 0}},
																			},
																		},
																	},
																	[]any{
																		alSym("set!"),
																		alSym("s2"),
																		[]any{
																			alSym("call"),
																			"rt_b_cons",
																			alSym("pad_job"),
																			[]any{alSym("call"), "rt_b_cons", alSym("alt_job"), alSym("s1")},
																		},
																	},
																},
															},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{
																		alSym("thn_job"),
																		alSym("val"),
																		[]any{
																			alSym("call"),
																			"rt_b_cons",
																			[]any{alSym("i64->val"), 8},
																			[]any{
																				alSym("call"),
																				"rt_b_cons",
																				alSym("thn"),
																				[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("ind"), 2}, 3}},
																			},
																		},
																	},
																	[]any{
																		alSym("pad_job"),
																		alSym("val"),
																		[]any{
																			alSym("call"),
																			"rt_b_cons",
																			[]any{alSym("i64->val"), 0},
																			[]any{alSym("call"), "rt_b_cons", alSym("pad"), []any{alSym("i64->val"), 0}},
																		},
																	},
																	[]any{
																		alSym("tst_job"),
																		alSym("val"),
																		[]any{
																			alSym("call"),
																			"rt_b_cons",
																			[]any{alSym("i64->val"), 8},
																			[]any{
																				alSym("call"),
																				"rt_b_cons",
																				alSym("tst"),
																				[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("ind"), 4}, 3}},
																			},
																		},
																	},
																},
																[]any{
																	alSym("set!"),
																	alSym("stk"),
																	[]any{
																		alSym("call"),
																		"rt_b_cons",
																		alSym("tst_job"),
																		[]any{
																			alSym("call"),
																			"rt_b_cons",
																			alSym("pad_job"),
																			[]any{alSym("call"), "rt_b_cons", alSym("thn_job"), alSym("s2")},
																		},
																	},
																},
																[]any{
																	alSym("set!"),
																	alSym("out"),
																	[]any{
																		alSym("call"),
																		"rt_b_cons",
																		[]any{
																			alSym("call"),
																			"rt_str_append2",
																			[]any{alSym("data"), "rt_d_lparen"},
																			[]any{alSym("data"), "rt_d_w1s_fp_if_p"},
																		},
																		alSym("out"),
																	},
																},
																[]any{alSym("set!"), alSym("handled"), 1},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), alSym("handled"), 0},
															[]any{
																alSym("=="),
																[]any{alSym("val->i64"), alSym("hd")},
																[]any{alSym("val->i64"), alSym("k_while")},
															},
															[]any{alSym(">="), alSym("n"), 3},
														},
														[]any{
															alSym("let*"),
															[]any{
																[]any{alSym("wcond"), alSym("val"), []any{alSym("call"), "rt_b_cadr", alSym("v")}},
																[]any{alSym("body"), alSym("val"), []any{alSym("call"), "rt_b_cddr", alSym("v")}},
																[]any{alSym("nind"), alSym("i64"), []any{alSym("+"), alSym("ind"), 2}},
																[]any{
																	alSym("pad"),
																	alSym("val"),
																	[]any{
																		alSym("call"),
																		"rt_str_append2",
																		[]any{alSym("data"), "rt_d_nl"},
																		[]any{alSym("call"), "rt_w1s_spaces", alSym("nind")},
																	},
																},
																[]any{
																	alSym("s1"),
																	alSym("val"),
																	[]any{alSym("call"), "rt_b_cons", alSym("rp_job"), alSym("stk")},
																},
																[]any{
																	alSym("s2"),
																	alSym("val"),
																	[]any{
																		alSym("call"),
																		"rt_w1s_fmt_prog_push_rev",
																		alSym("body"),
																		alSym("nind"),
																		alSym("pad"),
																		alSym("s1"),
																	},
																},
																[]any{
																	alSym("cjob"),
																	alSym("val"),
																	[]any{
																		alSym("call"),
																		"rt_b_cons",
																		[]any{alSym("i64->val"), 8},
																		[]any{
																			alSym("call"),
																			"rt_b_cons",
																			alSym("wcond"),
																			[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("ind"), 7}, 3}},
																		},
																	},
																},
															},
															[]any{
																alSym("set!"),
																alSym("stk"),
																[]any{alSym("call"), "rt_b_cons", alSym("cjob"), alSym("s2")},
															},
															[]any{
																alSym("set!"),
																alSym("out"),
																[]any{
																	alSym("call"),
																	"rt_b_cons",
																	[]any{
																		alSym("call"),
																		"rt_str_append2",
																		[]any{alSym("data"), "rt_d_lparen"},
																		[]any{alSym("data"), "rt_d_w1s_fp_while_p"},
																	},
																	alSym("out"),
																},
															},
															[]any{alSym("set!"), alSym("handled"), 1},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("handled"), 0},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("is_blk"), alSym("i64"), 0}},
															[]any{
																alSym("if"),
																[]any{
																	alSym("or"),
																	[]any{
																		alSym("and"),
																		[]any{
																			alSym("=="),
																			[]any{alSym("val->i64"), alSym("hd")},
																			[]any{alSym("val->i64"), alSym("k_list")},
																		},
																		[]any{alSym(">="), alSym("n"), 4},
																	},
																	[]any{
																		alSym("and"),
																		[]any{
																			alSym("=="),
																			[]any{alSym("val->i64"), alSym("hd")},
																			[]any{alSym("val->i64"), alSym("k_catch")},
																		},
																		[]any{alSym(">="), alSym("n"), 2},
																	},
																	[]any{
																		alSym("and"),
																		[]any{
																			alSym("=="),
																			[]any{alSym("val->i64"), alSym("hd")},
																			[]any{alSym("val->i64"), alSym("k_progn")},
																		},
																		[]any{alSym(">="), alSym("n"), 2},
																	},
																	[]any{
																		alSym("and"),
																		[]any{
																			alSym("=="),
																			[]any{alSym("val->i64"), alSym("hd")},
																			[]any{alSym("val->i64"), alSym("k_and")},
																		},
																		[]any{alSym(">="), alSym("n"), 3},
																	},
																	[]any{
																		alSym("and"),
																		[]any{
																			alSym("=="),
																			[]any{alSym("val->i64"), alSym("hd")},
																			[]any{alSym("val->i64"), alSym("k_or")},
																		},
																		[]any{alSym(">="), alSym("n"), 3},
																	},
																},
																[]any{alSym("set!"), alSym("is_blk"), 1},
															},
															[]any{
																alSym("if"),
																[]any{alSym("!="), alSym("is_blk"), 0},
																[]any{
																	alSym("let*"),
																	[]any{
																		[]any{alSym("nind"), alSym("i64"), []any{alSym("+"), alSym("ind"), 2}},
																		[]any{
																			alSym("pad"),
																			alSym("val"),
																			[]any{
																				alSym("call"),
																				"rt_str_append2",
																				[]any{alSym("data"), "rt_d_nl"},
																				[]any{alSym("call"), "rt_w1s_spaces", alSym("nind")},
																			},
																		},
																		[]any{
																			alSym("s1"),
																			alSym("val"),
																			[]any{alSym("call"), "rt_b_cons", alSym("rp_job"), alSym("stk")},
																		},
																		[]any{alSym("bname"), alSym("val"), []any{alSym("call"), "rt_b_symbol_to_string", alSym("hd")}},
																	},
																	[]any{
																		alSym("set!"),
																		alSym("stk"),
																		[]any{
																			alSym("call"),
																			"rt_w1s_fmt_prog_push_rev",
																			[]any{alSym("call"), "rt_b_cdr", alSym("v")},
																			alSym("nind"),
																			alSym("pad"),
																			alSym("s1"),
																		},
																	},
																	[]any{
																		alSym("set!"),
																		alSym("out"),
																		[]any{
																			alSym("call"),
																			"rt_b_cons",
																			[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_lparen"}, alSym("bname")},
																			alSym("out"),
																		},
																	},
																},
																[]any{
																	alSym("set!"),
																	alSym("out"),
																	[]any{alSym("call"), "rt_b_cons", alSym("flat"), alSym("out")},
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
				[]any{alSym("tailcall"), "rt_w1s_str_join_rev", alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_format_program",
			[]any{[]any{alSym("forms"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("slim"), alSym("i64"), []any{alSym("tc-load"), alSym("stack-limit")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("slim"), 0},
							[]any{alSym("u<="), []any{alSym("fp-get")}, alSym("slim")},
						},
						[]any{alSym("call-void"), "rt_sb_stack_err"},
					},
				},
			},
			[]any{alSym("call-void"), "rt_w1s_sb_tick"},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("val->i64"), alSym("forms")}, 7},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("val"), alSym("forms")},
					[]any{alSym("acc"), alSym("val"), []any{nil}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{alSym("call-void"), "rt_w1s_sb_tick"},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("f"), alSym("val"), []any{alSym("call"), "rt_b_car", alSym("cur")}},
							[]any{alSym("nxt"), alSym("val"), []any{alSym("call"), "rt_b_cdr", alSym("cur")}},
							[]any{alSym("fstr"), alSym("val"), []any{alSym("call"), "rt_w1s_fmt_one_form", alSym("f")}},
						},
						[]any{
							alSym("set!"),
							alSym("acc"),
							[]any{alSym("call"), "rt_b_cons", alSym("fstr"), alSym("acc")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("nxt")}, 7}, 1},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_w1s_fp_nl2"}, alSym("acc")},
							},
						},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("set!"),
					alSym("acc"),
					[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_w1s_fp_nl"}, alSym("acc")},
				},
				[]any{alSym("tailcall"), "rt_w1s_str_join_rev", alSym("acc")},
			},
		},
	}
}

// Returns Wave 1 System CLI entry helpers for loading file/source arguments and emitting
// formatted S-exp, raw string, binary ELF, or hex-decoded ELF outputs.
func xaAirRtW1sCliRoutines() any {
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
						alSym("slen"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("content")}, 2}},
							8,
						},
					},
					[]any{alSym("pos"), alSym("i64"), 0},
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
								[]any{
									alSym("!="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), alSym("eol")}},
									10,
								},
							},
							[]any{alSym("set!"), alSym("eol"), []any{alSym("+"), alSym("eol"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("ls"), alSym("i64"), alSym("pos")},
								[]any{alSym("le"), alSym("i64"), alSym("eol")},
							},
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
									alSym("let"),
									[]any{
										[]any{
											alSym("c"),
											alSym("i64"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), alSym("ls")}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("c"), 32},
											[]any{alSym("=="), alSym("c"), 9},
											[]any{alSym("=="), alSym("c"), 13},
										},
										[]any{alSym("set!"), alSym("ls"), []any{alSym("+"), alSym("ls"), 1}},
										[]any{alSym("break")},
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("le"), alSym("ls")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), alSym("bp"), []any{alSym("-"), alSym("le"), 1}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("c"), 32},
											[]any{alSym("=="), alSym("c"), 9},
											[]any{alSym("=="), alSym("c"), 13},
										},
										[]any{alSym("set!"), alSym("le"), []any{alSym("-"), alSym("le"), 1}},
										[]any{alSym("break")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), alSym("ls"), alSym("le")},
									[]any{
										alSym("!="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), alSym("ls")}},
										35,
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("fname"),
											alSym("val"),
											[]any{
												alSym("call"),
												"rt_b_substring",
												alSym("content"),
												[]any{alSym("fix-word"), []any{alSym("shl"), alSym("ls"), 3}},
												[]any{alSym("fix-word"), []any{alSym("shl"), alSym("le"), 3}},
											},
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
											[]any{alSym("set!"), alSym("forms"), alSym("tl")},
											[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("hd"), alSym("acc")}},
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
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("cstr"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
					[]any{
						alSym("slen"),
						alSym("i64"),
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
						alSym("let"),
						[]any{
							[]any{
								alSym("cc"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("cp"), alSym("i")}},
							},
						},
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
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), alSym("cp"), alSym("slen")},
						},
						0,
					},
					[]any{alSym("ret"), 1},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_validate_u64",
			[]any{[]any{alSym("val_cstr"), alSym("i64")}, []any{alSym("max_v"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("val_cstr"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("val_cstr")}},
					[]any{alSym("acc"), alSym("i64"), 0},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("n")}},
							},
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
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("val_cstr"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("val_cstr")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("c0"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
						},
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
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), alSym("i")}},
								},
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
				[]any{alSym("flag_cstr"), alSym("i64")},
				[]any{alSym("val_cstr"), alSym("i64")},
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
		[]any{
			alSym("routine"),
			"rt_cli_is_val_flag",
			[]any{[]any{alSym("arg"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_call"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_arg"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_args"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_filearg"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_filearg2"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_alnfile"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_alnman"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_out"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_outelf"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_outhex"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_jitaln"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_rinit"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_rstep"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_rreply"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_tsep"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_sfile"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_cli_is_bool_flag",
			[]any{[]any{alSym("arg"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_raw"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_fmtp"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_gcst"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_prof"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_profj"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_sbw"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_compd"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_notc"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_cli_cstr_eq_str",
						alSym("arg"),
						[]any{alSym("data"), "rt_d_w1s_fl_strict"},
					},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_cli_validate_flags",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("argc"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argc"}},
							0,
						},
					},
					[]any{
						alSym("argv"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argv"}},
							0,
						},
					},
					[]any{alSym("i"), alSym("i64"), 1},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("argv"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("arg"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("arg"), 0}, []any{alSym("break")}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("call"), "rt_cli_cstr_eq_str", alSym("arg"), []any{alSym("data"), "rt_d_w1s_fl_dd"}},
								0,
							},
							[]any{alSym("ret")},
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
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("i"), alSym("argc")},
									[]any{alSym("call-void"), "rt_cli_vcf_die_missing", alSym("arg")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("v"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("call"), "rt_cli_validate_u64", alSym("v"), 4294967296}, 0},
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
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("call"), "rt_cli_cstr_eq_str", alSym("arg"), []any{alSym("data"), "rt_d_w1s_fl_s"}},
								0,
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
									alSym("let"),
									[]any{
										[]any{
											alSym("v"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("call"), "rt_cli_validate_u64", alSym("v"), 1099511627776}, 0},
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
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("call"),
									"rt_cli_cstr_eq_str",
									alSym("arg"),
									[]any{alSym("data"), "rt_d_w1s_fl_bench"},
								},
								0,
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
									alSym("let"),
									[]any{
										[]any{
											alSym("v"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("call"), "rt_cli_validate_u64", alSym("v"), 4294967295}, 0},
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
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("call"),
									"rt_cli_cstr_eq_str",
									alSym("arg"),
									[]any{alSym("data"), "rt_d_w1s_fl_intarg"},
								},
								0,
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
									alSym("let"),
									[]any{
										[]any{
											alSym("v"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("argv")}, alSym("i"), 8, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("call"), "rt_cli_validate_int", alSym("v")}, 0},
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
							alSym("if"),
							[]any{alSym("!="), []any{alSym("call"), "rt_cli_is_val_flag", alSym("arg")}, 0},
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
							alSym("if"),
							[]any{alSym("!="), []any{alSym("call"), "rt_cli_is_bool_flag", alSym("arg")}, 0},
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
			[]any{[]any{alSym("a"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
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
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pa"), alSym("i")}},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pb"), alSym("i")}},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("ca"), alSym("cb")}, []any{alSym("ret"), 0}},
						[]any{alSym("if"), []any{alSym("=="), alSym("ca"), 0}, []any{alSym("ret"), 1}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_repl_readline",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("line_buf"), alSym("i64")},
				[]any{alSym("in_buf"), alSym("i64")},
				[]any{alSym("st_ptr"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("line_buf")}},
					[]any{alSym("ip"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("in_buf")}},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st_ptr")}},
					[]any{alSym("n"), alSym("i64"), 0},
					[]any{alSym("got"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("pos"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}},
							[]any{alSym("end_i"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
							[]any{alSym("ch"), alSym("i64"), -1},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("pos"), alSym("end_i")},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("ch"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("ip"), alSym("pos")}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, []any{alSym("+"), alSym("pos"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("read"), alSym("fd"), alSym("in_buf"), 65536},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
									[]any{alSym("if"), []any{alSym("<="), alSym("rc"), 0}, []any{alSym("break")}},
									[]any{alSym("store"), alSym("i64"), alSym("sp"), 8, alSym("rc")},
									[]any{
										alSym("set!"),
										alSym("ch"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("ip"), 0}},
									},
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
							alSym("if"),
							[]any{alSym("<"), alSym("n"), 65534},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("lp"),
									alSym("n"),
									[]any{alSym("trunc"), alSym("i8"), alSym("ch")},
								},
								[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{
							alSym("=="),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), alSym("lp"), []any{alSym("-"), alSym("n"), 1}},
							},
							13,
						},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("-"), alSym("n"), 1}},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("lp"),
					alSym("n"),
					[]any{alSym("trunc"), alSym("i8"), 0},
				},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_run_repl",
			[]any{
				[]any{alSym("init_cstr"), alSym("i64")},
				[]any{alSym("step_cstr"), alSym("i64")},
				[]any{alSym("reply_cstr"), alSym("i64")},
				[]any{alSym("tsep_cstr"), alSym("i64")},
				[]any{alSym("sfile_cstr"), alSym("i64")},
				[]any{alSym("raw_flag"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("let"),
				[]any{[]any{alSym("etab"), alSym("i64"), []any{alSym("sym-addr"), "xa_exports_table"}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("init_cstr"), 0},
						[]any{alSym("=="), alSym("step_cstr"), 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_bad_call"}},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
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
								alSym("if"),
								[]any{alSym("!="), alSym("reply_cstr"), 0},
								[]any{alSym("call"), "rt_find_export", alSym("etab"), alSym("reply_cstr")},
								[]any{nil},
							},
						},
					},
					[]any{
						alSym("if"),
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
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_bad_call"}},
							[]any{alSym("ret")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("state"),
								alSym("val"),
								[]any{alSym("call"), "rt_apply_list", alSym("init_clo"), []any{nil}},
							},
							[]any{alSym("fd"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("sfile_cstr"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("fd"),
									[]any{alSym("sys"), alSym("openat"), -100, alSym("sfile_cstr"), 0, 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("fd"), 0},
									[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1s_io_err"}, []any{alSym("ret")}},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("line_buf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", 65536, 0}},
								[]any{alSym("turn_buf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", 1048576, 0}},
								[]any{alSym("in_buf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", 65536, 0}},
								[]any{alSym("rb_st_addr"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
								[]any{alSym("turn_num"), alSym("i64"), 0},
								[]any{alSym("eof_flag"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<="), alSym("line_buf"), 0},
									[]any{alSym("<="), alSym("turn_buf"), 0},
									[]any{alSym("<="), alSym("in_buf"), 0},
								},
								[]any{
									alSym("progn"),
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
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rb_st_addr")}, 0, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rb_st_addr")}, 8, 0},
							[]any{
								alSym("while"),
								[]any{alSym("=="), alSym("eof_flag"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tlen"), alSym("i64"), 0}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("tsep_cstr"), 0},
										[]any{
											alSym("while"),
											[]any{alSym("=="), 1, 1},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("rlen"),
														alSym("i64"),
														[]any{
															alSym("call"),
															"rt_cli_repl_readline",
															alSym("fd"),
															alSym("line_buf"),
															alSym("in_buf"),
															alSym("rb_st_addr"),
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("<"), alSym("rlen"), 0},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("eof_flag"), 1}, []any{alSym("break")}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("call"), "rt_cli_repl_cstr_eq", alSym("line_buf"), alSym("tsep_cstr")},
														0,
													},
													[]any{alSym("break")},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("tlen"), 0},
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("tlen"), 1048570},
														[]any{
															alSym("progn"),
															[]any{
																alSym("store"),
																alSym("i8"),
																[]any{alSym("i64->ptr"), alSym("turn_buf")},
																alSym("tlen"),
																[]any{alSym("trunc"), alSym("i8"), 10},
															},
															[]any{alSym("set!"), alSym("tlen"), []any{alSym("+"), alSym("tlen"), 1}},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym(">"), alSym("rlen"), 0},
														[]any{alSym("<"), []any{alSym("+"), alSym("tlen"), alSym("rlen")}, 1048570},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("memcpy"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("turn_buf"), alSym("tlen")}},
															[]any{alSym("i64->ptr"), alSym("line_buf")},
															alSym("rlen"),
														},
														[]any{alSym("set!"), alSym("tlen"), []any{alSym("+"), alSym("tlen"), alSym("rlen")}},
													},
												},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("rlen"),
													alSym("i64"),
													[]any{
														alSym("call"),
														"rt_cli_repl_readline",
														alSym("fd"),
														alSym("line_buf"),
														alSym("in_buf"),
														alSym("rb_st_addr"),
													},
												},
											},
											[]any{alSym("if"), []any{alSym("<"), alSym("rlen"), 0}, []any{alSym("break")}},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("rlen"), 0},
												[]any{
													alSym("progn"),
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
											[]any{alSym("s"), alSym("i64"), 0},
											[]any{alSym("e"), alSym("i64"), alSym("tlen")},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("s"), alSym("e")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("c"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("tp"), alSym("s")}},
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
													[]any{alSym("set!"), alSym("s"), []any{alSym("+"), alSym("s"), 1}},
													[]any{alSym("break")},
												},
											},
										},
										[]any{
											alSym("while"),
											[]any{alSym(">"), alSym("e"), alSym("s")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("c"),
														alSym("i64"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), alSym("tp"), []any{alSym("-"), alSym("e"), 1}},
														},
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
													[]any{alSym("set!"), alSym("e"), []any{alSym("-"), alSym("e"), 1}},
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
												[]any{
													alSym("=="),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("tp"), alSym("s")}},
													35,
												},
											},
											[]any{alSym("continue")},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("-"), alSym("e"), alSym("s")}, 4},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("c0"),
														alSym("i64"),
														[]any{
															alSym("or"),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("tp"), alSym("s")}},
															32,
														},
													},
													[]any{
														alSym("c1"),
														alSym("i64"),
														[]any{
															alSym("or"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), alSym("tp"), []any{alSym("+"), alSym("s"), 1}},
															},
															32,
														},
													},
													[]any{
														alSym("c2"),
														alSym("i64"),
														[]any{
															alSym("or"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), alSym("tp"), []any{alSym("+"), alSym("s"), 2}},
															},
															32,
														},
													},
													[]any{
														alSym("c3"),
														alSym("i64"),
														[]any{
															alSym("or"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), alSym("tp"), []any{alSym("+"), alSym("s"), 3}},
															},
															32,
														},
													},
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
															alSym("if"),
															[]any{alSym("!="), alSym("reply_cstr"), 0},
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
												[]any{alSym("set!"), alSym("turn_num"), []any{alSym("+"), alSym("turn_num"), 1}},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("raw_flag"), 0},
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
						},
					},
				},
			},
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
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("pfx_clo")}, 0},
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("comp_clo")}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_bad_call"}},
						[]any{alSym("ret")},
					},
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
								alSym("let*"),
								[]any{
									[]any{
										alSym("lobj"),
										alSym("i64"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("line")}, 2},
									},
									[]any{
										alSym("slen"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lobj")}, 8},
									},
								},
								[]any{alSym("if"), []any{alSym("<="), alSym("slen"), 0}, []any{alSym("continue")}},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("lobj"), 16}}},
										[]any{
											alSym("b0"),
											alSym("i64"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lp"), 0}},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("b0"), 113}, []any{alSym("break")}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("is_man"),
												alSym("i64"),
												[]any{alSym("if"), []any{alSym("=="), alSym("b0"), 109}, 1, 0},
											},
											[]any{alSym("p1"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("p1"), alSym("slen")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("c"),
														alSym("i64"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lp"), alSym("p1")}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("or"), []any{alSym("=="), alSym("c"), 9}, []any{alSym("=="), alSym("c"), 32}},
													[]any{alSym("break")},
												},
												[]any{alSym("set!"), alSym("p1"), []any{alSym("+"), alSym("p1"), 1}},
											},
										},
										[]any{alSym("if"), []any{alSym(">="), alSym("p1"), alSym("slen")}, []any{alSym("continue")}},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("p2"), alSym("i64"), []any{alSym("+"), alSym("p1"), 1}}},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("p2"), alSym("slen")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("c"),
															alSym("i64"),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lp"), alSym("p2")}},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("or"), []any{alSym("=="), alSym("c"), 9}, []any{alSym("=="), alSym("c"), 32}},
														[]any{alSym("break")},
													},
													[]any{alSym("set!"), alSym("p2"), []any{alSym("+"), alSym("p2"), 1}},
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
															alSym("if"),
															[]any{alSym("!="), alSym("is_man"), 0},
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
			"rt_cli_write_elf_hex",
			[]any{[]any{alSym("path"), alSym("val")}, []any{alSym("hex_str"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("hex_str")}, 7}, 2},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_str"}, []any{alSym("ret")}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ho0"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("hex_str")}, 2},
					},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ho0")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("slen"), 1}, 0},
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
							alSym("let"),
							[]any{
								[]any{
									alSym("hp"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hex_str")}, 2}, 16},
									},
								},
								[]any{
									alSym("dp"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("raw")}, 2}, 16},
									},
								},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("nbytes")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("j"), alSym("i64"), []any{alSym("shl"), alSym("i"), 1}},
										[]any{
											alSym("c0"),
											alSym("i64"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("hp"), alSym("j")}},
										},
										[]any{
											alSym("c1"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), alSym("hp"), []any{alSym("+"), alSym("j"), 1}},
											},
										},
										[]any{alSym("l0"), alSym("i64"), []any{alSym("or"), alSym("c0"), 32}},
										[]any{alSym("l1"), alSym("i64"), []any{alSym("or"), alSym("c1"), 32}},
										[]any{
											alSym("h0"),
											alSym("i64"),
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
										},
										[]any{
											alSym("h1"),
											alSym("i64"),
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
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<"), alSym("h0"), 0}, []any{alSym("<"), alSym("h1"), 0}},
										[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret")}},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("dp"),
										alSym("i"),
										[]any{
											alSym("trunc"),
											alSym("i8"),
											[]any{alSym("or"), []any{alSym("shl"), alSym("h0"), 4}, alSym("h1")},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("_wr"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_b_bytes_write_file",
									alSym("raw"),
									alSym("path"),
									[]any{alSym("fix-word"), []any{alSym("shl"), 493, 3}},
								},
							},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_env_flag1",
			[]any{[]any{alSym("pfx"), alSym("val")}, []any{alSym("plen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("envp"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
							0,
						},
					},
					[]any{alSym("idx"), alSym("i64"), 0},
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
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("call"), "rt_cli_env_prefix_eq1", alSym("ent"), alSym("pfx"), alSym("plen")},
								0,
							},
							[]any{alSym("ret"), 1},
						},
						[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_helper_spawn",
			[]any{
				[]any{alSym("kind"), alSym("i64")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("end"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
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
					[]any{
						alSym("let"),
						[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 131072, 3, 34, -1, 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("stk"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("m"), 65535}, -65536},
								},
								[]any{
									alSym("tail"),
									alSym("i64"),
									[]any{alSym("-"), []any{alSym("+"), alSym("m"), 131072}, []any{alSym("+"), alSym("stk"), 65536}},
								},
								[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("stk"), 65464}},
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
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("sp")},
								0,
								[]any{alSym("sys"), alSym("getpid")},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8, alSym("kind")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 16, alSym("start")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24, alSym("end")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("pid"), alSym("i64"), []any{alSym("call"), "rt_w1s_helper_fork", alSym("sp")}}},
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
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pid"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("clone"), 256, alSym("sp"), 0, 0, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("pid"), 0},
							[]any{alSym("tailcall"), "rt_w1s_helper_main"},
						},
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
							[]any{alSym("n"), alSym("i64"), 0},
							[]any{alSym("waited"), alSym("i64"), 0},
						},
						[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 1000000},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("n"), 64},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("rc"), alSym("i64"), []any{alSym("sys"), alSym("wait4"), -1, 0, 2147483649, 0}}},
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
			[]any{
				[]any{alSym("sig"), alSym("i64")},
				[]any{alSym("info"), alSym("i64")},
				[]any{alSym("uc"), alSym("i64")},
			},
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
							[]any{alSym("mb"), alSym("i64"), []any{alSym("+"), []any{alSym("fp-get")}, 8}},
							[]any{alSym("sig"), alSym("i64"), 1},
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
									[]any{alSym("set!"), alSym("fd"), []any{alSym("+"), alSym("fd"), 1}},
								},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("sa"), 0, 1},
						[]any{alSym("store"), alSym("i64"), alSym("sa"), 8, 0},
						[]any{alSym("store"), alSym("i64"), alSym("sa"), 16, 0},
						[]any{alSym("store"), alSym("i64"), alSym("sa"), 24, 0},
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
							alSym("store"),
							alSym("i64"),
							alSym("sa"),
							0,
							[]any{alSym("sym-addr"), "rt_w1s_helper_fault"},
						},
						[]any{alSym("store"), alSym("i64"), alSym("sa"), 8, 67108864},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("sa"),
							16,
							[]any{alSym("sym-addr"), "rt_w1s_helper_fault"},
						},
						[]any{alSym("sys-void"), alSym("rt_sigaction"), 11, []any{alSym("ptr->i64"), alSym("sa")}, 0, 8},
						[]any{alSym("sys-void"), alSym("rt_sigaction"), 7, []any{alSym("ptr->i64"), alSym("sa")}, 0, 8},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ppid"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mb")}, 0},
								},
								[]any{
									alSym("kind"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mb")}, 8},
								},
								[]any{
									alSym("p"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mb")}, 16},
								},
								[]any{
									alSym("end"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mb")}, 24},
								},
								[]any{alSym("n"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("kind"), 1},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("p"), alSym("end")},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
												0,
											},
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
								alSym("if"),
								[]any{alSym("=="), alSym("kind"), 2},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
									[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 100000},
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
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("span"),
						alSym("i64"),
						[]any{
							alSym("-"),
							[]any{alSym("sym-addr"), "rt_static_roots_start"},
							[]any{alSym("sym-addr"), "xa_init_program"},
						},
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
			[]any{[]any{alSym("base"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("span"), alSym("i64"), []any{alSym("call"), "rt_w1s_init_code_span"}},
					[]any{
						alSym("re"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_end"}},
							0,
						},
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
					alSym("let*"),
					[]any{
						[]any{alSym("start"), alSym("i64"), []any{alSym("+"), alSym("base"), 524288}},
						[]any{
							alSym("end0"),
							alSym("i64"),
							[]any{
								alSym("+"),
								alSym("base"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), alSym("span"), []any{alSym("shr"), alSym("span"), 1}},
									alSym("sz"),
								},
							},
						},
						[]any{
							alSym("end1"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("u<"), alSym("end0"), alSym("re")}, alSym("end0"), alSym("re")},
						},
						[]any{
							alSym("end"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("u<"), []any{alSym("+"), alSym("start"), 67108864}, alSym("end1")},
								[]any{alSym("+"), alSym("start"), 67108864},
								alSym("end1"),
							},
						},
					},
					[]any{alSym("if"), []any{alSym("u>="), alSym("start"), alSym("end")}, []any{alSym("ret")}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("_pid"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_helper_spawn", 1, alSym("start"), alSym("end")},
							},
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
				alSym("let*"),
				[]any{
					[]any{
						alSym("start"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("tc-load"), alSym("nursery-start")}, 262144},
					},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{
						alSym("end"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("u<"), []any{alSym("+"), alSym("start"), 67108864}, alSym("ne")},
							[]any{alSym("+"), alSym("start"), 67108864},
							alSym("ne"),
						},
					},
					[]any{
						alSym("_pid"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1s_helper_spawn", 1, alSym("start"), alSym("end")},
					},
				},
				[]any{alSym("ret")},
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
				alSym("let*"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{
						alSym("used"),
						alSym("i64"),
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
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("call"), "rt_w1s_env_flag1", []any{alSym("data"), "rt_d_w1s_env_syncexit"}, 16},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("_pid"), alSym("i64"), []any{alSym("call"), "rt_w1s_helper_spawn", 2, 0, 0}}},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_cli_emit_result",
			[]any{
				[]any{alSym("res"), alSym("val")},
				[]any{alSym("raw_flag"), alSym("i64")},
				[]any{alSym("out_cstr"), alSym("i64")},
				[]any{alSym("outelf_cstr"), alSym("i64")},
				[]any{alSym("outelfhex_cstr"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("outelf_cstr"), 0},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("path"),
							alSym("val"),
							[]any{alSym("call"), "rt_w1s_str_from_cstr", alSym("outelf_cstr")},
						},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("res")}, 7}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 1},
						[]any{
							alSym("let"),
							[]any{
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
								alSym("let"),
								[]any{
									[]any{
										alSym("_w"),
										alSym("val"),
										[]any{
											alSym("call"),
											"rt_b_bytes_write_file",
											alSym("res"),
											alSym("path"),
											[]any{alSym("fix-word"), []any{alSym("shl"), 493, 3}},
										},
									},
								},
								[]any{alSym("call-void"), "rt_w1s_exit_detach"},
								[]any{alSym("ret")},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret")}},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("outelfhex_cstr"), 0},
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
				alSym("if"),
				[]any{alSym("!="), alSym("out_cstr"), 0},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("path"),
							alSym("val"),
							[]any{alSym("call"), "rt_w1s_str_from_cstr", alSym("out_cstr")},
						},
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
						[]any{
							alSym("_w"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_b_bytes_write_file",
								alSym("s"),
								alSym("path"),
								[]any{alSym("fix-word"), []any{alSym("shl"), 420, 3}},
							},
						},
					},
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

// Returns Wave 1 System streaming subprocess pipe builtins (proc-spawn/write/read-line/wait)
// backed by a 64-slot generation-pinned process table and the shared dynamic line reader.
func xaAirRtW1sProcRoutines() any {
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
		[]any{
			alSym("routine"),
			"rt_b_proc_spawn",
			[]any{[]any{alSym("argv"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("argv")}, 7}, 1},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2064}}},
					[]any{alSym("cur"), alSym("val"), alSym("argv")},
					[]any{alSym("argc"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("argc"), 256},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("elem"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									8,
								},
							},
						},
						[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("elem")},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("av_buf")},
							alSym("argc"),
							8,
							0,
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("elem")}, 2}, 16},
						},
						[]any{alSym("set!"), alSym("argc"), []any{alSym("+"), alSym("argc"), 1}},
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
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("storex"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("av_buf")},
					alSym("argc"),
					8,
					0,
					0,
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("slot_idx"), alSym("i64"), -1},
						[]any{alSym("handle_i"), alSym("i64"), 0},
						[]any{alSym("tab"), alSym("i64"), []any{alSym("sym-addr"), "rt_proc_tab"}},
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
						alSym("if"),
						[]any{alSym("<"), alSym("slot_idx"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_full"}},
							[]any{alSym("ret"), []any{nil}},
						},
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
							alSym("if"),
							[]any{alSym("u>="), alSym("gen"), 281474976710655},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_full"}},
								[]any{alSym("ret"), []any{nil}},
							},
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
						alSym("let*"),
						[]any{
							[]any{alSym("p_in"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{alSym("p_out"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{alSym("r1"), alSym("i64"), []any{alSym("sys"), alSym("pipe2"), alSym("p_in"), 524288}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("r1"), 0},
							[]any{
								alSym("progn"),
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
							alSym("let"),
							[]any{[]any{alSym("r2"), alSym("i64"), []any{alSym("sys"), alSym("pipe2"), alSym("p_out"), 524288}}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("r2"), 0},
								[]any{
									alSym("progn"),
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
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("in_rd"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_in")}, 0},
									},
								},
								[]any{
									alSym("in_wr"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_in")}, 4},
									},
								},
								[]any{
									alSym("out_rd"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_out")}, 0},
									},
								},
								[]any{
									alSym("out_wr"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p_out")}, 4},
									},
								},
								[]any{alSym("pid"), alSym("i64"), []any{alSym("sys"), alSym("clone"), 17, 0, 0, 0, 0}},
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
								alSym("if"),
								[]any{alSym("<"), alSym("pid"), 0},
								[]any{
									alSym("progn"),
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
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("pid"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("cmd0"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("av_buf")}, 0},
										},
										[]any{
											alSym("envp"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
												0,
											},
										},
										[]any{alSym("pbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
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
										alSym("let"),
										[]any{[]any{alSym("has_slash"), alSym("i64"), 0}, []any{alSym("clen"), alSym("i64"), 0}},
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
											alSym("if"),
											[]any{alSym("!="), alSym("has_slash"), 0},
											[]any{alSym("sys-void"), alSym("execve"), alSym("cmd0"), alSym("av_buf"), alSym("envp")},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("clen"), 0},
												[]any{
													alSym("progn"),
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
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 8, alSym("pid")},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 16, alSym("in_wr")},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 24, alSym("out_rd")},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, alSym("handle_i")},
							},
							[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("handle_i"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_proc_write",
			[]any{[]any{alSym("h"), alSym("val")}, []any{alSym("data"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}},
					[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("data")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("hi"), 64},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
							[]any{alSym("ret"), []any{nil}},
						},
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
							alSym("if"),
							[]any{alSym("=="), alSym("dw"), 7},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_proc_lock"},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("old_fd"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}}},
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
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
									[]any{alSym("call-void"), "rt_w1s_io_err"},
									[]any{alSym("ret"), []any{nil}},
								},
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
									alSym("let*"),
									[]any{
										[]any{alSym("so"), alSym("i64"), []any{alSym("-"), alSym("dw"), 2}},
										[]any{
											alSym("slen"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
										},
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_w1s_write_all_chk",
												alSym("dupfd"),
												[]any{alSym("+"), alSym("so"), 16},
												alSym("slen"),
											},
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
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("hi"), 64},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
							[]any{alSym("ret"), []any{nil}},
						},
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
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
									[]any{alSym("call-void"), "rt_w1s_io_err"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("shr"), alSym("fd"), 32}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_rl_toolarge"}},
									[]any{alSym("ret"), []any{nil}},
								},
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
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("hi"), 64},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
							[]any{alSym("ret"), []any{nil}},
						},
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
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, alSym("hi")},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1s_proc_handle"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("pid"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
								[]any{alSym("in_w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{alSym("out_raw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
								[]any{
									alSym("out_r"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("out_raw"), 0},
										-1,
										[]any{alSym("and"), alSym("out_raw"), 2147483647},
									},
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, -1},
							[]any{alSym("store"), alSym("i64"), alSym("sp"), 8, 0},
							[]any{alSym("store"), alSym("i64"), alSym("sp"), 16, -1},
							[]any{alSym("store"), alSym("i64"), alSym("sp"), 24, -1},
							[]any{alSym("call-void"), "rt_w1s_proc_unlock"},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("in_w"), 0},
								[]any{alSym("sys-void"), alSym("close"), alSym("in_w")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("wst"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
									[]any{alSym("wrc"), alSym("i64"), 0},
									[]any{alSym("reaped"), alSym("i64"), 0},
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
												alSym("if"),
												[]any{alSym("!="), alSym("wrc"), 0},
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
											[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("ts"),
												8,
												[]any{alSym("*"), alSym("poll_ms"), 1000000},
											},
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
													alSym("if"),
													[]any{alSym("=="), alSym("prc"), 0},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("poll_ms"), 50},
															[]any{
																alSym("progn"),
																[]any{alSym("set!"), alSym("poll_ms"), []any{alSym("+"), alSym("poll_ms"), alSym("poll_ms")}},
																[]any{
																	alSym("if"),
																	[]any{alSym(">"), alSym("poll_ms"), 50},
																	[]any{alSym("set!"), alSym("poll_ms"), 50},
																},
															},
														},
														[]any{alSym("continue")},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("rev"),
															alSym("i64"),
															[]any{
																alSym("and"),
																[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("pfd"), 6}},
																65535,
															},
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
									alSym("if"),
									[]any{alSym("=="), alSym("reaped"), 0},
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
									alSym("let*"),
									[]any{
										[]any{
											alSym("status"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{
													alSym("sext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("wst")}, 0},
												},
												65535,
											},
										},
										[]any{alSym("sig"), alSym("i64"), []any{alSym("and"), alSym("status"), 127}},
										[]any{
											alSym("code"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sig"), 0},
												[]any{alSym("and"), []any{alSym("shr"), alSym("status"), 8}, 255},
												[]any{alSym("+"), 128, alSym("sig")},
											},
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
	)
}

