// [Alien pure view (go) | 34 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Tail-recursively flattens reversed routine-group lists while preserving routine order.
func xaAirRtW2sConcatRev(revLists any, acc any) any {
	if (revLists == nil) {
		return acc
	} else {
		return xaAirRtW2sConcatRev(alTail(revLists), xaObjWasmBs(reverse(alHead(revLists)), acc))
	}
}

// Concatenates a list of routine-form lists in order; each shard-local part aggregator uses it to splice
// per-part `def-` helpers back into one bundle `equal` to the original single quoted list.
func xaAirRtW2sConcat(parts any) any {
	return xaAirRtW2sConcatRev(reverse(parts), nil)
}

// Public export returning Wave 2 Sandbox static (data ...) forms: fuel/mem/stack/capability traps,
// isolated-sandbox diagnostics, worker exec flags, and ok/err result tags.
func xaAirRtW2sData() any {
	return []any{
		[]any{
			alSym("data"),
			"rt_vdso_clock_clo",
			"raw",
			[]any{
				32,
				32,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				2,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
			},
		},
		[]any{alSym("data"), "rt_d_vdso_clock_x64", "raw", "__vdso_clock_gettime"},
		[]any{alSym("data"), "rt_d_vdso_clock_a64", "raw", "__kernel_clock_gettime"},
		[]any{alSym("data"), "rt_d_w2s_ok", "string", "ok"},
		[]any{alSym("data"), "rt_d_w2s_err", "string", "err"},
		[]any{alSym("data"), "rt_d_w2s_jit_comp", "string", "xa-jit-compile"},
		[]any{alSym("data"), "rt_d_w2s_jit_dem", "string", "xa-jit-compile-demand"},
		[]any{alSym("data"), "rt_d_w2s_jit_sb", "string", "xa-jit-compile-sandbox"},
		[]any{alSym("data"), "rt_d_w2s_msg_sb_fuel", "string", "Sandbox fuel limit exceeded"},
		[]any{alSym("data"), "rt_d_w2s_msg_sb_mem", "string", "Sandbox memory limit exceeded"},
		[]any{alSym("data"), "rt_d_w2s_msg_sb_stack", "string", "Sandbox stack limit exceeded"},
		[]any{alSym("data"), "rt_d_w2s_msg_sb_cap", "string", "Capability violation"},
		[]any{alSym("data"), "rt_d_w2s_msg_sb_lim", "string", "Sandbox invalid limits"},
		[]any{alSym("data"), "rt_d_w2s_msg_sb_arity", "string", "xa-jit-sandbox expects 6 arguments"},
		[]any{alSym("data"), "rt_d_w2s_msg_sb_err", "string", "Sandbox runtime error"},
		[]any{
			alSym("data"),
			"rt_d_w2s_msg_sb_jitcall",
			"string",
			"xa-jit-call is not allowed inside a sandbox",
		},
		[]any{
			alSym("data"),
			"rt_d_w2s_msg_sb_nested",
			"string",
			"xa-jit-sandbox cannot be nested inside a sandbox or xa-try",
		},
		[]any{
			alSym("data"),
			"rt_d_w2s_msg_sb_try",
			"string",
			"xa-try is not available inside a sandbox",
		},
		[]any{alSym("data"), "rt_d_w2s_msg_jit_oom", "string", "JIT compilation or mmap failed"},
		[]any{alSym("data"), "rt_d_w2s_msg_notfound", "string", "Function not found"},
		[]any{
			alSym("data"),
			"rt_d_w2s_msg_nojit",
			"string",
			"JIT compiler is not available in this binary (JIT needs the embedded compiler)",
		},
		[]any{alSym("data"), "rt_d_w2s_msg_clo_jit", "string", "JIT function cannot return closure"},
		[]any{alSym("data"), "rt_d_w2s_msg_depth", "string", "Maximum recursion depth exceeded\n"},
		[]any{alSym("data"), "rt_d_w2s_iso_self_exe", "string", "/proc/self/exe"},
		[]any{alSym("data"), "rt_d_w2s_iso_worker_flag", "string", "--sandbox-worker"},
		[]any{alSym("data"), "rt_d_w2s_iso_notc_flag", "string", "--no-typecheck"},
		[]any{alSym("data"), "rt_d_w2s_iso_strict_flag", "string", "--strict-types"},
		[]any{alSym("data"), "rt_d_w2s_iso_dashdash", "string", "--"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_call", "string", "--call"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_args", "string", "--args"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_arg", "string", "--arg"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_intarg", "string", "--int-arg"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_farg", "string", "--file-arg"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_farg2", "string", "--file-arg2"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_larg", "string", "--aln-file-arg"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_lman", "string", "--aln-manifest"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_out", "string", "--out"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_oelf", "string", "--out-elf"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_ohex", "string", "--out-elf-hex"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_jit", "string", "--jit-aln"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_gcsz", "string", "--gc-size"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_gcth", "string", "--gc-thresh"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_bench", "string", "--bench"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_rinit", "string", "--repl-init"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_rstep", "string", "--repl-step"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_rrep", "string", "--repl-reply"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_tsep", "string", "--turn-sep"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_sfile", "string", "--script-file"},
		[]any{alSym("data"), "rt_d_w2s_iso_f_s", "string", "-s"},
		[]any{alSym("data"), "rt_d_w2s_iso_none", "string", "none"},
		[]any{
			alSym("data"),
			"rt_d_w2s_iso_arity",
			"string",
			"xa-jit-sandbox-isolated expects 6 or 7 arguments",
		},
		[]any{alSym("data"), "rt_d_w2s_iso_fn", "string", "Isolated sandbox invalid fn-name"},
		[]any{alSym("data"), "rt_d_w2s_iso_args", "string", "Isolated sandbox invalid args"},
		[]any{alSym("data"), "rt_d_w2s_iso_caps", "string", "Isolated sandbox requires caps=none"},
		[]any{alSym("data"), "rt_d_w2s_iso_limits", "string", "Isolated sandbox invalid limits"},
		[]any{alSym("data"), "rt_d_w2s_iso_enc", "string", "Isolated sandbox request encode failed"},
		[]any{alSym("data"), "rt_d_w2s_iso_pipe", "string", "Isolated sandbox pipe failed"},
		[]any{alSym("data"), "rt_d_w2s_iso_fork", "string", "Isolated sandbox fork failed"},
		[]any{alSym("data"), "rt_d_w2s_iso_timeout", "string", "Isolated sandbox timeout"},
		[]any{alSym("data"), "rt_d_w2s_iso_seccomp", "string", "Isolated sandbox seccomp violation"},
		[]any{alSym("data"), "rt_d_w2s_iso_xcpu", "string", "Isolated sandbox CPU limit exceeded"},
		[]any{alSym("data"), "rt_d_w2s_iso_segv", "string", "Isolated sandbox memory/stack fault"},
		[]any{alSym("data"), "rt_d_w2s_iso_term", "string", "Isolated sandbox terminated"},
		[]any{alSym("data"), "rt_d_w2s_iso_inv_rep", "string", "Isolated sandbox invalid reply"},
		[]any{alSym("data"), "rt_d_w2s_iso_mal_rep", "string", "Isolated sandbox malformed reply"},
		[]any{alSym("data"), "rt_d_w2s_iso_rep_big", "string", "Isolated sandbox reply too large"},
		[]any{alSym("data"), "rt_d_w2s_iso_forms", "string", "Isolated sandbox invalid forms"},
		[]any{
			alSym("data"),
			"rt_d_w2s_jit_cache",
			"bytes",
			[]any{
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
			},
		},
	}
}

// Compact Wave 2 isolate codec routines (part 1).
// local
func xaAirRtW2sIcG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_iso_enc_u8",
			[]any{[]any{alSym("$x7"), alSym("cur_ptr"), alSym("b")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
					},
				},
				[]any{alSym("if"), []any{alSym("u>="), alSym("p"), alSym("e")}, []any{alSym("ret"), -1}},
				[]any{alSym("$x4"), []any{alSym("i64->ptr"), alSym("p")}, 0, alSym("b")},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("p"), 1}},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_enc_u32",
			[]any{[]any{alSym("$x7"), alSym("cur_ptr"), alSym("v")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), []any{alSym("+"), alSym("p"), 4}, alSym("e")},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), alSym("p")},
					0,
					[]any{alSym("trunc"), alSym("i32"), alSym("v")},
				},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("p"), 4}},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_enc_i64",
			[]any{[]any{alSym("$x7"), alSym("cur_ptr"), alSym("v")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), []any{alSym("+"), alSym("p"), 8}, alSym("e")},
					[]any{alSym("ret"), -1},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, alSym("v")},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("p"), 8}},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_enc_bytes",
			[]any{[]any{alSym("$x7"), alSym("cur_ptr"), alSym("src"), alSym("n")}},
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("ret"), -1}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("n"), []any{alSym("-"), alSym("e"), alSym("p")}},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{alSym("i64->ptr"), alSym("src")},
						alSym("n"),
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("p"), alSym("n")}},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_count_hnode",
			[]any{[]any{alSym("hn"), alSym("val")}, []any{alSym("d"), alSym("i64")}},
			alSym("i64"),
			[]any{alSym("if"), []any{alSym(">"), alSym("d"), 64}, []any{alSym("ret"), -1}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("op"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
					},
					[]any{
						alSym("$x2"),
						alSym("totb"),
						[]any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}, 8},
						alSym("nslots"),
						[]any{alSym("shr"), []any{alSym("-"), alSym("totb"), 16}, 3},
						alSym("cnt"),
						0,
						alSym("i"),
						0,
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("nslots")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), alSym("op"), alSym("i"), 8, 16},
							},
							[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
							[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 5},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("sub"),
										[]any{alSym("call"), "rt_w2s_iso_count_hnode", alSym("el"), []any{alSym("+"), alSym("d"), 1}},
									},
									[]any{alSym("if"), []any{alSym("<"), alSym("sub"), 0}, []any{alSym("ret"), -1}},
									[]any{alSym("$x23"), alSym("cnt"), alSym("sub")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("cnt")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_enc_hnode",
			[]any{
				[]any{alSym("cur_ptr"), alSym("i64")},
				[]any{alSym("hn"), alSym("val")},
				[]any{alSym("d"), alSym("i64")},
			},
			alSym("i64"),
			[]any{alSym("if"), []any{alSym(">"), alSym("d"), 64}, []any{alSym("ret"), -1}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("op"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
					},
					[]any{
						alSym("$x2"),
						alSym("totb"),
						[]any{alSym("shr"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}, 8},
						alSym("nslots"),
						[]any{alSym("shr"), []any{alSym("-"), alSym("totb"), 16}, 3},
						alSym("i"),
						0,
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("nslots")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), alSym("op"), alSym("i"), 8, 16},
							},
							[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}}},
									[]any{alSym("k"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("pp"), 8}},
									[]any{alSym("v"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("pp"), 16}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("<"),
										[]any{
											alSym("call"),
											"rt_w2s_iso_enc_val",
											alSym("cur_ptr"),
											alSym("k"),
											[]any{alSym("+"), alSym("d"), 1},
										},
										0,
									},
									[]any{alSym("ret"), -1},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("<"),
										[]any{
											alSym("call"),
											"rt_w2s_iso_enc_val",
											alSym("cur_ptr"),
											alSym("v"),
											[]any{alSym("+"), alSym("d"), 1},
										},
										0,
									},
									[]any{alSym("ret"), -1},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 5},
								[]any{
									alSym("if"),
									[]any{
										alSym("<"),
										[]any{
											alSym("call"),
											"rt_w2s_iso_enc_hnode",
											alSym("cur_ptr"),
											alSym("el"),
											[]any{alSym("+"), alSym("d"), 1},
										},
										0,
									},
									[]any{alSym("ret"), -1},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
	}
}

// Compact Wave 2 isolate codec routines (part 2).
// local
func xaAirRtW2sIcG2() any {
	return []any{[]any{alSym("routine"), "rt_w2s_iso_enc_val", []any{
		[]any{alSym("cur_ptr"), alSym("i64")},
		[]any{alSym("v"), alSym("val")},
		[]any{alSym("d"), alSym("i64")},
	}, alSym("i64"), []any{alSym("if"), []any{alSym(">"), alSym("d"), 256}, []any{alSym("ret"), -1}}, []any{alSym("$x8"), []any{
		alSym("w"),
		[]any{alSym("val->i64"), alSym("v")},
		alSym("tg"),
		[]any{alSym("and"), alSym("w"), 7},
	}, []any{
		alSym("$x16"),
		[]any{alSym("=="), alSym("w"), 7},
		"rt_w2s_iso_enc_u8",
		alSym("cur_ptr"),
		0,
	}, []any{
		alSym("$x11"),
		[]any{alSym("=="), alSym("tg"), 0},
		[]any{
			alSym("if"),
			[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 1}, 0},
			[]any{alSym("ret"), -1},
		},
		[]any{
			alSym("tailcall"),
			"rt_w2s_iso_enc_i64",
			alSym("cur_ptr"),
			[]any{alSym("sar"), alSym("w"), 3},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("tg"), 2},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("so"),
				[]any{alSym("-"), alSym("w"), 2},
				alSym("slen"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("slen"), 0},
					[]any{alSym("u>"), alSym("slen"), 4194304},
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 3}, 0},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("<"),
					[]any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("slen")},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("tailcall"),
				"rt_w2s_iso_enc_bytes",
				alSym("cur_ptr"),
				[]any{alSym("+"), alSym("so"), 16},
				alSym("slen"),
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("tg"), 3},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("sv"),
					alSym("val"),
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 3}},
						8,
					},
				},
				[]any{
					alSym("$x2"),
					alSym("so"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("sv")}, 2},
					alSym("slen"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("slen"), 0}, []any{alSym("u>"), alSym("slen"), 4096}},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 4}, 0},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("<"),
					[]any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("slen")},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("tailcall"),
				"rt_w2s_iso_enc_bytes",
				alSym("cur_ptr"),
				[]any{alSym("+"), alSym("so"), 16},
				alSym("slen"),
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("tg"), 6},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("bo"),
				[]any{alSym("-"), alSym("w"), 6},
				alSym("sign"),
				[]any{alSym("$x6"), alSym("bo"), 8},
				alSym("nl"),
				[]any{alSym("$x6"), alSym("bo"), 16},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<="), alSym("nl"), 0}, []any{alSym("u>"), alSym("nl"), 65536}},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 2}, 0},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("<"),
					[]any{alSym("call"), "rt_w2s_iso_enc_i64", alSym("cur_ptr"), alSym("sign")},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("nl")}, 0},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("tailcall"),
				"rt_w2s_iso_enc_bytes",
				alSym("cur_ptr"),
				[]any{alSym("+"), alSym("bo"), 24},
				[]any{alSym("shl"), alSym("nl"), 2},
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("tg"), 1},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("cur"), alSym("val"), alSym("v")}, []any{alSym("n_el"), alSym("i64"), 0}},
			[]any{
				alSym("while"),
				[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
				[]any{alSym("$x23"), alSym("n_el"), 1},
				[]any{alSym("if"), []any{alSym(">"), alSym("n_el"), 65536}, []any{alSym("ret"), -1}},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 5}, 0},
					[]any{alSym("ret"), -1},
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
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("<"),
							[]any{
								alSym("call"),
								"rt_w2s_iso_enc_val",
								alSym("cur_ptr"),
								alSym("hd"),
								[]any{alSym("+"), alSym("d"), 1},
							},
							0,
						},
						[]any{alSym("ret"), -1},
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
				alSym("tailcall"),
				"rt_w2s_iso_enc_val",
				alSym("cur_ptr"),
				alSym("cur"),
				[]any{alSym("+"), alSym("d"), 1},
			},
		},
	}, []any{alSym("if"), []any{alSym("=="), alSym("tg"), 5}, []any{
		alSym("$x8"),
		[]any{
			alSym("obj"),
			[]any{alSym("-"), alSym("w"), 5},
			alSym("hdr"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
			alSym("sub"),
			[]any{alSym("and"), alSym("hdr"), 248},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("=="), alSym("sub"), 216},
			[]any{
				alSym("if"),
				[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 11}, 0},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("tailcall"),
				"rt_w2s_iso_enc_i64",
				alSym("cur_ptr"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("totb"),
						[]any{alSym("shr"), alSym("hdr"), 8},
						alSym("nf"),
						[]any{alSym("shr"), []any{alSym("-"), alSym("totb"), 16}, 3},
						alSym("tcode"),
						[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 120}, 13, 14},
					},
					[]any{
						alSym("tval"),
						alSym("val"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("nf"), 0}, []any{alSym("u>"), alSym("nf"), 65536}},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), alSym("tcode")},
						0,
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("nf")}, 0},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{
							alSym("call"),
							"rt_w2s_iso_enc_val",
							alSym("cur_ptr"),
							alSym("tval"),
							[]any{alSym("+"), alSym("d"), 1},
						},
						0,
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("tailcall"),
					"rt_w2s_iso_enc_bytes",
					alSym("cur_ptr"),
					[]any{alSym("+"), alSym("obj"), 16},
					[]any{alSym("shl"), alSym("nf"), 3},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("sub"), 104},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("n"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					alSym("i"),
					0,
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 65536}},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 6}, 0},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("n")}, 0},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, alSym("i"), 8, 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{
									alSym("call"),
									"rt_w2s_iso_enc_val",
									alSym("cur_ptr"),
									alSym("el"),
									[]any{alSym("+"), alSym("d"), 1},
								},
								0,
							},
							[]any{alSym("ret"), -1},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("sub"), 168},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("root"),
						alSym("val"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 7}, 0},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("=="), []any{alSym("val->i64"), alSym("root")}, 7},
					"rt_w2s_iso_enc_u32",
					alSym("cur_ptr"),
					0,
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("cnt"), []any{alSym("call"), "rt_w2s_iso_count_hnode", alSym("root"), 0}},
					[]any{alSym("if"), []any{alSym("<"), alSym("cnt"), 0}, []any{alSym("ret"), -1}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("cnt")}, 0},
						[]any{alSym("ret"), -1},
					},
					[]any{alSym("tailcall"), "rt_w2s_iso_enc_hnode", alSym("cur_ptr"), alSym("root"), 0},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 136}, []any{alSym("=="), alSym("sub"), 56}},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("n"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					alSym("tcode"),
					[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 136}, 12, 21},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 524288}},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), alSym("tcode")},
						0,
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("n")}, 0},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("tailcall"),
					"rt_w2s_iso_enc_bytes",
					alSym("cur_ptr"),
					[]any{alSym("+"), alSym("obj"), 16},
					[]any{alSym("shl"), alSym("n"), 3},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 88}, []any{alSym("=="), alSym("sub"), 184}},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("n"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					alSym("tcode"),
					[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 88}, 16, 17},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 1048576}},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), alSym("tcode")},
						0,
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("n")}, 0},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("tailcall"),
					"rt_w2s_iso_enc_bytes",
					alSym("cur_ptr"),
					[]any{alSym("+"), alSym("obj"), 16},
					[]any{alSym("shl"), alSym("n"), 2},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("sub"), 248},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 4194304}},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 18}, 0},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("n")}, 0},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("tailcall"),
					"rt_w2s_iso_enc_bytes",
					alSym("cur_ptr"),
					[]any{alSym("+"), alSym("obj"), 16},
					alSym("n"),
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("sub"), 64},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("bk"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("bk"), 7}, []any{alSym("ret"), -1}},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("off"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
						alSym("slen"),
						[]any{alSym("$x6"), alSym("obj"), 24},
						alSym("bko"),
						[]any{alSym("-"), alSym("bk"), 2},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("slen"), 0},
							[]any{alSym("u>"), alSym("slen"), 4194304},
						},
						[]any{alSym("ret"), -1},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 22}, 0},
						[]any{alSym("ret"), -1},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("<"),
							[]any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("slen")},
							0,
						},
						[]any{alSym("ret"), -1},
					},
					[]any{
						alSym("tailcall"),
						"rt_w2s_iso_enc_bytes",
						alSym("cur_ptr"),
						[]any{alSym("+"), alSym("bko"), 16, alSym("off")},
						alSym("slen"),
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("sub"), 200},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("bk"),
						alSym("val"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					},
					[]any{
						alSym("$x2"),
						alSym("off"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
						alSym("slen"),
						[]any{alSym("$x6"), alSym("obj"), 24},
						alSym("bko"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("bk")}, 2},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("slen"), 0},
						[]any{alSym("u>"), alSym("slen"), 4194304},
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_enc_u8", alSym("cur_ptr"), 3}, 0},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{alSym("call"), "rt_w2s_iso_enc_u32", alSym("cur_ptr"), alSym("slen")},
						0,
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("tailcall"),
					"rt_w2s_iso_enc_bytes",
					alSym("cur_ptr"),
					[]any{alSym("+"), alSym("bko"), 16, alSym("off")},
					alSym("slen"),
				},
			},
		},
	}}, []any{alSym("ret"), -1}}}, []any{
		alSym("routine"),
		"rt_w2s_iso_encode_into",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("buf"), alSym("max_len")}},
		alSym("i64"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("cp"), alSym("ptr"), []any{alSym("alloca"), 16}}},
			[]any{
				alSym("$x3"),
				alSym("cp"),
				0,
				alSym("buf"),
				8,
				[]any{alSym("+"), alSym("buf"), alSym("max_len")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("<"),
					[]any{alSym("call"), "rt_w2s_iso_enc_val", []any{alSym("ptr->i64"), alSym("cp")}, alSym("v"), 0},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("ret"),
				[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("cp"), 0}, alSym("buf")},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2s_iso_dec_u8",
		[]any{[]any{alSym("cur_ptr"), alSym("i64")}},
		alSym("i64"),
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
				[]any{
					alSym("$x2"),
					alSym("p"),
					[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
					alSym("e"),
					[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
				},
			},
			[]any{
				alSym("$x11"),
				[]any{alSym("u>="), alSym("p"), alSym("e")},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("b"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("p"), 1}},
				[]any{alSym("ret"), alSym("b")},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2s_iso_dec_u32",
		[]any{[]any{alSym("cur_ptr"), alSym("i64")}},
		alSym("i64"),
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
				[]any{
					alSym("$x2"),
					alSym("p"),
					[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
					alSym("e"),
					[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
				},
			},
			[]any{
				alSym("$x11"),
				[]any{alSym("u>"), []any{alSym("+"), alSym("p"), 4}, alSym("e")},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("v"),
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 0},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("p"), 4}},
				[]any{alSym("ret"), alSym("v")},
			},
		},
	}}
}

// Compact Wave 2 isolate codec routines (part 3).
// local
func xaAirRtW2sIcG3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_iso_dec_i64",
			[]any{[]any{alSym("cur_ptr"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("u>"), []any{alSym("+"), alSym("p"), 8}, alSym("e")},
					[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("v"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0}},
					[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("p"), 8}},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
	}
}

// Compact Wave 2 isolate codec routines (part 4).
// local
func xaAirRtW2sIcG4() any {
	return []any{[]any{alSym("routine"), "rt_w2s_iso_dec_val", []any{[]any{alSym("$x7"), alSym("cur_ptr"), alSym("d")}}, alSym("->"), []any{alSym("val")}, []any{alSym("let"), []any{[]any{alSym("cp0"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}}}, []any{
		alSym("$x13"),
		[]any{alSym("load"), alSym("i64"), alSym("cp0"), 16},
		[]any{alSym("ret"), []any{nil}},
	}, []any{
		alSym("$x11"),
		[]any{alSym(">"), alSym("d"), 256},
		[]any{alSym("store"), alSym("i64"), alSym("cp0"), 16, 0},
		[]any{alSym("ret"), []any{nil}},
	}, []any{
		alSym("$x9"),
		[]any{alSym("tag"), []any{alSym("call"), "rt_w2s_iso_dec_u8", alSym("cur_ptr")}},
		[]any{alSym("$x13"), []any{alSym("$x6"), alSym("cur_ptr"), 16}, []any{alSym("ret"), []any{nil}}},
		[]any{alSym("if"), []any{alSym("=="), alSym("tag"), 0}, []any{alSym("ret"), []any{nil}}},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("tag"), 1},
			[]any{
				alSym("$x9"),
				[]any{alSym("x"), []any{alSym("call"), "rt_w2s_iso_dec_i64", alSym("cur_ptr")}},
				[]any{alSym("$x13"), []any{alSym("$x6"), alSym("cur_ptr"), 16}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), []any{alSym("sar"), []any{alSym("shl"), alSym("x"), 3}, 3}, alSym("x")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_ptr")}, 16, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("shl"), alSym("x"), 3}}},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("tag"), 11},
			[]any{
				alSym("$x9"),
				[]any{alSym("bits"), []any{alSym("call"), "rt_w2s_iso_dec_i64", alSym("cur_ptr")}},
				[]any{alSym("$x13"), []any{alSym("$x6"), alSym("cur_ptr"), 16}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					},
					[]any{alSym("$x3"), alSym("pp"), 0, 4312, 8, alSym("bits")},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("or"), []any{alSym("=="), alSym("tag"), 13}, []any{alSym("=="), alSym("tag"), 14}},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("nf"),
					[]any{alSym("call"), "rt_w2s_iso_dec_u32", alSym("cur_ptr")},
					alSym("sub"),
					[]any{alSym("if"), []any{alSym("=="), alSym("tag"), 13}, 120, 152},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("$x6"), alSym("cur_ptr"), 16}, 0},
						[]any{alSym("u>"), alSym("nf"), 65536},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_ptr")}, 16, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("tval"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2s_iso_dec_val", alSym("cur_ptr"), []any{alSym("+"), alSym("d"), 1}},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("$x6"), alSym("cur_ptr"), 16}, 0},
							[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("tval")}, 7}, 3},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_ptr")}, 16, 0},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
							[]any{
								alSym("$x2"),
								alSym("p"),
								[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
								alSym("e"),
								[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
								alSym("dbytes"),
								[]any{alSym("shl"), alSym("nf"), 3},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("dbytes"), []any{alSym("-"), alSym("e"), alSym("p")}},
								[]any{alSym("u>"), alSym("dbytes"), 4194304},
							},
							[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("cp"),
							0,
							[]any{alSym("+"), alSym("p"), alSym("dbytes")},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("totb"),
								[]any{alSym("+"), 16, alSym("dbytes")},
								alSym("vp"),
								[]any{alSym("call"), "rt_alloc", alSym("totb")},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("vp")},
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("sub")},
							},
							[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("vp")}, 8, alSym("tval")},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("dbytes"), 0},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("vp"), 16}},
									[]any{alSym("i64->ptr"), alSym("p")},
									alSym("dbytes"),
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("vp"), 5}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("tag"), 22},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("slen"), alSym("i64"), []any{alSym("call"), "rt_w2s_iso_dec_u32", alSym("cur_ptr")}},
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 16}, 0},
						[]any{alSym("u>"), alSym("slen"), []any{alSym("-"), alSym("e"), alSym("p")}},
						[]any{alSym("u>"), alSym("slen"), 4194304},
					},
					[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("cp"),
					0,
					[]any{alSym("+"), alSym("p"), alSym("slen")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sv"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2s_str_from_buf", alSym("p"), alSym("slen")},
						},
					},
					[]any{alSym("ret"), []any{alSym("call"), "rt_ext_bytes_from_str", alSym("sv")}},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("tag"), 3},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("slen"), alSym("i64"), []any{alSym("call"), "rt_w2s_iso_dec_u32", alSym("cur_ptr")}},
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 16}, 0},
						[]any{alSym("u>"), alSym("slen"), []any{alSym("-"), alSym("e"), alSym("p")}},
						[]any{alSym("u>"), alSym("slen"), 4194304},
					},
					[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("cp"),
					0,
					[]any{alSym("+"), alSym("p"), alSym("slen")},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_w2s_str_from_buf", alSym("p"), alSym("slen")}},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("tag"), 4},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("slen"), alSym("i64"), []any{alSym("call"), "rt_w2s_iso_dec_u32", alSym("cur_ptr")}},
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 16}, 0},
						[]any{alSym("u>"), alSym("slen"), []any{alSym("-"), alSym("e"), alSym("p")}},
						[]any{alSym("u>"), alSym("slen"), 4096},
					},
					[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("k"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("slen")},
						[]any{
							alSym("$x13"),
							[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("p")}, alSym("k")},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("cp"),
					0,
					[]any{alSym("+"), alSym("p"), alSym("slen")},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_intern_buf", alSym("p"), alSym("slen")}},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("tag"), 2},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("sign"),
						[]any{alSym("call"), "rt_w2s_iso_dec_i64", alSym("cur_ptr")},
						alSym("nl"),
						[]any{alSym("call"), "rt_w2s_iso_dec_u32", alSym("cur_ptr")},
					},
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
						alSym("nbytes"),
						[]any{alSym("shl"), alSym("nl"), 2},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 16}, 0},
						[]any{alSym("and"), []any{alSym("!="), alSym("sign"), 1}, []any{alSym("!="), alSym("sign"), -1}},
						[]any{alSym("<="), alSym("nl"), 0},
						[]any{alSym("u>"), alSym("nl"), 65536},
						[]any{alSym("u>"), alSym("nbytes"), []any{alSym("-"), alSym("e"), alSym("p")}},
					},
					[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x13"),
					[]any{
						alSym("$x29"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{alSym("*"), []any{alSym("-"), alSym("nl"), 1}, 4},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("cp"),
					0,
					[]any{alSym("+"), alSym("p"), alSym("nbytes")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("totb"),
							[]any{alSym("and"), []any{alSym("+"), 24, alSym("nbytes"), 7}, -8},
							alSym("bp"),
							[]any{alSym("call"), "rt_alloc", alSym("totb")},
						},
						[]any{alSym("bpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("bp")}},
					},
					[]any{
						alSym("$x3"),
						alSym("bpp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 48},
						8,
						alSym("sign"),
						16,
						alSym("nl"),
						[]any{alSym("-"), alSym("totb"), 8},
						0,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 24}},
						[]any{alSym("i64->ptr"), alSym("p")},
						alSym("nbytes"),
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("call"),
							"rt_big_norm",
							[]any{alSym("i64->val"), []any{alSym("or"), alSym("bp"), 6}},
						},
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("tag"), 5},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("rev"), alSym("val"), []any{nil}}, []any{alSym("cnt"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
					[]any{
						alSym("$x11"),
						[]any{alSym(">"), alSym("cnt"), 65536},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_ptr")}, 16, 0},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("val"),
								[]any{alSym("call"), "rt_w2s_iso_dec_val", alSym("cur_ptr"), []any{alSym("+"), alSym("d"), 1}},
							},
						},
						[]any{alSym("$x13"), []any{alSym("$x6"), alSym("cur_ptr"), 16}, []any{alSym("ret"), []any{nil}}},
						[]any{alSym("set!"), alSym("rev"), []any{alSym("call"), "rt_b_cons", alSym("hd"), alSym("rev")}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
							[]any{
								alSym("$x2"),
								alSym("p"),
								[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
								alSym("e"),
								[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("u>="), alSym("p"), alSym("e")},
							[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
								},
								5,
							},
							[]any{alSym("break")},
						},
						[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("p"), 1}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("acc"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2s_iso_dec_val", alSym("cur_ptr"), []any{alSym("+"), alSym("d"), 1}},
						},
					},
					[]any{alSym("$x13"), []any{alSym("$x6"), alSym("cur_ptr"), 16}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("rev")}, 7}, 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("hd"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rev")}, 1}},
										8,
									},
								},
								[]any{
									alSym("tl"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rev")}, 1}},
										16,
									},
								},
							},
							[]any{
								alSym("$x10"),
								alSym("rev"),
								alSym("tl"),
								alSym("acc"),
								[]any{alSym("call"), "rt_b_cons", alSym("hd"), alSym("acc")},
							},
						},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("tag"), 6},
			[]any{
				alSym("$x9"),
				[]any{alSym("n"), []any{alSym("call"), "rt_w2s_iso_dec_u32", alSym("cur_ptr")}},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("$x6"), alSym("cur_ptr"), 16}, 0},
						[]any{alSym("u>"), alSym("n"), 65536},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_ptr")}, 16, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rev"), alSym("val"), []any{nil}}, []any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{alSym("call"), "rt_w2s_iso_dec_val", alSym("cur_ptr"), []any{alSym("+"), alSym("d"), 1}},
								},
							},
							[]any{alSym("$x13"), []any{alSym("$x6"), alSym("cur_ptr"), 16}, []any{alSym("ret"), []any{nil}}},
							[]any{alSym("set!"), alSym("rev"), []any{alSym("call"), "rt_b_cons", alSym("el"), alSym("rev")}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("totb"),
								[]any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}},
								alSym("vp"),
								[]any{alSym("call"), "rt_alloc", alSym("totb")},
							},
							[]any{alSym("vpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("vp")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("-"), alSym("n"), 1}},
						},
						[]any{
							alSym("$x3"),
							alSym("vpp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
							8,
							alSym("n"),
						},
						[]any{
							alSym("while"),
							[]any{alSym(">="), alSym("k"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hd"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rev")}, 1}},
											8,
										},
									},
									[]any{
										alSym("tl"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rev")}, 1}},
											16,
										},
									},
								},
								[]any{alSym("set!"), alSym("rev"), alSym("tl")},
								[]any{alSym("storex"), alSym("val"), alSym("vpp"), alSym("k"), 8, 16, alSym("hd")},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("vp"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("tag"), 7},
			[]any{
				alSym("$x9"),
				[]any{alSym("cnt"), []any{alSym("call"), "rt_w2s_iso_dec_u32", alSym("cur_ptr")}},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("$x6"), alSym("cur_ptr"), 16}, 0},
						[]any{alSym("u>"), alSym("cnt"), 65536},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_ptr")}, 16, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("m"), alSym("val"), []any{alSym("call-rt"), "rt_b_make_map"}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("k"),
									alSym("val"),
									[]any{alSym("call"), "rt_w2s_iso_dec_val", alSym("cur_ptr"), []any{alSym("+"), alSym("d"), 1}},
								},
								[]any{
									alSym("v"),
									alSym("val"),
									[]any{alSym("call"), "rt_w2s_iso_dec_val", alSym("cur_ptr"), []any{alSym("+"), alSym("d"), 1}},
								},
							},
							[]any{alSym("$x13"), []any{alSym("$x6"), alSym("cur_ptr"), 16}, []any{alSym("ret"), []any{nil}}},
							[]any{
								alSym("set!"),
								alSym("m"),
								[]any{alSym("call-rt"), "rt_b_map_put", alSym("m"), alSym("k"), alSym("v")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("m")},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("=="), alSym("tag"), 12},
				[]any{alSym("=="), alSym("tag"), 21},
				[]any{alSym("=="), alSym("tag"), 16},
				[]any{alSym("=="), alSym("tag"), 17},
				[]any{alSym("=="), alSym("tag"), 18},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("n"),
						[]any{alSym("call"), "rt_w2s_iso_dec_u32", alSym("cur_ptr")},
						alSym("shift"),
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("tag"), 12}, []any{alSym("=="), alSym("tag"), 21}},
							3,
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("tag"), 16}, []any{alSym("=="), alSym("tag"), 17}},
								2,
								0,
							},
						},
						alSym("sub"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tag"), 12},
							136,
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("tag"), 21},
								56,
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tag"), 16},
									88,
									[]any{alSym("if"), []any{alSym("=="), alSym("tag"), 17}, 184, 248},
								},
							},
						},
						alSym("nbytes"),
						[]any{alSym("shl"), alSym("n"), alSym("shift")},
					},
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur_ptr")}},
					[]any{
						alSym("$x2"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 16}, 0},
						[]any{alSym("u>"), alSym("nbytes"), []any{alSym("-"), alSym("e"), alSym("p")}},
						[]any{alSym("u>"), alSym("nbytes"), 4194304},
					},
					[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("cp"),
					0,
					[]any{alSym("+"), alSym("p"), alSym("nbytes")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("totb"),
							[]any{alSym("and"), []any{alSym("+"), 16, alSym("nbytes"), 7}, -8},
							alSym("vp"),
							[]any{alSym("call"), "rt_alloc", alSym("totb")},
						},
						[]any{alSym("vpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("vp")}},
					},
					[]any{
						alSym("$x3"),
						alSym("vpp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("sub")},
						8,
						alSym("n"),
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("totb"), 16},
						[]any{alSym("store"), alSym("i64"), alSym("vpp"), []any{alSym("-"), alSym("totb"), 8}, 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nbytes"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("vp"), 16}},
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("nbytes"),
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("vp"), 5}}},
				},
			},
		},
		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_ptr")}, 16, 0},
		[]any{alSym("ret"), []any{nil}},
	}}}}
}

// Compact Wave 2 isolate codec routines (part 5).
// local
func xaAirRtW2sIcG5() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_iso_decode_from",
			[]any{[]any{alSym("$x7"), alSym("buf"), alSym("nbytes"), alSym("ok_out")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("alloca"), 24}},
					[]any{alSym("cp_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("cp")}},
				},
				[]any{
					alSym("$x3"),
					alSym("cp"),
					0,
					alSym("buf"),
					8,
					[]any{alSym("+"), alSym("buf"), alSym("nbytes")},
					16,
					1,
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("v"), alSym("val"), []any{alSym("call"), "rt_w2s_iso_dec_val", alSym("cp_i"), 0}},
						[]any{
							alSym("$x2"),
							alSym("ok"),
							[]any{alSym("$x6"), alSym("cp_i"), 16},
							alSym("endp"),
							[]any{alSym("$x6"), alSym("cp_i"), 0},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("ok"), 0},
							[]any{alSym("!="), alSym("endp"), []any{alSym("+"), alSym("buf"), alSym("nbytes")}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ok_out")}, 0, 0},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ok_out")}, 0, 1},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
	}
}

// Compact Wave 2 isolate lifecycle routines (part 1).
// local
func xaAirRtW2sIsoG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_emit_bpf_ins",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("buf_i64"),
					alSym("idx"),
					alSym("code"),
					alSym("jt"),
					alSym("jf"),
					alSym("k"),
				},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), alSym("buf_i64"), []any{alSym("*"), alSym("idx"), 8}},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i16"),
					alSym("p"),
					0,
					[]any{alSym("trunc"), alSym("i16"), alSym("code")},
				},
				[]any{alSym("$x4"), alSym("p"), 2, alSym("jt")},
				[]any{alSym("$x4"), alSym("p"), 3, alSym("jf")},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("p"),
					4,
					[]any{alSym("trunc"), alSym("i32"), alSym("k")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_build_seccomp_bpf",
			[]any{[]any{alSym("buf"), alSym("ptr")}, []any{alSym("is_a64"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("bi"), alSym("i64"), []any{alSym("ptr->i64"), alSym("buf")}},
					[]any{alSym("a64"), alSym("b1"), []any{alSym("!="), alSym("is_a64"), 0}},
					[]any{
						alSym("$x2"),
						alSym("arch_c"),
						[]any{alSym("if"), alSym("a64"), 3221225655, 3221225534},
						alSym("nr_rd"),
						[]any{alSym("if"), alSym("a64"), 63, 0},
						alSym("nr_wr"),
						[]any{alSym("if"), alSym("a64"), 64, 1},
						alSym("nr_mp"),
						[]any{alSym("if"), alSym("a64"), 222, 9},
						alSym("nr_pr"),
						[]any{alSym("if"), alSym("a64"), 226, 10},
						alSym("nr_mu"),
						[]any{alSym("if"), alSym("a64"), 215, 11},
						alSym("nr_ex"),
						[]any{alSym("if"), alSym("a64"), 93, 60},
						alSym("nr_eg"),
						[]any{alSym("if"), alSym("a64"), 94, 231},
					},
				},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 0, 32, 0, 0, 4},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 1, 21, 0, 32, alSym("arch_c")},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 2, 32, 0, 0, 0},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 3, 21, 6, 0, alSym("nr_rd")},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 4, 21, 9, 0, alSym("nr_wr")},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 5, 21, 12, 0, alSym("nr_mp")},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 6, 21, 21, 0, alSym("nr_pr")},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 7, 21, 25, 0, alSym("nr_mu")},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 8, 21, 24, 0, alSym("nr_ex")},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 9, 21, 23, 24, alSym("nr_eg")},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 10, 32, 0, 0, 20},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 11, 21, 0, 22, 0},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 12, 32, 0, 0, 16},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 13, 21, 19, 20, 0},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 14, 32, 0, 0, 20},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 15, 21, 0, 18, 0},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 16, 32, 0, 0, 16},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 17, 21, 15, 16, 1},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 18, 32, 0, 0, 36},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 19, 21, 0, 14, 0},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 20, 32, 0, 0, 32},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 21, 69, 12, 0, 4},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 22, 32, 0, 0, 40},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 23, 69, 0, 10, 32},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 24, 32, 0, 0, 52},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 25, 21, 0, 8, 4294967295},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 26, 32, 0, 0, 48},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 27, 21, 5, 6, 4294967295},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 28, 32, 0, 0, 36},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 29, 21, 0, 4, 0},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 30, 32, 0, 0, 32},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 31, 69, 0, 1, 2},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 32, 69, 1, 0, 4},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 33, 6, 0, 0, 2147418112},
				[]any{alSym("call-void"), "rt_w2s_emit_bpf_ins", alSym("bi"), 34, 6, 0, 0, 2147483648},
				[]any{alSym("ret"), 35},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_mk_pair",
			[]any{[]any{alSym("tag"), alSym("val")}, []any{alSym("payload"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("$x3"), alSym("pp"), 0, 8296, 8, 2},
				[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("tag")},
				[]any{alSym("store"), alSym("val"), alSym("pp"), 24, alSym("payload")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_mk_err",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("esym"),
						alSym("val"),
						[]any{
							alSym("call"),
							"rt_intern_buf",
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_err"}}, 2},
								16,
							},
							3,
						},
					},
				},
				[]any{alSym("tailcall"), "rt_w2s_iso_mk_pair", alSym("esym"), alSym("msg")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_now_ms",
			nil,
			alSym("i64"),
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
				[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("$x22"),
						[]any{alSym("load"), alSym("i64"), alSym("ts"), 0},
						1000,
						[]any{alSym("sdiv"), []any{alSym("load"), alSym("i64"), alSym("ts"), 8}, 1000000},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_write_timed",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("buf_in"), alSym("n_in"), alSym("deadline_ms")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("buf"),
					alSym("buf_in"),
					alSym("rem"),
					alSym("n_in"),
					alSym("pfd"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
					alSym("ts"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("rem"), 0},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("left_ms"),
							[]any{alSym("-"), alSym("deadline_ms"), []any{alSym("call"), "rt_w2s_iso_now_ms"}},
						},
						[]any{alSym("if"), []any{alSym("<="), alSym("left_ms"), 0}, []any{alSym("ret"), -2}},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("pfd")},
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
						},
						[]any{
							alSym("store"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), alSym("pfd")},
							4,
							[]any{alSym("trunc"), alSym("i16"), 4},
						},
						[]any{
							alSym("store"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), alSym("pfd")},
							6,
							[]any{alSym("trunc"), alSym("i16"), 0},
						},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("ts")},
							0,
							[]any{alSym("sdiv"), alSym("left_ms"), 1000},
							8,
							[]any{alSym("*"), []any{alSym("srem"), alSym("left_ms"), 1000}, 1000000},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("prc"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("ppoll"), alSym("pfd"), 1, alSym("ts"), 0, 8},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym("continue")}},
							[]any{alSym("if"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("ret"), -2}},
							[]any{alSym("if"), []any{alSym("<"), alSym("prc"), 0}, []any{alSym("ret"), -1}},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("rev"),
									[]any{
										alSym("and"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("pfd")}, 6},
										},
										65535,
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 56}, 0},
									[]any{alSym("ret"), -1},
								},
								[]any{alSym("$x13"), []any{alSym("and"), alSym("rev"), 4}, []any{alSym("continue")}},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("chunk"),
									[]any{alSym("if"), []any{alSym(">"), alSym("rem"), 4096}, 4096, alSym("rem")},
									alSym("wrc"),
									[]any{alSym("sys"), alSym("write"), alSym("fd"), alSym("buf"), alSym("chunk")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("wrc"), -4}, []any{alSym("=="), alSym("wrc"), -11}},
									[]any{alSym("continue")},
								},
								[]any{alSym("if"), []any{alSym("<="), alSym("wrc"), 0}, []any{alSym("ret"), -1}},
								[]any{alSym("$x23"), alSym("buf"), alSym("wrc")},
								[]any{alSym("$x24"), alSym("rem"), alSym("wrc")},
							},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_read_timed",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("buf_in"), alSym("n_in"), alSym("deadline_ms")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("buf"),
					alSym("buf_in"),
					alSym("rem"),
					alSym("n_in"),
					alSym("pfd"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
					alSym("ts"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("rem"), 0},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("left_ms"),
							[]any{alSym("-"), alSym("deadline_ms"), []any{alSym("call"), "rt_w2s_iso_now_ms"}},
						},
						[]any{alSym("if"), []any{alSym("<="), alSym("left_ms"), 0}, []any{alSym("ret"), -2}},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("pfd")},
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
						},
						[]any{
							alSym("store"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), alSym("pfd")},
							4,
							[]any{alSym("trunc"), alSym("i16"), 1},
						},
						[]any{
							alSym("store"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), alSym("pfd")},
							6,
							[]any{alSym("trunc"), alSym("i16"), 0},
						},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("ts")},
							0,
							[]any{alSym("sdiv"), alSym("left_ms"), 1000},
							8,
							[]any{alSym("*"), []any{alSym("srem"), alSym("left_ms"), 1000}, 1000000},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("prc"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("ppoll"), alSym("pfd"), 1, alSym("ts"), 0, 8},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym("continue")}},
							[]any{alSym("if"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("ret"), -2}},
							[]any{alSym("if"), []any{alSym("<"), alSym("prc"), 0}, []any{alSym("ret"), -1}},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("rev"),
									[]any{
										alSym("and"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("pfd")}, 6},
										},
										65535,
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), alSym("rev"), 1}, 0},
									[]any{alSym("ret"), -1},
								},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("rrc"), []any{alSym("sys"), alSym("read"), alSym("fd"), alSym("buf"), alSym("rem")}},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("rrc"), -4}, []any{alSym("=="), alSym("rrc"), -11}},
									[]any{alSym("continue")},
								},
								[]any{alSym("if"), []any{alSym("<="), alSym("rrc"), 0}, []any{alSym("ret"), -1}},
								[]any{alSym("$x23"), alSym("buf"), alSym("rrc")},
								[]any{alSym("$x24"), alSym("rem"), alSym("rrc")},
							},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
	}
}

// Compact Wave 2 isolate lifecycle routines (part 2).
// local
func xaAirRtW2sIsoG2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_iso_read_exact",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("buf_in"), alSym("n_in")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("buf"), alSym("buf_in"), alSym("rem"), alSym("n_in")},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("rem"), 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("rc"), []any{alSym("sys"), alSym("read"), alSym("fd"), alSym("buf"), alSym("rem")}},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{alSym("if"), []any{alSym("<="), alSym("rc"), 0}, []any{alSym("ret"), 0}},
						[]any{alSym("$x23"), alSym("buf"), alSym("rc")},
						[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), alSym("rc")}},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_write_all_chk",
			[]any{[]any{alSym("$x7"), alSym("fd"), alSym("buf_in"), alSym("n_in")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("buf"), alSym("buf_in"), alSym("rem"), alSym("n_in")},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("rem"), 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("rc"), []any{alSym("sys"), alSym("write"), alSym("fd"), alSym("buf"), alSym("rem")}},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{alSym("if"), []any{alSym("<="), alSym("rc"), 0}, []any{alSym("ret"), -1}},
						[]any{alSym("$x23"), alSym("buf"), alSym("rc")},
						[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), alSym("rc")}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_wait_reap",
			[]any{[]any{alSym("pid"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wst"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}}},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wst")}, 0, 0},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("sys"), alSym("wait4"), alSym("pid"), alSym("wst"), 0, 0}, -4},
					[]any{alSym("set!"), alSym("pid"), alSym("pid")},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("wst")}, 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_reap_err",
			[]any{[]any{alSym("pid"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("wst"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
					alSym("ts"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 16}},
					alSym("tries"),
					10,
					alSym("status"),
					0,
					alSym("got"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("tries"), 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wst")}, 0, 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("wrc"), []any{alSym("sys"), alSym("wait4"), alSym("pid"), alSym("wst"), 1, 0}},
						[]any{alSym("if"), []any{alSym("=="), alSym("wrc"), -4}, []any{alSym("continue")}},
						[]any{
							alSym("$x11"),
							[]any{alSym(">"), alSym("wrc"), 0},
							[]any{
								alSym("$x10"),
								alSym("status"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("wst")}, 0},
								},
								alSym("got"),
								1,
							},
							[]any{alSym("break")},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("<"), alSym("wrc"), 0},
							[]any{alSym("set!"), alSym("got"), 1},
							[]any{alSym("break")},
						},
					},
					[]any{alSym("$x24"), alSym("tries"), 1},
					[]any{
						alSym("$x11"),
						[]any{alSym(">"), alSym("tries"), 0},
						[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("ts")}, 0, 0, 8, 5000000},
						[]any{alSym("sys-void"), alSym("nanosleep"), alSym("ts"), 0},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), alSym("got"), 0},
					[]any{alSym("sys-void"), alSym("kill"), alSym("pid"), 9},
					[]any{
						alSym("set!"),
						alSym("status"),
						[]any{alSym("call"), "rt_w2s_iso_wait_reap", alSym("pid")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sig"), alSym("i64"), []any{alSym("and"), alSym("status"), 127}}},
					[]any{
						alSym("$x16"),
						[]any{alSym("=="), alSym("sig"), 31},
						"rt_w2s_iso_mk_err",
						[]any{alSym("data"), "rt_d_w2s_iso_seccomp"},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("=="), alSym("sig"), 24},
						"rt_w2s_iso_mk_err",
						[]any{alSym("data"), "rt_d_w2s_iso_xcpu"},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("=="), alSym("sig"), 11},
						"rt_w2s_iso_mk_err",
						[]any{alSym("data"), "rt_d_w2s_iso_segv"},
					},
					[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_term"}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_move_fd_ge2",
			[]any{[]any{alSym("fd_in"), alSym("i64")}},
			alSym("i64"),
			[]any{alSym("$x14"), []any{alSym(">="), alSym("fd_in"), 2}, alSym("fd_in")},
			[]any{
				alSym("$x9"),
				[]any{alSym("nfd"), []any{alSym("sys"), alSym("fcntl"), alSym("fd_in"), 0, 3}},
				[]any{alSym("ret"), alSym("nfd")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_iso_dup3_retry",
			[]any{[]any{alSym("$x7"), alSym("oldfd"), alSym("newfd")}},
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("=="), alSym("oldfd"), alSym("newfd")}, []any{alSym("ret"), 0}},
			[]any{
				alSym("while"),
				[]any{alSym("=="), 1, 1},
				[]any{
					alSym("$x9"),
					[]any{alSym("rc"), []any{alSym("sys"), alSym("dup3"), alSym("oldfd"), alSym("newfd"), 0}},
					[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
					[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), -1}},
					[]any{alSym("ret"), 0},
				},
			},
			[]any{alSym("ret"), -1},
		},
	}
}

// Compact Wave 2 isolate lifecycle routines (sub-part 3.1).
// local
func xaAirRtW2sIsoG3S1() any {
	return []any{
		alSym("$x9"),
		[]any{
			alSym("deadline"),
			[]any{alSym("+"), []any{alSym("call"), "rt_w2s_iso_now_ms"}, alSym("tmo_ms")},
		},
		[]any{
			alSym("store"),
			alSym("i32"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ipc_buf"), 20}},
			0,
			[]any{alSym("trunc"), alSym("i32"), alSym("enc_len")},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("wrc"),
				[]any{
					alSym("call"),
					"rt_w2s_iso_write_timed",
					alSym("p0_wr"),
					[]any{alSym("+"), alSym("ipc_buf"), 20},
					[]any{alSym("+"), alSym("enc_len"), 4},
					alSym("deadline"),
				},
			},
			[]any{alSym("sys-void"), alSym("close"), alSym("p0_wr")},
			[]any{
				alSym("$x11"),
				[]any{alSym("=="), alSym("wrc"), -2},
				[]any{alSym("sys-void"), alSym("close"), alSym("p1_rd")},
				[]any{alSym("sys-void"), alSym("kill"), alSym("pid"), 9},
				[]any{alSym("call-void"), "rt_w2s_iso_wait_reap", alSym("pid")},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
				[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_timeout"}},
			},
			[]any{
				alSym("$x11"),
				[]any{alSym("<"), alSym("wrc"), 0},
				[]any{alSym("sys-void"), alSym("close"), alSym("p1_rd")},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
				[]any{alSym("tailcall"), "rt_w2s_iso_reap_err", alSym("pid")},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("rrc"),
				[]any{
					alSym("call"),
					"rt_w2s_iso_read_timed",
					alSym("p1_rd"),
					[]any{alSym("+"), alSym("ipc_buf"), 20},
					4,
					alSym("deadline"),
				},
			},
			[]any{
				alSym("$x11"),
				[]any{alSym("=="), alSym("rrc"), -2},
				[]any{alSym("sys-void"), alSym("close"), alSym("p1_rd")},
				[]any{alSym("sys-void"), alSym("kill"), alSym("pid"), 9},
				[]any{alSym("call-void"), "rt_w2s_iso_wait_reap", alSym("pid")},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
				[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_timeout"}},
			},
			[]any{
				alSym("$x11"),
				[]any{alSym("<"), alSym("rrc"), 0},
				[]any{alSym("sys-void"), alSym("close"), alSym("p1_rd")},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
				[]any{alSym("tailcall"), "rt_w2s_iso_reap_err", alSym("pid")},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("rep_len"),
				[]any{alSym("$x29"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ipc_buf"), 20}}, 0},
				alSym("rep_cap"),
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("mb"), 4096},
					4096,
					[]any{alSym("if"), []any{alSym(">"), alSym("mb"), 4194304}, 4194304, alSym("mb")},
				},
			},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("rep_len"), 1},
					[]any{alSym("u>"), alSym("rep_len"), alSym("rep_cap")},
				},
				[]any{alSym("sys-void"), alSym("close"), alSym("p1_rd")},
				[]any{alSym("sys-void"), alSym("kill"), alSym("pid"), 9},
				[]any{alSym("call-void"), "rt_w2s_iso_wait_reap", alSym("pid")},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
				[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_inv_rep"}},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("rrc2"),
					[]any{
						alSym("call"),
						"rt_w2s_iso_read_timed",
						alSym("p1_rd"),
						[]any{alSym("+"), alSym("ipc_buf"), 24},
						alSym("rep_len"),
						alSym("deadline"),
					},
				},
				[]any{alSym("sys-void"), alSym("close"), alSym("p1_rd")},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), alSym("rrc2"), -2},
					[]any{alSym("sys-void"), alSym("kill"), alSym("pid"), 9},
					[]any{alSym("call-void"), "rt_w2s_iso_wait_reap", alSym("pid")},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
					[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_timeout"}},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("<"), alSym("rrc2"), 0},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
					[]any{alSym("tailcall"), "rt_w2s_iso_reap_err", alSym("pid")},
				},
			},
			[]any{alSym("sys-void"), alSym("kill"), alSym("pid"), 9},
			[]any{alSym("call-void"), "rt_w2s_iso_wait_reap", alSym("pid")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("bgt"), alSym("ptr"), []any{alSym("alloca"), 24}},
					[]any{
						alSym("$x2"),
						alSym("nb0"),
						[]any{alSym("shr"), alSym("mb"), 3},
						alSym("nb1"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("nb0"), 512},
							512,
							[]any{alSym("if"), []any{alSym(">"), alSym("nb0"), 262144}, 262144, alSym("nb0")},
						},
						alSym("mb0"),
						[]any{alSym("shr"), alSym("mb"), 8},
						alSym("mb1"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("mb0"), 64},
							64,
							[]any{alSym("if"), []any{alSym(">"), alSym("mb0"), 65536}, 65536, alSym("mb0")},
						},
						alSym("rbuf"),
						[]any{alSym("+"), alSym("ipc_buf"), 24},
						alSym("rend"),
						[]any{alSym("+"), alSym("rbuf"), alSym("rep_len")},
					},
				},
				[]any{alSym("$x3"), alSym("bgt"), 0, 1024, 8, alSym("nb1"), 16, alSym("mb1")},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("!="),
						[]any{
							alSym("call"),
							"rt_w2p_validate_wire",
							alSym("rbuf"),
							alSym("rend"),
							0,
							[]any{alSym("ptr->i64"), alSym("bgt")},
						},
						alSym("rend"),
					},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
					[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_inv_rep"}},
				},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("ok_i"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
					0,
					alSym("ipc_buf"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
					0,
					4198400,
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("rep"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_w2s_iso_decode_from",
								[]any{alSym("+"), alSym("ipc_buf"), 24},
								alSym("rep_len"),
								alSym("ok_i"),
							},
						},
						[]any{alSym("ok"), alSym("i64"), []any{alSym("$x6"), alSym("ok_i"), 0}},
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
					[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
					[]any{
						alSym("$x16"),
						[]any{alSym("=="), alSym("ok"), 0},
						"rt_w2s_iso_mk_err",
						[]any{alSym("data"), "rt_d_w2s_iso_inv_rep"},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("rw"), []any{alSym("val->i64"), alSym("rep")}},
						[]any{
							alSym("$x16"),
							[]any{alSym("!="), []any{alSym("and"), alSym("rw"), 7}, 5},
							"rt_w2s_iso_mk_err",
							[]any{alSym("data"), "rt_d_w2s_iso_mal_rep"},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("rw"), 5}}}},
							[]any{
								alSym("$x16"),
								[]any{
									alSym("or"),
									[]any{
										alSym("!="),
										[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("rp"), 0}, 248},
										104,
									},
									[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("rp"), 8}, 2},
								},
								"rt_w2s_iso_mk_err",
								[]any{alSym("data"), "rt_d_w2s_iso_mal_rep"},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tag_v"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
									[]any{
										alSym("ok_sym"),
										alSym("val"),
										[]any{
											alSym("call"),
											"rt_intern_buf",
											[]any{
												alSym("+"),
												[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_ok"}}, 2},
												16,
											},
											2,
										},
									},
								},
								[]any{
									alSym("$x14"),
									[]any{
										alSym("=="),
										[]any{alSym("val->i64"), alSym("tag_v")},
										[]any{alSym("val->i64"), alSym("ok_sym")},
									},
									alSym("rep"),
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("rp2"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rep")}, 5}},
										},
										[]any{alSym("tag2"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp2"), 16}},
										[]any{
											alSym("err_sym"),
											alSym("val"),
											[]any{
												alSym("call"),
												"rt_intern_buf",
												[]any{
													alSym("+"),
													[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_err"}}, 2},
													16,
												},
												3,
											},
										},
									},
									[]any{
										alSym("$x14"),
										[]any{
											alSym("=="),
											[]any{alSym("val->i64"), alSym("tag2")},
											[]any{alSym("val->i64"), alSym("err_sym")},
										},
										alSym("rep"),
									},
								},
								[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_mal_rep"}},
							},
						},
					},
				},
			},
		},
	}
}

// Compact Wave 2 isolate lifecycle routines (sub-part 3.2).
// local
func xaAirRtW2sIsoG3S2() any {
	return []any{alSym("$x13"), alSym("pid"), []any{alSym("$x9"), []any{
		alSym("fd_in"),
		[]any{alSym("call"), "rt_w2s_iso_move_fd_ge2", alSym("p0_rd")},
		alSym("fd_out"),
		[]any{alSym("call"), "rt_w2s_iso_move_fd_ge2", alSym("p1_wr")},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("<"), alSym("fd_in"), 0},
			[]any{alSym("<"), alSym("fd_out"), 0},
			[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_dup3_retry", alSym("fd_in"), 0}, 0},
			[]any{alSym("<"), []any{alSym("call"), "rt_w2s_iso_dup3_retry", alSym("fd_out"), 1}, 0},
		},
		[]any{alSym("sys-void"), alSym("exit_group"), 127},
	}, []any{alSym("sys-void"), alSym("close"), 2}, []any{
		alSym("if"),
		[]any{alSym(">"), alSym("fd_in"), 2},
		[]any{alSym("sys-void"), alSym("close"), alSym("fd_in")},
	}, []any{
		alSym("if"),
		[]any{alSym(">"), alSym("fd_out"), 2},
		[]any{alSym("sys-void"), alSym("close"), alSym("fd_out")},
	}, []any{
		alSym("if"),
		[]any{alSym("<"), []any{alSym("sys"), alSym("close_range"), 3, 4294967295, 0}, 0},
		[]any{
			alSym("$x9"),
			[]any{alSym("cfd"), 3},
			[]any{
				alSym("while"),
				[]any{alSym("<="), alSym("cfd"), 1024},
				[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
				[]any{alSym("$x23"), alSym("cfd"), 1},
			},
		},
	}, []any{
		alSym("let"),
		[]any{
			[]any{alSym("av_exec"), alSym("ptr"), []any{alSym("alloca"), 40}},
			[]any{alSym("ev_exec"), alSym("ptr"), []any{alSym("alloca"), 8}},
			[]any{
				alSym("$x2"),
				alSym("notc"),
				0,
				alSym("argc"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argc"}},
					0,
				},
				alSym("argv_base"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argv"}},
					0,
				},
				alSym("ai"),
				1,
			},
		},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("ai"), alSym("argc")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ap"),
					[]any{
						alSym("$x6"),
						[]any{alSym("+"), alSym("argv_base"), []any{alSym("shl"), alSym("ai"), 3}},
						0,
					},
				},
				[]any{alSym("$x13"), alSym("ap"), []any{alSym("break")}},
				[]any{
					alSym("$x12"),
					[]any{
						alSym("call"),
						"rt_w2s_cstr_eq",
						alSym("ap"),
						[]any{
							alSym("+"),
							[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_dashdash"}}, 2},
							16,
						},
					},
					[]any{alSym("break")},
				},
				[]any{
					alSym("$x12"),
					[]any{
						alSym("call"),
						"rt_w2s_cstr_eq",
						alSym("ap"),
						[]any{
							alSym("+"),
							[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_notc_flag"}}, 2},
							16,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("notc"), []any{alSym("or"), alSym("notc"), 1}},
						[]any{alSym("set!"), alSym("ai"), []any{alSym("+"), alSym("ai"), 1}},
						[]any{alSym("continue")},
					},
				},
				[]any{
					alSym("$x12"),
					[]any{
						alSym("call"),
						"rt_w2s_cstr_eq",
						alSym("ap"),
						[]any{
							alSym("+"),
							[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_strict_flag"}}, 2},
							16,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("notc"), []any{alSym("or"), alSym("notc"), 2}},
						[]any{alSym("set!"), alSym("ai"), []any{alSym("+"), alSym("ai"), 1}},
						[]any{alSym("continue")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_call"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_args"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_arg"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_intarg"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_farg"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_farg2"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_larg"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_lman"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_out"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_oelf"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_ohex"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_jit"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_gcsz"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_gcth"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_bench"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_rinit"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_rstep"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_rrep"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_tsep"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_sfile"}}, 2},
									16,
								},
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_eq",
								alSym("ap"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_f_s"}}, 2},
									16,
								},
							},
							0,
						},
					},
					[]any{alSym("$x23"), alSym("ai"), 2},
					[]any{alSym("set!"), alSym("ai"), []any{alSym("+"), alSym("ai"), 1}},
				},
			},
		},
		[]any{
			alSym("$x3"),
			alSym("av_exec"),
			0,
			[]any{
				alSym("+"),
				[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_self_exe"}}, 2},
				16,
			},
			8,
			[]any{
				alSym("+"),
				[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_worker_flag"}}, 2},
				16,
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("notc"), 3},
			[]any{
				alSym("progn"),
				[]any{
					alSym("$x3"),
					alSym("av_exec"),
					16,
					[]any{
						alSym("+"),
						[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_notc_flag"}}, 2},
						16,
					},
					24,
					[]any{
						alSym("+"),
						[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_strict_flag"}}, 2},
						16,
					},
					32,
					0,
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("notc"), 1},
				[]any{
					alSym("progn"),
					[]any{
						alSym("$x3"),
						alSym("av_exec"),
						16,
						[]any{
							alSym("+"),
							[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_notc_flag"}}, 2},
							16,
						},
						24,
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("notc"), 2},
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x3"),
							alSym("av_exec"),
							16,
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_iso_strict_flag"}}, 2},
								16,
							},
							24,
							0,
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("av_exec"), 16, 0},
				},
			},
		},
		[]any{alSym("store"), alSym("i64"), alSym("ev_exec"), 0, 0},
		[]any{
			alSym("sys-void"),
			alSym("execve"),
			[]any{alSym("load"), alSym("i64"), alSym("av_exec"), 0},
			[]any{alSym("ptr->i64"), alSym("av_exec")},
			[]any{alSym("ptr->i64"), alSym("ev_exec")},
		},
		[]any{alSym("sys-void"), alSym("exit_group"), 127},
	}}}
}

// Compact Wave 2 isolate lifecycle routines (part 3).
// local
func xaAirRtW2sIsoG3() any {
	return []any{append([]any{
		alSym("routine"),
		"rt_b_xa_jit_sandbox_isolated",
		[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
		alSym("->"),
		[]any{alSym("val")},
	}, []any{[]any{
		alSym("let"),
		[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
		[]any{
			alSym("if"),
			[]any{alSym("or"), []any{alSym("=="), alSym("sb"), 2}, []any{alSym("=="), alSym("sb"), 1}},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_sb_cap_err"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
	}, []any{
		alSym("$x16"),
		[]any{alSym("and"), []any{alSym("!="), alSym("argc"), 6}, []any{alSym("!="), alSym("argc"), 7}},
		"rt_w2s_iso_mk_err",
		[]any{alSym("data"), "rt_d_w2s_iso_arity"},
	}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
			[]any{
				alSym("forms"),
				alSym("val"),
				[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 0, 8, 0},
			},
			[]any{
				alSym("fn_name"),
				alSym("val"),
				[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 1, 8, 0},
			},
			[]any{
				alSym("fn_args"),
				alSym("val"),
				[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 2, 8, 0},
			},
			[]any{
				alSym("caps"),
				alSym("val"),
				[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 3, 8, 0},
			},
			[]any{
				alSym("mem_v"),
				alSym("val"),
				[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 4, 8, 0},
			},
			[]any{
				alSym("steps_v"),
				alSym("val"),
				[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 5, 8, 0},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("fw"),
				[]any{alSym("val->i64"), alSym("forms")},
				alSym("ftg"),
				[]any{alSym("and"), alSym("fw"), 7},
			},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym("!="), alSym("fw"), 7}, []any{alSym("!="), alSym("ftg"), 1}},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), alSym("ftg"), 2},
						[]any{alSym("u>"), []any{alSym("$x6"), []any{alSym("-"), alSym("fw"), 2}, 8}, 1048576},
					},
					"rt_w2s_iso_mk_err",
					[]any{alSym("data"), "rt_d_w2s_iso_forms"},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("fnw"), []any{alSym("val->i64"), alSym("fn_name")}},
			[]any{
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("and"), alSym("fnw"), 7}, 2},
				"rt_w2s_iso_mk_err",
				[]any{alSym("data"), "rt_d_w2s_iso_fn"},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("fno"),
					[]any{alSym("-"), alSym("fnw"), 2},
					alSym("fnlen"),
					[]any{alSym("$x6"), alSym("fno"), 8},
					alSym("i"),
					0,
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("or"), []any{alSym("<"), alSym("fnlen"), 1}, []any{alSym(">"), alSym("fnlen"), 255}},
					"rt_w2s_iso_mk_err",
					[]any{alSym("data"), "rt_d_w2s_iso_fn"},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("fnlen")},
					[]any{
						alSym("$x13"),
						[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("fno"), 16}}, alSym("i")},
						[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_fn"}},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("aw"), []any{alSym("val->i64"), alSym("fn_args")}},
			[]any{
				alSym("$x16"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("aw"), 7},
					[]any{alSym("!="), []any{alSym("and"), alSym("aw"), 7}, 1},
				},
				"rt_w2s_iso_mk_err",
				[]any{alSym("data"), "rt_d_w2s_iso_args"},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("cw"), []any{alSym("val->i64"), alSym("caps")}},
			[]any{
				alSym("$x11"),
				[]any{alSym("!="), alSym("cw"), 7},
				[]any{
					alSym("$x16"),
					[]any{alSym("!="), []any{alSym("and"), alSym("cw"), 7}, 2},
					"rt_w2s_iso_mk_err",
					[]any{alSym("data"), "rt_d_w2s_iso_caps"},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("co"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cw"), 2}}}},
					[]any{
						alSym("$x16"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("co"), 8}, 4},
							[]any{alSym("!="), []any{alSym("$x29"), alSym("co"), 16}, 1701736302},
						},
						"rt_w2s_iso_mk_err",
						[]any{alSym("data"), "rt_d_w2s_iso_caps"},
					},
				},
			},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("$x2"),
					alSym("mw"),
					[]any{alSym("val->i64"), alSym("mem_v")},
					alSym("sw"),
					[]any{alSym("val->i64"), alSym("steps_v")},
				},
			},
			[]any{
				alSym("$x16"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("mw"), 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 0},
				},
				"rt_w2s_iso_mk_err",
				[]any{alSym("data"), "rt_d_w2s_iso_limits"},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("mb"),
					[]any{alSym("sar"), alSym("mw"), 3},
					alSym("ms"),
					[]any{alSym("sar"), alSym("sw"), 3},
					alSym("tmo_ms"),
					5000,
				},
				[]any{
					alSym("$x16"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("mb"), 1},
						[]any{alSym(">"), alSym("mb"), 67108864},
						[]any{alSym("<"), alSym("ms"), 1},
						[]any{alSym(">"), alSym("ms"), 1000000000},
					},
					"rt_w2s_iso_mk_err",
					[]any{alSym("data"), "rt_d_w2s_iso_limits"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("argc"), 7},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("tw"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 6, 8, 0},
							},
						},
						[]any{
							alSym("$x16"),
							[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
							"rt_w2s_iso_mk_err",
							[]any{alSym("data"), "rt_d_w2s_iso_limits"},
						},
						[]any{alSym("set!"), alSym("tmo_ms"), []any{alSym("sar"), alSym("tw"), 3}},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("tmo_ms"), 1},
								[]any{alSym(">"), alSym("tmo_ms"), 60000},
							},
							"rt_w2s_iso_mk_err",
							[]any{alSym("data"), "rt_d_w2s_iso_limits"},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("req_p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 56}},
						[]any{alSym("req_pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("req_p")}},
					},
					[]any{alSym("$x3"), alSym("req_pp"), 0, 14440, 8, 5},
					[]any{alSym("storex"), alSym("val"), alSym("req_pp"), 0, 8, 16, alSym("forms")},
					[]any{alSym("storex"), alSym("val"), alSym("req_pp"), 1, 8, 16, alSym("fn_name")},
					[]any{alSym("storex"), alSym("val"), alSym("req_pp"), 2, 8, 16, alSym("fn_args")},
					[]any{alSym("storex"), alSym("val"), alSym("req_pp"), 3, 8, 16, alSym("mem_v")},
					[]any{alSym("storex"), alSym("val"), alSym("req_pp"), 4, 8, 16, alSym("steps_v")},
					[]any{
						alSym("call-void"),
						"rt_ext_bytes_prescan_no_host",
						[]any{alSym("val->i64"), alSym("fn_args")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("req"),
								alSym("val"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("req_p"), 5}},
							},
							[]any{
								alSym("ipc_buf"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, 4198400, 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("or"),
								[]any{alSym("<="), alSym("ipc_buf"), 0},
								[]any{alSym("u>"), alSym("ipc_buf"), -4096},
							},
							"rt_w2s_iso_mk_err",
							[]any{alSym("data"), "rt_d_w2s_iso_enc"},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("enc_len"),
								[]any{
									alSym("call"),
									"rt_w2s_iso_encode_into",
									alSym("req"),
									[]any{alSym("+"), alSym("ipc_buf"), 24},
									4194304,
								},
							},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("or"),
									[]any{alSym("<="), alSym("enc_len"), 0},
									[]any{alSym("u>"), alSym("enc_len"), 4194304},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
								[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_enc"}},
							},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("p0"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
									alSym("p1"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
								},
								[]any{
									alSym("$x11"),
									[]any{alSym("<"), []any{alSym("sys"), alSym("pipe2"), alSym("p0"), 524288}, 0},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
									[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_pipe"}},
								},
								[]any{
									alSym("$x11"),
									[]any{alSym("<"), []any{alSym("sys"), alSym("pipe2"), alSym("p1"), 524288}, 0},
									[]any{
										alSym("sys-void"),
										alSym("close"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p0")}, 0},
										},
									},
									[]any{
										alSym("sys-void"),
										alSym("close"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p0")}, 4},
										},
									},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
									[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_pipe"}},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("p0_rd"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p0")}, 0},
										},
										alSym("p0_wr"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p0")}, 4},
										},
										alSym("p1_rd"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p1")}, 0},
										},
										alSym("p1_wr"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p1")}, 4},
										},
										alSym("pid"),
										[]any{alSym("sys"), alSym("clone"), 17, 0, 0, 0, 0},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("<"), alSym("pid"), 0},
										[]any{alSym("sys-void"), alSym("close"), alSym("p0_rd")},
										[]any{alSym("sys-void"), alSym("close"), alSym("p0_wr")},
										[]any{alSym("sys-void"), alSym("close"), alSym("p1_rd")},
										[]any{alSym("sys-void"), alSym("close"), alSym("p1_wr")},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("ipc_buf"), 4198400},
										[]any{alSym("tailcall"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_fork"}},
									},
									xaAirRtW2sIsoG3S2(),
									[]any{alSym("sys-void"), alSym("close"), alSym("p0_rd")},
									[]any{alSym("sys-void"), alSym("close"), alSym("p1_wr")},
									xaAirRtW2sIsoG3S1(),
								},
							},
						},
					},
				},
			},
		},
	}})}
}

// Compact Wave 2 isolate lifecycle routines (part 4).
// local
func xaAirRtW2sIsoG4() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2s_iso_set_rlimit",
		[]any{[]any{alSym("$x7"), alSym("res"), alSym("lim_in")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("rl"), alSym("ptr"), []any{alSym("alloca"), 16}},
				[]any{
					alSym("$x2"),
					alSym("rl_i"),
					[]any{alSym("ptr->i64"), alSym("rl")},
					alSym("lim"),
					alSym("lim_in"),
				},
			},
			[]any{
				alSym("$x13"),
				[]any{alSym("sys"), alSym("prlimit64"), 0, alSym("res"), 0, alSym("rl_i")},
				[]any{
					alSym("$x9"),
					[]any{alSym("hmax"), []any{alSym("load"), alSym("i64"), alSym("rl"), 8}},
					[]any{
						alSym("$x15"),
						[]any{alSym("u<"), alSym("hmax"), alSym("lim")},
						alSym("lim"),
						alSym("hmax"),
					},
				},
			},
			[]any{alSym("$x3"), alSym("rl"), 0, alSym("lim"), 8, alSym("lim")},
			[]any{
				alSym("if"),
				[]any{alSym("<"), []any{alSym("sys"), alSym("prlimit64"), 0, alSym("res"), alSym("rl_i"), 0}, 0},
				[]any{alSym("sys-void"), alSym("exit_group"), 125},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2s_iso_prctl",
		[]any{[]any{alSym("$x7"), alSym("opt"), alSym("a2")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{alSym("<"), []any{alSym("sys"), alSym("prctl"), alSym("opt"), alSym("a2"), 0, 0, 0}, 0},
			[]any{alSym("sys-void"), alSym("exit_group"), 124},
		},
	}, []any{alSym("routine"), "rt_sandbox_worker_main", nil, alSym("->"), nil, []any{alSym("attrs"), alSym("noreturn")}, []any{alSym("call-void"), "rt_w2s_iso_set_rlimit", 4, 0}, []any{alSym("call-void"), "rt_w2s_iso_set_rlimit", 1, 0}, []any{alSym("call-void"), "rt_w2s_iso_set_rlimit", 6, 0}, []any{alSym("call-void"), "rt_w2s_iso_set_rlimit", 7, 4}, []any{alSym("call-void"), "rt_w2s_iso_set_rlimit", 0, 60}, []any{alSym("call-void"), "rt_w2s_iso_set_rlimit", 9, 536870912}, []any{alSym("call-void"), "rt_w2s_iso_prctl", 1, 9}, []any{alSym("call-void"), "rt_w2s_iso_prctl", 4, 0}, []any{alSym("call-void"), "rt_w2s_iso_prctl", 38, 1}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("bpf_buf"), alSym("ptr"), []any{alSym("alloca"), 512}},
			[]any{
				alSym("n_insns"),
				alSym("i64"),
				[]any{alSym("call"), "rt_build_seccomp_bpf", alSym("bpf_buf"), []any{alSym("arch-id")}},
			},
			[]any{alSym("prog"), alSym("ptr"), []any{alSym("alloca"), 16}},
		},
		[]any{
			alSym("store"),
			alSym("i16"),
			alSym("prog"),
			0,
			[]any{alSym("trunc"), alSym("i16"), alSym("n_insns")},
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			alSym("prog"),
			8,
			[]any{alSym("ptr->i64"), alSym("bpf_buf")},
		},
		[]any{
			alSym("$x12"),
			[]any{alSym("sys"), alSym("seccomp"), 1, 0, []any{alSym("ptr->i64"), alSym("prog")}},
			[]any{alSym("sys-void"), alSym("exit_group"), 123},
		},
	}, []any{alSym("let"), []any{
		[]any{
			alSym("ipc_buf"),
			alSym("i64"),
			[]any{alSym("sys"), alSym("mmap"), 0, 4198400, 3, 34, -1, 0},
		},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("<="), alSym("ipc_buf"), 0},
			[]any{alSym("u>"), alSym("ipc_buf"), -4096},
		},
		[]any{alSym("sys-void"), alSym("exit_group"), 1},
	}, []any{
		alSym("$x13"),
		[]any{alSym("call"), "rt_w2s_iso_read_exact", 0, []any{alSym("+"), alSym("ipc_buf"), 20}, 4},
		[]any{alSym("sys-void"), alSym("exit_group"), 1},
	}, []any{alSym("$x9"), []any{
		alSym("req_len"),
		[]any{alSym("$x29"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ipc_buf"), 20}}, 0},
	}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("<"), alSym("req_len"), 1},
			[]any{alSym("u>"), alSym("req_len"), 4194304},
		},
		[]any{alSym("sys-void"), alSym("exit_group"), 1},
	}, []any{
		alSym("$x13"),
		[]any{
			alSym("call"),
			"rt_w2s_iso_read_exact",
			0,
			[]any{alSym("+"), alSym("ipc_buf"), 24},
			alSym("req_len"),
		},
		[]any{alSym("sys-void"), alSym("exit_group"), 1},
	}, []any{alSym("let*"), []any{
		[]any{alSym("ok_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
		[]any{
			alSym("req"),
			alSym("val"),
			[]any{
				alSym("call"),
				"rt_w2s_iso_decode_from",
				[]any{alSym("+"), alSym("ipc_buf"), 24},
				alSym("req_len"),
				alSym("ok_i"),
			},
		},
	}, []any{
		alSym("$x13"),
		[]any{alSym("$x6"), alSym("ok_i"), 0},
		[]any{alSym("sys-void"), alSym("exit_group"), 1},
	}, []any{alSym("let"), []any{[]any{alSym("rw"), alSym("i64"), []any{alSym("val->i64"), alSym("req")}}}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), alSym("rw"), 7}, 5},
		[]any{alSym("sys-void"), alSym("exit_group"), 1},
	}, []any{alSym("let"), []any{[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("rw"), 5}}}}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{
				alSym("!="),
				[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("rp"), 0}, 248},
				104,
			},
			[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("rp"), 8}, 5},
		},
		[]any{alSym("sys-void"), alSym("exit_group"), 1},
	}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("forms"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
			[]any{alSym("fn_name"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 24}},
			[]any{alSym("fn_args"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 32}},
			[]any{alSym("mem_v"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 40}},
			[]any{alSym("mem_v_orig"), alSym("val"), alSym("mem_v")},
			[]any{alSym("steps_v"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 48}},
			[]any{alSym("rep"), alSym("val"), []any{nil}},
			[]any{alSym("parse_err"), alSym("i64"), 0},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("forms")}, 7}, 2},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fo"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("forms")}, 2}},
					},
					[]any{
						alSym("$x2"),
						alSym("mw"),
						[]any{alSym("val->i64"), alSym("mem_v")},
						alSym("sw"),
						[]any{alSym("val->i64"), alSym("steps_v")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), []any{alSym("load"), alSym("i64"), alSym("fo"), 8}, 1048576},
						[]any{alSym("!="), []any{alSym("and"), alSym("mw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 0},
					},
					[]any{alSym("sys-void"), alSym("exit_group"), 1},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("mb"),
						[]any{alSym("sar"), alSym("mw"), 3},
						alSym("ms"),
						[]any{alSym("sar"), alSym("sw"), 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("mb"), 1},
							[]any{alSym(">"), alSym("mb"), 67108864},
							[]any{alSym("<"), alSym("ms"), 1},
							[]any{alSym(">"), alSym("ms"), 1000000000},
						},
						[]any{alSym("sys-void"), alSym("exit_group"), 1},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("pav"), alSym("ptr"), []any{alSym("alloca"), 8}},
							[]any{
								alSym("$x2"),
								alSym("tc"),
								[]any{alSym("tc-load"), alSym("base")},
								alSym("cur_hp"),
								[]any{alSym("hp-get")},
								alSym("cur_hl"),
								[]any{alSym("hl-get")},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
							0,
							alSym("cur_hp"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
							0,
							alSym("cur_hl"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 424}},
							0,
							0,
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("end_mb"), []any{alSym("+"), alSym("cur_hp"), alSym("mb")}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("end_mb"), alSym("cur_hp")},
									[]any{alSym("u<"), alSym("end_mb"), alSym("cur_hl")},
								},
								[]any{alSym("hl-set"), alSym("end_mb")},
							},
						},
						[]any{alSym("store"), alSym("val"), alSym("pav"), 0, alSym("forms")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pres"),
									alSym("val"),
									[]any{
										alSym("call-rt"),
										"rt_jit_invoke_tramp",
										[]any{alSym("sym-addr"), "rt_parse_lisp"},
										1,
										[]any{alSym("ptr->i64"), alSym("pav")},
										2,
										alSym("ms"),
										alSym("mb"),
										0,
									},
								},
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
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("prp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pres")}, 5}},
									},
									[]any{alSym("ptag"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("prp"), 16}},
									[]any{alSym("pval"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("prp"), 24}},
									[]any{
										alSym("ok_sym"),
										alSym("val"),
										[]any{alSym("call"), "rt_intern_buf", []any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_ok"}}, 2}, 16}, 2},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("val->i64"), alSym("ptag")},
										[]any{alSym("val->i64"), alSym("ok_sym")},
									},
									[]any{
										alSym("$x8"),
										[]any{alSym("rem_ms"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}}, 0}, alSym("rem_m"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}}, 0}, alSym("sbhp"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}}, 0}, alSym("oom_f"), []any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 424}, 0}, alSym("cur_hp2"), []any{alSym("hp-get")}, alSym("cur_used"), []any{alSym("if"), []any{alSym("u>"), alSym("cur_hp2"), alSym("sbhp")}, []any{alSym("-"), alSym("cur_hp2"), alSym("sbhp")}, 0}, alSym("rem_mb"), []any{alSym("$x12"), alSym("oom_f"), 0, []any{alSym("-"), alSym("rem_m"), alSym("cur_used")}}},
										[]any{alSym("if"), []any{alSym("<="), alSym("rem_mb"), 0}, []any{alSym("progn"), []any{alSym("$x10"), alSym("rep"), []any{alSym("call"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_msg_sb_mem"}}, alSym("parse_err"), 1}}, []any{alSym("if"), []any{alSym("<="), alSym("rem_ms"), 0}, []any{alSym("progn"), []any{alSym("$x10"), alSym("rep"), []any{alSym("call"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_msg_sb_fuel"}}, alSym("parse_err"), 1}}, []any{alSym("progn"), []any{alSym("$x10"), alSym("mem_v"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rem_mb"), 3}}, alSym("steps_v"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rem_ms"), 3}}, alSym("forms"), alSym("pval")}}}},
									},
									[]any{alSym("progn"), []any{alSym("$x10"), alSym("rep"), alSym("pres"), alSym("parse_err"), 1}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("$x13"),
			alSym("parse_err"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sba"), alSym("ptr"), []any{alSym("alloca"), 48}}},
				[]any{alSym("storex"), alSym("val"), alSym("sba"), 0, 8, 0, alSym("forms")},
				[]any{alSym("storex"), alSym("val"), alSym("sba"), 1, 8, 0, alSym("fn_name")},
				[]any{alSym("storex"), alSym("val"), alSym("sba"), 2, 8, 0, alSym("fn_args")},
				[]any{
					alSym("storex"),
					alSym("val"),
					alSym("sba"),
					3,
					8,
					0,
					[]any{alSym("data"), "rt_d_w2s_iso_none"},
				},
				[]any{alSym("storex"), alSym("val"), alSym("sba"), 4, 8, 0, alSym("mem_v")},
				[]any{alSym("storex"), alSym("val"), alSym("sba"), 5, 8, 0, alSym("steps_v")},
				[]any{alSym("set!"), alSym("rep"), []any{alSym("call"), "rt_w2s_sb_common", 6, alSym("sba"), 0}},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("mw_o"),
				[]any{alSym("val->i64"), alSym("mem_v_orig")},
				alSym("mb_o"),
				[]any{
					alSym("$x13"),
					[]any{alSym("and"), alSym("mw_o"), 7},
					[]any{alSym("sar"), alSym("mw_o"), 3},
					4194304,
				},
				alSym("rep_cap"),
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("mb_o"), 4096},
					4096,
					[]any{alSym("if"), []any{alSym(">"), alSym("mb_o"), 4194304}, 4194304, alSym("mb_o")},
				},
				alSym("rep_len"),
				[]any{
					alSym("call"),
					"rt_w2s_iso_encode_into",
					alSym("rep"),
					[]any{alSym("+"), alSym("ipc_buf"), 24},
					alSym("rep_cap"),
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<="), alSym("rep_len"), 0},
					[]any{alSym("u>"), alSym("rep_len"), alSym("rep_cap")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("er"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2s_iso_mk_err", []any{alSym("data"), "rt_d_w2s_iso_rep_big"}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("rep_len"),
						[]any{
							alSym("call"),
							"rt_w2s_iso_encode_into",
							alSym("er"),
							[]any{alSym("+"), alSym("ipc_buf"), 24},
							4096,
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<="), alSym("rep_len"), 0},
							[]any{alSym("u>"), alSym("rep_len"), 4096},
						},
						[]any{alSym("sys-void"), alSym("exit_group"), 1},
					},
				},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ipc_buf"), 20}},
				0,
				[]any{alSym("trunc"), alSym("i32"), alSym("rep_len")},
			},
			[]any{
				alSym("call-void"),
				"rt_w2s_iso_write_all_chk",
				1,
				[]any{alSym("+"), alSym("ipc_buf"), 20},
				[]any{alSym("+"), alSym("rep_len"), 4},
			},
			[]any{alSym("sys-void"), alSym("exit_group"), 0},
			[]any{alSym("ret")},
		},
	}}}}}}}}
}

// Compact Wave 2 sandbox JIT helper routines (part 1).
// local
func xaAirRtW2sJitG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_cstr_len",
			[]any{[]any{alSym("p"), alSym("i64")}},
			alSym("i64"),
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
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_cstr_eq",
			[]any{[]any{alSym("$x7"), alSym("a"), alSym("b")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("a")}, alSym("i")},
								},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("b")}, alSym("i")},
								},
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
			"rt_w2s_str_has_nul",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("obj"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
					alSym("slen"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					alSym("i"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("slen")},
					[]any{
						alSym("$x13"),
						[]any{alSym("$x5"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 16}}, alSym("i")},
						[]any{alSym("ret"), 1},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_check_no_nul",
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
					alSym("$x12"),
					[]any{alSym("call"), "rt_w2s_str_has_nul", alSym("s")},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_w1s_io_err"}, []any{alSym("ret")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_str_from_buf",
			[]any{[]any{alSym("$x7"), alSym("buf"), alSym("n")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("<="), alSym("n"), 0},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("n")}}},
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
			"rt_w2s_str_from_cstr",
			[]any{[]any{alSym("p"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x9"),
				[]any{alSym("n"), []any{alSym("call"), "rt_w2s_cstr_len", alSym("p")}},
				[]any{alSym("tailcall"), "rt_w2s_str_from_buf", alSym("p"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_find_export",
			[]any{[]any{alSym("$x7"), alSym("tbl"), alSym("name_cstr")}},
			alSym("val"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tbl")}},
					[]any{alSym("name_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("name_cstr")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tbl"), 0},
					[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
				},
				[]any{
					alSym("$x13"),
					[]any{alSym("load"), alSym("i64"), alSym("cur"), 0},
					[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("first"), []any{alSym("$x5"), alSym("name_p"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x9"),
							[]any{alSym("nm"), []any{alSym("load"), alSym("i64"), alSym("cur"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("nm"), 0},
								[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("nm_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("nm")}}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("first"), []any{alSym("$x5"), alSym("nm_p"), 0}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("i"), alSym("i64"), 1}},
										[]any{
											alSym("$x14"),
											[]any{alSym("=="), alSym("first"), 0},
											[]any{
												alSym("i64->val"),
												[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("cur"), 8}, 4},
											},
										},
										[]any{
											alSym("while"),
											[]any{alSym("=="), 1, 1},
											[]any{
												alSym("$x9"),
												[]any{alSym("ch"), []any{alSym("$x5"), alSym("nm_p"), alSym("i")}},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("ch"), []any{alSym("$x5"), alSym("name_p"), alSym("i")}},
													[]any{alSym("break")},
												},
												[]any{
													alSym("$x14"),
													[]any{alSym("=="), alSym("ch"), 0},
													[]any{
														alSym("i64->val"),
														[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("cur"), 8}, 4},
													},
												},
												[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
											},
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("cur"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("cur")}, 24}},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jit_cache_cells",
			nil,
			alSym("i64"),
			[]any{
				alSym("ret"),
				[]any{
					alSym("+"),
					[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_jit_cache"}}, 2},
					16,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_host_export_cached",
			[]any{[]any{alSym("$x7"), alSym("cell"), alSym("name_cstr")}},
			alSym("val"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("slot"),
					[]any{alSym("+"), []any{alSym("call"), "rt_w2s_jit_cache_cells"}, alSym("cell")},
					alSym("c"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("c"), 0},
					[]any{alSym("ret"), []any{alSym("i64->val"), alSym("c")}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("clo"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_find_export",
								[]any{alSym("sym-addr"), "xa_exports_table"},
								alSym("name_cstr"),
							},
						},
					},
					[]any{
						alSym("$x12"),
						[]any{alSym("val->i64"), alSym("clo")},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("slot")},
							0,
							[]any{alSym("val->i64"), alSym("clo")},
						},
					},
					[]any{alSym("ret"), alSym("clo")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_jit_lookup_sym",
			[]any{[]any{alSym("$x7"), alSym("symtab"), alSym("name_cstr")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("cur"), alSym("symtab")},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("nm"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("nm"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_w2s_cstr_eq", alSym("nm"), alSym("name_cstr")},
							[]any{
								alSym("ret"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
							},
						},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 16}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_build_jit_symalist",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("$x8"),
						[]any{
							alSym("slot"),
							[]any{alSym("call"), "rt_w2s_jit_cache_cells"},
							alSym("c"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("c"), 0},
							[]any{alSym("ret"), []any{alSym("i64->val"), alSym("c")}},
						},
						[]any{
							alSym("$x16"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							"rt_w2s_symalist_heap",
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("p"), []any{alSym("call"), "rt_w2s_symalist_perm"}},
							[]any{alSym("$x16"), []any{alSym("=="), alSym("p"), 0}, "rt_w2s_symalist_heap"},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0, 0, alSym("p")},
								[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), []any{alSym("i64->val"), alSym("p")}}},
								[]any{alSym("ret"), []any{alSym("i64->val"), alSym("old")}},
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("tailcall"), "rt_w2s_symalist_heap"}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_symalist_perm",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("cur"), []any{alSym("sym-addr"), "rt_jit_symtab"}, alSym("total"), 0},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						0,
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("n"),
							[]any{
								alSym("call"),
								"rt_w2s_cstr_len",
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("-"), alSym("n"), 1}, 67108863},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("$x23"),
							alSym("total"),
							[]any{alSym("+"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8}, 48},
						},
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 16}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("total"), 0}, []any{alSym("ret"), 7}},
				[]any{
					alSym("$x9"),
					[]any{alSym("p"), []any{alSym("call"), "rt_perm_alloc_try", alSym("total")}, alSym("acc"), 7},
					[]any{alSym("if"), []any{alSym("=="), alSym("p"), 0}, []any{alSym("ret"), 0}},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("sym-addr"), "rt_jit_symtab"}},
					[]any{
						alSym("while"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							0,
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("$x2"),
									alSym("nm"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									alSym("n"),
									[]any{alSym("call"), "rt_w2s_cstr_len", alSym("nm")},
									alSym("sbytes"),
									[]any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8},
								},
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
								[]any{alSym("pair"), alSym("i64"), []any{alSym("+"), alSym("p"), alSym("sbytes")}},
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pair")}},
							},
							[]any{
								alSym("$x3"),
								alSym("sp"),
								0,
								[]any{alSym("$x28"), alSym("sbytes"), 8, 16},
								8,
								alSym("n"),
								[]any{alSym("-"), alSym("sbytes"), 8},
								0,
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
								[]any{alSym("i64->ptr"), alSym("nm")},
								alSym("n"),
							},
							[]any{
								alSym("$x3"),
								alSym("pp"),
								0,
								6152,
								8,
								[]any{alSym("or"), alSym("p"), 2},
								16,
								[]any{
									alSym("shl"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									3,
								},
								24,
								6152,
								32,
								[]any{alSym("or"), alSym("pair"), 1},
								40,
								alSym("acc"),
							},
							[]any{
								alSym("$x10"),
								alSym("acc"),
								[]any{alSym("or"), []any{alSym("+"), alSym("pair"), 24}, 1},
								alSym("p"),
								[]any{alSym("+"), alSym("pair"), 48},
							},
						},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 16}},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
		},
	}
}

// Compact Wave 2 sandbox JIT helper routines (part 2).
// local
func xaAirRtW2sJitG2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_symalist_heap",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("acc"), alSym("val"), []any{nil}},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("sym-addr"), "rt_jit_symtab"}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("nm"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("nm"), 0}, []any{alSym("ret"), alSym("acc")}},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("addr"),
									alSym("val"),
									[]any{
										alSym("fix-word"),
										[]any{
											alSym("shl"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
											3,
										},
									},
								},
								[]any{
									alSym("$x2"),
									alSym("n"),
									[]any{alSym("call"), "rt_w2s_cstr_len", alSym("nm")},
									alSym("sbytes"),
									[]any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8},
									alSym("hp"),
									[]any{alSym("hp-get")},
									alSym("next"),
									[]any{alSym("$x40"), alSym("hp"), alSym("sbytes"), 48},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u<="), []any{alSym("-"), alSym("n"), 1}, 67108863},
									[]any{alSym("u<="), alSym("next"), []any{alSym("hl-get")}},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp")}},
										[]any{alSym("pair"), alSym("i64"), []any{alSym("+"), alSym("hp"), alSym("sbytes")}},
										[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pair")}},
									},
									[]any{alSym("hp-set"), alSym("next")},
									[]any{
										alSym("$x3"),
										alSym("sp"),
										0,
										[]any{alSym("$x28"), alSym("sbytes"), 8, 16},
										8,
										alSym("n"),
										[]any{alSym("-"), alSym("sbytes"), 8},
										0,
									},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("hp"), 16}},
										[]any{alSym("i64->ptr"), alSym("nm")},
										alSym("n"),
									},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 6152},
									[]any{
										alSym("store"),
										alSym("val"),
										alSym("pp"),
										8,
										[]any{alSym("i64->val"), []any{alSym("or"), alSym("hp"), 2}},
									},
									[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("addr")},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, 6152},
									[]any{
										alSym("store"),
										alSym("val"),
										alSym("pp"),
										32,
										[]any{alSym("i64->val"), []any{alSym("or"), alSym("pair"), 1}},
									},
									[]any{alSym("store"), alSym("val"), alSym("pp"), 40, alSym("acc")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("i64->val"), []any{alSym("or"), []any{alSym("+"), alSym("pair"), 24}, 1}},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("s"),
											alSym("val"),
											[]any{alSym("call"), "rt_w2s_str_from_buf", alSym("nm"), alSym("n")},
										},
										[]any{
											alSym("entry"),
											alSym("val"),
											[]any{alSym("call"), "rt_b_cons", alSym("s"), alSym("addr")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("call"), "rt_b_cons", alSym("entry"), alSym("acc")},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 16}},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_apply_list",
			[]any{[]any{alSym("clo"), alSym("val")}, []any{alSym("args"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("clo")}, 7}, 4},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_notfn"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("tailcall"), "rt_w1s_apply", alSym("clo"), alSym("args"), 0, 0, 0},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_unpack_chunks",
			[]any{
				[]any{alSym("dst_start"), alSym("i64")},
				[]any{alSym("chunks"), alSym("val")},
				[]any{alSym("dst_end"), alSym("i64")},
			},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("p"), alSym("dst_start"), alSym("cur"), []any{alSym("val->i64"), alSym("chunks")}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("el"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
								8,
							},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
								16,
							},
						},
						[]any{
							alSym("$x13"),
							[]any{alSym("and"), alSym("el"), 7},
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
											alSym("$x8"),
											[]any{
												alSym("wide"),
												[]any{alSym("and"), alSym("cnt"), 4},
												alSym("mid"),
												[]any{alSym("and"), alSym("cnt"), 2},
												alSym("tail"),
												[]any{alSym("+"), alSym("wide"), alSym("mid")},
											},
											[]any{
												alSym("$x12"),
												alSym("wide"),
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("p")},
													0,
													[]any{alSym("trunc"), alSym("i32"), alSym("v")},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("mid"), 0},
												[]any{
													alSym("store"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("wide")}},
													0,
													[]any{
														alSym("trunc"),
														alSym("i16"),
														[]any{alSym("shr"), alSym("v"), []any{alSym("shl"), alSym("wide"), 3}},
													},
												},
											},
											[]any{
												alSym("$x12"),
												[]any{alSym("and"), alSym("cnt"), 1},
												[]any{
													alSym("$x4"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("tail")}},
													0,
													[]any{alSym("shr"), alSym("v"), []any{alSym("shl"), alSym("tail"), 3}},
												},
											},
											[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), alSym("cnt")}},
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
								[]any{alSym("ret"), -1},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), alSym("cur"), 7},
						[]any{alSym("!="), alSym("p"), alSym("dst_end")},
					},
					[]any{alSym("ret"), -1},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_install_jit",
			[]any{[]any{alSym("base"), alSym("i64")}, []any{alSym("pkg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64"), alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("pkg")}},
					[]any{alSym("fields"), alSym("ptr"), []any{alSym("alloca"), 48}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 6},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("cur"), 7}, 1},
						[]any{alSym("ret"), 0, 0, 0, 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cell"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}}},
							[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cell"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
							[]any{alSym("ret"), 0, 0, 0, 0},
						},
						[]any{
							alSym("storex"),
							alSym("i64"),
							alSym("fields"),
							alSym("i"),
							8,
							0,
							[]any{alSym("sar"), alSym("w"), 3},
						},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("load"), alSym("i64"), alSym("cell"), 16}},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("cur"), 7}, 1},
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
								16,
							},
							7,
						},
					},
					[]any{alSym("ret"), 0, 0, 0, 0},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("total"),
						[]any{alSym("load"), alSym("i64"), alSym("fields"), 0},
						alSym("code"),
						[]any{alSym("load"), alSym("i64"), alSym("fields"), 8},
						alSym("entry"),
						[]any{alSym("load"), alSym("i64"), alSym("fields"), 16},
						alSym("exports"),
						[]any{alSym("load"), alSym("i64"), alSym("fields"), 24},
						alSym("roots_lo"),
						[]any{alSym("load"), alSym("i64"), alSym("fields"), 32},
						alSym("roots_hi"),
						[]any{alSym("load"), alSym("i64"), alSym("fields"), 40},
						alSym("align_mask"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 65535, 4095},
						alSym("data_lo"),
						[]any{alSym("+"), alSym("base"), alSym("code")},
						alSym("end"),
						[]any{alSym("+"), alSym("base"), alSym("total")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<="), alSym("code"), 0},
							[]any{alSym("u>"), alSym("code"), 33488896},
							[]any{alSym("u>"), alSym("total"), 33554344},
							[]any{alSym("u>"), alSym("code"), alSym("total")},
							[]any{alSym("!="), []any{alSym("and"), alSym("code"), alSym("align_mask")}, 0},
							[]any{alSym("u>="), []any{alSym("-"), alSym("entry"), alSym("base")}, alSym("code")},
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("arch-id")}, 1},
								[]any{alSym("!="), []any{alSym("and"), alSym("entry"), 3}, 0},
							},
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("exports"), 0},
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("exports"), alSym("data_lo")},
									[]any{alSym("u>"), alSym("exports"), alSym("end")},
									[]any{alSym("u<"), []any{alSym("-"), alSym("end"), alSym("exports")}, 24},
									[]any{alSym("!="), []any{alSym("and"), alSym("exports"), 7}, 0},
								},
							},
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("roots_lo"), 0},
									[]any{alSym("!="), alSym("roots_hi"), 0},
								},
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("roots_lo"), alSym("data_lo")},
									[]any{alSym("u>"), alSym("roots_lo"), alSym("roots_hi")},
									[]any{alSym("u>"), alSym("roots_hi"), alSym("end")},
									[]any{
										alSym("!="),
										[]any{alSym("and"), []any{alSym("or"), alSym("roots_lo"), alSym("roots_hi")}, 7},
										0,
									},
								},
							},
						},
						[]any{alSym("ret"), 0, 0, 0, 0},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("darwin"),
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("mj"), alSym("i64"), []any{alSym("$x6"), alSym("base"), 33554344}},
									[]any{
										alSym("chunks"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
											8,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("mj"), 0},
										[]any{alSym("u<"), alSym("code"), 33488896},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("sys"),
												alSym("mmap"),
												[]any{alSym("+"), alSym("base"), alSym("code")},
												[]any{alSym("-"), 33488896, alSym("code")},
												3,
												50,
												-1,
												0,
											},
											[]any{alSym("+"), alSym("base"), alSym("code")},
										},
										[]any{alSym("ret"), 0, 0, 0, 0},
									},
								},
								[]any{alSym("call-void"), "rt_pal_jit_write_protect", 1},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("urc"),
										[]any{alSym("call"), "rt_w2s_unpack_chunks", alSym("base"), alSym("chunks"), alSym("end")},
									},
									[]any{alSym("call-void"), "rt_pal_jit_write_protect", 0},
									[]any{alSym("$x12"), alSym("urc"), []any{alSym("ret"), 0, 0, 0, 0}},
								},
								[]any{alSym("call-void"), "rt_pal_jit_icache_invalidate", alSym("base"), alSym("code")},
								[]any{
									alSym("$x13"),
									alSym("mj"),
									[]any{
										alSym("if"),
										[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("base"), alSym("code"), 5}, 0},
										[]any{alSym("ret"), 0, 0, 0, 0},
									},
								},
							},
						},
						[]any{
							alSym("portable"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("base")},
								33554344,
								alSym("total"),
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("chunks"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
											8,
										},
									},
								},
								[]any{
									alSym("$x12"),
									[]any{alSym("call"), "rt_w2s_unpack_chunks", alSym("base"), alSym("chunks"), alSym("end")},
									[]any{alSym("ret"), 0, 0, 0, 0},
								},
							},
							[]any{alSym("icache-flush"), alSym("base"), alSym("code")},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("base"), alSym("code"), 5}, 0},
								[]any{alSym("ret"), 0, 0, 0, 0},
							},
						},
					},
					[]any{
						alSym("$x3"),
						[]any{alSym("i64->ptr"), alSym("base")},
						33554408,
						alSym("roots_lo"),
						33554416,
						alSym("roots_hi"),
					},
					[]any{alSym("ret"), alSym("entry"), alSym("exports"), alSym("roots_lo"), alSym("roots_hi")},
				},
			},
		},
	}
}

// Compact Wave 2 sandbox JIT helper routines (part 3).
// local
func xaAirRtW2sJitG3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_jit_mmap",
			nil,
			alSym("i64"),
			[]any{
				alSym("impl"),
				[]any{
					alSym("darwin"),
					[]any{
						alSym("$x9"),
						[]any{alSym("mj"), []any{alSym("call"), "rt_pal_jit_alloc", 33554432}},
						[]any{
							alSym("$x11"),
							[]any{alSym("and"), []any{alSym(">"), alSym("mj"), 0}, []any{alSym("u<="), alSym("mj"), -4096}},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("=="),
									[]any{
										alSym("sys"),
										alSym("mmap"),
										[]any{alSym("+"), alSym("mj"), 33488896},
										65536,
										3,
										50,
										-1,
										0,
									},
									[]any{alSym("+"), alSym("mj"), 33488896},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mj")}, 33554344, 1},
								[]any{alSym("ret"), alSym("mj")},
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("mj"), 33554432},
						},
					},
				},
				[]any{alSym("portable")},
			},
			[]any{
				alSym("$x13"),
				[]any{alSym("arch-id")},
				[]any{
					alSym("$x9"),
					[]any{alSym("m"), []any{alSym("sys"), alSym("mmap"), 0, 33554432, 3, 98, -1, 0}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym(">"), alSym("m"), 0}, []any{alSym("u<="), alSym("m"), -4096}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<="), alSym("m"), 1515870975},
								[]any{alSym("u>"), []any{alSym("+"), alSym("m"), 33554432}, 1515870720},
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), 33554432},
							[]any{alSym("ret"), alSym("m")},
						},
					},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("m2"), []any{alSym("sys"), alSym("mmap"), 0, 33554432, 3, 34, -1, 0}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("m2"), 0}, []any{alSym("u>"), alSym("m2"), -4096}},
					[]any{alSym("ret"), -1},
				},
				[]any{alSym("ret"), alSym("m2")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_now_ns",
			nil,
			alSym("i64"),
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
				[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("sec"),
						[]any{alSym("load"), alSym("i64"), alSym("ts"), 0},
						alSym("nsec"),
						[]any{alSym("load"), alSym("i64"), alSym("ts"), 8},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("+"), []any{alSym("*"), alSym("sec"), 1000000000}, alSym("nsec")},
					},
				},
			},
		},
	}
}

// Compact Wave 2 sandbox pool routines (part 1).
// local
func xaAirRtW2sPoolG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_jit_acquire",
			nil,
			alSym("i64"),
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("$x9"),
						[]any{alSym("cells"), []any{alSym("call"), "rt_w2s_jit_cache_cells"}, alSym("i"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 2},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("sp"),
									[]any{alSym("+"), alSym("cells"), []any{alSym("+"), 24, []any{alSym("shl"), alSym("i"), 3}}},
									alSym("r"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("r"), 0},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0, alSym("r"), 0},
										[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), alSym("r")}},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("tailcall"), "rt_w2s_jit_mmap"},
					},
				},
				[]any{alSym("portable"), []any{alSym("tailcall"), "rt_w2s_jit_mmap"}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jit_release",
			[]any{[]any{alSym("base"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("$x9"),
						[]any{alSym("ext"), []any{alSym("$x6"), alSym("base"), 33554344}},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("ext"), 1048576},
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ext"), 0},
									[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("base"), alSym("ext"), 3}, 0},
								},
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("base"), 33554432},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("$x12"),
							alSym("ext"),
							[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("base")}, 0, alSym("ext")},
						},
						[]any{
							alSym("memset"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), 33554344}},
							0,
							88,
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("cells"), []any{alSym("call"), "rt_w2s_jit_cache_cells"}, alSym("i"), 0},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), 2},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{
										alSym("cas"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("cells"), []any{alSym("+"), 24, []any{alSym("shl"), alSym("i"), 3}}},
										},
										0,
										0,
										alSym("base"),
									},
									[]any{alSym("if"), alSym("ok"), []any{alSym("ret")}},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("base"), 33554432},
					},
				},
				[]any{alSym("portable"), []any{alSym("sys-void"), alSym("munmap"), alSym("base"), 33554432}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_freeze_chain_roots",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("node"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 400}},
						0,
					},
					alSym("changed"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("node"), 0},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("cur"),
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554408}, 0},
							alSym("hi"),
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554416}, 0},
						},
						[]any{
							alSym("$x12"),
							alSym("cur"),
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("cur"), alSym("hi")},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("v"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										alSym("fv"),
										[]any{alSym("call"), "rt_w1s_freeze_val", alSym("v")},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("!="), alSym("fv"), alSym("v")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, alSym("fv")},
										[]any{alSym("set!"), alSym("changed"), 1},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 8}},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("node"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
							0,
						},
					},
				},
				[]any{alSym("ret"), alSym("changed")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_freeze_chain_gc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("sb"),
					[]any{alSym("call"), "rt_w2s_freeze_enter"},
					alSym("gc"),
					[]any{alSym("call"), "rt_w2s_freeze_chain_roots"},
				},
				[]any{
					alSym("$x12"),
					alSym("gc"),
					[]any{
						alSym("progn"),
						[]any{alSym("tc-store"), alSym("is-major"), 1},
						[]any{alSym("call-void"), "rt_gc_entry"},
					},
				},
				[]any{alSym("call-void"), "rt_w2s_freeze_leave", alSym("sb"), alSym("gc")},
				[]any{alSym("ret"), alSym("gc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_cli_freeze",
			[]any{[]any{alSym("late"), alSym("i64")}},
			alSym("->"),
			nil,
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
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("node"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 400}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("node"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554352}},
							0,
						},
						2,
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("sb"),
						[]any{alSym("call"), "rt_w2s_freeze_enter"},
						alSym("moved"),
						[]any{alSym("call"), "rt_w2s_freeze_chain_roots"},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("moved"), 0}, []any{alSym("!="), alSym("late"), 0}},
						[]any{
							alSym("progn"),
							[]any{alSym("tc-store"), alSym("is-major"), 1},
							[]any{alSym("call-void"), "rt_gc_entry"},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("moved"), 0}, []any{alSym("=="), alSym("late"), 0}},
						[]any{alSym("call-void"), "rt_w1s_fwd_all_roots"},
					},
					[]any{
						alSym("tailcall"),
						"rt_w2s_freeze_leave",
						alSym("sb"),
						[]any{alSym("$x13"), alSym("late"), 0, alSym("moved")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jit_init_freeze",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w2s_cli_freeze", 0},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_freeze_enter",
			nil,
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("sb"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("slim"), alSym("i64"), []any{alSym("tc-load"), alSym("stack-limit")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("slim"), 0},
							[]any{alSym("u<="), []any{alSym("-"), []any{alSym("fp-get")}, 16384}, alSym("slim")},
						},
						[]any{alSym("call-void"), "rt_sb_stack_err"},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("tc_p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("tc-load"), alSym("base")}},
							},
							[]any{
								alSym("$x2"),
								alSym("cur_hp"),
								[]any{alSym("hp-get")},
								alSym("sbhp"),
								[]any{alSym("load"), alSym("i64"), alSym("tc_p"), 408},
								alSym("used"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("cur_hp"), alSym("sbhp")},
									[]any{alSym("-"), alSym("cur_hp"), alSym("sbhp")},
									0,
								},
								alSym("mlft"),
								[]any{alSym("load"), alSym("i64"), alSym("tc_p"), 336},
							},
						},
						[]any{
							alSym("$x3"),
							alSym("tc_p"),
							336,
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("used"), alSym("mlft")},
								0,
								[]any{alSym("-"), alSym("mlft"), alSym("used")},
							},
							408,
							alSym("cur_hp"),
							416,
							alSym("cur_hp"),
						},
					},
				},
				[]any{alSym("tc-store"), alSym("sandbox"), 0},
				[]any{alSym("ret"), alSym("sb")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_freeze_leave",
			[]any{[]any{alSym("$x7"), alSym("sb"), alSym("gc")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("sb"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym("=="), alSym("sb"), 2}, []any{alSym("!="), alSym("gc"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("tc_p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("tc-load"), alSym("base")}},
						},
						[]any{
							alSym("$x2"),
							alSym("cur_hp"),
							[]any{alSym("hp-get")},
							alSym("cur_hl"),
							[]any{alSym("hl-get")},
							alSym("mlft"),
							[]any{alSym("load"), alSym("i64"), alSym("tc_p"), 336},
						},
					},
					[]any{
						alSym("$x3"),
						alSym("tc_p"),
						368,
						alSym("cur_hl"),
						408,
						alSym("cur_hp"),
						416,
						alSym("cur_hp"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("mlft"), []any{alSym("-"), alSym("cur_hl"), alSym("cur_hp")}},
						[]any{alSym("hl-set"), []any{alSym("+"), alSym("cur_hp"), alSym("mlft")}},
					},
				},
			},
			[]any{alSym("tc-store"), alSym("sandbox"), alSym("sb")},
		},
	}
}

// Compact Wave 2 nursery THP routines (part 1).
// local
func xaAirRtW2sThpG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_nursery_soft_init",
			[]any{[]any{alSym("$x7"), alSym("base"), alSym("nb"), alSym("nsz")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("e"),
					[]any{alSym("+"), alSym("nb"), []any{alSym("call"), "rt_w1s_nursery_soft0", alSym("nsz")}},
					alSym("thp"),
					[]any{alSym("and"), []any{alSym("+"), alSym("base"), 4194303}, -2097152},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<="), alSym("e"), alSym("thp")},
						[]any{alSym("u>="), alSym("e"), []any{alSym("+"), alSym("nb"), alSym("nsz")}},
					},
					[]any{alSym("ret"), alSym("e")},
				},
				[]any{
					alSym("$x14"),
					[]any{alSym("u>="), alSym("thp"), []any{alSym("+"), alSym("nb"), 65536}},
					alSym("thp"),
				},
				[]any{
					alSym("call-void"),
					"rt_w2s_thp_advise",
					[]any{alSym("and"), []any{alSym("+"), alSym("nb"), 2097151}, -2097152},
					[]any{alSym("and"), []any{alSym("+"), alSym("e"), 2097151}, -2097152},
					15,
				},
				[]any{alSym("ret"), alSym("e")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_thp_advise",
			[]any{[]any{alSym("$x7"), alSym("lo"), alSym("hi"), alSym("advice")}},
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
								[]any{alSym("u<"), alSym("lo"), alSym("hi")},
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
								alSym("lo"),
								[]any{alSym("-"), alSym("hi"), alSym("lo")},
								alSym("advice"),
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
	}
}

// Compact Wave 2 qs prefault routines (part 1).
// local
func xaAirRtW2sQspG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_qs_prefault",
			[]any{[]any{alSym("$x7"), alSym("pf"), alSym("lo"), alSym("hi")}},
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
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_w1s_env_flag1", []any{alSym("data"), "rt_d_w1s_env_noprefault"}, 18},
						0,
					},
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
					alSym("rb"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
						0,
					},
					alSym("re"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_end"}},
						0,
					},
					alSym("start"),
					[]any{alSym("+"), alSym("rb"), 524288},
					alSym("e0"),
					[]any{
						alSym("$x40"),
						alSym("rb"),
						[]any{alSym("call"), "rt_w1s_nursery_soft0", []any{alSym("tc-load"), alSym("nursery-size")}},
						1048576,
					},
					alSym("e1"),
					[]any{alSym("if"), []any{alSym("u<"), alSym("e0"), alSym("re")}, alSym("e0"), alSym("re")},
					alSym("end"),
					[]any{
						alSym("if"),
						[]any{alSym("u<"), []any{alSym("+"), alSym("start"), 67108864}, alSym("e1")},
						[]any{alSym("+"), alSym("start"), 67108864},
						alSym("e1"),
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("rb"), 0},
						[]any{alSym("u<"), alSym("start"), alSym("end")},
						[]any{alSym("=="), []any{alSym("call"), "rt_w1s_init_code_span"}, 0},
					},
					[]any{alSym("call-void"), "rt_w1s_helper_spawn", 1, alSym("start"), alSym("end")},
				},
			},
			[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pf")}, 0, 1},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("call"), "rt_w1s_compile_run_p"}, 0},
				[]any{alSym("call-void"), "rt_w2s_qs_pf_kick", alSym("pf"), alSym("lo"), alSym("hi")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_qs_pf_kick",
			[]any{[]any{alSym("$x7"), alSym("pf"), alSym("lo"), alSym("hi")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{
						alSym("=="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pf")}, 0},
						1,
					},
					[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
					[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pf")}, 0, 1, 2},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("old"), 1},
						[]any{alSym("call-void"), "rt_w1s_helper_spawn", 1, alSym("lo"), alSym("hi")},
					},
				},
			},
			[]any{alSym("ret")},
		},
	}
}

// Raw compact isolate codec routine group for w2_sb.
// local
func xaAirRtW2sIcRaw() any {
	return append(
		xaAirRtW2sIcG1(),
		append(xaAirRtW2sIcG2(), append(xaAirRtW2sIcG3(), append(xaAirRtW2sIcG4(), xaAirRtW2sIcG5()))),
	)
}

// Raw compact isolate lifecycle routine group for w2_sb.
// local
func xaAirRtW2sIsoRaw() any {
	return append(
		xaAirRtW2sIsoG1(),
		append(xaAirRtW2sIsoG2(), append(xaAirRtW2sIsoG3(), xaAirRtW2sIsoG4())),
	)
}

// Raw compact sandbox JIT helper routine group for w2_sb.
// local
func xaAirRtW2sJitRaw() any {
	return append(xaAirRtW2sJitG1(), append(xaAirRtW2sJitG2(), xaAirRtW2sJitG3()))
}

// Raw compact sandbox pool routine group for w2_sb.
// local
func xaAirRtW2sPoolRaw() any {
	return xaAirRtW2sPoolG1()
}

// Raw compact nursery THP routine group for w2_sb.
// local
func xaAirRtW2sThpRaw() any {
	return xaAirRtW2sThpG1()
}

// Raw compact qs prefault routine group for w2_sb.
// local
func xaAirRtW2sQspRaw() any {
	return xaAirRtW2sQspG1()
}

// Public export returning Wave 2 isolate codec Alien-S v2 routines (eagerly expanded).
func xaAirRtW2sIsoCodecRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2sIcRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Public export returning Wave 2 isolate lifecycle Alien-S v2 routines (eagerly expanded).
func xaAirRtW2sIsoRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2sIsoRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Public export returning Wave 2 sandbox JIT helper Alien-S v2 routines (eagerly expanded).
func xaAirRtW2sJitHelpers() any {
	return xaAirRtW1nExpandList(xaAirRtW2sJitRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Public export returning Wave 2 sandbox pool Alien-S v2 routines (eagerly expanded).
func xaAirRtW2sPoolRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2sPoolRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Public export returning Wave 2 nursery THP Alien-S v2 routines (eagerly expanded).
func xaAirRtW2sNurseryThpRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2sThpRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Public export returning Wave 2 qs prefault Alien-S v2 routines (eagerly expanded).
func xaAirRtW2sQsPrefaultRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2sQspRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Public export concatenating all Wave 2 Sandbox Alien-S v2 routine groups for AIR runtime assembly (eagerly expanded).
func xaAirRtW2sRoutines() any {
	return xaAirRtW2sConcatRev(
		reverse(
			[]any{
				xaAirRtW2sGuardRoutines(),
				xaAirRtW2sJitHelpers(),
				xaAirRtW2sJevRoutines(),
				xaAirRtW2sSbRoutines(),
				xaAirRtW2sIsoCodecRoutines(),
				xaAirRtW2sIsoRoutines(),
				xaAirRtW2sPoolRoutines(),
				xaAirRtW2sNurseryThpRoutines(),
				xaAirRtW2sQsPrefaultRoutines(),
			},
		),
		nil,
	)
}

// Lazy Wave 2 Sandbox routine aggregator keeping all w2_sb/w2_sb_iso bodies unexpanded until reachable.
func xaAirRtW2sRoutinesLazy() any {
	return xaAirRtW2sConcatRev(
		reverse(
			[]any{
				xaAirRtW2sGuardRoutinesLazy(),
				xaAirRtW1nLazyList(xaAirRtW2sJitRaw(), alSym("w2p"), nil, nil),
				xaAirRtW2sJevRoutinesLazy(),
				xaAirRtW2sSbRoutinesLazy(),
				xaAirRtW1nLazyList(xaAirRtW2sIcRaw(), alSym("w2p"), nil, nil),
				xaAirRtW1nLazyList(xaAirRtW2sIsoRaw(), alSym("w2p"), nil, nil),
				xaAirRtW1nLazyList(xaAirRtW2sPoolRaw(), alSym("w2p"), nil, nil),
				xaAirRtW1nLazyList(xaAirRtW2sThpRaw(), alSym("w2p"), nil, nil),
				xaAirRtW1nLazyList(xaAirRtW2sQspRaw(), alSym("w2p"), nil, nil),
			},
		),
		nil,
	)
}

